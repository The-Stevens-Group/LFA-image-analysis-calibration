%% make_figure3E.m
% Figure 3E — Deskewed lane crop with score map overlay (SVG only).
% - Uses deskewStrips() on rawStrips from processed_40nm_AuNP.mat
% - Shows the deskewed lane image and overlays the principal axis (from mask)
% - Exports to figures/Figure_3/Figure_3E/raw_figure/raw_figure3E.svg
% Run from PROJECT ROOT.

clear; close all; clc;

%% Paths
root    = pwd;
procDir = fullfile(root,'data','processed_data','40nm_AuNP');
outdir  = fullfile(root,'figures','Figure_3','Figure_3E','raw_figure');
if ~exist(outdir,'dir'), mkdir(outdir); end

%% Load processed bundle (needs rawStrips; chosen_idx optional)
load(fullfile(procDir,'processed_40nm_AuNP.mat'));

%% Apply strip mask BEFORE display scaling
M   = stripMasks{idx_ex};
Img = scoreMaps{idx_ex};
Img(~M) = 0;

%% Draw 
fig = figure('Color','w');
ax  = axes('Parent',fig,'Position',[0 0 1 1]);
imshow(Img,[], 'Parent', ax); axis(ax,'off');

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
svgPath = fullfile(outdir,'raw_figure3E.svg');
set(fig,'Renderer','painters','InvertHardcopy','off');
print(fig, svgPath, '-dsvg');
fprintf('[OK] Figure 3E written (SVG): %s\n', svgPath);

