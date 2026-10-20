%% Shared setup for Figure 4B-D
clear; close all; clc

% Run from the project root, as with the other figure scripts.
root = pwd;
addpath(fullfile(root,'code','functions'));
procDir = fullfile(root, 'data', 'processed_data', '40nm_AuNP');

load(fullfile(procDir, 'processed_40nm_AuNP.mat'), ...
    'x','fitMask','xx','var_total','diagnostics','LoD','qdr_x','qdrValid');

x = x(:);
fitMask = logical(fitMask(:));
xFit = x(fitMask);
residualsFit = diagnostics.residuals(:);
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

% Figure 4B - Total predictive variance
% Shows concentration-dependent total predictive variance from the model,
% compared with empirical replicate residual variance.

H_in = 1.45;

figB = figure('Color', 'w', 'Renderer', 'painters');
set(figB, 'Units', 'inches', 'Position', [1 1 W_in H_in]);

% Manual axes position prevents rotated ylabel clipping on export.
axB = axes('Parent', figB, 'Position', [0.25 0.31 0.69 0.55]);
hold(axB, 'on'); box(axB, 'on'); grid(axB, 'on');

set(axB, ...
    'FontName', FONT, ...
    'FontSize', FS, ...
    'TickLabelInterpreter', 'none', ...
    'LineWidth', 0.75);

% Model total predictive variance in signal space.
pred_var_model = var_total;

% Residuals contain only fitted observations, in x(fitMask) order.
xu = unique(xFit);
xulog = log10(xu + 1);
obs_var_emp = nan(numel(xu), 1);

for i = 1:numel(xu)
    idx = xFit == xu(i);
    if nnz(idx) >= 2
        obs_var_emp(i) = var(residualsFit(idx), 0);
    end
end

% Scale variance for cleaner tick labels.
scaleV = 1e4;

hModel = plot(axB, xx, pred_var_model * scaleV, '-', ...
    'Color', col.purple, ...
    'LineWidth', 1.4, ...
    'DisplayName', 'Total predictive variance');

hEmp = plot(axB, xulog, obs_var_emp * scaleV, 'o', ...
    'MarkerFaceColor', [0.82 0.82 0.82], ...
    'MarkerEdgeColor', 'k', ...
    'MarkerSize', 4.5, ...
    'LineWidth', 0.45, ...
    'DisplayName', 'Empirical residual variance');

% QDR background.
yl = ylim(axB);

if showQDR
    hQDR = patch(axB, ...
        [qdr_x(1) qdr_x(2) qdr_x(2) qdr_x(1)], ...
        [yl(1) yl(1) yl(2) yl(2)], ...
        col.qdrFill, ...
        'FaceAlpha', 0.35, ...
        'EdgeColor', 'none', ...
        'HandleVisibility', 'off');

    uistack(hQDR, 'bottom');

    xline(axB, qdr_x(1), '-', ...
        'Color', col.qdrEdge, ...
        'LineWidth', 1.0, ...
        'HandleVisibility', 'off');

    xline(axB, qdr_x(2), '-', ...
        'Color', col.qdrEdge, ...
        'LineWidth', 1.0, ...
        'HandleVisibility', 'off');
else
    text(axB,0.98,0.04,'No valid QDR','Units','normalized', ...
        'HorizontalAlignment','right','FontSize',7,'BackgroundColor','w');
end

if isscalar(LoD) && isfinite(LoD)
    xline(axB, LoD, '-.', ...
        'Color', col.black, ...
        'LineWidth', 1.0, ...
        'HandleVisibility', 'off');
end

uistack(hModel, 'top');
uistack(hEmp, 'top');

xlabel(axB, 'Concentration [ng/mL]', 'Interpreter', 'none');
ylabB = ylabel(axB, 'Variance (x10^-4)', 'Interpreter', 'none');
set(ylabB, 'Units', 'normalized');
ylabB.Position = [-0.17 0.50 0];

setNiceLogTicks(axB, xFit);

lgdB = legend(axB, [hModel hEmp], ...
    {'Total predictive var.', 'Empirical residual var.'}, ...
    'Location', 'northwest', ...
    'Box', 'on', ...
    'Interpreter', 'none');

set(lgdB, 'FontName', FONT, 'FontSize', 7);
lgdB.ItemTokenSize = [12 6];
not_so_tight('Y');

outdir = fullfile(root, 'figures', 'Figure_4', 'Figure_4B', 'raw_figure');
if ~isfolder(outdir), mkdir(outdir); end
print(figB, fullfile(outdir, 'Figure_4B.svg'), '-dsvg');
