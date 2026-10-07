%function [stdTestlineMasks, windowScoresList, bestCols] = standardizeTestlineMask( ...
    %testlineMasks, scoreMaps, outlierFlags, x)
function [stdTestlineMasks, windowScoresList, bestCols] = standardizeTestlineMask( ...
    testlineMasks, scoreMaps, outlierFlags, x, fixedWstd, fixedHstd)
% STANDARDIZETESTLINEMASK — fixed width, detector-anchored, area-max placement
% Inputs:
%   testlineMasks  Nx1 cell logical  (detector masks; define the span)
%   scoreMaps      Nx1 cell double   (smoothed score maps)
%   outlierFlags     Nx1 logical       (true => trough; maximize negative profile)
%   x              Nx1 double        (used only to pool Wstd/Hstd from top 30%)
%
% Outputs:
%   stdTestlineMasks  Nx1 cell logical  (final standardized rectangles)
%   windowScoresList  Nx1 cell double   (scalar mean score in final window)
%   bestCols          Nx1 double        (left edge of final window)

    N = numel(testlineMasks);

    % Optional fixed window geometry.
    %
    % Calibration calls normally leave these empty, so Wstd/Hstd are
    % learned exactly as before.
    %
    % Test/inference calls supply the dimensions learned from calibration.

    if nargin < 5
        fixedWstd = [];
    end

    if nargin < 6
        fixedHstd = [];
    end

    if xor(isempty(fixedWstd), isempty(fixedHstd))
        error('standardizeTestlineMask:FixedGeometry', ...
            'fixedWstd and fixedHstd must either both be supplied or both be empty.');
    end

    useFixedGeometry = ...
        ~isempty(fixedWstd) && ~isempty(fixedHstd);

    % ---- Input length checks (prevents silent misalignment) ----
    assert(numel(scoreMaps)  == N, 'standardizeTestlineMask: scoreMaps must have N cells.');
    assert(numel(outlierFlags) == N, 'standardizeTestlineMask: outlierFlags must have length N.');
    assert(numel(x)          == N, 'standardizeTestlineMask: x must have length N.');

    if useFixedGeometry

        % TEST / INFERENCE MODE
        %
        % Reuse geometry learned from the calibration data.
        Wstd = max(1, round(fixedWstd));
        Hstd = max(1, round(fixedHstd));

    else
        %% ----- Pool Wstd and Hstd from top 30% by x -----
        validIdx = find(~isnan(x));
        if isempty(validIdx)
            highIdx = 1:N;
        else
            [~, order] = sort(x(validIdx), 'descend');
            H = ceil(numel(validIdx)*0.30);
            highIdx = validIdx(order(1:H));
        end

        widths  = zeros(numel(highIdx),1);
        heights = zeros(numel(highIdx),1);
        for k = 1:numel(highIdx)
            M0 = testlineMasks{highIdx(k)};
            widths(k) = sum(any(M0,1));                 % detector width (columns)

            [rAll,~] = find(M0);
            if isempty(rAll)
                heights(k) = 1;
            else
                Hi = size(M0,1);
                r0 = ceil(0.10*Hi); r1 = floor(0.90*Hi);
                inC = rAll>=r0 & rAll<=r1;
                rs  = rAll(inC);
                if isempty(rs)
                    heights(k) = max(rAll)-min(rAll)+1;
                else
                    heights(k) = max(rs)-min(rs)+1;
                end
            end
        end
        Wstd = max(1, round(median(widths)));
        Hstd = max(1, round(median(heights)));
    end

    % must match the visualizer
    smoothWinFrac = 0.01;   % small optional smoothing (no baseline subtraction)
    alphaOverlap  = 0.60;   % fallback: require ≥60% overlap with detector

    stdTestlineMasks = cell(N,1);
    windowScoresList = cell(N,1);
    bestCols         = nan(N,1);

    for i = 1:N
        S    = scoreMaps{i};
        Mdet = testlineMasks{i};

        % ---- Robust empty handling: ensure output mask matches score map size if available ----
        if isempty(S) || isempty(Mdet)
            if ~isempty(S)
                stdTestlineMasks{i} = false(size(S));
            else
                stdTestlineMasks{i} = false(size(Mdet));
            end
            windowScoresList{i} = NaN;
            bestCols(i) = NaN;
            continue
        end

        [Hi, Wi] = size(S);
        isOutlier  = logical(outlierFlags(i));

        % ---- Detector span (columns) ----
        detCols = find(any(Mdet,1));
        if isempty(detCols)
            spanMin = 1; spanMax = Wi;
        else
            spanMin = min(detCols); spanMax = max(detCols);
        end

        % ---- Vertical placement: center of detector rows; fixed Hstd ----
        detRows = find(any(Mdet,2));
        if isempty(detRows)
            centerMask = round(Hi/2);
        else
            centerMask = round((min(detRows)+max(detRows))/2);
        end

        Huse = min(Hstd, Hi);
        rStart = max(1, ...
                min(centerMask - floor(Huse/2), ...
                    Hi - Huse + 1));

        %rStart = max(1, min(centerMask - floor(Huse/2), Hi - Huse + 1));
        rEnd   = rStart + Huse - 1;

        % ---- Lane profile from the SAME rows we will quantify (raw) ----
        colProf = mean(S(rStart:rEnd, :), 1);      % no baseline subtraction
        if smoothWinFrac > 0
            sw = max(3, round(Wi * smoothWinFrac));
            if mod(sw,2)==0, sw = sw+1; end
            colProf = smoothdata(colProf, 'movmean', sw);
        end

        % Objective profile (flip for outliers to seek troughs)
        objProf = colProf;
        if isOutlier
            objProf = -objProf;
        end

        % ---- Robustness: avoid NaNs/Infs breaking cumsum/areas ----
        objProf(~isfinite(objProf)) = 0;

        % ---- Fixed window width for ALL strips ----
        W = min(Wstd, Wi);                         % guard if image narrower

        % ---- Candidate left edges: fit image & center inside span ----
        if Wi < W
            L = 1;                                 % degenerate: occupy full width
        else
            leftAll  = 1:(Wi - W + 1);
            centers  = leftAll + (W-1)/2;          % supports even/odd widths

            % primary constraint: window center inside detector span
            centerOK = (centers >= (spanMin - 0.5)) & (centers <= (spanMax + 0.5));
            Lcands   = leftAll(centerOK);

            if isempty(Lcands)
                % fallback: require ≥ alphaOverlap of window inside detector span
                ov = max(0, min(leftAll+W-1, spanMax) - max(leftAll, spanMin) + 1);
                Lcands = leftAll( ov >= max(1, round(alphaOverlap*W)) );
                if isempty(Lcands)
                    % final fallback: closest-to-span center that fits image
                    [~,k] = min(abs(centers - min(max((spanMin+spanMax)/2,1),Wi)));
                    Lcands = leftAll(k);
                end
            end

            % exact sliding-area among allowed candidates (objective = objProf)
            cs = [0, cumsum(objProf)];
            areas = cs(Lcands + W) - cs(Lcands);

            % strict argmax; tie-break by leftmost equal-maximum
            [~, im] = max(areas);
            L = Lcands(im);
            epsA = max(1e-12, 1e-6 * max(abs(areas)));
            ties = find(areas >= areas(im) - epsA);
            if numel(ties) > 1
                L = Lcands(ties(1));   % leftmost among equal maxima
            end
        end
        R = L + W - 1;

        % ---- Build standardized mask & outputs ----
        rect = false(size(S));
        rect(rStart:rEnd, L:R) = true;
        stdTestlineMasks{i} = rect;

        % Quantification uses the score map mean (not objProf)
        windowScoresList{i} = mean(S(rStart:rEnd, L:R), 'all');
        bestCols(i)         = L;
    end
end
