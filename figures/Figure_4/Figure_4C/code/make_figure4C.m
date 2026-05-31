%% Shared setup for Figure 4B-D
clear; close all; clc

root    = pwd;
procDir = fullfile(root, 'data', 'processed_data', '40nm_AuNP');

load(fullfile(procDir, 'processed_40nm_AuNP.mat'));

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

H_in = 1.45;

figC = figure('Color', 'w', 'Renderer', 'painters');
set(figC, 'Units', 'inches', 'Position', [1 1 W_in H_in]);

axC = axes('Parent', figC);
hold(axC, 'on'); box(axC, 'on'); grid(axC, 'on');

set(axC, 'FontName', FONT, 'FontSize', FS, ...
    'TickLabelInterpreter', 'none', 'LineWidth', 0.75);

CVpct      = info_qdr.CV_Profile * 100;
MaxCVpct   = info_qdr.MaxCV_Used * 100;
CVcap      = 200;
CVpct_plot = min(CVpct, CVcap);

yMax = max([CVpct_plot(:); MaxCVpct]) * 1.10;

hQDR = patch(axC, ...
    [qdr_x(1) qdr_x(2) qdr_x(2) qdr_x(1)], ...
    [0 0 yMax yMax], ...
    col.qdrFill, ...
    'FaceAlpha', 0.45, ...
    'EdgeColor', 'none', ...
    'DisplayName', 'QDR');
uistack(hQDR, 'bottom');

hCV = plot(axC, xx, CVpct_plot, '-', ...
    'Color', col.purple, ...
    'LineWidth', 1.4, ...
    'DisplayName', 'Predicted concentration CV');

hThr = yline(axC, MaxCVpct, '-.', ...
    'Color', col.gray, ...
    'LineWidth', 1.1, ...
    'DisplayName', 'CV threshold');

xline(axC, qdr_x(1), '-', 'Color', col.qdrEdge, ...
    'LineWidth', 1.0, 'HandleVisibility', 'off');
xline(axC, qdr_x(2), '-', 'Color', col.qdrEdge, ...
    'LineWidth', 1.0, 'HandleVisibility', 'off');

if exist('LoD', 'var')
    xline(axC, LoD, '-.', 'Color', col.black, ...
        'LineWidth', 1.0, 'HandleVisibility', 'off');
end

ylim(axC, [0 yMax]);

xlabel(axC, 'Concentration [ng/mL]', 'Interpreter', 'none');
ylabel(axC, 'Concentration CV [%]', 'Interpreter', 'none');

orig = pwd;
cd(fullfile(root, 'code', 'functions'));
setNiceLogTicks(axC, x);
cd(orig);

lgdC = legend(axC, [hCV hThr hQDR], ...
    {'Concentration CV', 'CV threshold', 'QDR'}, ...
    'Location', 'northeast', 'Box', 'on', 'Interpreter', 'none');
set(lgdC, 'FontName', FONT, 'FontSize', 7);
lgdC.ItemTokenSize = [12 6];

outdir = fullfile(root, 'figures', 'Figure_4', 'Figure_4C', 'raw_figure');
print(figC, fullfile(outdir, 'Figure_4C.svg'), '-dsvg');
