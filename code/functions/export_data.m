function export_data(x, testInt, outlierFlags, xx, y_hat, lower_bound, upper_bound, ...
    export_path, figure_name, units_figure, w, h, export_format, resolution, ...
    LC, LoD, theta_main_hat, theta_aux_hat, kernel, alpha_error, beta_error, max_cv, conc_unit, ...
    qdr_x, qdr_conc, overlay_QDR, LoD_boot_ci, LoD_boot_reps, LoD_boot_seed, testData)

% EXPORT_DATA
% Saves calibration data & model estimates to CSV, computes RMSEC_scaled
% (in-sample, scale-free), exports metadata (LoD, LC, kernel params), and
% prints a figure with fit + CI and legend.
%
% Inputs (key):
%   x, testInt, outlierFlags : raw calibration vectors (same length)
%   xx, y_hat, lower_bound, upper_bound : model grid and predictions
%   export_path, figure_name, units_figure, w, h, export_format, resolution
%   LC, LoD : limits to draw & export
%   theta_main_hat : [l_main; sigma_f_main; sn]
%   theta_aux_hat  : [l_aux; sigma_f_aux]
%   kernel : @(X1,X2,theta) -> K
%
% Output files:
%   calibration_data.csv
%   model_estimates.csv
%   model_metadata.csv
%   <figure_name>.<export_format>
%   <figure_name>_overlay_outliers.<export_format> (if any outliers)
%   <figure_name>_test_data.csv (when independent test strips are supplied)
% Optional final input: testData, a table from make_test_data_table. Test
% strips are drawn in both figures; excluded test strips appear only in the
% outlier-overlay figure. They never enter calibration fitting or RMSEC.

conc_unit = char(conc_unit);
if nargin < 27 || isempty(LoD_boot_ci), LoD_boot_ci = [NaN NaN]; end
if nargin < 28 || isempty(LoD_boot_reps), LoD_boot_reps = 0; end
if nargin < 29 || isempty(LoD_boot_seed), LoD_boot_seed = NaN; end
if nargin < 30, testData = table(); end

% ---------- 0) Prep ----------
if ~exist(export_path, 'dir')
    mkdir(export_path);
end

%fprintf("Starting to export %s ...", figure_name);
fprintf('[%s] Starting to export %s ...\n', ...
        string(datetime('now','Format','yyyy-MM-dd HH:mm:ss')), ...
        figure_name);

mask   = ~outlierFlags(:) & isfinite(x(:)) & x(:) >= 0 & isfinite(testInt(:));
x_tr   = log10(x(mask)+1);
y_tr   = testInt(mask);

% ---------- 1) Export calibration data ----------
Data = [x(:), log10(x(:)+1), testInt(:), outlierFlags(:)];
Data_lab = {['conc [', conc_unit, ']'], 'log10_conc_plus1', 'testline_int', 'outlier_flag'};
T_Data = array2table(Data, 'VariableNames', Data_lab);
writetable(T_Data, fullfile(export_path, [figure_name '_calibration_data.csv']));
if ~isempty(testData)
    writetable(testData, fullfile(export_path, [figure_name '_test_data.csv']));
end
hasTestOutliers = ~isempty(testData) && any(testData.outlier_flag);
hasOutliers = any(outlierFlags(:)) || hasTestOutliers;

% ---------- 2) Export model estimates on grid ----------
Model = [10.^xx(:)-1, xx(:), y_hat(:), lower_bound(:), upper_bound(:)];
Model_lab = {['conc [',conc_unit,']'], 'log10_conc_plus1', 'testline_int_hat', 'lower_CI', 'upper_CI'};
T_Model = array2table(Model, 'VariableNames', Model_lab);
writetable(T_Model, fullfile(export_path, [figure_name '_model_estimates.csv']));

% ---------- 3) Compute RMSEC_scaled (no refit) ----------
y_fit = gp_in_sample_fit(x_tr, y_tr, kernel, theta_main_hat);
RMSEC_scaled = sqrt(mean((y_tr - y_fit).^2)) / std(y_tr);

