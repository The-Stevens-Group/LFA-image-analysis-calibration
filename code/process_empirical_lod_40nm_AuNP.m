%% Process held-out 40 nm AuNP LoD-validation data (no plotting)
% Run from the project root, after process_data_40nm_AuNP.m.
% The calibration representation, GP and LC remain frozen. Each detected
% strip must be a distinct physical replicate, not a repeat scan.
clear; clc;

root = pwd;
addpath(fullfile(root,'code','functions'));
rawDir = fullfile(root,'data','raw_data','40nm_AuNP','LoD_validation');
processedDir = fullfile(root,'data','processed_data','40nm_AuNP','LoD_validation');
calibrationFile = fullfile(root,'data','processed_data','40nm_AuNP', ...
    'processed_40nm_AuNP.mat');

bootstrapCount = 5000;
bootstrapSeed = 1;
confidenceAlpha = 0.05;

requiredFields = {'gpModel','xx','LC','LoD_conc','alpha_error','beta_error', ...
    'blankLatent','blankMean','signedTestlineLatent','brightMeanDefl', ...
    'priorBins','priorRel','windowDimensions','imageProcessingParams'};
cal = load(calibrationFile,requiredFields{:});

%% Apply the frozen image representation, as in LFAnalytics test mode
[rawStrips,concentration,bboxes,fileIDs] = processLFA(rawDir);
concentration = double(concentration(:));
N = numel(rawStrips);

transformedConcentration = log10(concentration+1);

imageProcessingParams = cal.imageProcessingParams;
p = imageProcessingParams;
[rotatedStrips,stripMasks] = deskewStrips(rawStrips, ...
    p.maskThreshold,p.minArea,p.erosionRadius);
[scoreMaps,testlineMasks] = detectTestlineMasksInference( ...
    rotatedStrips,stripMasks,cal.blankLatent,cal.blankMean, ...
    cal.signedTestlineLatent,cal.brightMeanDefl, ...
    cal.priorBins,cal.priorRel,p.postBlurSigma,cal.windowDimensions(1));

% Concentration labels are not used to locate or quantify test lines.
windowDimensions = cal.windowDimensions;
[stdTestlineMasks,~,~] = standardizeTestlineMask( ...
    testlineMasks,scoreMaps,false(N,1),nan(N,1), ...
    windowDimensions(1),windowDimensions(2));
response = nan(N,1);
for i = 1:N
    M = stdTestlineMasks{i};
    if ~isempty(M) && any(M(:))
        response(i) = mean(scoreMaps{i}(M));
    end
end

[predictedMean,predictionCI,predictionVarEpistemic, ...
    predictionVarAleatoric,predictionVarTotal] = ...
    GP_heteroscedasticity_predict(cal.gpModel, ...
    transformedConcentration,cal.alpha_error);

sourceFile = string(fileIDs(:));
stripInFile = zeros(N,1);
sourceFiles = unique(sourceFile,'stable');
for i = 1:numel(sourceFiles)
    idx = find(sourceFile == sourceFiles(i));
    stripInFile(idx) = (1:numel(idx))';
end
individualResults = table((1:N)',sourceFile,stripInFile,concentration, ...
    response,response > cal.LC,true(N,1),bboxes(:,1),bboxes(:,2), ...
    bboxes(:,3),bboxes(:,4),predictedMean,predictedMean-predictionCI, ...
    predictedMean+predictionCI,predictionVarEpistemic, ...
    predictionVarAleatoric,predictionVarTotal, ...
    'VariableNames',{'StripIndex','ImageFile','StripInFile','Concentration', ...
    'Response','Detected','Included','BoundingBoxX','BoundingBoxY', ...
    'BoundingBoxWidth','BoundingBoxHeight','PredictedMean', ...
    'PredictionLower','PredictionUpper','EpistemicVariance', ...
    'AleatoricVariance','TotalVariance'});

%% Summarize each concentration, keeping LC fixed
% Normal-fit tails use maximum-likelihood between-strip SD (divisor n),
% not the standard error of the mean. Bootstrap fits use the same estimator.
% All responses are retained: there is no response-based outlier exclusion.
levels = unique(concentration);
summaryValues = nan(numel(levels),17);
bootstrapBeta = nan(bootstrapCount,numel(levels));
bootstrapStream = RandStream('mt19937ar','Seed',bootstrapSeed);
densityCurves = repmat(struct('Concentration',[], ...
    'ResponseGrid',[],'NormalDensity',[],'GPDensity',[], ...
    'LeftTailGrid',[],'LeftTailDensity',[]),numel(levels),1);

