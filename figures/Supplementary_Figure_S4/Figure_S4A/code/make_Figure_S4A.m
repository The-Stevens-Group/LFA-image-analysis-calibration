clear; close all; clc;

% Run from PROJECT ROOT.
root = pwd;
procPath = fullfile(root, 'data', 'processed_data', '40nm_AuNP', 'processed_40nm_AuNP.mat');
outDir = fullfile(root, 'figures', 'Supplementary_Figure_S4', 'Figure_S4A', 'raw_figure');
% if ~exist(outDir, 'dir'), mkdir(outDir); end
stripPosition = 3;
panelKind = 'A';
figurePanel = 'S4A';

S = load(procPath);
i = S.idx_S2Fig1(stripPosition);
Img = S.rotatedStrips{i};
Mstrip = S.stripMasks{i};
Smap = S.scoreMaps{i};
Mdet = S.testlineMasks{i};
Mstd = S.stdTestlineMasks{i};

switch panelKind
    case 'A'
        suffix = 'deskewed_strip';
        [fig, ax] = imageCanvas();
        imshow(Img, 'Parent', ax); hold(ax, 'on');
        % Draw the axis from the original mask after the deskew rotation.
        p = S.imageProcessingParams;
        axisMask = rgb2gray(S.rawStrips{i}) > p.maskThreshold;
        axisMask = imfill(axisMask, 'holes');
        axisMask = bwareaopen(axisMask, p.minArea);
        axisMask = imerode(axisMask, strel('disk', p.erosionRadius));
        axisMask = bwareafilt(axisMask, 1);
        rawProps = regionprops(axisMask, 'Orientation');
        if ~isempty(rawProps)
            axisMask = imrotate(axisMask, -rawProps.Orientation, 'nearest', 'crop');
        end
        props = regionprops(axisMask, 'Area', 'Orientation', 'Centroid', 'MajorAxisLength');
        if ~isempty(props)
            [~, k] = max([props.Area]); props = props(k);
            theta = deg2rad(props.Orientation);
            Laxis = 0.9 * props.MajorAxisLength;
            cx = props.Centroid(1); cy = props.Centroid(2);
            plot(ax, [cx - (Laxis/2)*cos(theta), cx + (Laxis/2)*cos(theta)], ...
                [cy - (Laxis/2)*sin(theta), cy + (Laxis/2)*sin(theta)], ...
                'g-', 'LineWidth', 1.0);
            plot(ax, cx, cy, 'wo', 'MarkerSize', 8, 'MarkerFaceColor', 'g');
            thetaRounded = round(props.Orientation);
            if thetaRounded == 0, thetaRounded = 0; end % Avoid negative zero.
            text(ax, cx, cy - 18, sprintf('\\theta = %.0f^\\circ', thetaRounded), ...
                'Color', 'k', 'FontSize', 10, 'HorizontalAlignment', 'center', ...
                'VerticalAlignment', 'middle', 'Clipping', 'off');
        end
        sizeImageFigure(fig);

    case 'B'
        suffix = 'blank_deflated_image';
        [fig, ax] = imageCanvas();
        [h, w, ~] = size(Img);
        pixels = im2double(reshape(Img, [], 3));
        D1 = pixels - S.blankMean;
        D2 = D1 - (D1 * S.blankLatent) * S.blankLatent';
        Ic = reshape(D2, h, w, 3);
        M3 = repmat(Mstrip, [1 1 3]);
        Ic(~M3) = 0;
        vals = Ic(M3); if isempty(vals), vals = Ic(:); end
        lo = prctile(vals, 1); hi = prctile(vals, 99);
        Ic = min(max((Ic - lo) ./ max(hi - lo, eps), 0), 1);
        imshow(Ic, 'Parent', ax);
        sizeImageFigure(fig);

    case 'C'
        suffix = 'score_map';
        [fig, ax] = imageCanvas();
        ImgScore = Smap;
        ImgScore(~Mstrip) = 0;
        imshow(ImgScore, [], 'Parent', ax);
        sizeImageFigure(fig);

    case 'D'
        suffix = 'profile_baseline';
        [fig, ax] = plotCanvas(3.25, 1.35);
        [~, W] = size(Smap);
        [rStart, rEnd] = stdRows(Mstd, size(Smap, 1));
        colProf = mean(Smap(rStart:rEnd, :), 1);
        baseline = movmedian(colProf, oddWindow(round(0.20 * W), 3));
        plot(ax, 1:W, colProf, '-', 'Color', [0 0 0], 'LineWidth', 1.0);
        plot(ax, 1:W, baseline, '--', 'Color', [0.40 0.55 0.70], 'LineWidth', 0.9);
        xlim(ax, [1 W]); xlabel(ax, 'column'); ylabel(ax, 'score (a.u.)');
        legend(ax, {'column profile', 'baseline'}, 'Box', 'off', 'Location', 'northeast');
        ytickformat(ax, '%.2f'); grid(ax, 'on');
        sizePlotFigure(fig, 3.25, 1.35);

    case 'E'
        suffix = 'localization_evidence';
        [fig, ax] = plotCanvas(3.25, 1.35);
        [~, W] = size(Smap);
        [rStart, rEnd] = stdRows(Mstd, size(Smap, 1));
        colProf = mean(Smap(rStart:rEnd, :), 1);
        baseline = movmedian(colProf, oddWindow(round(0.20 * W), 3));
        diffProfile = colProf - baseline;
        relPos = linspace(0, 1, W);
        priorVec = interp1(S.priorBins, S.priorRel, relPos, 'linear', 0);
        like = max(diffProfile, 0);
        like = smoothdata(like, 'movmean', oddWindow(round(0.01 * W), 3));
        amp = prctile(abs(diffProfile), 95); if ~(amp > 0), amp = 1; end
        priorS = (priorVec ./ (max(priorVec) + eps)) * amp;
        likeS = (like ./ (max(like) + eps)) * amp;
        postRaw = priorVec(:) .* like(:);
        postS = (postRaw ./ (max(postRaw) + eps)) * amp;
        hPrior = plot(ax, 1:W, priorS, '-', 'Color', [0.55 0.60 0.00], 'LineWidth', 1.2);
        hLike = plot(ax, 1:W, likeS, '-', 'Color', [0.00 0.45 0.70], 'LineWidth', 1.4);
        hPost = plot(ax, 1:W, postS, '-', 'Color', [0.60 0.20 0.70], 'LineWidth', 1.6);
        [spanMin, spanMax] = detectorSpan(Mdet, W);
        yl = ylim(ax);
        hSpan = patch(ax, [spanMin spanMax spanMax spanMin], [yl(1) yl(1) yl(2) yl(2)], ...
            [0.95 0.60 0.30], 'EdgeColor', 'none', 'FaceAlpha', 0.18);
        uistack(hSpan, 'bottom');
        xlim(ax, [1 W]); xlabel(ax, 'column'); ylabel(ax, 'relative evidence (a.u.)');
        legend(ax, [hPrior hLike hPost hSpan], ...
            {'prior weight', 'likelihood', 'posterior score', 'test line range'}, ...
            'Box', 'off', 'Location', 'northeast');
        ytickformat(ax, '%.3f'); grid(ax, 'on');
        sizePlotFigure(fig, 3.25, 1.35);

    case 'F'
        suffix = 'sliding_window';
        [fig, ax] = plotCanvas(3.25, 1.35);
        [~, W] = size(Smap);
        [rStart, rEnd] = stdRows(Mstd, size(Smap, 1));
        Wstd = stdWidth(Mstd, W);
        [spanMin, spanMax] = detectorSpan(Mdet, W);
        objProf = mean(Smap(rStart:rEnd, :), 1);
        if getOutlierFlag(S, i), objProf = -objProf; end
        area = conv(objProf, ones(1, Wstd), 'valid') ./ Wstd;
        Lvals = 1:(W - Wstd + 1);
        centers = Lvals + (Wstd - 1) / 2;
        allowed = (centers >= (spanMin - 0.5)) & (centers <= (spanMax + 0.5));
        areaPlot = area; areaPlot(~allowed) = NaN;
        [L, R] = chooseWindow(W, Wstd, spanMin, spanMax, area, getBestCol(S, i));
        hObj = plot(ax, 1:W, objProf, '-', 'Color', [0.45 0.45 0.45], 'LineWidth', 1.0);
        hArea = plot(ax, centers, areaPlot, '-', 'Color', [0.00 0.60 0.50], 'LineWidth', 2.0);
        yl = ylim(ax);
        hSpan = patch(ax, [spanMin spanMax spanMax spanMin], [yl(1) yl(1) yl(2) yl(2)], ...
            [0.95 0.60 0.30], 'EdgeColor', 'none', 'FaceAlpha', 0.18);
        uistack(hSpan, 'bottom');
        annColor = [0.95 0.40 0.10];
        rectangle(ax, 'Position', [L, yl(1), Wstd, yl(2) - yl(1)], ...
            'EdgeColor', annColor, 'LineWidth', 1.2, 'FaceColor', 'none');
        text(ax, R + max(3, round(0.03 * W)), yl(1) + 0.30 * (yl(2) - yl(1)), ...
            'test line window', 'Color', annColor, 'FontSize', 10, ...
            'HorizontalAlignment', 'left', 'VerticalAlignment', 'middle', 'Clipping', 'off');
        xlim(ax, [1 W]); xlabel(ax, 'column'); ylabel(ax, 'score (a.u.)');
        legend(ax, [hObj hArea hSpan], {'column profile', 'sliding mean', 'test line range'}, ...
            'Box', 'off', 'Location', 'northeast');
        ytickformat(ax, '%.2f'); grid(ax, 'on');
        sizePlotFigure(fig, 3.25, 1.35);

    case 'G'
        suffix = 'window_on_score_map';
        [fig, ax] = imageCanvas();
        [H, W] = size(Smap);
        [rStart, rEnd] = stdRows(Mstd, H);
        Wstd = stdWidth(Mstd, W);
        [spanMin, spanMax] = detectorSpan(Mdet, W);
        objProf = mean(Smap(rStart:rEnd, :), 1);
        if getOutlierFlag(S, i), objProf = -objProf; end
        area = conv(objProf, ones(1, Wstd), 'valid');
        [L, R] = chooseWindow(W, Wstd, spanMin, spanMax, area, getBestCol(S, i));
        ImgScore = Smap; ImgScore(~Mstrip) = 0;
        imshow(ImgScore, [], 'Parent', ax); hold(ax, 'on');
        drawWindow(ax, L, R, rStart, rEnd);
        sizeImageFigure(fig);

    case 'H'
        suffix = 'window_on_rgb_strip';
        [fig, ax] = imageCanvas();
        [H, W] = size(Smap);
        [rStart, rEnd] = stdRows(Mstd, H);
        Wstd = stdWidth(Mstd, W);
        [spanMin, spanMax] = detectorSpan(Mdet, W);
        objProf = mean(Smap(rStart:rEnd, :), 1);
        if getOutlierFlag(S, i), objProf = -objProf; end
        area = conv(objProf, ones(1, Wstd), 'valid');
        [L, R] = chooseWindow(W, Wstd, spanMin, spanMax, area, getBestCol(S, i));
        imshow(Img, 'Parent', ax); hold(ax, 'on');
        drawWindow(ax, L, R, rStart, rEnd);
        sizeImageFigure(fig);

    otherwise
        error('Unknown panelKind.');
