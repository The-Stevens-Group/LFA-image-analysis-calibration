%% Shared setup for Figure 4B-D
clear; close all; clc

% Run from the project root, as with the other figure scripts.
root = pwd;
addpath(fullfile(root,'code','functions'));
procDir = fullfile(root, 'data', 'processed_data', '40nm_AuNP');

load(fullfile(procDir, 'processed_40nm_AuNP.mat'), ...
    'x','fitMask','xx','info_qdr','max_cv','LoD','qdr_x','qdrValid');

x = x(:);
fitMask = logical(fitMask(:));
showQDR = qdrValid && numel(qdr_x) == 2 && ...
    all(isfinite(qdr_x)) && qdr_x(2) > qdr_x(1);

FONT = 'Helvetica';
FS   = 8;

col.gp      = [0.850 0.325 0.098];
col.blue    = [0.000 0.447 0.741];
col.purple  = [0.494 0.184 0.556];
col.black   = [0.100 0.100 0.100];
col.gray    = [0.550 0.550 0.550];
col.qdrFill = [0.86 0.94 0.86];
col.qdrEdge = [0.10 0.50 0.10];

W_in = 3.25;

% Figure 4C - QDR criterion from concentration CV
% Shows where inverse concentration estimates satisfy the chosen CV limit.
% CV is conditional on the increasing calibration branch (see estimate_QDR).

H_in = 1.45;

figC = figure('Color', 'w', 'Renderer', 'painters');
set(figC, 'Units', 'inches', 'Position', [1 1 W_in H_in]);

axC = axes('Parent', figC);
hold(axC, 'on'); box(axC, 'on'); grid(axC, 'on');

set(axC, 'FontName', FONT, 'FontSize', FS, ...
    'TickLabelInterpreter', 'none', 'LineWidth', 0.75);

% A missing LoD can leave info_qdr empty; show that case without inventing CVs.
CVpct = nan(size(xx));
if isfield(info_qdr,'CV_Profile')
    CVpct = info_qdr.CV_Profile(:) * 100;
end
MaxCVpct   = max_cv * 100;
CVpct_plot = CVpct;
unavailable = ~isfinite(CVpct);
% Keep finite CV data unchanged; the axes crop off-scale values visually.
% Undetermined values remain gaps, not artificial points at the axis limit.
CVpct_plot(unavailable) = NaN;

yMax = 150;  % Display limit [%]; does not cap the stored CV or affect QDR.

hQDR = gobjects(0);
if showQDR
    hQDR = patch(axC, ...
        [qdr_x(1) qdr_x(2) qdr_x(2) qdr_x(1)], ...
        [0 0 yMax yMax], ...
        col.qdrFill, ...
        'FaceAlpha', 0.45, ...
        'EdgeColor', 'none', ...
        'DisplayName', 'QDR');
    uistack(hQDR, 'bottom');
end

hCV = plot(axC, xx, CVpct_plot, '-', ...
    'Color', col.purple, ...
    'LineWidth', 1.4, ...
    'DisplayName', 'Predicted concentration CV');

hThr = yline(axC, MaxCVpct, '-.', ...
    'Color', col.gray, ...
    'LineWidth', 1.1, ...
    'DisplayName', 'CV threshold');

if showQDR
    xline(axC, qdr_x(1), '-', 'Color', col.qdrEdge, ...
        'LineWidth', 1.0, 'HandleVisibility', 'off');
    xline(axC, qdr_x(2), '-', 'Color', col.qdrEdge, ...
        'LineWidth', 1.0, 'HandleVisibility', 'off');
else
    text(axC,0.98,0.14,'No valid QDR','Units','normalized', ...
        'HorizontalAlignment','right','FontSize',7,'BackgroundColor','w');
end

if isscalar(LoD) && isfinite(LoD)
    xline(axC, LoD, '-.', 'Color', col.black, ...
        'LineWidth', 1.0, 'HandleVisibility', 'off');
end

ylim(axC, [0 yMax]);

xlabel(axC, 'Concentration [ng/mL]', 'Interpreter', 'none');
ylabel(axC, 'Concentration CV [%]', 'Interpreter', 'none');

setNiceLogTicks(axC, x(fitMask));
% Keep the full calibration prediction range on the x-axis.
xlim(axC, [min(xx) max(xx)]);

legendHandles = [hCV hThr];
legendLabels = {'Concentration CV','CV threshold'};
if showQDR
    legendHandles(end+1) = hQDR;
    legendLabels{end+1} = 'QDR';
end
lgdC = legend(axC, legendHandles, legendLabels, ...
    'Location', 'northwest', 'Box', 'on', 'Interpreter', 'none');
set(lgdC, 'FontName', FONT, 'FontSize', 7);
lgdC.ItemTokenSize = [12 6];

outdir = fullfile(root, 'figures', 'Figure_4', 'Figure_4C', 'raw_figure');
if ~isfolder(outdir), mkdir(outdir); end
print(figC, fullfile(outdir, 'Figure_4C.svg'), '-dsvg');