for j = 1:numel(levels)
    idx = concentration == levels(j);
    y = response(idx);
    n = numel(y);
    mu = mean(y);
    sd = std(y,1);

    betaNormal = normcdf(cal.LC,mu,sd);
    powerNormal = normcdf(cal.LC,mu,sd,'upper');
    detected = sum(y > cal.LC);
    [powerObserved,powerCI] = binofit(detected,n,confidenceAlpha);

    draws = y(randi(bootstrapStream,n,n,bootstrapCount));
    sdBoot = std(draws,1,1);
    validBoot = isfinite(sdBoot) & sdBoot > 0;
    bootstrapBeta(validBoot,j) = normcdf(cal.LC, ...
        mean(draws(:,validBoot),1),sdBoot(validBoot))';
    betaCI = prctile(bootstrapBeta(validBoot,j), ...
        100*[confidenceAlpha/2,1-confidenceAlpha/2]);

    first = find(idx,1);
    gpMu = predictedMean(first);
    gpSD = sqrt(predictionVarTotal(first));
    betaGP = normcdf(cal.LC,gpMu,gpSD);
    powerGP = normcdf(cal.LC,gpMu,gpSD,'upper');
    summaryValues(j,:) = [levels(j),n,mu,sd,betaNormal,betaCI, ...
        powerNormal,detected,powerObserved,powerCI,betaGP,powerGP, ...
        gpMu,gpSD,nnz(validBoot)];

    % Save plot-ready densities; the figure script never fits distributions.
    lo = min([mu-4*sd,gpMu-4*gpSD,cal.LC-sd]);
    hi = max([mu+4*sd,gpMu+4*gpSD,cal.LC+sd]);
    yy = unique([linspace(lo,hi,1000),cal.LC]);
    tail = linspace(lo,cal.LC,400);
    densityCurves(j).Concentration = levels(j);
    densityCurves(j).ResponseGrid = yy;
    densityCurves(j).NormalDensity = normpdf(yy,mu,sd);
    densityCurves(j).GPDensity = normpdf(yy,gpMu,gpSD);
    densityCurves(j).LeftTailGrid = tail;
    densityCurves(j).LeftTailDensity = normpdf(tail,mu,sd);
end
empiricalSummary = array2table(summaryValues,'VariableNames', ...
    {'Concentration','N','MeanResponse','ResponseSD','BetaNormal', ...
    'BetaCI95Low','BetaCI95High','PowerNormal','Detected', ...
    'PowerObserved','PowerCI95Low','PowerCI95High','BetaGP','PowerGP', ...
    'GPMean','GPSD','ValidBootstrapDraws'});

%% Save data only; Figure S7 loads this bundle in a separate step
calFileInfo = dir(calibrationFile);
calibrationInfo = struct('File',calibrationFile, ...
    'Modified',calFileInfo.date,'Bytes',calFileInfo.bytes, ...
    'LC',cal.LC,'LoDConcentration',cal.LoD_conc, ...
    'Alpha',cal.alpha_error,'BetaTarget',cal.beta_error, ...
    'Refitted',false);
analysisInfo = struct('Version','empirical_lod_validation_v2_mle', ...
    'Created',datestr(now,31),'RawDirectory',rawDir, ...
    'NormalSDMethod','Maximum likelihood; std(y,1), divisor n', ...
    'BootstrapCount',bootstrapCount,'BootstrapSeed',bootstrapSeed, ...
    'ConfidenceAlpha',confidenceAlpha, ...
    'Exclusions','None; all detected validation strips retained', ...
    'ReplicateAssumption','Each row is a distinct independent physical strip', ...
    'BootstrapInterpretation','Approximate percentile interval conditional on fixed calibration LC', ...
    'Interpretation','BetaNormal is false-negative probability at positive concentration; at zero, PowerObserved is false-positive probability; these are not new LoD estimates');

if ~isfolder(processedDir), mkdir(processedDir); end
processedFile = fullfile(processedDir,'empirical_lod_40nm_AuNP.mat');
save(processedFile,'individualResults','empiricalSummary','densityCurves', ...
    'bootstrapBeta','calibrationInfo','analysisInfo', ...
    'imageProcessingParams','windowDimensions','stdTestlineMasks','scoreMaps');
writetable(individualResults,fullfile(processedDir, ...
    'strip_responses_and_predictions.csv'));
writetable(empiricalSummary,fullfile(processedDir,'empirical_lod_summary.csv'));

fprintf('Processed %d held-out strips from %d image(s).\n',N,numel(sourceFiles));
fprintf('Fixed LC = %.7g; calibration LoD = %.4g ng/mL.\n', ...
    calibrationInfo.LC,calibrationInfo.LoDConcentration);
disp(empiricalSummary);
fprintf('Saved data to:\n%s\nNo calibration models were refitted.\n',processedFile);
