% Fit the 40 nm AuNP calibration and save its image model and GP model.
%
% Reads only data/raw_data/40nm_AuNP/calibration (not its sibling folders).
% Enter reviewed exclusions in manualOutliers below. Entries identify a
% source image and within-image strip numbers, not global row numbers.
% With an empty list, runs a preliminary all-finite-observations baseline.
% Detector flags are kept separate from reviewed GP exclusion flags.
% LoD validation and inference must use the saved calibration without refitting.
%
% Can be run from any current folder. Optional workspace setting:
% calibrationProcessedDir selects a different output folder for verification.

clearvars -except calibrationProcessedDir;
close all; clc;

%% Manually reviewed outliers (edit this list)
% One row per image: filename, [within-image strip numbers to exclude].
% Use calibrationTable.SourceFile and calibrationTable.StripInFile to
% identify strips. StripInFile is 1-based within each source image; it is
% NOT the global StripIndex or a visual grid row/column number.
% Recheck numbering if the source images or strip-detection settings change.
% Example syntax only (not an actual outlier selection):
%   'image_filename.tif', [2 5];
manualOutliers = {
    'Calibration_01.tif', [1 2 6 9 13 14 15 16 22 28 29 30 35 39 40];
};

if ~isempty(manualOutliers) && (~iscell(manualOutliers) || size(manualOutliers,2) ~= 2)
    error('CalibrationOutliers:SelectionFormat', ...
        'manualOutliers must have two columns: image filename and strip numbers.');
end

%% index of example image
% These indices refer to the current calibration-only strip order.
% Review the example choices before regenerating manuscript figures.
idx_ex     = 82;          % Main manuscript: intermediate positive
idx_S2Fig1 = [81,61,36];   % SI: clear positive, weak positive, blank

%% Paths
scriptDir = fileparts(mfilename('fullpath'));
% Prefer the repository containing this script. The current MATLAB folder
% may be a different project with a similar directory structure.
rootCandidates = {scriptDir, pwd};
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
dataDir = fullfile(root,'data','raw_data','40nm_AuNP','calibration');
procDir = fullfile(root,'data','processed_data','40nm_AuNP');
if exist('calibrationProcessedDir','var') && ~isempty(calibrationProcessedDir)
    procDir = char(calibrationProcessedDir);
end
if ~isfolder(dataDir)
    error('process_data_40nm_AuNP:MissingCalibrationFolder', ...
        'Calibration images and their concentration maps are required in: %s', dataDir);
end

%% Add functions folder once (avoid repeated cd calls)
funcDir = fullfile(root,'code','functions');
addpath(funcDir);

%% Load + initial processing
% processLFA reads files directly in this folder; it does not recurse into
% LoD_validation or inference. Concentrations must come from the maps.
fprintf('Calibration input:\n%s\n', dataDir);
[rawStrips, x, bboxes, fileIDs] = processLFA(dataDir);
x = double(x(:));
if isempty(rawStrips)
    error('process_data_40nm_AuNP:NoStrips', ...
        'No calibration strips were detected in %s.', dataDir);
end
if any(~isfinite(x) | x < 0)
    error('process_data_40nm_AuNP:InvalidConcentrations', ...
        'Every calibration strip must have a finite, nonnegative concentration.');
end
if ~any(x == 0) || numel(unique(x)) < 2
    error('process_data_40nm_AuNP:MissingLevels', ...
        'Calibration requires blank strips and at least one positive concentration.');
end
selectedFiles = unique(string(fileIDs(:)), 'stable');
fprintf('Detected %d calibration strips from %d source images.\n', ...
    numel(x), numel(selectedFiles));

%% Deskew
maskThreshold = 30;
minArea       = 1000;
erosionRadius = 10;

[rotatedStrips, stripMasks] = deskewStrips(rawStrips, maskThreshold, minArea, erosionRadius);

%% Compute blank latent via SVD on zero‐conc strips
preBlurSigma = 2;
[blankLatent, blankMean] = computeBlankLatent(rotatedStrips, stripMasks, x, preBlurSigma, maskThreshold, minArea);

%% Detect test‐line masks and obtain scoreMaps & peakColumns
[testlineLatent, brightMeanDefl] = computeTestlineLatent( ...
    rotatedStrips, stripMasks, x, ...
    blankLatent, blankMean, ...
    preBlurSigma, maskThreshold, minArea);

postBlurSigma = 2;
[scoreMaps, testlineMasks, peakColumns, profiles, baselines, diffs, ...
    priorBins, priorRel, detectorOutlierFlags, signedTestlineLatent, detectorReference] = ...
    detectTestlineMasks( rotatedStrips, stripMasks, x, ...
                         blankLatent, blankMean, ...
                         testlineLatent, brightMeanDefl, ...
                         postBlurSigma, maskThreshold, minArea);

