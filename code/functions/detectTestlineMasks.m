function [scoreMaps, testlineMasks, peakColumns, profiles, baselines, diffs, priorBins, priorRel, ghostFlags] = detectTestlineMasks( ...
    rotatedStrips, stripMasks, x, ...
    blankLatent, blankMean, ...
    testlineLatent, brightMeanDefl, ...
    postBlurSigma, maskThreshold, minArea)

    N = numel(rotatedStrips);

    % Preallocate storage
    diffProfiles = cell(N,1);
    scoreMaps    = cell(N,1);
    profiles     = cell(N,1);
    baselines    = cell(N,1);
    diffs        = cell(N,1);

    %% STEP 1a: preliminary diffProfiles for prior/sign
    for i = 1:N
        Img = rotatedStrips{i};
        stripM = stripMasks{i};
        if isempty(Img) || isempty(stripM), continue; end

        % raw projection & smoothing
        grayImg = imgaussfilt(rgb2gray(Img), postBlurSigma);
        pm      = reshape(Img,[],3);
        pm = im2double(pm);
        %%%%%%%%%%%%%%%%%%%%%
%         pm = pm-mean(pm,2);
        %%%%%%%%%%%%%%%%%%%%%%
        D1      = pm - blankMean;
        D2      = D1 - (D1*blankLatent)*blankLatent';
        D3      = D2 - brightMeanDefl;
        [h_i,w_i,~] = size(Img);
        rawScores = reshape(D3*testlineLatent, h_i, w_i);
        smoothMap = imgaussfilt(rawScores, postBlurSigma);

        colProf = mean(smoothMap,1);
        winSize = round(w_i*0.20);
        if mod(winSize,2)==0, winSize = winSize+1; end
        baseline = movmedian(colProf, winSize);

        diffProfiles{i} = colProf - baseline;
    end

    %% STEP 2: build relative-position prior & determine latent sign
    knownIdx = find(~isnan(x));
    if isempty(knownIdx)
        priorRel     = ones(1,100)/100;
        priorBins    = linspace(0,1,100);
        expectedSign = +1;
        highIdx      = [];
    else
        [~,sk] = sort(x(knownIdx),'descend');
        H      = ceil(numel(knownIdx)*0.30);
        highIdx = knownIdx(sk(1:H));

        relPeaks = nan(H,1);
        signs    = nan(H,1);
        for k = 1:H
            dp = diffProfiles{highIdx(k)};
            if isempty(dp), continue; end
            wdp = numel(dp);
            dp0 = dp - mean(dp);
            seg = round(0.05*wdp):round(0.95*wdp);
            [~,m] = max(abs(dp0(seg)));
            pk    = seg(1)-1 + m;
            relPeaks(k) = pk/wdp;
            signs(k)    = sign(dp(pk));
        end
        relPeaks = relPeaks(~isnan(relPeaks));
        signs    = signs(~isnan(signs));

        nb       = 100;
        edges    = linspace(0,1,nb+1);
        pr       = histcounts(relPeaks, edges);
        priorRel = pr/sum(pr);
        priorRel = conv(priorRel, ones(1,5)/5, 'same');
        priorRel = priorRel/sum(priorRel);
        priorBins= linspace(0,1,nb);

        expectedSign = sign(median(signs));
        if expectedSign==0, expectedSign=+1; end
    end

    % flip latent so true lines are positive bumps
    testlineLatent = expectedSign * testlineLatent;

    %% STEP 1b: recompute scoreMaps, profiles, baselines, diffs
    for i = 1:N
        Img = rotatedStrips{i};
        stripM = stripMasks{i};
        if isempty(Img) || isempty(stripM), continue; end

        grayImg = imgaussfilt(rgb2gray(Img), postBlurSigma);
        pm      = reshape(Img,[],3);
        pm = im2double(pm);
        %%%%%%%%%%%%%%%%%
%         pm = pm-mean(pm,2);
        %%%%%%%%%%%%%%%%%%
        D1      = pm - blankMean;
        D2      = D1 - (D1*blankLatent)*blankLatent';
        D3      = D2 - brightMeanDefl;
        [h_i,w_i,~] = size(Img);
        scores    = reshape(D3*testlineLatent, h_i, w_i);
        smoothMap = imgaussfilt(scores, postBlurSigma);

        scoreMaps{i} = smoothMap;
        colProf      = mean(smoothMap,1);
        winSize = round(w_i*0.20);
        if mod(winSize,2)==0, winSize = winSize+1; end
        baseline = movmedian(colProf, winSize);

        profiles{i}  = colProf;
        baselines{i} = baseline;
        diffs{i}     = colProf - baseline;
        diffProfiles{i} = diffs{i};
    end

    %% STEP 2b: compute global baseline variability from high-conc strips
    if isempty(highIdx)
        sigmaBase = 0;
    else
        % use MAD of each baseline
        madVals = nan(numel(highIdx),1);
        for k = 1:numel(highIdx)
            b = baselines{highIdx(k)};
            madVals(k) = median(abs(b - median(b)));
        end
        sigmaBase = median(madVals);
    end
    % choose multiplier for ghost detection
    m = 3;
    ghostThr = m * sigmaBase;

    %% STEP 3: detect masks & ghost flags (using global ghostThr)
    valleyFrac = 0.80;
    rawMasks   = cell(N,1);
    ghostFlags = false(N,1);
    peakColumns= nan(N,1);

    for i = 1:N
        Img = rotatedStrips{i};
        stripM = stripMasks{i};
        dp  = diffProfiles{i};
        if isempty(Img)||isempty(stripM)||isempty(dp), continue; end
        wdp = numel(dp);

        % main dip via prior
        relPos   = linspace(0,1,wdp);
        priorVec = interp1(priorBins, priorRel, relPos,'linear',0);
        post     = abs(dp) .* priorVec;
        cS = round(0.05*wdp); cE = round(0.95*wdp);
        [~,midx] = max(post(cS:cE)); pk = midx + cS - 1;
        peakColumns(i) = pk;

        % ghost flag if inverted trough deeper than global threshold
        if dp(pk) < -ghostThr
            ghostFlags(i) = true;
        end

        % valley-based boundary carve
        amp    = dp(pk);
        thrVal = valleyFrac * amp;
        L = find(dp(1:pk) < thrVal, 1, 'last');  if isempty(L), L = max(1,pk-5); end
        R = find(dp(pk:end) < thrVal, 1, 'first') + pk - 1; if isempty(R), R = min(wdp,pk+5); end

        [h_i,w_i,~] = size(Img);
        band = false(h_i,w_i);
        cols = max(1,L):min(w_i,R);
        band(:,cols) = true;
        rawMasks{i}      = band & stripM;
        testlineMasks{i} = rawMasks{i};
    end

    %% STEP 4: enforce median-width fallback
    widths = cellfun(@(m) sum(any(m,1)), rawMasks);
    posIdx = find(x>0);
    if isempty(posIdx), medianW = max(widths);
    else               medianW = median(widths(posIdx));
    end
    halfW = floor(medianW/2);

    %% STEP 5: final masks with fallback
    for i = 1:N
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
