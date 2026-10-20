% Build figure-ready data for the paper (80 nm AuNP).
%
% Can be run from any current folder.

clear; close all; clc;

%% index of example image

idx_ex = 23;
idx_S2 = [1,5,10];
%%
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
dataDir = fullfile(root,'data','raw_data','Single LFA Images');
procDir = fullfile(root,'data','processed_data','Single LFA Images');
funcDir = fullfile(root,'code','functions');
addpath(funcDir);

if ~exist(procDir, 'dir'), mkdir(procDir); end

cd(funcDir);
[rawStrips, x, bboxes, fileIDs] = processLFA(dataDir);
cd(root);

numStrips = numel(rawStrips);

%% Deskew (change into functions folder, then back)
maskThreshold = 30;
minArea       = 1000;
erosionRadius = 10;

if ~exist(procDir, 'dir'), mkdir(procDir); end

cd(funcDir);
[rotatedStrips, stripMasks] = deskewStrips(rawStrips, maskThreshold, minArea, erosionRadius);
cd(root);

%% Compute blank latent via SVD on zeroâ€conc strips
cd(funcDir);
preBlurSigma = 2;
[blankLatent, blankMean] = computeBlankLatent(rotatedStrips, stripMasks, x, preBlurSigma, maskThreshold, minArea);
cd(root);

%% Detect testâ€line masks and obtain scoreMaps & peakColumns
cd(funcDir);
[testlineLatent, brightMeanDefl] = computeTestlineLatent( ...
    rotatedStrips, stripMasks, x, ...
    blankLatent, blankMean, ...
    preBlurSigma, maskThreshold, minArea);

postBlurSigma = 2;
[scoreMaps, testlineMasks, peakColumns, profiles, baselines, diffs, priorBins, priorRel, outlierFlags] = ...
         detectTestlineMasks( rotatedStrips, stripMasks, x, ...
                              blankLatent, blankMean, ...
                              testlineLatent, brightMeanDefl, ...
                              postBlurSigma, maskThreshold, minArea);
cd(root);

%% Standardize testâ€line masks
cd(funcDir);
[stdTestlineMasks, windowScoresList, bestCols] = standardizeTestlineMask( ...
    testlineMasks, scoreMaps, outlierFlags, x);
cd(root);

%% GP regression modelling
alpha_error = 0.05;
beta_error = 0.05;
lod_bootstrap_reps = 1000;
lod_bootstrap_seed = 1;
N = numel(stdTestlineMasks);
testInt = nan(N,1);

% use score map
for i = 1:N
    M = stdTestlineMasks{i};
    S = scoreMaps{i};
    if ~isempty(M) && any(M(:))
        testInt(i) = mean( S(M) );
    end
end



outlierFlags([1:3,11:13,21:23]) = true;
fitMask = ~outlierFlags(:) & isfinite(x(:)) & isfinite(testInt(:));
xx = linspace(log10(0+1), max(log10(x(fitMask)+1)),1000)';
rng(lod_bootstrap_seed, 'twister');
% Define kernel
kernel = @(xi,xj,theta) theta(2)^2 * exp(-0.5 * (xi - xj').^2 / theta(1)^2);
cd(funcDir);

xTrain = log10(x(fitMask) + 1);
yTrain = testInt(fitMask);
gpOptsMean = struct('seed', 104729);
gpOptsVariance = struct('seed', 130363);
gpModel = GP_heteroscedasticity_fit(xTrain, yTrain, [], gpOptsMean, gpOptsVariance);
[y_hat, CI_95, var_epistemic, var_aleatoric, var_total] = ...
    GP_heteroscedasticity_predict(gpModel, xx, alpha_error);
theta_main_hat = gpModel.meanGP.theta_hat;
theta_aux_hat = gpModel.varianceGP.theta_hat;
diagnostics = struct('residuals', yTrain - ...
    GP_heteroscedasticity_predict(gpModel, xTrain, alpha_error), ...
    'var_main', var_epistemic, 'aux_eff', var_aleatoric);

lower_bound = y_hat-CI_95;
upper_bound = y_hat+CI_95;

% LoD
% Blank distribution (assumed to be the first grid point xx(1))
mu_blank = y_hat(1);
sd_blank = sqrt(var_total(1));                 % predictive SD at blank

% Critical level LC in score space: P(Y > LC | blank) = alpha_error
LC = mu_blank + norminv(1 - alpha_error) * sd_blank;

% Detection power curve as a function of concentration grid xx
sd_y      = sqrt(var_total);                  % predictive SD at each xx
power_det = 1 - normcdf( (LC - y_hat) ./ sd_y );  % P(Y > LC | c)

% LoD = smallest concentration where power >= 1 - beta_error
idx_LoD = find(power_det >= 1 - beta_error, 1, 'first');
LoD     = xx(idx_LoD);   % note: LoD is on the same (log10) scale as xx

max_cv = 0.30;
% Compute QDR
[qdr_conc, qdr_x, idx_range, info_qdr] = estimate_QDR( ...
    xx, y_hat, var_total, ...
    'MaxCV',  max_cv, ...
    'LoD_x',  LoD, ...
    'InputIsCI', false);         % var_total is a variance
        
[LoD_boot_ci, LoD_boot_reps_done] = bootstrap_lod( ...
    xTrain, yTrain, xx, alpha_error, beta_error, ...
    lod_bootstrap_reps, lod_bootstrap_seed);
ldr_conc = qdr_conc;
ldr_x = qdr_x;
info_ldr = info_qdr;

% fprintf('QDR â‰ˆ [%.3g, %.3g] (conc units)\n', qdr_conc(1), qdr_conc(2));

cd(root);
%% Save processed bundle for figure scripts
save(fullfile(procDir,'processed_single_LFA_images.mat'), ...
    'bboxes','fileIDs','rawStrips','x', 'idx_ex', 'idx_S2',...
    'rotatedStrips','stripMasks',...
    'blankLatent','blankMean',...
    'scoreMaps','profiles',...
    'testlineMasks','stdTestlineMasks','priorBins','priorRel','peakColumns',...
    'bestCols','outlierFlags',...
    'alpha_error','beta_error','max_cv','lod_bootstrap_reps','lod_bootstrap_seed','LoD_boot_ci','LoD_boot_reps_done','testInt','xx','kernel','y_hat','CI_95','theta_main_hat','theta_aux_hat', 'upper_bound','lower_bound','var_total','diagnostics','gpModel','fitMask',...
    'LC','LoD',...
    'qdr_conc','qdr_x','idx_range','info_qdr','ldr_conc','ldr_x','info_ldr');
