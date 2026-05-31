%% make_figure3D.m
% Figure 3D — Lane image with blank-latent removed (SVG only).
% - Mirrors the blank-mean + blank-latent deflation used in detectTestlineMasks.m (D1, D2)
% - No recomputation beyond applying D1/D2 to the chosen lane image
% - Exports to figures/Figure_3/Figure_3D/raw_figure/raw_figure3C.svg
% Run from PROJECT ROOT.

clear; close all; clc;

%% Paths
root    = pwd;
procDir = fullfile(root,'data','processed_data','40nm_AuNP');
outdir  = fullfile(root,'figures','Figure_3','Figure_3D','raw_figure');
if ~exist(outdir,'dir'), mkdir(outdir); end

%% Load only what we need (no struct)
% Expect: rotatedStrips (cell HxWx3), blankLatent (3x1), blankMean (1x3 or 1x3 double), chosen_idx (scalar)
load(fullfile(procDir,'processed_40nm_AuNP.mat'));

Img = rotatedStrips{idx_ex};
[h,w,~] = size(Img);

% --- Apply the same blank-mean + blank-latent removal as in detectTestlineMasks.m ---
pm = im2double(reshape(Img,[],3));      % N×3
D1 = pm - blankMean;                    % subtract blank mean
D2 = D1 - (D1*blankLatent)*blankLatent';% remove projection on blank latent (deflation)

Ic = reshape(D2, h, w, 3);              % back to image

%% Apply strip mask BEFORE display scaling
M   = stripMasks{idx_ex};
M3 = repmat(M, [1 1 3]);
Ic(~M3) = 0;

%% Robust rescale for display to [0,1] using in-mask pixels only
vals = Ic(M3);                         % in-mask values across channels
if isempty(vals), vals = Ic(:); end
lo = prctile(vals, 1);
hi = prctile(vals, 99);
scale = max(hi - lo, eps);
Ic_disp = min(max((Ic - lo)./scale, 0), 1);

%% Draw
fig = figure('Color','w');
ax  = axes('Parent',fig,'Position',[0 0 1 1]);
imshow(Ic_disp, 'Parent', ax); axis(ax,'off');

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
svgPath = fullfile(outdir,'raw_figure3D.svg');
set(fig,'Renderer','painters','InvertHardcopy','off');
set(ax,'Clipping','off');
print(fig, svgPath, '-dsvg');
fprintf('[OK] Figure 3D written (SVG): %s\n', svgPath);
