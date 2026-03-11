% remmeber to add a function of application, so that you can use the model
% to estimate concentration of unknown strip


%% runFullPipeline.m
% Master script for LFIA test‐line detection pipeline
%cd('C:\Users\ceskilds\OneDrive - Imperial College London\Documents\mydoc20220808\Publications\Automated Analysis of LFIA strips'); % project folder
cd('D:\Imperial\backup20251007\mydocs\Publications\Automated Analysis of LFIA strips');
clear; close all; clc

cd('code/functions/');
[alpha_error, beta_error, export_path, figure_name, ...
          units_figure, w, h, export_format, resolution, conc_unit, overlay_LDR] = user_input();

% 1) Load and crop raw strips + concentrations

% folder = '40nm_AUNP';
% folder = '80nm_10_AuNP';
% folder = '80nm_AuNP';
% folder = '120nm_10_PtNC';
folder = 'Single LFIA Images';
% folder = 'old_test_data';

cd('../..')
baseDir = cd;
dataDir = [baseDir,'/data/raw_data/', folder];
cd('code/functions');
[rawStrips, x] = processLFIA(dataDir);
numStrips = numel(rawStrips);

% 2) Deskew each strip and build its mask

maskThreshold = 30;
minArea       = 1000;
erosionRadius = 10;
[rotatedStrips, stripMasks] = deskewStrips(rawStrips, maskThreshold, minArea, erosionRadius);


% 3) Compute blank latent via SVD on zero‐conc strips

preBlurSigma = 2;
[blankLatent, blankMean] = computeBlankLatent(rotatedStrips, stripMasks, x, preBlurSigma, maskThreshold, minArea);


% 4) Compute test‐line latent via SVD on top 30% strips

[testlineLatent, brightMeanDefl] = computeTestlineLatent( ...
    rotatedStrips, stripMasks, x, ...
    blankLatent, blankMean, ...
    preBlurSigma, maskThreshold, minArea);


% Step 5) Detect test‐line masks and obtain scoreMaps & peakColumns

postBlurSigma = 2;
[scoreMaps, testlineMasks, peakColumns, profiles, baselines, diffs, priorBins, priorRel, ghostFlags] = ...
         detectTestlineMasks( rotatedStrips, stripMasks, x, ...
                              blankLatent, blankMean, ...
                              testlineLatent, brightMeanDefl, ...
                              postBlurSigma, maskThreshold, minArea);


% Step 6) Standardize test‐line masks

[stdTestlineMasks, windowScoresList, bestCols] = standardizeTestlineMask( ...
    testlineMasks, scoreMaps, ghostFlags, x);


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
cd('../..');
%% GP regression modelling
xx = linspace(log10(0+1), max(log10(x+1)),1000)';
% Define kernel
kernel = @(xi,xj,theta) theta(2)^2 * exp(-0.5 * (xi - xj').^2 / theta(1)^2);
cd('code/functions');
[y_hat, CI_95, theta_main_hat, theta_aux_hat, var_total] = GP_heteroscedasticity(log10(x(~ghostFlags)+1), testInt(~ghostFlags), kernel, xx, alpha_error);

lower_bound = y_hat-CI_95;
upper_bound = y_hat+CI_95;

% LoD
mn_blank = y_hat(1);
std_blank = sqrt(var_total(1));
LC = y_hat(1) + CI_95(1);
LoD = min(xx(LC<(y_hat - norminv(1-beta_error/2).*sqrt(var_total))));

% Compute LDR
[ldr_conc, ldr_x, idx_range, info_ldr] = estimate_LDR( ...
    xx, y_hat, var_total, ...
    'Monotone', true, ...
    'Smooth', 0, ...
    'LoD_x', LoD);
        
% fprintf('LDR ≈ [%.3g, %.3g] (conc units)\n', ldr_conc(1), ldr_conc(2));

cd('../..');
    %% Export
cd('code/functions');
export_data(x, testInt, ghostFlags, xx, y_hat, lower_bound, upper_bound, ...
    export_path, figure_name, units_figure, w, h, export_format, resolution, ...
    LC, LoD, theta_main_hat, theta_aux_hat, kernel, alpha_error, beta_error, conc_unit, ...
    ldr_x, ldr_conc, overlay_LDR)
cd('../..');