end

outPath = fullfile(outDir, sprintf('raw_Figure_%s_%s.svg', figurePanel, suffix));
set(gcf, 'Renderer', 'painters', 'InvertHardcopy', 'off');
print(gcf, outPath, '-dsvg');
fprintf('[OK] wrote %s\n', outPath);

function tf = getOutlierFlag(S, i)
tf = isfield(S, 'outlierFlags') && numel(S.outlierFlags) >= i && logical(S.outlierFlags(i));
end

function bestCol = getBestCol(S, i)
bestCol = NaN;
if isfield(S, 'bestCols') && numel(S.bestCols) >= i
    bestCol = S.bestCols(i);
end
end

function [fig, ax] = imageCanvas()
fig = figure('Color', 'w');
ax = axes('Parent', fig, 'Position', [0 0 1 1]);
axis(ax, 'off');
end

function [fig, ax] = plotCanvas(w, h)
fig = figure('Color', 'w', 'Units', 'inches', 'Position', [1 1 w h], 'PaperPositionMode', 'auto');
ax = axes('Parent', fig); hold(ax, 'on'); box(ax, 'on');
end

function sizeImageFigure(fig)
W_in = 3.25;
pos = get(fig, 'Position');
ratio = pos(3) / pos(4);
H_in = W_in / ratio;
set(fig, 'Units', 'inches');
pos = get(fig, 'Position');
set(fig, 'Position', [pos(1) pos(2) W_in H_in]);
end

