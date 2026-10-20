%% Figure 4A - Heteroscedastic GP calibration
% Single-column panel: calibration data, GP mean, 95% predictive interval,
% LoD marker, and QDR region.
%
% Assumes processed_40nm_AuNP.mat contains:
% x, testInt, fitMask, xx, y_hat, lower_bound, upper_bound, LoD,
% qdr_x, qdrValid. Only observations used for fitting are displayed.

clear; close all; clc

% Run from the project root, as with the other figure scripts.
root = pwd;
addpath(fullfile(root,'code','functions'));
procDir = fullfile(root, 'data', 'processed_data', '40nm_AuNP');

load(fullfile(procDir, 'processed_40nm_AuNP.mat'), ...
    'x', 'testInt', 'xx', 'y_hat', 'lower_bound', 'upper_bound', ...
    'LoD', 'qdr_x', 'qdrValid', 'fitMask');

x = x(:);
testInt = testInt(:);
fitMask = logical(fitMask(:));
showQDR = qdrValid && numel(qdr_x) == 2 && ...
    all(isfinite(qdr_x)) && qdr_x(2) > qdr_x(1);

% Internal x-axis is log10(conc + 1), matching existing code.
xlog = log10(x + 1);

% ---------------- Figure size: ACS single-column ----------------
W_in = 3.25;
H_in = 1.95;

fig = figure('Color', 'w', 'Renderer', 'painters');
set(fig, 'Units', 'inches', 'Position', [1 1 W_in H_in]);

ax = axes('Parent', fig);
hold(ax, 'on'); box(ax, 'on'); grid(ax, 'on');

set(ax, ...
    'FontName', 'Helvetica', ...
    'FontSize', 8, ...
    'TickLabelInterpreter', 'none', ...
    'LineWidth', 0.75);

% ---------------- Styling ----------------
col.data    = [0.000 0.447 0.741];
col.gp      = [0.850 0.325 0.098];
col.lod     = [0.100 0.100 0.100];
col.qdrFill = [0.86 0.94 0.86];
col.qdrEdge = [0.10 0.50 0.10];

MS = 4.5;
LW = 1.4;

% ---------------- Plot model and data ----------------
hCI = fill(ax, ...
    [xx; flipud(xx)], ...
    [lower_bound; flipud(upper_bound)], ...
    col.gp, ...
    'FaceAlpha', 0.16, ...
    'EdgeColor', 'none', ...
    'DisplayName', '95% predictive interval');

hMean = plot(ax, xx, y_hat, '-', ...
    'Color', col.gp, ...
    'LineWidth', LW, ...
    'DisplayName', 'GP mean');

hData = plot(ax, xlog(fitMask), testInt(fitMask), 'o', ...
    'MarkerFaceColor', col.data, ...
    'MarkerEdgeColor', 'k', ...
    'MarkerSize', MS, ...
    'LineWidth', 0.45, ...
    'DisplayName', 'Calibration data');

% Put limits in place before shaded regions.
ax_lim = not_so_tight('Y', ax);
ylim(ax, [ax_lim(3) ax_lim(4)]);

yl = ylim(ax);

% ---------------- QDR region ----------------
hQDR = gobjects(0);
if showQDR
    hQDR = patch(ax, ...
        [qdr_x(1) qdr_x(2) qdr_x(2) qdr_x(1)], ...
        [yl(1) yl(1) yl(2) yl(2)], ...
        col.qdrFill, ...
        'FaceAlpha', 0.55, ...
        'EdgeColor', 'none', ...
        'DisplayName', 'QDR');

    uistack(hQDR, 'bottom');

    xline(ax, qdr_x(1), '-', ...
        'Color', col.qdrEdge, ...
        'LineWidth', 1.1, ...
        'HandleVisibility', 'off');

    xline(ax, qdr_x(2), '-', ...
        'Color', col.qdrEdge, ...
        'LineWidth', 1.1, ...
        'HandleVisibility', 'off');
else
    text(ax,0.98,0.04,'No valid QDR','Units','normalized', ...
        'HorizontalAlignment','right','FontSize',7,'BackgroundColor','w');
end

% ---------------- LoD marker ----------------
hLoD = gobjects(0);
if isscalar(LoD) && isfinite(LoD)
    hLoD = xline(ax, LoD, '-.', ...
        'Color', col.lod, ...
        'LineWidth', 1.2, ...
        'DisplayName', 'LoD');
end

% Keep data and mean above the shaded QDR.
uistack(hCI, 'top');
uistack(hMean, 'top');
uistack(hData, 'top');
if ~isempty(hLoD), uistack(hLoD, 'top'); end

% ---------------- Labels and ticks ----------------
xlabel(ax, 'Concentration [ng/mL]', 'Interpreter', 'none');
ylabel(ax, 'Test line intensity [a.u.]', 'Interpreter', 'none');

setNiceLogTicks(ax, x(fitMask));

ytickformat(ax, '%.3f');

% ---------------- Legend ----------------
legendHandles = [hData hMean hCI];
legendLabels = {'Calibration data','GP mean','95% pred. int.'};
if showQDR
    legendHandles(end+1) = hQDR;
    legendLabels{end+1} = 'QDR';
end
if ~isempty(hLoD)
    legendHandles(end+1) = hLoD;
    legendLabels{end+1} = 'LoD';
end
lgd = legend(ax, legendHandles, legendLabels, ...
    'Location', 'northwest', ...
    'Box', 'on', ...
    'Interpreter', 'none');

set(lgd, 'FontName', 'Helvetica', 'FontSize', 7);
lgd.ItemTokenSize = [12 6];


outdir = fullfile(root, 'figures', 'Figure_4', 'Figure_4A', 'raw_figure');
if ~isfolder(outdir), mkdir(outdir); end
print(fig, fullfile(outdir, 'Figure_4A.svg'), '-dsvg');
