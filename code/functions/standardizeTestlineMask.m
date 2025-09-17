function [stdTestlineMasks, windowScoresList, bestCols] = standardizeTestlineMask( ...
    testlineMasks, scoreMaps, ghostFlags, x)
%STANDARDIZETESTLINEMASK Aligns all test‐line (and ghost) masks to a common
% fixed size [Hstd × Wstd], positioning each rectangle to maximize (or
% minimize, for ghosts) the mean score within each fixed Hstd×Wstd block,
% **with the rectangle always anchored within the original mask’s horizontal span**.
%
% Inputs:
%   testlineMasks  – Nx1 cell array of binary masks (one per strip)
%   scoreMaps      – Nx1 cell array of corresponding score maps
%   ghostFlags     – Nx1 logical vector; true for ghost lines
%   x              – Nx1 vector of concentration values (may contain NaNs)
%
% Outputs:
%   stdTestlineMasks – Nx1 cell array of standardized rectangular masks
%   windowScoresList – Nx1 cell array of 1×Mi vectors of window mean‐scores
%   bestCols         – Nx1 vector of chosen start‐column indices

    N = numel(testlineMasks);

    %% 1. Identify top 30% “high‐conc” strips
    validIdx = find(~isnan(x));
    if isempty(validIdx)
        highIdx = 1:N;
    else
        [~, order] = sort(x(validIdx), 'descend');
        H = ceil(numel(validIdx)*0.30);
        highIdx = validIdx(order(1:H));
    end

    %% 2. Compute standard width Wstd
    widths = zeros(numel(highIdx),1);
    for k = 1:numel(highIdx)
        M0 = testlineMasks{highIdx(k)};
        widths(k) = sum(any(M0,1));
    end
    Wstd = max(1, round(median(widths)));

    %% 3. Compute standard height Hstd from mask‐rows (central 80%)
    heights = zeros(numel(highIdx),1);
    for k = 1:numel(highIdx)
        M0 = testlineMasks{highIdx(k)};
        [rAll,~] = find(M0);
        if isempty(rAll)
            heights(k) = 1;
            continue;
        end
        Hi = size(M0,1);
        r0 = ceil(0.10*Hi);
        r1 = floor(0.90*Hi);
        inCentral = rAll >= r0 & rAll <= r1;
        rs = rAll(inCentral);
        if isempty(rs)
            heights(k) = max(rAll)-min(rAll)+1;
        else
            heights(k) = max(rs)-min(rs)+1;
        end
    end
    Hstd = max(1, round(median(heights)));

    %% 4. Slide & place Hstd×Wstd rectangles on each strip
    stdTestlineMasks  = cell(N,1);
    windowScoresList = cell(N,1);
    bestCols         = nan(N,1);

    for i = 1:N
        S       = scoreMaps{i};
        M0      = testlineMasks{i};
        isGhost = ghostFlags(i);

        if isempty(S) || isempty(M0)
            stdTestlineMasks{i}  = false(size(M0));
            windowScoresList{i} = [];
            continue;
        end

        [Hi, Wi] = size(S);

        % Determine mask's vertical center
        [rAll,~] = find(M0);
        if isempty(rAll)
            centerMask = round(Hi/2);
        else
            centerMask = round((min(rAll)+max(rAll))/2);
        end

        % Vertical placement
        rStart = max(1, min(centerMask - floor(Hstd/2), Hi - Hstd + 1));
        rEnd   = rStart + Hstd - 1;

        % Determine horizontal span of original mask
        maskCols = find(any(M0,1));
        maskMin  = min(maskCols);
        maskMax  = max(maskCols);

        % Horizontal search range: ensure left edge stays within [maskMin .. maskMax-Wstd+1]
        startMin = maskMin;
        startMax = maskMax - Wstd + 1;
        if startMax < startMin
            % mask narrower than Wstd: clamp to maskMin
            offsets = maskMin;
        else
            offsets = startMin:startMax;
        end

        numOff = numel(offsets);
        windowScores = nan(1,numOff);

        % initialize best score so it always updates
        if isGhost
            bestScore = +inf;
        else
            bestScore = -inf;
        end
        bestCol   = offsets(1);

        % Slide window over allowed offsets
        for idxOff = 1:numOff
            cStart = offsets(idxOff);
            cEnd   = min(Wi, cStart + Wstd - 1);

            % Score over the full fixed Hstd×Wstd block
            patch = S(rStart:rEnd, cStart:cEnd);
            mval  = mean(patch(:));
            windowScores(idxOff) = mval;

            % update best
            if (~isGhost && mval > bestScore) || (isGhost && mval < bestScore)
                bestScore = mval;
                bestCol   = cStart;
            end
        end

        % store diagnostics
        windowScoresList{i} = windowScores;
        bestCols(i)         = bestCol;

        % build standardized mask
        rect = false(Hi, Wi);
        cStart = bestCol;
        cEnd   = min(Wi, cStart + Wstd - 1);
        rect(rStart:rEnd, cStart:cEnd) = true;
        stdTestlineMasks{i} = rect;
    end
end
