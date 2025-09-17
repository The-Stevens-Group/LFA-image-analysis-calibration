function [strips, x, bboxes, fileIDs] = processLFIA(dataDir)% hng
% processLFIA  Extracts cropped LFIA strips and their concentrations.
%
%   [strips, x] = processLFIA(dataDir) scans the folder specified by
%   dataDir for image files (.jpg or .tif). For each image, it detects
%   rectangular strip regions based on size, shape, and intensity criteria,
%   crops those regions, and returns them in a cell array 'strips'. The
%   corresponding concentration values are returned in the numeric vector 'x'.
%
%   In single‐strip mode, each image is assumed to represent exactly one
%   LFIA strip, and concentration values are looked up in a master Excel
%   file named "LFIA Concentrations.xlsx" (with columns [ID, Concentration]).
%   In multi‐strip (grid) mode, each image has an accompanying .xlsx file
%   with a grid of concentrations; concentrations are assigned by spatial
%   location via the helper function assignConcentrationGrid.
%
% Inputs:
%   dataDir  – path to a directory containing:
%                  • Image files (.jpg or .tif)
%                  • (Optional) Per-holder Excel grids named <imagename>.xlsx
%                  • Master “LFIA Concentrations.xlsx” with columns [ID, Concentration]
%
% Outputs:
%   strips   – M×1 cell array of cropped RGB strip images
%   x        – M×1 double vector of corresponding concentration values
%
% Example usage:
%   dataDir = 'C:\Users\Me\LFIA_Data';
%   [strips, x] = processLFIA(dataDir);

    %% 1) Set detection parameters
    singleMapFile   = 'LFIA Concentrations.xlsx'; 
    threshold_value = 30;          % intensity threshold for background removal
    min_background_px = 1000;      % remove small background blobs
    se = strel('disk',10);         % structuring element for erosion
    minArea       = 500;           % minimum area for a connected component to be a strip
    maxAreaFrac   = 0.3;           % maximum fraction of image area a strip may occupy
    minEcc        = 0.90;          % minimum eccentricity (long, thin shape)
    minSolidity   = 0.70;          % minimum solidity (exclude very hollow shapes)
    minAspect     = 5;             % minimum aspect ratio (length:width)
    maxAspect     = 15;            % maximum aspect ratio

    %% 2) List only image files (.jpg or .tif) in dataDir
    D     = dir(dataDir);
    D     = D(~[D.isdir]);                  % remove subdirectories
    names = {D.name}.';                     
    isImg = endsWith(names, '.jpg', 'IgnoreCase', true) ...
          | endsWith(names, '.tif', 'IgnoreCase', true);
    files = D(isImg);                        % struct array of image files
    N     = numel(files);                    % total number of image files

    %% 3) Load single-strip concentration lookup if present
    Tsingle = []; 
    singleMapPath = fullfile(dataDir, singleMapFile);
    if exist(singleMapPath, 'file') == 2
        % Read the Excel file into a table, preserving text types
        Tsingle = readtable(singleMapPath, ...
                            'TextType', 'string', ...
                            'VariableNamingRule', 'preserve');
        % Verify that there is an "ID" column
        assert(any(strcmp(Tsingle.Properties.VariableNames, 'ID')), ...
               'LFIA Concentrations.xlsx must have an "ID" column.');
    end

    %% 4) Initialize outputs
    strips = cell(0,1);  % will grow to M×1 cell array of RGB images
    x      = [];         % will grow to M×1 double vector of concentrations
    % hng
    bboxes = [];         % M×4 array of bounding boxes [x y w h]
    fileIDs = {};         % filenames for each strip


    %% 5) Process each image file
    for i = 1:N
        fname = files(i).name;
        [~, base] = fileparts(fname);
        origImg   = imread(fullfile(dataDir, fname));  % read RGB image

        % Check if a per-holder Excel grid exists (multi-strip mode)
        gridFile = fullfile(dataDir, [base, '.xlsx']);
        isGrid   = (exist(gridFile, 'file') == 2);

        % Rotate image if necessary so strips lie horizontally
        if isGrid
            [H0, W0, ~] = size(origImg);
            if W0 > H0
                img = imrotate(origImg, -90);  % rotate 90° CCW
            else
                img = origImg;
            end
        else
            img = origImg;
        end

        [H, W, ~] = size(img);
        maxAreaPx = maxAreaFrac * H * W;  % maximum allowed area for a strip

        % Build a cleaned binary mask to detect strip candidates
        gray = rgb2gray(img) > threshold_value;  % foreground mask by threshold
        mask = bwareaopen(gray, min_background_px);  % remove small blobs
        mask = imfill(mask, 'holes');                 % fill holes
        mask = imerode(mask, se);                     % erode to separate objects

        % Find connected components in the mask
        CC    = bwconncomp(mask);
        props = regionprops(CC, 'BoundingBox', 'Area', 'Eccentricity', 'Solidity');

        % Compute shape metrics and select components that resemble strips
        Areas  = [props.Area].';                   
        Eccs   = [props.Eccentricity].';           
        Sols   = [props.Solidity].';               
        BBoxes = reshape([props.BoundingBox], 4, []).';  % each row: [x y w h]
        Wd     = BBoxes(:,3);  % width of each bounding box
        Ht     = BBoxes(:,4);  % height of each bounding box
        ARs    = max(Wd, Ht) ./ min(Wd, Ht);  % aspect ratio (≥1)

        % Logical selection of components that satisfy all criteria
        sel = (Areas   >= minArea)       & ...
              (Areas   <= maxAreaPx)     & ...
              (Eccs    >= minEcc)        & ...
              (Sols    >= minSolidity)   & ...
              (ARs     >= minAspect)     & ...
              (ARs     <= maxAspect);
        selProps = props(sel);  % only keep those regions

        %% Determine concentration(s) for the selected strip(s)
        if isGrid
            % Multi-strip mode: read the concentration grid as a numeric matrix
            concTable = readmatrix(gridFile);
            localX    = assignConcentrationGrid(selProps, concTable);
        else
            % Single-strip mode: look up in the master Tsingle table
            if isempty(Tsingle)
                error('No single-strip map found for "%s".', fname);
            end
            idx = find(Tsingle.ID == string(base), 1);
            if isempty(idx)
                error('No matching ID "%s" in %s.', base, singleMapFile);
            end
            % Assign the same concentration to all detected components
            localX = repmat(Tsingle{idx, 2}, numel(selProps), 1);
        end

        % If single-strip mode but multiple candidates were found, keep only the largest
        if ~isGrid && numel(selProps) > 1
            [~, midx] = max([selProps.Area]);
            selProps = selProps(midx);
            localX   = localX(midx);
        elseif isempty(selProps)
            error('No strip detected in %s.', fname);
        end

        %% Crop each selected bounding box and append to outputs
        for k = 1:numel(selProps)
            bb = selProps(k).BoundingBox;  % [x y w h]
            croppedStrip = imcrop(img, bb);
            strips{end+1, 1} = croppedStrip;  % append cropped image
            x(end+1, 1)      = localX(k);    % append concentration value
            % hng
            bboxes(end+1, :) = bb;             % append bounding box
            fileIDs{end+1,1}  = fname;  % keep original file name
        end
    end