% ---------- 4) Export metadata ----------
l_main       = theta_main_hat(1);
sigma_f_main = theta_main_hat(2);
l_aux        = theta_aux_hat(1);
sigma_f_aux  = theta_aux_hat(2);

Labels = { ...
    'LC'; ...
    ['LoD [', conc_unit,']']; ...
    ['LoD bootstrap 95% CI low [', conc_unit,']']; ...
    ['LoD bootstrap 95% CI high [', conc_unit,']']; ...
    'LoD bootstrap replicates'; ...
    'LoD bootstrap seed'; ...
    'alpha error'; ...
    'beta error';...
    'QDR max CV';...
    ['QDR low [',conc_unit,']'];...
    ['QDR high [',conc_unit,']'];...
    'RMSEC_scaled'; ...
    'Main GP length-scale (l_main)'; ...
    'Main GP signal variance (sigma_f_main)'; ...
    'Var GP length-scale (l_aux)'; ...
    'Var GP signal variance (sigma_f_aux)'};

Values = [LC; power(10,LoD)-1; LoD_boot_ci(1); LoD_boot_ci(2); LoD_boot_reps; LoD_boot_seed; ...
    alpha_error; beta_error; max_cv; qdr_conc(1); qdr_conc(2); RMSEC_scaled; ...
    l_main; sigma_f_main; ...
    l_aux; sigma_f_aux];

T_Meta = table(Labels, Values);
writetable(T_Meta, fullfile(export_path, [figure_name '_model_metadata.csv']));

% ---------- 5) Figures ----------
% base figure (no outlier overlay)
hf_print = figure('Visible','off');
figureCleanup = onCleanup(@() closeIfValid(hf_print)); %#ok<NASGU>
ha_print = axes('Parent', hf_print); hold(ha_print, 'on'); grid(ha_print, 'on'); box(ha_print, 'on');

% outlier-overlay figure
hf_out_print = figure('Visible','off');
outFigureCleanup = onCleanup(@() closeIfValid(hf_out_print)); %#ok<NASGU>
ha_out_print = axes('Parent', hf_out_print); hold(ha_out_print, 'on'); grid(ha_out_print, 'on'); box(ha_out_print, 'on');

% --- Colorblind-safe palette & styles ---
col.blue   = [0 0.447 0.741];     % calibration points
col.red    = [0.850 0.325 0.098]; % GP mean (keep red)
col.teal   = [0 0.620 0.451];     % (alt GP mean)
col.gray   = [0.55 0.55 0.55];    % LC
col.black  = [0.10 0.10 0.10];    % LoD
col.qdrFill= [0.86 0.94 0.86];    % QDR fill
col.qdrEdge= [0.10 0.50 0.10];    % QDR edge lines
col.out    = [0.8 0.8 0.8];       % outliers

MS = 6;         % marker size
LW = 1.8;       % main line width
LW_Thick = 2.6; % LoD emphasis
CIalpha = 0.15; % CI opacity

gpColor = col.red; % or: gpColor = col.teal;

% ----- Calibration data -----
% main figure
plot(ha_print, log10(x(mask)+1), testInt(mask), 'o', ...
    'MarkerFaceColor', col.blue, 'MarkerEdgeColor','k', ...
    'MarkerSize', MS, 'LineWidth', 0.5, 'DisplayName','Calibration');

% outlier-overlay figure: calibration points + outliers
plot(ha_out_print, log10(x(mask)+1), testInt(mask), 'o', ...
    'MarkerFaceColor', col.blue, 'MarkerEdgeColor','k', ...
    'MarkerSize', MS, 'LineWidth', 0.5, 'DisplayName','Calibration');

if any(~mask)
    plot(ha_out_print, log10(x(~mask)+1), testInt(~mask), 's', ...
        'MarkerFaceColor', col.out, 'MarkerEdgeColor','k', ...
        'MarkerSize', MS, 'LineWidth', 0.5, 'DisplayName','Outlier');
end

% The same marker sizes, colors and labels are used by LFAnalytics.
plot_test_data(ha_print, testData, false);
plot_test_data(ha_out_print, testData, true);

