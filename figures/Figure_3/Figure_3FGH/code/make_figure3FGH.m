%% make_figure3FGH.m

clear; close all; clc;

%% Paths
root    = pwd;
procDir = fullfile(root,'data','processed_data','40nm_AuNP');
outDir  = fullfile(root,'figures','Figure_3','Figure_3FGH','raw_figure');
if ~exist(outDir,'dir'), mkdir(outDir); end

%% Target size for F/G/H
W_IN = 3.25;   
H_IN = 1.35;   

%% ---- palette (colorblind-friendly) ----
colBlack        = [0.00 0.00 0.00];   % column profile
colBaseGreyBlue = [0.40 0.55 0.70];   % baseline

colRangeFace    = [0.95 0.60 0.30];   % test line range face (faded orange)
colRangeEdge    = [0.85 0.35 0.08];   % (only if you want a visible border)
colWindow       = [0.95 0.40 0.10];   % test line window + label (safety orange)

colPriorOlive   = [0.55 0.60 0.00];   % prior
colLikeBlue     = [0.00 0.45 0.70];   % likelihood
colPostPurple   = [0.60 0.20 0.70];   % posterior

colMeanTeal     = [0.00 0.60 0.50];   % sliding mean in H
%% --------------------------------------

%% Load
load(fullfile(procDir,'processed_40nm_AuNP.mat'));
Smap = scoreMaps{idx_ex};
Mdet = testlineMasks{idx_ex};
Mstd = stdTestlineMasks{idx_ex};
[H,W] = size(Smap);

rowsStd = find(any(Mstd,2)); if isempty(rowsStd), rowsStd = 1:H; end
rStart = min(rowsStd); rEnd = max(rowsStd);

colProf = mean(Smap(rStart:rEnd,:), 1);
winSize = max(3, round(0.20*W)); if mod(winSize,2)==0, winSize = winSize+1; end
baseline = movmedian(colProf, winSize);

diffProfile = colProf - baseline;
relPos   = linspace(0,1,W);
priorVec = interp1(priorBins, priorRel, relPos, 'linear', 0);

detCols = find(any(Mdet,1));
if isempty(detCols), spanMin = 1; spanMax = W; else, spanMin = min(detCols); spanMax = max(detCols); end

% pk kept loaded but not plotted now
pk = peakColumns(idx_ex); 
if isnan(pk) || pk<1 || pk>W, pk = []; end

%% --------- Figure 3F (profile + baseline only) ---------
figF = figure('Color','w','Units','inches','Position',[1 1 W_IN H_IN],'PaperPositionMode','auto');
axF  = axes('Parent',figF); hold(axF,'on'); axis(axF,'tight'); box(axF,'on');

hCol  = plot(axF, 1:W, colProf, '-', 'Color', colBlack,        'LineWidth',1.0);
hBase = plot(axF, 1:W, baseline, '--', 'Color', colBaseGreyBlue,'LineWidth',0.9);

xlabel(axF,'column'); ylabel(axF,'score (a.u.)');
legend(axF,[hCol hBase], {'column profile','baseline'}, ...
    'Box','off','Location','northeast');
grid on;
ytickformat(axF,'%.2f');   % 2 decimals on Figure F

svgF = fullfile(outDir,'raw_figure3F.svg');
set(figF,'Renderer','painters','InvertHardcopy','off'); print(figF, svgF, '-dsvg');

%% --------- Figure 3G (prior / likelihood / posterior + range) ---------
figG = figure('Color','w','Units','inches','Position',[1 1 W_IN H_IN],'PaperPositionMode','auto');
axG  = axes('Parent',figG); hold(axG,'on'); axis(axG,'tight'); box(axG,'on');

sigma0 = 1.4826*mad(diffProfile,1); 
if ~(sigma0>0), sigma0 = std(diffProfile); if ~(sigma0>0), sigma0 = 1; end, end
like = max(diffProfile,0);
like = smoothdata(like,'movmean', max(3,round(0.01*W)));

priorN = priorVec / max(priorVec + eps);
post   = priorN(:) .* like(:);

amp    = prctile(abs(diffProfile),95); if amp<=0, amp = 1; end
priorS = (priorVec / (max(priorVec)+eps)) * amp;
likeS  = (like     / (max(like)+eps))     * amp;
postS  = ((priorVec(:).*like(:)) / (max(priorVec(:).*like(:))+eps)) * amp;

hPrior = plot(axG, 1:W, priorS, '-', 'Color', colPriorOlive, 'LineWidth',1.2);
hLike  = plot(axG, 1:W, likeS,  '-', 'Color', colLikeBlue,   'LineWidth',1.4);
hPost  = plot(axG, 1:W, postS,  '-', 'Color', colPostPurple, 'LineWidth',1.6);

yl2 = ylim(axG);
hSpanBot = patch(axG,[spanMin spanMax spanMax spanMin],[yl2(1) yl2(1) yl2(2) yl2(2)], ...
    colRangeFace, 'EdgeColor','none', 'FaceAlpha',0.18);   % no dotted border