end

%% Helper function: assignConcentrationGrid
function stripConcs = assignConcentrationGrid(props, concTable)
% assignConcentrationGrid  Assign concentrations based on a 2-D grid.
%
%   stripConcs = assignConcentrationGrid(props, concTable) takes:
%     props     – array of regionprops structs (each has BoundingBox)
%     concTable – R×C numeric matrix of concentrations
%
%   It clusters the component centroids along the “grid dimension” (rows or columns),
%   sorts them, and maps each component to the appropriate entry in concTable. Returns
%   an M×1 vector of concentration values, where M = numel(props).

    M       = numel(props);
    cents   = zeros(M, 2);   % will hold [xCenter, yCenter] for each component
    widths  = zeros(M, 1);
    heights = zeros(M, 1);

    for j = 1:M
        bb = props(j).BoundingBox;  
        % Compute centroid of bounding box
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
    else
        % Strips are wider than tall → grid varies by columns
        useDim   = 1;  % cluster by x-coordinate
        orthDim  = 2;  % sort within each cluster by y-coordinate
        nGroups  = C;  % number of columns
    end

    % Cluster component centroids into nGroups using kmeans along the “grid dimension”
    labels = kmeans(cents(:, useDim), nGroups, 'Replicates', 5);

    % Compute median coordinate per cluster to figure out ordering
    meds = arrayfun(@(g) median(cents(labels == g, useDim)), 1:nGroups)';

    % Sort cluster labels by their median coordinate
    [~, order] = sort(meds);

    stripConcs = nan(M, 1);
    for g = 1:nGroups
        members = find(labels == order(g));            % indices of components in cluster g
        % Sort those members along the orthogonal dimension
        [~, so] = sort(cents(members, orthDim), 'ascend');
        for r = 1:numel(so)
            idx = members(so(r));  
            if useDim == 1
                % Grid is arranged in C columns: row index = r, column index = g
                if r <= R
                    stripConcs(idx) = concTable(r, g);
                end
            else
                % Grid is arranged in R rows: row index = g, column index = r
                if r <= C
                    stripConcs(idx) = concTable(g, r);
                end
            end
        end
    end
end
