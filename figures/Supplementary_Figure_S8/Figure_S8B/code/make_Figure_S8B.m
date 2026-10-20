%% Figure S8B - 80 nm AuNP table-input regression
clear; close all; clc

scriptDir = fileparts(mfilename('fullpath'));
rootCandidates = {pwd, scriptDir};
root = '';
for c = 1:numel(rootCandidates)
    candidate = rootCandidates{c};
    while ~isempty(candidate)
        if exist(fullfile(candidate,'code','functions'),'dir') && exist(fullfile(candidate,'data','processed_data'),'dir')
            root = candidate;
            break;
        end
        parent = fileparts(candidate);
        if strcmp(parent, candidate)
            break;
        end
        candidate = parent;
    end
    if ~isempty(root)
        break;
    end
end
if isempty(root)
    error('Could not locate the project root. Open the project folder or the figure script folder and rerun this script.');
end

funcDir = fullfile(root, 'code', 'functions');
addpath(funcDir);

procPath = fullfile(root, 'data','processed_data','80nm_10_AuNP_conc_int_table','processed_80nm_10_AuNP_conc_int_table.mat');
outdir = fullfile(scriptDir, '..', 'raw_figure');
if ~exist(outdir, 'dir'), mkdir(outdir); end

S = load(procPath, 'x', 'testInt', 'outlierFlags', 'xx', 'y_hat', ...
    'lower_bound', 'upper_bound', 'LoD', 'qdr_x', 'qdr_conc', 'alpha_error');

x = S.x(:);
testInt = S.testInt(:);
outlierFlags = false(size(x));
if isfield(S, 'outlierFlags') && ~isempty(S.outlierFlags)
    nG = min(numel(outlierFlags), numel(S.outlierFlags));
    outlierFlags(1:nG) = logical(S.outlierFlags(1:nG));
end
usedMask = ~outlierFlags & isfinite(x) & isfinite(testInt);
outMask = outlierFlags & isfinite(x) & isfinite(testInt);

xx = S.xx(:);
y_hat = S.y_hat(:);
lower_bound = S.lower_bound(:);
upper_bound = S.upper_bound(:);
LoD = S.LoD;
qdr_x = S.qdr_x(:)';
qdr_conc = S.qdr_conc(:)';
alpha_error = S.alpha_error;

conc_unit = 'ng/mL';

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

col.data    = [0.000 0.447 0.741];
col.out     = [0.75 0.75 0.75];
col.gp      = [0.850 0.325 0.098];
col.lod     = [0.100 0.100 0.100];
col.qdrFill = [0.86 0.94 0.86];
col.qdrEdge = [0.10 0.50 0.10];

MS = 4.5;
LW = 1.4;
CIalpha = 0.16;

hCI = fill(ax, ...
    [xx; flipud(xx)], ...
    [lower_bound; flipud(upper_bound)], ...
    col.gp, ...
    'FaceAlpha', CIalpha, ...
    'EdgeColor', 'none', ...
    'DisplayName', sprintf('%.0f%% predictive interval', (1-alpha_error)*100));

hMean = plot(ax, xx, y_hat, '-', ...
    'Color', col.gp, ...
    'LineWidth', LW, ...
    'DisplayName', 'GP mean');

hData = plot(ax, log10(x(usedMask)+1), testInt(usedMask), 'o', ...
    'MarkerFaceColor', col.data, ...
    'MarkerEdgeColor', 'k', ...
    'MarkerSize', MS, ...
    'LineWidth', 0.45, ...
    'DisplayName', 'Calibration data');

hOut = gobjects(0);
if any(outMask)
    hOut = plot(ax, log10(x(outMask)+1), testInt(outMask), 's', ...
        'MarkerFaceColor', col.out, ...
        'MarkerEdgeColor', 'k', ...
        'MarkerSize', MS, ...
        'LineWidth', 0.45, ...
        'DisplayName', 'Outlier');
end

ax_lim = not_so_tight('Y', ax);
ylim(ax, [ax_lim(3) ax_lim(4)]);
yl = ylim(ax);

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

hLoD = xline(ax, LoD, '-.', ...
    'Color', col.lod, ...
    'LineWidth', 1.2, ...
    'DisplayName', 'LoD');

uistack(hCI, 'top');
uistack(hMean, 'top');
uistack(hData, 'top');
if ~isempty(hOut), uistack(hOut, 'top'); end
uistack(hLoD, 'top');

xlabel(ax, ['Concentration [', conc_unit, ']'], 'Interpreter', 'none');
ylabel(ax, 'Test line intensity [a.u.]', 'Interpreter', 'none');
setNiceLogTicks(ax, x(usedMask));
ytickformat(ax, '%.2f');

title(ax, '80 nm AuNP table input', 'Interpreter', 'none', 'FontWeight', 'normal');

if any(outMask)
    lgd = legend(ax, [hData hOut hMean hCI hQDR hLoD], ...
        {'Calibration data', 'Outlier', 'GP mean', '95% pred. int.', 'QDR', 'LoD'}, ...
        'Location', 'northwest', ...
        'Box', 'on', ...
        'Interpreter', 'none');
else
    lgd = legend(ax, [hData hMean hCI hQDR hLoD], ...
        {'Calibration data', 'GP mean', '95% pred. int.', 'QDR', 'LoD'}, ...
        'Location', 'northwest', ...
        'Box', 'on', ...
        'Interpreter', 'none');
end
set(lgd, 'FontName', 'Helvetica', 'FontSize', 7);
lgd.ItemTokenSize = [12 6];

print(fig, fullfile(outdir, 'raw_Figure_S8B_80nm_table_regression.svg'), '-dsvg');
