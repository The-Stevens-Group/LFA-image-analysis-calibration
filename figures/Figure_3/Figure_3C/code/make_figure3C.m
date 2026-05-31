%% make_figure3C.m
% Figure 3C — Deskewed lane crop with principal axis overlay (SVG only).
% - Uses deskewStrips() on rawStrips from processed_40nm_AuNP.mat
% - Shows the deskewed lane image and overlays the principal axis (from mask)
% - Exports to figures/Figure 3/Figure_3C/raw_figure/raw_figure3C.svg
% Run from PROJECT ROOT.

clear; close all; clc;

%% Paths
root    = pwd;
procDir = fullfile(root,'data','processed_data','40nm_AuNP');
outdir  = fullfile(root,'figures','Figure_3','Figure_3C','raw_figure');
if ~exist(outdir,'dir'), mkdir(outdir); end

%% Load processed bundle (needs rawStrips; chosen_idx optional)
load(fullfile(procDir,'processed_40nm_AuNP.mat'));

%% Prepare image and mask
img = rotatedStrips{idx_ex};
M   = stripMasks{idx_ex};            % logical mask for the lane

%% Draw (full lane, no masking-out; overlay principal axis)
fig = figure('Color','w');
ax  = axes('Parent',fig,'Position',[0 0 1 1]);
imshow(img,'Parent',ax); hold(ax,'on'); axis(ax,'off');

Sprop = regionprops(M,'Area','Orientation','Centroid','MajorAxisLength');
if ~isempty(Sprop)
    th = deg2rad(Sprop.Orientation);           % degrees -> radians
    L  = 0.9 * Sprop.MajorAxisLength;          % draw ~90% of major axis
    cx = Sprop.Centroid(1); cy = Sprop.Centroid(2);
    x1 = cx - (L/2)*cos(th);  y1 = cy - (L/2)*sin(th);
    x2 = cx + (L/2)*cos(th);  y2 = cy + (L/2)*sin(th);
    thetaR = round(Sprop.Orientation);
    % avoid "-0"
    if thetaR == 0
        thetaStr = '0';
    else
        thetaStr = sprintf('%.0f', thetaR);
    end

    plot(ax, [x1 x2], [y1 y2], 'g-', 'LineWidth', 1.0);
    plot(ax, cx, cy, 'wo', 'MarkerSize', 8, 'MarkerFaceColor','g');
    text(cx, cy-18, sprintf('\\theta = %s^\\circ', thetaStr), ...
        'Color','k','FontSize',10,'HorizontalAlignment','center','Parent',ax, ...
        'Clipping','off');
else
    warning('regionprops returned empty; skipping principal axis overlay.');
end

% ---- set target width, compute height from aspect ratio ----
W_in  = 3.25;                            % << set your desired width here
pos = get(fig,'position');
ratio = pos(3) / pos(4);       % image width/height (pixels)
H_in  = W_in / ratio;
% ---- size the figure exactly ----
set(fig, 'Units','inches');
pos = get(fig,'Position');               % keep current x,y
set(fig, 'Position', [pos(1) pos(2) W_in H_in]);
%% Save SVG
svgPath = fullfile(outdir,'raw_figure3C.svg');
set(fig,'Renderer','painters','InvertHardcopy','off');
set(ax,'Clipping','off');
print(fig, svgPath, '-dsvg');
fprintf('[OK] Figure 3C written (SVG): %s\n', svgPath);