%% Standardize test‐line masks
[stdTestlineMasks, windowScoresList, bestCols, windowDimensions] = standardizeTestlineMask( ...
    testlineMasks, scoreMaps, detectorOutlierFlags, x);

% Save all settings needed to apply this representation to independent data.
% testlineLatent is the original SVD direction used with detectorReference;
% signedTestlineLatent is the already-oriented direction for inference.
imageProcessingParams = struct('maskThreshold',maskThreshold, ...
    'minArea',minArea, 'erosionRadius',erosionRadius, ...
    'preBlurSigma',preBlurSigma, 'postBlurSigma',postBlurSigma);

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

%% Reviewed outlier flags: exclude from GP fitting, not image-model learning
% Detector flags describe localisation/line polarity and are not a reviewed
% decision to exclude a strip from calibration. Keep them separate.
% Build the within-image IDs before applying exclusions; no rows are deleted.
stripInFile = zeros(N,1);
for k = 1:numel(selectedFiles)
    rows = find(string(fileIDs(:)) == selectedFiles(k));
    stripInFile(rows) = (1:numel(rows))';
end
outlierFlags = false(N,1);
outlierPolicy = 'preliminary_all_finite_observations_no_manual_exclusions';
for k = 1:size(manualOutliers,1)
    imageName = string(manualOutliers{k,1});
    if ~isscalar(imageName) || ismissing(imageName) || strlength(imageName) == 0
        error('CalibrationOutliers:ImageName', ...
            'Each exclusion row must specify one source image filename.');
    end
    fileRows = find(strcmpi(string(fileIDs(:)),imageName));
    if isempty(fileRows)
        error('CalibrationOutliers:UnknownImage', ...
            'The excluded image was not processed from the calibration folder: %s', imageName);
    end
    stripNumbers = manualOutliers{k,2};
    validateattributes(stripNumbers, {'numeric'}, ...
        {'vector','nonempty','real','finite','integer','positive','<=',numel(fileRows)}, ...
        mfilename, 'manualOutliers strip numbers');
    if numel(unique(stripNumbers)) ~= numel(stripNumbers) || ...
            any(outlierFlags(fileRows(stripNumbers)))
        error('CalibrationOutliers:DuplicateStrip', ...
            'A strip is listed more than once for image %s.', imageName);
    end
    outlierFlags(fileRows(stripNumbers)) = true;
end
if any(outlierFlags)
    outlierPolicy = 'manual_source_image_and_strip_gp_fit_only';
    fprintf('Applied %d manually specified outlier exclusions.\n', sum(outlierFlags));
else
    disp('PRELIMINARY BASELINE: no manual outlier exclusions specified.');
end
validObservationMask = isfinite(x) & isfinite(testInt);
fitMask = validObservationMask & ~outlierFlags;
if any(~validObservationMask)
    warning('process_data_40nm_AuNP:UnusableResponses', ...
        '%d strips have unusable responses and cannot enter the GP fit.', ...
        sum(~validObservationMask));
end
if ~any(x(fitMask) == 0) || numel(unique(x(fitMask))) < 2
    error('process_data_40nm_AuNP:InsufficientUsableLevels', ...
        'The usable responses must include blank and positive concentrations.');
end
fprintf('Including %d/%d strips; %d detector-flagged strips retained for review.\n', ...
    sum(fitMask), N, sum(detectorOutlierFlags & fitMask));

