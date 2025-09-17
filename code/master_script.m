% remmeber to add a function of application, so that you can use the model
% to estimate concentration of unknown strip


%% runFullPipeline.m
% Master script for LFIA test‐line detection pipeline
cd('C:\Users\ceskilds\OneDrive - Imperial College London\Documents\mydoc20220808\Publications\Automated Analysis of LFIA strips'); % project folder
clear; close all; clc

% 1) Load and crop raw strips + concentrations

% folder = '80nm_10_AuNP';
% folder = '80nm_AuNP';
% folder = '120nm_10_PtNC';
% folder = 'Single LFIA Images';
folder = 'old_test_data';


dataDir = ['data/raw_data/', folder];
[rawStrips, x] = processLFIA(dataDir);
numStrips = numel(rawStrips);

% 2) Deskew each strip and build its mask
cd('code/functions');
maskThreshold = 30;
minArea       = 1000;
erosionRadius = 10;
[rotatedStrips, stripMasks] = deskewStrips(rawStrips, maskThreshold, minArea, erosionRadius);
cd('../..');

% 3) Compute blank latent via SVD on zero‐conc strips
cd('code/functions');
preBlurSigma = 2;
[blankLatent, blankMean] = computeBlankLatent(rotatedStrips, stripMasks, x, preBlurSigma, maskThreshold, minArea);
cd('../..');

% 4) Compute test‐line latent via SVD on top 30% strips
cd('code/functions');
[testlineLatent, brightMeanDefl] = computeTestlineLatent( ...
    rotatedStrips, stripMasks, x, ...
    blankLatent, blankMean, ...
    preBlurSigma, maskThreshold, minArea);
cd('../..');

% Step 5) Detect test‐line masks and obtain scoreMaps & peakColumns
cd('code/functions');
postBlurSigma = 2;
[scoreMaps, testlineMasks, peakColumns, profiles, baselines, diffs, priorBins, priorRel, ghostFlags] = ...
         detectTestlineMasks( rotatedStrips, stripMasks, x, ...
                              blankLatent, blankMean, ...
                              testlineLatent, brightMeanDefl, ...
                              postBlurSigma, maskThreshold, minArea);
cd('../..');

% Step 6) Standardize test‐line masks
cd('code/functions');
[stdTestlineMasks, windowScoresList, bestCols] = standardizeTestlineMask( ...
    testlineMasks, scoreMaps, ghostFlags, x);
cd('../..');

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


% plot

%%
alpha_error = 0.05;
beta_error = 0.05;

xx = linspace(log10(0+1), max(log10(x+1)),1000)';
% Define kernel
kernel = @(xi,xj,theta) theta(2)^2 * exp(-0.5 * (xi - xj').^2 / theta(1)^2);
% ghostFlags(2) = true;
cd('code/functions');
[y_hat, CI_95, theta_main_hat, theta_aux_hat, var_total] = GP_heteroscadiscity(log10(x(~ghostFlags)+1), testInt(~ghostFlags), kernel, xx, alpha_error);


mn_blank = y_hat(1);
std_blank = sqrt(var_total(1));
LC = y_hat(1) + CI_95(1);
LoD = LC<(y_hat - norminv(1-beta_error/2).*sqrt(var_total));





cd('../..');
lower_bound = y_hat-CI_95;
upper_bound = y_hat+CI_95;

figure;
plot(log10(x+1),testInt,'.'); hold on;
plot(xx,y_hat);
fill([xx; flipud(xx)], [lower_bound; flipud(upper_bound)], 'b', 'FaceAlpha', 0.1, 'EdgeColor', 'none'); hold off;
not_so_tight('Y');
axis square; grid on;
shg


%% Export
Data = [x,log10(x+1),testInt];
Data_lab = {'conc', 'log10(conc+1)', 'testline int'};

Model = [xx,y_hat,lower_bound,upper_bound];
Model_lab = {'conc', 'testline int_hat', 'lower CI', 'upper CI'};

hf_print = figure('Visible','off');
plot(log10(x(~ghostFlags)+1),testInt(~ghostFlags),'.'); hold on;
plot(xx,y_hat);
fill([xx; flipud(xx)], [lower_bound; flipud(upper_bound)], 'b', 'FaceAlpha', 0.1, 'EdgeColor', 'none'); hold off;
not_so_tight('Y');
grid on;


export_path = 'C:\Users\ceskilds\OneDrive - Imperial College London\Documents\mydoc20220808\Publications\Automated Analysis of LFIA strips';
% cd(export_path);

units_figure = 'centimeters';
w = 15;
h = 7;

export_format = 'svg';

resolution = num2str(1200);


set(hf_print, 'Units', units_figure, 'Position', [0, 0, w, h]);
print(gcf, [export_path,'/calibration.',export_format], ...
      ['-d',export_format], ['-r', resolution]);






