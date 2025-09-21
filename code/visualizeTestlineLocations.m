% visualizeTestlineLocations.m
% Script to step through each strip, overlay the standardized test-line mask,
% display the score map and column profile, and indicate ghost-line flags.

close all

% keep in sync with standardizeTestlineMask
smoothWinFrac = 0.01;   % set to 0 if you disabled smoothing there

for idx = 1:numStrips
    % Use the standardized masks
    Mstd = stdTestlineMasks{idx};
    if isempty(Mstd) || ~any(Mstd(:)), continue; end

    % Detector mask (optional, if you want to overlay span in Panel 3)
    Mdet = testlineMasks{idx};

    % Ghost flag => color & title suffix only (plot stays raw)
    isGhost = logical(ghostFlags(idx));
    if isGhost
        rectColor   = 'm';      % magenta for ghost
        titleSuffix = '  (GHOST)';
    else
        rectColor   = 'r';      % red for normal
        titleSuffix = '';
    end

    % Bbox of standardized mask
    [r, c] = find(Mstd);
    rowMin = min(r); rowMax = max(r);
    colMin = min(c); colMax = max(c);
    boxW   = colMax - colMin + 1;
    boxH   = rowMax - rowMin + 1;
    bbox   = [colMin, rowMin, boxW, boxH];

    % ---------- Panel 1: deskewed RGB strip ----------
    h1 = subplot(3,1,1);
    imshow(rotatedStrips{idx});
    title(sprintf('Conc = %.3g%s', x(idx), titleSuffix));
    hold(h1, 'on');
    rectangle('Position', bbox, 'EdgeColor', rectColor, 'LineWidth', 2);
    hold(h1, 'off');

    % ---------- Panel 2: smoothed score map ----------
    h2 = subplot(3,1,2);
    S = scoreMaps{idx};
    imshow(S, []);  % auto-scale
    title(['Smoothed Score Map' titleSuffix]);
    hold(h2, 'on');
    rectangle('Position', bbox, 'EdgeColor', rectColor, 'LineWidth', 2);
    hold(h2, 'off');

    % ---------- Panel 3: lane‐restricted mean profile ----------
    % IMPORTANT: use the SAME rows that the standardizer/quantification uses
    rows_std = find(any(Mstd,2));           % rows covered by the standardized mask
    rStart = min(rows_std); rEnd = max(rows_std);

    prof = mean(S(rStart:rEnd, :), 1);      % raw (no baseline subtraction)
    if smoothWinFrac > 0
        [~, Wmap] = size(S);
        sw = max(3, round(Wmap * smoothWinFrac));
        if mod(sw,2)==0, sw = sw+1; end
        prof = smoothdata(prof, 'movmean', sw);
    end

% ---------- Panel 3: lane‐restricted mean profile (smoothed) ----------
h3 = subplot(3,1,3);
S = scoreMaps{idx};
[~, Wmap] = size(S);

% use the SAME rows as the standardized mask
rows_std = find(any(stdTestlineMasks{idx},2));
rStart = min(rows_std);  rEnd = max(rows_std);

% lane‐restricted raw profile
prof = mean(S(rStart:rEnd, :), 1);

% apply the SAME smoothing as the standardizer
if smoothWinFrac > 0
    sw = max(3, round(Wmap * smoothWinFrac));
    if mod(sw,2)==0, sw = sw+1; end          % make odd
    prof = smoothdata(prof, 'movmean', sw);
end

plot(1:Wmap, prof, 'LineWidth', 1.2);
xlabel('Column Index');
ylabel('Score Value');
title(['Mean Row Profile' titleSuffix]);
grid on
hold(h3, 'on')
yl = ylim;
set(gca,'YLimMode','manual');             % lock them so they don't rescale
rectangle('Position',[colMin, yl(1), boxW, diff(yl)], ...
          'EdgeColor', rectColor, 'LineWidth', 2, 'Clipping','off');
hold(h3, 'off')


    % Link x-axes
    linkaxes([h1, h2, h3], 'x');
    drawnow
    pause  % press any key to advance
end