function sizePlotFigure(fig, w, h)
set(fig, 'Units', 'inches');
pos = get(fig, 'Position');
set(fig, 'Position', [pos(1) pos(2) w h]);
end

function [rStart, rEnd] = stdRows(Mstd, H)
rows = find(any(Mstd, 2));
if isempty(rows), rows = 1:H; end
rStart = min(rows);
rEnd = max(rows);
end

function Wstd = stdWidth(Mstd, W)
Wstd = max(1, min(W, sum(any(Mstd, 1))));
end

function [spanMin, spanMax] = detectorSpan(Mdet, W)
detCols = find(any(Mdet, 1));
if isempty(detCols)
    spanMin = 1; spanMax = W;
else
    spanMin = min(detCols); spanMax = max(detCols);
end
end

function n = oddWindow(n, minValue)
n = max(minValue, n);
if mod(n, 2) == 0, n = n + 1; end
end

function [L, R] = chooseWindow(W, Wstd, spanMin, spanMax, area, bestCol)
if ~isnan(bestCol)
    L = max(1, min(W - Wstd + 1, round(bestCol)));
else
    Lvals = 1:(W - Wstd + 1);
    centers = Lvals + (Wstd - 1) / 2;
    allowed = (centers >= (spanMin - 0.5)) & (centers <= (spanMax + 0.5));
    area(~allowed) = -inf;
    [~, k] = max(area);
    L = Lvals(k);
end
R = min(W, L + Wstd - 1);
end

function drawWindow(ax, L, R, rStart, rEnd)
annColor = [0.95 0.40 0.10];
Wstd = R - L + 1;
Hstd = rEnd - rStart + 1;
yMid = rStart + Hstd / 2;
rectangle(ax, 'Position', [L, rStart, Wstd, Hstd], ...
    'EdgeColor', annColor, 'LineWidth', 1.2, 'FaceColor', 'none');
text(ax, R + 8, yMid, {'test line window'}, 'Color', annColor, 'FontSize', 10, ...
    'HorizontalAlignment', 'left', 'VerticalAlignment', 'middle', 'Clipping', 'off');
end
