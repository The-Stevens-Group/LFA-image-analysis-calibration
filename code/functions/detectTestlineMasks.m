function [scoreMaps, testlineMasks, peakColumns, profiles, baselines, diffs, priorBins, priorRel, outlierFlags, signedTestlineLatent, detectorReference] = detectTestlineMasks( ...
    rotatedStrips, stripMasks, x, ...
    blankLatent, blankMean, ...
    testlineLatent, brightMeanDefl, ...
    postBlurSigma, maskThreshold, minArea, fixedReference)

if nargin < 11
    fixedReference = [];
end

N = numel(rotatedStrips);

% Basic input checks
if numel(stripMasks) ~= N || numel(x) ~= N
    error('detectTestlineMasks:InputSizeMismatch', ...
        'rotatedStrips (%d), stripMasks (%d), and x (%d) must have the same length.', ...
        N, numel(stripMasks), numel(x));
end

% Preallocate storage
diffProfiles  = cell(N,1);
scoreMaps     = cell(N,1);
profiles      = cell(N,1);
baselines     = cell(N,1);
diffs         = cell(N,1);
testlineMasks = cell(N,1);
rawMasks      = cell(N,1);

outlierFlags   = false(N,1);
peakColumns  = nan(N,1);

% Default prior (will be overwritten if we can estimate from data)
nb        = 100;
priorBins = linspace(0,1,nb);
priorRel  = ones(1,nb) / nb;

%% STEP 1a: preliminary diffProfiles for prior/sign
for i = 1:N
    Img   = rotatedStrips{i};
    stripM= stripMasks{i};
    if isempty(Img) || isempty(stripM), continue; end

    pm      = im2double(reshape(Img,[],3));
    D1      = pm - blankMean;
    D2      = D1 - (D1*blankLatent)*blankLatent';
    D3      = D2 - brightMeanDefl;

    [h_i,w_i,~] = size(Img);
    rawScores   = reshape(D3*testlineLatent, h_i, w_i);
    smoothMap   = imgaussfilt(rawScores, postBlurSigma);

    colProf = mean(smoothMap,1);
    winSize = round(w_i*0.20); 
    if mod(winSize,2)==0, winSize = winSize+1; end
    baseline = movmedian(colProf, winSize);

    diffProfiles{i} = colProf - baseline;
end

%% STEP 2: build relative-position prior & determine latent sign
knownIdx = find(~isnan(x));
if ~isempty(knownIdx)
    [~,sk]  = sort(x(knownIdx),'descend');
    H       = ceil(numel(knownIdx)*0.30);
    highIdx = knownIdx(sk(1:H));

    relPeaks = nan(H,1);
    signs    = nan(H,1);

    for k = 1:H
        dp = diffProfiles{highIdx(k)};
        if isempty(dp), continue; end
        wdp = numel(dp);

        % Guard against very short profiles
        cS = round(0.05*wdp);
        cE = round(0.95*wdp);
        if cE <= cS + 1
            continue
        end

        dp0 = dp - mean(dp);
        seg = cS:cE;

        [~,m] = max(abs(dp0(seg)));
        pk    = seg(1)-1 + m;

        relPeaks(k) = pk/wdp;
        signs(k)    = sign(dp(pk));
    end

    relPeaks = relPeaks(~isnan(relPeaks));
    signs    = signs(~isnan(signs));

    % Build prior only if we actually have peak locations
    if ~isempty(relPeaks)
        edges = linspace(0,1,nb+1);
        pr    = histcounts(relPeaks, edges);

        if sum(pr) > 0
            priorRel  = pr/sum(pr);
            priorRel  = conv(priorRel, ones(1,5)/5, 'same');
            priorRel  = priorRel/sum(priorRel);
        end
    end

    % Determine sign only if we have signs
    if isempty(signs) || all(signs==0) || any(isnan(signs))
        expectedSign = +1;
    else
        expectedSign = sign(median(signs));
        if ~(expectedSign==+1 || expectedSign==-1)
            expectedSign = +1;
        end
    end
else
    highIdx      = [];
    expectedSign = +1;
end

% For independent validation, reuse the calibration detector's sign and
% position prior instead of learning them from the new concentrations.
if ~isempty(fixedReference)
    priorBins = fixedReference.priorBins;
    priorRel = fixedReference.priorRel;
    expectedSign = fixedReference.expectedSign;
end

% flip latent so true lines are positive bumps
testlineLatent = expectedSign * testlineLatent;
% Return the signed latent so it can be reused for inference
signedTestlineLatent = testlineLatent;

