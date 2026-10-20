function [strips, x, bboxes, fileIDs] = processLFA(dataDir, folderConcentration, selectedFiles, allowMissingConcentrations)
% processLFA  Extracts cropped LFA strips and their concentrations.
%
%   [strips, x] = processLFA(dataDir) scans the folder specified by
%   dataDir for image files (.jpg/.jpeg or .tif/.tiff). For each image, it detects
%   rectangular strip regions based on size, shape, and intensity criteria,
%   crops those regions, and returns them in a cell array 'strips'. The
%   corresponding concentration values are returned in the numeric vector 'x'.
%
%   In single-strip mode, each image is assumed to represent exactly one
%   LFA strip, and concentration values are looked up in a master Excel
%   file named "LFA Concentrations.xlsx" or "LFA Concentrations.csv"
%   (with columns [ID, Concentration]).
%   In multi-strip (grid) mode, each image has an accompanying .xlsx or .csv file
%   with a grid of concentrations; concentrations are assigned by spatial
%   location via the helper function assignConcentrationGrid.
%
% Inputs:
%   dataDir  – path to a directory containing:
%                  • Image files (.jpg/.jpeg or .tif/.tiff)
%                  • (Optional) Per-holder concentration grids named <imagename>.xlsx or <imagename>.csv
%                  • Master "LFA Concentrations.xlsx" or "LFA Concentrations.csv" with columns [ID, Concentration]
%
% Outputs:
%   strips   – M×1 cell array of cropped RGB strip images
%   x        – M×1 double vector of corresponding concentration values
%   bboxes   – M×4 array of bounding boxes [x y w h]
%   fileIDs  – M×1 cell array of filenames for each strip
%   folderConcentration : optional scalar concentration for every strip in
%                         every image in this folder (multi-strip scans).
%   allowMissingConcentrations : optional logical, default false. Test images
%                         without a concentration map receive NaN values.

    if nargin < 2
        folderConcentration = [];
    end
    if nargin < 3
        selectedFiles = [];
    end
    if nargin < 4
        allowMissingConcentrations = false;
    end
    validateattributes(allowMissingConcentrations, {'logical'}, {'scalar'});
    if ~isempty(folderConcentration)
        validateattributes(folderConcentration, {'numeric'}, ...
            {'scalar', 'real', 'finite', 'nonnegative'});
    end

    %% 1) Set detection parameters
    singleMapFiles    = {'LFA Concentrations.xlsx', ...
                         'LFA Concentrations.csv', ...
                         'LFA_concentrations.xlsx', ...
                         'LFA_concentrations.csv', ...
                         'LIFA_concentrations.xlsx', ...
                         'LIFA_concentrations.csv'};
    singleMapFile     = singleMapFiles{1};
    threshold_value   = 30;          % intensity threshold for background removal
    min_background_px = 1000;        % remove small background blobs
    se               = strel('disk',10); % structuring element for erosion
    minArea          = 500;          % minimum area for a connected component to be a strip
    maxAreaFrac      = 0.3;          % maximum fraction of image area a strip may occupy
    minEcc           = 0.90;         % minimum eccentricity (long, thin shape)
    minSolidity      = 0.70;         % minimum solidity (exclude very hollow shapes)
    minAspect        = 5;            % minimum aspect ratio (length:width)
    maxAspect        = 15;           % maximum aspect ratio

    %% 2) List only image files in dataDir
    D     = dir(dataDir);
    D     = D(~[D.isdir]);                  % remove subdirectories
    names = {D.name}.';
    isImg = endsWith(names, '.jpg',  'IgnoreCase', true) | ...
            endsWith(names, '.jpeg', 'IgnoreCase', true) | ...
            endsWith(names, '.tif',  'IgnoreCase', true) | ...
            endsWith(names, '.tiff', 'IgnoreCase', true) | ...
            endsWith(names, '.png', 'IgnoreCase', true) | ...
            endsWith(names, '.bmp', 'IgnoreCase', true);
    files = D(isImg);
    if ~isempty(selectedFiles)
        selectedFiles = string(selectedFiles);
        files = files(ismember(string({files.name}), selectedFiles));
        if numel(files) ~= numel(selectedFiles)
            error('One or more selected image files are missing from %s.', dataDir);
        end
    end
    N     = numel(files);

    %% 3) Load single-strip concentration lookup if present
    Tsingle = [];
    singleMapPath = '';
    for mapIdx = 1:numel(singleMapFiles)
        candidatePath = fullfile(dataDir, singleMapFiles{mapIdx});
        if exist(candidatePath, 'file') == 2
            singleMapFile = singleMapFiles{mapIdx};
            singleMapPath = candidatePath;
            break
        end
    end
    if exist(singleMapPath, 'file') == 2
        Tsingle = readtable(singleMapPath, ...
                            'TextType', 'string', ...
                            'VariableNamingRule', 'preserve');
        assert(any(strcmp(Tsingle.Properties.VariableNames, 'ID')), ...
               '%s must have an "ID" column.', singleMapFile);
    end

    %% 4) Initialize outputs
    strips  = cell(0,1);
    x       = [];
    bboxes  = [];
    fileIDs = {};

    %% 5) Process each image file
    for i = 1:N
        fname = files(i).name;
        [~, base] = fileparts(fname);
        origImg   = imread(fullfile(dataDir, fname));

        % Check if a per-holder concentration grid exists (multi-strip mode)
        gridFile = '';
        gridCandidates = {fullfile(dataDir, [base, '.xlsx']), ...
                          fullfile(dataDir, [base, '.csv'])};
        for gridIdx = 1:numel(gridCandidates)
            if exist(gridCandidates{gridIdx}, 'file') == 2
                gridFile = gridCandidates{gridIdx};
                break
            end
        end
        isGrid = ~isempty(gridFile) || ~isempty(folderConcentration);

        % Rotate image if necessary so strips lie horizontally (clockwise 90°)
        if isGrid
            [H0, W0, ~] = size(origImg);
            if W0 > H0
                img = imrotate(origImg, -90);  % rotate 90° clockwise
            else
                img = origImg;
            end
        else
            img = origImg;
        end

        [H, W, ~] = size(img);
        maxAreaPx = maxAreaFrac * H * W;

        % Build a cleaned binary mask to detect strip candidates
        gray = rgb2gray(img) > threshold_value;
        mask = bwareaopen(gray, min_background_px);
        mask = imfill(mask, 'holes');
        mask = imerode(mask, se);

        % Find connected components in the mask
        CC    = bwconncomp(mask);
        props = regionprops(CC, 'BoundingBox', 'Area', 'Eccentricity', 'Solidity');

        Areas  = [props.Area].';
        Eccs   = [props.Eccentricity].';
        Sols   = [props.Solidity].';
        BBoxes = reshape([props.BoundingBox], 4, []).';
        Wd     = BBoxes(:,3);
        Ht     = BBoxes(:,4);
        ARs    = max(Wd, Ht) ./ min(Wd, Ht);

        % Logical selection of components that satisfy all criteria
        sel = (Areas >= minArea) & (Areas <= maxAreaPx) & ...
              (Eccs  >= minEcc)  & (Sols  >= minSolidity) & ...
              (ARs   >= minAspect) & (ARs <= maxAspect);

        selProps = props(sel);

        % IMPORTANT: fail early if nothing detected (prevents downstream errors)
        if isempty(selProps)
            error('No strip detected in "%s".', fname);
        end

        %% Determine concentration(s) for the selected strip(s)
        if ~isempty(folderConcentration)
            localX = repmat(folderConcentration, numel(selProps), 1);
        elseif isGrid
            concTable = readmatrix(gridFile);
            localX    = assignConcentrationGrid(selProps, concTable);
        else
            if isempty(Tsingle)
                if allowMissingConcentrations
                    localX = nan(numel(selProps), 1);
                else
                    error('No single-strip map found for "%s".', fname);
                end
            else
                idx = find(Tsingle.ID == string(base), 1);
                if isempty(idx)
                    if allowMissingConcentrations
                        localX = nan(numel(selProps), 1);
                    else
                        error('No matching ID "%s" in %s.', base, singleMapFile);
                    end
                else
                    localX = repmat(Tsingle{idx, 2}, numel(selProps), 1);
                end
            end
        end

        % Calibration single-strip images keep the largest candidate. Test
        % mode retains all detected strips, including unlabeled multi-strip images.
        if ~isGrid && ~allowMissingConcentrations && numel(selProps) > 1
            [~, midx] = max([selProps.Area]);
            selProps = selProps(midx);
            localX   = localX(midx);
        end

        %% Crop each selected bounding box and append to outputs
        for k = 1:numel(selProps)
            bb = selProps(k).BoundingBox;
            croppedStrip = imcrop(img, bb);
            strips{end+1, 1} = croppedStrip;
            x(end+1, 1)      = localX(k);
            bboxes(end+1, :) = bb;
            fileIDs{end+1,1} = fname;
        end
    end
