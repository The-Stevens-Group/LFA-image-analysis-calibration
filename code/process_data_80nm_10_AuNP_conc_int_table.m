% Build regression-ready data from the 80 nm AuNP concentration-response table.
%
% Can be run from any current folder.

clear; close all; clc;

%% Paths
scriptDir = fileparts(mfilename('fullpath'));
rootCandidates = {pwd, scriptDir};
root = '';
for c = 1:numel(rootCandidates)
    candidate = rootCandidates{c};
    while ~isempty(candidate)
        if exist(fullfile(candidate,'code','functions'),'dir') && exist(fullfile(candidate,'data','raw_data'),'dir')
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
    error('Could not locate the project root. Open the project folder or the code folder and rerun this script.');
end
dataDir = fullfile(root,'data','raw_data','80nm_10_AuNP_conc_int_table');
procDir = fullfile(root,'data','processed_data','80nm_10_AuNP_conc_int_table');
if ~exist(procDir, 'dir'), mkdir(procDir); end

funcDir = fullfile(root,'code','functions');
addpath(funcDir);

%% Read concentration-response table
tablePath = fullfile(dataDir,'calibration_input.csv');
T = readtable(tablePath, 'VariableNamingRule', 'preserve');

names = string(T.Properties.VariableNames);
idCol = find(contains(lower(names), 'id'), 1, 'first');
concCol = find(contains(lower(names), 'conc'), 1, 'first');
intCol = find(contains(lower(names), 'testline') | contains(lower(names), 'intensity'), 1, 'first');

if isempty(concCol) || isempty(intCol)
    error('Could not identify concentration and test-line intensity columns in %s.', tablePath);
end

if isempty(idCol)
    fileIDs = compose('row_%02d', (1:height(T))');
else
    fileIDs = cellstr(string(T{:, idCol}));
end

x = double(T{:, concCol});
testInt = double(T{:, intCol});

good = isfinite(x) & isfinite(testInt);
x = x(good);
testInt = testInt(good);
fileIDs = fileIDs(good);

[x, order] = sort(x);
testInt = testInt(order);
fileIDs = fileIDs(order);

outlierFlags = false(size(x));

%% GP regression modelling
alpha_error = 0.05;
beta_error = 0.05;
max_cv = 0.30;
lod_bootstrap_reps = 100;
lod_bootstrap_seed = 1;

xx = linspace(log10(0+1), max(log10(x+1)), 1000)';
kernel = @(xi,xj,theta) theta(2)^2 * exp(-0.5 * (xi - xj').^2 / theta(1)^2);

rng(lod_bootstrap_seed, 'twister');
[y_hat, CI_95, theta_main_hat, theta_aux_hat, var_total, diagnostics] = GP_heteroscedasticity( ...
    log10(x(~outlierFlags)+1), testInt(~outlierFlags), kernel, xx, alpha_error);

lower_bound = y_hat - CI_95;
upper_bound = y_hat + CI_95;

[LoD, LC] = estimate_lod_from_fit(xx, y_hat, var_total, alpha_error, beta_error);

[qdr_conc, qdr_x, idx_range, info_qdr] = estimate_QDR( ...
    xx, y_hat, var_total, ...
    'MaxCV', max_cv, ...
    'LoD_x', LoD, ...
    'Alpha', alpha_error, ...
    'InputIsCI', false);

[LoD_boot_ci, LoD_boot_reps_done] = bootstrap_lod( ...
    x, testInt, outlierFlags, kernel, xx, alpha_error, beta_error, ...
    lod_bootstrap_reps, lod_bootstrap_seed);

ldr_conc = qdr_conc;
ldr_x = qdr_x;
info_ldr = info_qdr;

%% Empty image-analysis fields for compatibility with figure-building code
bboxes = [];
rawStrips = {};
rotatedStrips = {};
stripMasks = {};
blankLatent = [];
blankMean = [];
scoreMaps = {};
profiles = {};
testlineMasks = {};
stdTestlineMasks = {};
priorBins = [];
priorRel = [];
peakColumns = [];
bestCols = [];
idx_ex = [];
idx_S2 = [];
sourceTable = tablePath;

%% Save processed bundle for regression figure scripts
save(fullfile(procDir,'processed_80nm_10_AuNP_conc_int_table.mat'), ...
    'sourceTable', ...
    'bboxes','fileIDs','rawStrips','x','idx_ex','idx_S2', ...
    'rotatedStrips','stripMasks', ...
    'blankLatent','blankMean', ...
    'scoreMaps','profiles', ...
    'testlineMasks','stdTestlineMasks','priorBins','priorRel','peakColumns', ...
    'bestCols','outlierFlags', ...
    'alpha_error','beta_error','max_cv','lod_bootstrap_reps','lod_bootstrap_seed','LoD_boot_ci','LoD_boot_reps_done','testInt','xx','kernel','y_hat','CI_95','theta_main_hat','theta_aux_hat','upper_bound','lower_bound','var_total','diagnostics', ...
    'LC','LoD', ...
    'qdr_conc','qdr_x','idx_range','info_qdr','ldr_conc','ldr_x','info_ldr');

function [LoD, LC] = estimate_lod_from_fit(xx, y_hat, var_total, alpha_error, beta_error)
    mu_blank = y_hat(1);
    sd_blank = sqrt(var_total(1));
    LC = mu_blank + norminv(1 - alpha_error) * sd_blank;

    sd_y = sqrt(var_total);
    power_det = 1 - normcdf((LC - y_hat) ./ sd_y);
    idx_LoD = find(power_det >= 1 - beta_error, 1, 'first');

    if isempty(idx_LoD)
        LoD = NaN;
    else
        LoD = xx(idx_LoD);
    end
end

function [LoD_boot_ci, nDone] = bootstrap_lod(x, testInt, outlierFlags, kernel, xx, alpha_error, beta_error, nBoot, seed)
    x_fit = log10(x(~outlierFlags)+1);
    y_fit = testInt(~outlierFlags);
    n = numel(y_fit);
    lod_x = NaN(nBoot, 1);
    nDone = 0;

    if n < 3 || nBoot < 1
        LoD_boot_ci = [NaN NaN];
        return;
    end

    rng(seed + 1, 'twister');
    for b = 1:nBoot
        idx = randi(n, n, 1);
        try
            [yb_hat, ~, ~, ~, vb_total, ~] = GP_heteroscedasticity(x_fit(idx), y_fit(idx), kernel, xx, alpha_error);
            [lod_b, ~] = estimate_lod_from_fit(xx, yb_hat, vb_total, alpha_error, beta_error);
            if isfinite(lod_b)
                nDone = nDone + 1;
                lod_x(nDone) = lod_b;
            end
        catch
        end
    end

    lod_x = lod_x(1:nDone);
    if nDone < 2
        LoD_boot_ci = [NaN NaN];
    else
        LoD_boot_ci = 10.^prctile(lod_x, [2.5 97.5]) - 1;
    end
end