%% STEP 1b: recompute scoreMaps, profiles, baselines, diffs (with signed latent)
for i = 1:N
    Img   = rotatedStrips{i};
    stripM= stripMasks{i};
    if isempty(Img) || isempty(stripM), continue; end

    pm      = im2double(reshape(Img,[],3));
    D1      = pm - blankMean;
    D2      = D1 - (D1*blankLatent)*blankLatent';
    D3      = D2 - brightMeanDefl;

    [h_i,w_i,~] = size(Img);
    scores    = reshape(D3*testlineLatent, h_i, w_i);
    smoothMap = imgaussfilt(scores, postBlurSigma);

    scoreMaps{i} = smoothMap;
    colProf      = mean(smoothMap,1);
    winSize      = round(w_i*0.20);
    if mod(winSize,2)==0, winSize = winSize+1; end
    baseline     = movmedian(colProf, winSize);

    profiles{i}  = colProf;
    baselines{i} = baseline;
    diffs{i}     = colProf - baseline;

    diffProfiles{i} = diffs{i};
end

%% STEP 2b: compute global baseline variability from high-conc strips
if isempty(highIdx)
    sigmaBase = 0;
else
    madVals = nan(numel(highIdx),1);
    for k = 1:numel(highIdx)
        b = baselines{highIdx(k)};
        if isempty(b), continue; end
        madVals(k) = median(abs(b - median(b)));
    end
    madVals = madVals(~isnan(madVals));
    if isempty(madVals)
        sigmaBase = 0;
    else
        sigmaBase = median(madVals);
    end
end

if ~isempty(fixedReference)
    sigmaBase = fixedReference.sigmaBase;
end

m        = 3;
outlierThr = m * max(sigmaBase, eps);
detectorReference = struct('priorBins', priorBins, 'priorRel', priorRel, ...
    'expectedSign', expectedSign, 'sigmaBase', sigmaBase);

%% STEP 3: detect masks & outlier flags
valleyFrac  = 0.80;

for i = 1:N
    Img   = rotatedStrips{i};
    stripM= stripMasks{i};
    dp    = diffProfiles{i};
    if isempty(Img) || isempty(stripM) || isempty(dp), continue; end

    wdp = numel(dp);

    % prior over relative position
    relPos   = linspace(0,1,wdp);
    priorVec = interp1(priorBins, priorRel, relPos,'linear',0);

    % likelihood proxy
    L = abs(dp);

    % light smoothing
    sw = max(3, round(0.01*wdp));
    if mod(sw,2)==0, sw=sw+1; end
    L = smoothdata(L, 'movmean', sw);

    % confine to detector span
    detCols = find(any(stripM,1));
    if ~isempty(detCols)
        span = false(1,wdp);
        span(min(detCols):max(detCols)) = true;
        L(~span) = 0;
    end

    post = priorVec(:) .* L(:);

    cS = round(0.05*wdp);
    cE = round(0.95*wdp);
    if cE <= cS + 1
        cS = 1; cE = wdp;
    end

    [~,midx] = max(post(cS:cE));
    pk = midx + cS - 1;
    peakColumns(i) = pk;

    % outlier flag if inverted trough deeper than global threshold
    if dp(pk) < -outlierThr
        outlierFlags(i) = true;
    end

    % valley-based boundary carve around pk
    amp    = dp(pk);
    thrVal = valleyFrac * amp;

    Lb = find(dp(1:pk) < thrVal, 1, 'last');
    if isempty(Lb), Lb = max(1,pk-5); end

    Rb = find(dp(pk:end) < thrVal, 1, 'first') + pk - 1;
    if isempty(Rb), Rb = min(wdp,pk+5); end

    [h_i,w_i,~] = size(Img);
    band = false(h_i,w_i);
    cols = max(1,Lb):min(w_i,Rb);
    band(:,cols) = true;

    rawMasks{i}      = band & stripM;
    testlineMasks{i} = rawMasks{i};
end

%% STEP 4: enforce median-width fallback
widths = cellfun(@(m) sum(any(m,1)), rawMasks);
posIdx = find(x>0);

if isempty(posIdx)
    medianW = max(widths);
else
    medianW = median(widths(posIdx));
end

if ~(medianW > 0)
    medianW = 1;
else
    medianW = round(medianW);
end
halfW = floor(medianW/2);

%% STEP 5: final masks with fallback
for i = 1:N
    if isempty(stripMasks{i}) || isnan(peakColumns(i))
        continue
    end

    m0 = rawMasks{i};
    [h_i,w_i] = size(stripMasks{i});

    if isempty(m0) || sum(any(m0,1)) < medianW
        pk = peakColumns(i);
        c1 = max(1, pk-halfW);
        c2 = min(w_i, pk+halfW);

        band = false(h_i,w_i);
        band(:,c1:c2) = true;

        testlineMasks{i} = band & stripMasks{i};
    end
end

end