end

%% Helper function: assignConcentrationGrid
function stripConcs = assignConcentrationGrid(props, concTable)
% assignConcentrationGrid  Assign concentrations based on a 2-D grid.
%
%   stripConcs = assignConcentrationGrid(props, concTable) clusters strip
%   centroids and maps each detected strip to the appropriate grid entry.

    M = numel(props);
    if M == 0
        error('assignConcentrationGrid:NoStrips', ...
              'No strips were provided for grid assignment.');
    end

    cents   = zeros(M, 2);
    widths  = zeros(M, 1);
    heights = zeros(M, 1);

    for j = 1:M
        bb = props(j).BoundingBox;
        cents(j, :) = [bb(1) + bb(3)/2, bb(2) + bb(4)/2];
        widths(j)   = bb(3);
        heights(j)  = bb(4);
    end

    [R, C] = size(concTable);

    % Decide whether grid is arranged in rows or columns by comparing median dimensions
    if median(heights) > median(widths)
        % Strips are taller than wide → grid varies by rows
        useDim   = 2;  % cluster by y-coordinate
        orthDim  = 1;  % sort within each cluster by x-coordinate
        nGroups  = R;  % number of rows
        gridDesc = sprintf('%d row(s)', R);
    else
        % Strips are wider than tall → grid varies by columns
        useDim   = 1;  % cluster by x-coordinate
        orthDim  = 2;  % sort within each cluster by y-coordinate
        nGroups  = C;  % number of columns
        gridDesc = sprintf('%d column(s)', C);
    end

    % Safety check: kmeans needs at least one point per group
    if M < nGroups
        error('assignConcentrationGrid:TooFewStrips', ...
              'Detected %d strip(s), but concentration grid expects %s. Check detection thresholds or the grid file.', ...
              M, gridDesc);
    end

    labels = kmeans(cents(:, useDim), nGroups, 'Replicates', 5);

    meds = arrayfun(@(g) median(cents(labels == g, useDim)), 1:nGroups).';
    [~, order] = sort(meds);

    stripConcs = nan(M, 1);
    for g = 1:nGroups
        members = find(labels == order(g));
        [~, so] = sort(cents(members, orthDim), 'ascend');
        for r = 1:numel(so)
            idx = members(so(r));
            if useDim == 1
                % Grid arranged in columns: row index = r, column index = g
                if r <= R
                    stripConcs(idx) = concTable(r, g);
                end
            else
                % Grid arranged in rows: row index = g, column index = r
                if r <= C
                    stripConcs(idx) = concTable(g, r);
                end
            end
        end
    end
end