% Peak column marker removed for cleanliness:
% if ~isempty(pk), xline(axG, pk, ':', 'Color',[0.25 0.25 0.25], 'LineWidth',0.9); end

xlabel(axG,'column'); ylabel(axG,'relative evidence (a.u.)');
legend(axG,[hPrior hLike hPost hSpanBot], ...
    {'prior weight','likelihood','posterior score','test line range'}, ...
    'Box','off','Location','northeast');
grid on;
ytickformat(axG,'%.3f');   % 3 decimals on Figure G

svgG = fullfile(outDir,'raw_figure3G.svg');
set(figG,'Renderer','painters','InvertHardcopy','off'); print(figG, svgG, '-dsvg');

%% --------- Figure 3H (column profile vs sliding mean; FULL range) ---------

if ~exist('W_IN','var'), W_IN = 3.25; end
if ~exist('H_IN','var'), H_IN = 1.80; end

[H,W]   = size(Smap);
rowsStd = find(any(Mstd,2)); if isempty(rowsStd), rowsStd = 1:H; end
rStart  = min(rowsStd);
rEnd    = max(rowsStd);

% Sliding window width (pixels) from standardized mask span
Wstd = max(1, min(W, sum(any(Mstd,1))));

% Column profile (same units/scale as 3F)
objProf = mean(Smap(rStart:rEnd,:), 1);
if exist('outlierFlags','var') && numel(outlierFlags)>=idx_ex && logical(outlierFlags(idx_ex))
    objProf = -objProf;
end

% Test line range from mask
detCols = find(any(Mdet,1));
if isempty(detCols), spanMin = 1; spanMax = W; else, spanMin = min(detCols); spanMax = max(detCols); end

% Sliding MEAN (same units as objProf)
area     = conv(objProf, ones(1,Wstd), 'valid'); % sum
az_mean  = area / Wstd;                           % mean
Lvals    = 1:(W - Wstd + 1);
centers  = Lvals + (Wstd-1)/2;

% Choose window [L,R] (center constrained to test line range)
allowedCenters = (centers >= (spanMin - 0.5)) & (centers <= (spanMax + 0.5));
if exist('bestCols','var') && numel(bestCols)>=idx_ex && ~isnan(bestCols(idx_ex))
    L = max(1, min(W - Wstd + 1, round(bestCols(idx_ex))));
else
    aa = az_mean; aa(~allowedCenters) = -inf;
    [~,k] = max(aa); L = Lvals(k);
end
R = min(W, L + Wstd - 1);

% Mask sliding curve outside test line range
az_plot = az_mean;
az_plot(~allowedCenters) = NaN;

% ----- Figure -----
figH = figure('Color','w','Units','inches','Position',[1 1 W_IN H_IN],'PaperPositionMode','auto');
axH  = axes('Parent',figH); hold(axH,'on'); box(axH,'on');

% Lighter profile (so sliding mean stands out) + thicker sliding mean
hObj  = plot(axH, 1:W, objProf, '-', 'Color',[0.45 0.45 0.45], 'LineWidth',1.0);      % column profile (lighter)
hArea = plot(axH, centers, az_plot, '-', 'Color', colMeanTeal,   'LineWidth',2.0);    % sliding mean (masked)

% Shaded test line range (no border)
yl = ylim(axH);  % [ymin ymax]
hSpan = patch(axH, ...
    [spanMin spanMax spanMax spanMin], ...
    [yl(1)   yl(1)   yl(2)   yl(2)], ...
    colRangeFace, 'EdgeColor','none', 'FaceAlpha',0.18);

% Keep lines above the patch
uistack(hSpan,'bottom');

% Safety-orange window rectangle + lowered label
annColor = colWindow;
rectangle(axH,'Position',[L, yl(1), Wstd, yl(2)-yl(1)], ...
    'EdgeColor',annColor, 'LineWidth',1.2, 'FaceColor','none');

yTxt = yl(1) + 0.30*(yl(2)-yl(1));        % your placement
gapX = max(3, round(0.03*W));
text(axH, R + gapX, yTxt, 'test line window', ...
    'Color',annColor,'FontSize',10, ...
    'HorizontalAlignment','left','VerticalAlignment','middle','Clipping','off');

xlim(axH,[1 W]);
xlabel(axH,'column');
ylabel(axH,'score (a.u.)');

% Legend (consistent with G wording)
legend(axH,[hObj hArea hSpan], ...
    {'column profile','sliding mean','test line range'}, ...
    'Box','off','Location','northeast');
grid on;
ytickformat(axH,'%.2f');   % 2 decimals on Figure H

% ----- Export -----
svgH = fullfile(outDir,'raw_figure3H.svg');
set(figH,'Renderer','painters','InvertHardcopy','off');
print(figH, svgH, '-dsvg');
fprintf('[OK] Figure 3H written (SVG): %s\n', svgH);