% ----- Model fit -----
plot(ha_print, xx, y_hat, '-', 'Color', gpColor, 'LineWidth', LW, 'DisplayName','GP mean');
plot(ha_out_print, xx, y_hat, '-', 'Color', gpColor, 'LineWidth', LW, 'DisplayName','GP mean');

% ----- Confidence interval -----
fill(ha_print, [xx; flipud(xx)], [lower_bound; flipud(upper_bound)], ...
    gpColor, 'FaceAlpha', CIalpha, 'EdgeColor', 'none', ...
    'DisplayName', sprintf('%.1f%% CI', (1 - alpha_error)*100));

fill(ha_out_print, [xx; flipud(xx)], [lower_bound; flipud(upper_bound)], ...
    gpColor, 'FaceAlpha', CIalpha, 'EdgeColor', 'none', ...
    'DisplayName', sprintf('%.1f%% CI', (1 - alpha_error)*100));

% ----- Axes helpers / limits (with robust fallback) -----
ax_lim = not_so_tight('Y', ha_print);
ax_lim_out = not_so_tight('Y', ha_out_print);

% ---------- Quantifiable Dynamic Range (QDR) overlay ----------
if overlay_QDR && exist('qdr_x','var') && all(isfinite(qdr_x))
    qdrLabel = sprintf('QDR (max CV %.3g%%)', max_cv*100);
    % shaded band (behind points/CI)
    hp = patch(ha_print, ...
        [qdr_x(1) qdr_x(2) qdr_x(2) qdr_x(1)], ...
        [ax_lim(3) ax_lim(3) ax_lim(4) ax_lim(4)], ...
        col.qdrFill, ...
        'FaceAlpha', 0.35, 'EdgeColor','none', 'DisplayName',qdrLabel);
    uistack(hp,'bottom');

    hp_out = patch(ha_out_print, ...
        [qdr_x(1) qdr_x(2) qdr_x(2) qdr_x(1)], ...
        [ax_lim_out(3) ax_lim_out(3) ax_lim_out(4) ax_lim_out(4)], ...
        col.qdrFill, ...
        'FaceAlpha', 0.35, 'EdgeColor','none', 'DisplayName',qdrLabel);
    uistack(hp_out,'bottom');

    % end markers
    line(ha_print, [qdr_x(1) qdr_x(1)], [ax_lim(3) ax_lim(4)], ...
        'Color', col.qdrEdge, 'LineStyle','-', 'LineWidth', LW, 'HandleVisibility','off');
    line(ha_print, [qdr_x(2) qdr_x(2)], [ax_lim(3) ax_lim(4)], ...
        'Color', col.qdrEdge, 'LineStyle','-', 'LineWidth', LW, 'HandleVisibility','off');

    line(ha_out_print, [qdr_x(1) qdr_x(1)], [ax_lim_out(3) ax_lim_out(4)], ...
        'Color', col.qdrEdge, 'LineStyle','-', 'LineWidth', LW, 'HandleVisibility','off');
    line(ha_out_print, [qdr_x(2) qdr_x(2)], [ax_lim_out(3) ax_lim_out(4)], ...
        'Color', col.qdrEdge, 'LineStyle','-', 'LineWidth', LW, 'HandleVisibility','off');
end

% ---------- LC & LoD overlays ----------
% LC (secondary) – light gray, dotted, thin
if ~isempty(LC) && isfinite(LC)
    line(ha_print,[ax_lim(1), ax_lim(2)], [LC, LC], ...
        'Color', col.gray, 'LineStyle', ':', 'LineWidth', 1.2, 'DisplayName','LC');

    line(ha_out_print, [ax_lim_out(1), ax_lim_out(2)], [LC, LC], ...
        'Color', col.gray, 'LineStyle', ':', 'LineWidth', 1.2, 'DisplayName','LC');
end

