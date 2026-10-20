%% Shared setup for Figure 4B-D
clear; close all; clc

% Run from the project root, as with the other figure scripts.
root = pwd;
addpath(fullfile(root,'code','functions'));
procDir = fullfile(root, 'data', 'processed_data', '40nm_AuNP');

load(fullfile(procDir, 'processed_40nm_AuNP.mat'), ...
    'x','fitMask','xx','y_hat','var_total','LoD','qdr_x','qdrValid');

x = x(:);
fitMask = logical(fitMask(:));
showQDR = qdrValid && numel(qdr_x) == 2 && ...
    all(isfinite(qdr_x)) && qdr_x(2) > qdr_x(1) && ...
    qdr_x(1) >= min(xx) && qdr_x(2) <= max(xx);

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

% Figure 4D - Inverse concentration posteriors
% Shows how representative test-line intensities map to concentration
% posteriors with concentration-dependent uncertainty.
%
% This plots posterior density over x = log10(concentration + 1), while
% relabelling the x-axis in concentration units using setNiceLogTicks.

H_in = 1.70;

figD = figure('Color', 'w', 'Renderer', 'painters');
set(figD, 'Units', 'inches', 'Position', [1 1 W_in H_in]);

axD = axes('Parent', figD);
hold(axD, 'on'); box(axD, 'on'); grid(axD, 'on');

set(axD, ...
    'FontName', FONT, ...
    'FontSize', FS, ...
    'TickLabelInterpreter', 'none', ...
    'LineWidth', 0.75);

sd_y = sqrt(var_total);

% ---------------- QDR background ----------------
if showQDR
    hQDR = patch(axD, ...
        [qdr_x(1) qdr_x(2) qdr_x(2) qdr_x(1)], ...
        [0 0 1.12 1.12], ...
        col.qdrFill, ...
        'FaceAlpha', 0.25, ...
        'EdgeColor', 'none', ...
        'HandleVisibility', 'off');
    uistack(hQDR, 'bottom');

    xline(axD, qdr_x(1), '-', ...
        'Color', col.qdrEdge, ...
        'LineWidth', 1.0, ...
        'HandleVisibility', 'off');

    xline(axD, qdr_x(2), '-', ...
        'Color', col.qdrEdge, ...
        'LineWidth', 1.0, ...
        'HandleVisibility', 'off');
end

if isscalar(LoD) && isfinite(LoD)
    xline(axD, LoD, '-.', ...
        'Color', col.black, ...
        'LineWidth', 1.0, ...
        'HandleVisibility', 'off');
end

% ---------------- Representative posterior examples ----------------
% Pick examples across the QDR in displayed log-concentration space.
% A fallback single point is not a QDR and cannot define these three cases.
hPost = gobjects(0);
caseNames = {};
if showQDR
    pad = 0.12 * range(qdr_x);

    xq = [
        qdr_x(1) + pad
        mean(qdr_x)
        qdr_x(2) - pad
    ];

    % Expected signal for each representative concentration.
    y_star = interp1(xx, y_hat, xq, 'linear');

    caseCols = [
        0.000 0.447 0.741   % low QDR
        0.466 0.674 0.188   % mid QDR
        0.850 0.325 0.098   % high QDR
    ];

    caseNames = {'Low QDR', 'Mid QDR', 'High QDR'};

    hPost = gobjects(1, 3);

    for k = 1:3
        % Likelihood p(y* | x), where x = log10(c + 1).
        lik = normpdf(y_star(k), y_hat, sd_y);

        % Posterior over displayed x-axis, assuming flat prior in log-conc space.
        Zx = trapz(xx, lik);
        post_x = lik ./ max(Zx, eps);

        % Scale each posterior to unit peak for shape comparison.
        post_scaled = post_x ./ max(post_x);

        hPost(k) = plot(axD, xx, post_scaled, '-', ...
            'Color', caseCols(k, :), ...
            'LineWidth', 1.4, ...
            'DisplayName', caseNames{k});

        [~, idxMap] = max(post_x);
        xline(axD, xx(idxMap), ':', ...
            'Color', caseCols(k, :), ...
            'LineWidth', 0.9, ...
            'HandleVisibility', 'off');
    end

    % Keep posterior curves above the shaded QDR.
    uistack(hPost, 'top');
else
    text(axD,0.5,0.5,{'No valid QDR', ...
        'QDR-based posterior examples unavailable'},'Units','normalized', ...
        'HorizontalAlignment','center','FontSize',8,'BackgroundColor','w');
end

ylim(axD, [0 1.12]);
xlim(axD, [min(xx) max(xx)]);

xlabel(axD, 'Concentration [ng/mL]', 'Interpreter', 'none');
ylabel(axD, 'Scaled posterior density', 'Interpreter', 'none');

setNiceLogTicks(axD, x(fitMask));

if ~isempty(hPost)
    lgdD = legend(axD, hPost, caseNames, ...
        'Location', 'northwest', ...
        'Box', 'on', ...
        'Interpreter', 'none');

    set(lgdD, 'FontName', FONT, 'FontSize', 7);
    lgdD.ItemTokenSize = [12 6];
end

outdir = fullfile(root, 'figures', 'Figure_4', 'Figure_4D', 'raw_figure');
if ~isfolder(outdir), mkdir(outdir); end
print(figD, fullfile(outdir, 'Figure_4D.svg'), '-dsvg');