% The grid is defined only by the calibration observations used for fitting.
xx = linspace(0, max(log10(x(fitMask)+1)),1000)';
rng(lod_bootstrap_seed, 'twister');
% Define kernel
kernel = @(xi,xj,theta) theta(2)^2 * exp(-0.5 * (xi - xj').^2 / theta(1)^2);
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
if isempty(idx_LoD)
    LoD = NaN;
    warning('process_data_40nm_AuNP:LoDNotReached', ...
        'The target detection probability is not reached within the calibration range.');
else
    LoD = xx(idx_LoD);   % LoD is on the log10(concentration+1) scale.
end
LoD_conc = 10.^LoD - 1;

fprintf('Preliminary LoD = %.4g ng/mL (log10(c+1) = %.6g).\n', ...
    LoD_conc, LoD);

max_cv = 0.40; % Existing script setting; independent of LFAnalytics session settings.
% Keep the existing QDR algorithm. It may return a fallback single point
% when no interval qualifies, so record whether a genuine range was found.
qdrValid = false;
if isfinite(LoD)
    [qdr_conc, qdr_x, idx_range, info_qdr] = estimate_QDR( ...
        xx, y_hat, var_total, 'MaxCV',max_cv, 'LoD_x',LoD, ...
        'Alpha',alpha_error, 'InputIsCI',false);
    qdrValid = qdr_x(2) > qdr_x(1) && qdr_x(1) >= LoD && ...
        all(info_qdr.CV_Profile(idx_range(1):idx_range(2)) <= max_cv);
else
    qdr_conc = [NaN NaN];
    qdr_x = [NaN NaN];
    idx_range = [];
    info_qdr = struct();
end
if qdrValid
    fprintf('Preliminary QDR (max CV %.0f%%): %.4g to %.4g ng/mL.\n', ...
        max_cv*100, qdr_conc(1), qdr_conc(2));
else
    fprintf('No valid QDR interval at max CV %.0f%%; any fallback point is not a QDR.\n', ...
        max_cv*100);
end

        
[LoD_boot_ci, LoD_boot_reps_done] = bootstrap_lod( ...
    xTrain, yTrain, xx, alpha_error, beta_error, ...
    lod_bootstrap_reps, lod_bootstrap_seed);
ldr_conc = qdr_conc;
ldr_x = qdr_x;
info_ldr = info_qdr;

%% Calibration audit tables (all rows retained for later outlier review)
stripIndex = (1:N)';
calibrationTable = table(stripIndex, string(fileIDs(:)), stripInFile, ...
    x, testInt, logical(detectorOutlierFlags(:)), outlierFlags, fitMask, ...
    'VariableNames', {'StripIndex','SourceFile','StripInFile', ...
    'Concentration','Response','DetectorFlag','OutlierFlag','Included'});
concentrationLevels = unique(x);
nStrips = zeros(numel(concentrationLevels),1);
nIncluded = nStrips;
nDetectorFlagged = nStrips;
nOutliers = nStrips;
for j = 1:numel(concentrationLevels)
    rows = x == concentrationLevels(j);
    nStrips(j) = sum(rows);
    nIncluded(j) = sum(rows & fitMask);
    nDetectorFlagged(j) = sum(rows & detectorOutlierFlags(:));
    nOutliers(j) = sum(rows & outlierFlags);
end
calibrationSummary = table(concentrationLevels, nStrips, nIncluded, ...
    nDetectorFlagged, nOutliers, 'VariableNames', ...
    {'Concentration','NStrips','NIncluded','NDetectorFlagged','NOutliers'});
disp('Calibration-only summary (concentrations in ng/mL):');
disp(calibrationSummary);
if any(outlierFlags)
    disp('Manually excluded strips (retained in the saved data):');
    disp(calibrationTable(outlierFlags, ...
        {'StripIndex','SourceFile','StripInFile','Concentration','Response'}));
end

%% Save processed bundle for figure scripts
% This replaces the generated calibration bundle only when the script is
% run successfully. Raw images and concentration maps are never modified.
if ~isfolder(procDir), mkdir(procDir); end
processedFile = fullfile(procDir,'processed_40nm_AuNP.mat');
save(processedFile, ...
    'dataDir','selectedFiles','outlierPolicy','manualOutliers', ...
    'imageProcessingParams', ...
    'calibrationTable','calibrationSummary', ...
    'bboxes','fileIDs','rawStrips','x', 'idx_ex', 'idx_S2Fig1',...
    'rotatedStrips','stripMasks',...
    'blankLatent','blankMean','testlineLatent','signedTestlineLatent', ...
    'brightMeanDefl','detectorReference','windowDimensions',...
    'scoreMaps','profiles',...
    'testlineMasks','stdTestlineMasks','priorBins','priorRel','peakColumns',...
    'bestCols','outlierFlags','detectorOutlierFlags','validObservationMask',...
    'alpha_error','beta_error','max_cv','lod_bootstrap_reps','lod_bootstrap_seed','LoD_boot_ci','LoD_boot_reps_done','testInt','xx','kernel','y_hat','CI_95','theta_main_hat','theta_aux_hat', 'upper_bound','lower_bound','var_total','diagnostics','gpModel','fitMask',...
    'LC','LoD','LoD_conc','power_det',...
    'qdr_conc','qdr_x','idx_range','info_qdr','qdrValid','ldr_conc','ldr_x','info_ldr');
fprintf('Saved processed data to:\n%s\n', processedFile);
if ~any(outlierFlags)
    disp('Preliminary baseline only: review outliers before final reporting.');
else
    disp('Reviewed flags and fitMask saved for consistent figure filtering.');
end