% LoD (primary) – dark, thicker, dashed
if ~isempty(LoD) && isfinite(LoD)
    line(ha_print, [LoD, LoD], [ax_lim(3), ax_lim(4)], ...
        'Color', col.black, 'LineStyle','--', 'LineWidth', LW_Thick, 'DisplayName','LoD');

    line(ha_out_print, [LoD, LoD], [ax_lim_out(3), ax_lim_out(4)], ...
        'Color', col.black, 'LineStyle','--', 'LineWidth', LW_Thick, 'DisplayName','LoD');
end

% ---------- LoD estimate label ----------
% if ~isempty(LoD) && isfinite(LoD)
%     lodLabel = sprintf('LoD = %.3g %s', power(10, LoD)-1, conc_unit);
%     text(ha_print, 0.03, 0.94, lodLabel, ...
%         'Units', 'normalized', ...
%         'HorizontalAlignment', 'left', ...
%         'VerticalAlignment', 'top', ...
%         'BackgroundColor', 'w', ...
%         'Margin', 4, ...
%         'EdgeColor', [0.85 0.85 0.85], ...
%         'Interpreter', 'none', ...
%         'FontWeight', 'bold');
%     text(ha_out_print, 0.03, 0.94, lodLabel, ...
%         'Units', 'normalized', ...
%         'HorizontalAlignment', 'left', ...
%         'VerticalAlignment', 'top', ...
%         'BackgroundColor', 'w', ...
%         'Margin', 4, ...
%         'EdgeColor', [0.85 0.85 0.85], ...
%         'Interpreter', 'none', ...
%         'FontWeight', 'bold');
% end

% ---------- Labels, ticks, legend ----------
xlabel(ha_print,['Concentration [', conc_unit, ']']);
tickConcentrations = x(mask);
if ~isempty(testData)
    tickConcentrations = [tickConcentrations(:); testData.plotted_concentration( ...
        isfinite(testData.plotted_concentration) & testData.plotted_concentration >= 0)];
end
setNiceLogTicks(ha_print, tickConcentrations);
ylabel(ha_print, 'Test line intensity [a.u.]');

xlabel(ha_out_print,['Concentration [', conc_unit, ']']);
setNiceLogTicks(ha_out_print, tickConcentrations);
ylabel(ha_out_print, 'Test line intensity [a.u.]');

legend(ha_print,   'Location','best','Box','on');
legend(ha_out_print,'Location','best','Box','on');

% ---------- Print & close ----------
set(hf_print, 'Units', units_figure, 'Position', [0, 0, w, h]);
set(hf_out_print, 'Units', units_figure, 'Position', [0, 0, w, h]);

print(hf_print, fullfile(export_path, [figure_name '.' export_format]), ...
    ['-d' export_format], ['-r' num2str(resolution)]);
close(hf_print);

if hasOutliers
    print(hf_out_print, fullfile(export_path, [figure_name '_overlay_outliers.' export_format]), ...
        ['-d' export_format], ['-r' num2str(resolution)]);
end
close(hf_out_print);

end


function closeIfValid(fig)
    if isgraphics(fig), close(fig); end
end

% ===== Local helper: in-sample GP predictions with fixed hyperparameters =====
function y_fit = gp_in_sample_fit(x_raw, y_raw, kernel, theta_main_hat)
% In-sample GP predictions with fixed hyperparameters
% theta_main_hat = [l; sf; sn]

mu_x = mean(x_raw, 1);
sx   = std(x_raw, 0, 1);  sx(sx==0) = 1;
x_s  = (x_raw - mu_x) ./ sx;

mu_y = mean(y_raw);
sy   = std(y_raw);  if sy==0, sy=1; end
y_s  = (y_raw - mu_y) / sy;

N = size(x_s,1);

% Use optimised sn from theta, pass only [l; sf] to kernel
sn = theta_main_hat(3);
K  = kernel(x_s, x_s, theta_main_hat(1:2)) + sn^2 * eye(N) + 1e-6*eye(N);
L  = chol(K, 'lower');
al = L' \ (L \ y_s);

% Predict at training inputs
Kxx     = kernel(x_s, x_s, theta_main_hat(1:2));
y_fit_s = Kxx * al;

% De-standardize
y_fit = y_fit_s * sy + mu_y;
end
