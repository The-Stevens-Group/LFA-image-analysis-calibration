%% make_figure3IJ.m
% Run from PROJECT ROOT.

clear; close all; clc;

%% Paths
root    = pwd;
procDir = fullfile(root,'data','processed_data','40nm_AuNP');
outDir  = fullfile(root,'figures','Figure_3','Figure_3IJ','raw_figure');
if ~exist(outDir,'dir'), mkdir(outDir); end

%% Load bundle
load(fullfile(procDir,'processed_40nm_AuNP.mat'));
% Expect: idx_ex, scoreMaps, stripMasks, rotatedStrips, testlineMasks, stdTestlineMasks, outlierFlags, bestCols

% --- Common geometry / window ---
Smap = scoreMaps{idx_ex};
Mstd = stdTestlineMasks{idx_ex};
Mdet = testlineMasks{idx_ex};
Ilane = rotatedStrips{idx_ex};   % RGB (or grayscale) raw lane

[H,W]  = size(Smap);
rowsStd = find(any(Mstd,2)); if isempty(rowsStd), rowsStd = 1:H; end
rStart  = min(rowsStd); rEnd = max(rowsStd);
Wstd    = max(1, min(W, sum(any(Mstd,1))));

detCols = find(any(Mdet,1));
if isempty(detCols), spanMin = 1; spanMax = W; else, spanMin = min(detCols); spanMax = max(detCols); end

% Objective for choosing the window (unchanged from earlier)
objProf = mean(Smap(rStart:rEnd,:), 1);
if exist('outlierFlags','var') && numel(outlierFlags)>=idx_ex && logical(outlierFlags(idx_ex))
    objProf = -objProf;
end
area    = conv(objProf, ones(1,Wstd), 'valid');        % length W-Wstd+1
Lvals   = 1:(W - Wstd + 1);
centers = Lvals + (Wstd-1)/2;
allowed = (centers >= (spanMin - 0.5)) & (centers <= (spanMax + 0.5));
if exist('bestCols','var') && numel(bestCols)>=idx_ex && ~isnan(bestCols(idx_ex))
    L = max(1, min(W - Wstd + 1, round(bestCols(idx_ex))));
else
    aa = area; aa(~allowed) = -inf; [~,k] = max(aa); L = Lvals(k);
end
R = min(W, L + Wstd - 1);

annColor = [0.95 0.40 0.10];   % bright cyan (good contrast on grey lanes)
yMid    = rStart + (rEnd - rStart + 1)/2;

%% ===================== Figure 3I (score map) ============================
% Match E: mask before scaling and use imshow(...,[]) with full canvas axes
ImgI = scoreMaps{idx_ex};
M    = stripMasks{idx_ex};
if ~isempty(M), ImgI(~M) = 0; end

figI = figure('Color','w');
axI  = axes('Parent',figI,'Position',[0 0 1 1]);
imshow(ImgI, [], 'Parent', axI);  % EXACTLY like E
axis(axI,'off');

% Overlay rectangle in pixel coordinates (same frame)
rectangle(axI,'Position',[L, rStart, Wstd, (rEnd - rStart + 1)], ...
    'EdgeColor',annColor,'LineWidth',1.2,'FaceColor','none');
text(axI, R + 8, yMid, {'test line window'}, 'Color',annColor,'FontSize',10, ...
    'HorizontalAlignment','left','VerticalAlignment','middle','Clipping','off');

% --- Size exactly like E (width fixed, height from aspect) ---
W_in  = 3.25;                         % same as E
pos   = get(figI,'position');         % in pixels
ratio = pos(3) / pos(4);              % width/height
H_in  = W_in / ratio;
set(figI,'Units','inches'); pos = get(figI,'Position');
set(figI,'Position',[pos(1) pos(2) W_in H_in]);

svgI = fullfile(outDir,'raw_figure3I.svg');
set(figI,'Renderer','painters','InvertHardcopy','off'); print(figI, svgI, '-dsvg');
fprintf('[OK] Figure 3I written (SVG): %s\n', svgI);

%% ===================== Figure 3J (raw lane) =============================
% Show the same strip frame with identical sizing logic as E/I
figJ = figure('Color','w');
axJ  = axes('Parent',figJ,'Position',[0 0 1 1]);
imshow(Ilane, 'Parent', axJ);        % let imshow handle RGB/grayscale correctly
axis(axJ,'off');

rectangle(axJ,'Position',[L, rStart, Wstd, (rEnd - rStart + 1)], ...
    'EdgeColor',annColor,'LineWidth',1.2,'FaceColor','none');
text(axJ, R + 8, yMid, {'test line window'}, 'Color',annColor,'FontSize',10, ...
    'HorizontalAlignment','left','VerticalAlignment','middle','Clipping','off');

% Match E sizing again
W_in  = 3.25;
pos   = get(figJ,'position'); ratio = pos(3) / pos(4); H_in = W_in / ratio;
set(figJ,'Units','inches'); pos = get(figJ,'Position');
set(figJ,'Position',[pos(1) pos(2) W_in H_in]);

svgJ = fullfile(outDir,'raw_figure3J.svg');
set(figJ,'Renderer','painters','InvertHardcopy','off'); print(figJ, svgJ, '-dsvg');
fprintf('[OK] Figure 3J written (SVG): %s\n', svgJ);
