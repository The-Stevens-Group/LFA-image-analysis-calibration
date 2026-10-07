function [scoreMaps, testlineMasks, peakColumns, profiles, baselines, diffs] = ...
    detectTestlineMasksInference( ...
        rotatedStrips, stripMasks, ...
        blankLatent, blankMean, ...
        testlineLatent, brightMeanDefl, ...
        priorBins, priorRel, ...
        postBlurSigma, fallbackWidth)

% DETECTTESTLINEMASKSINFERENCE
%
% Detect test-line regions in TEST/INFERENCE strips using a
% representation learned previously from CALIBRATION data.
%
% Important:
%   This function does NOT use test concentrations.
%   It does NOT relearn:
%       blank latent
%       test-line latent
%       latent sign
%       spatial prior
%
% These are supplied from the completed calibration run.

    N = numel(rotatedStrips);

    if numel(stripMasks) ~= N
        error('detectTestlineMasksInference:InputSizeMismatch', ...
            'rotatedStrips and stripMasks must have the same length.');
    end

    if isempty(blankLatent) || isempty(blankMean) || ...
            isempty(testlineLatent) || isempty(brightMeanDefl)

        error('detectTestlineMasksInference:MissingCalibrationModel', ...
            'Calibration image-model quantities are missing.');
    end

    if isempty(priorBins) || isempty(priorRel)
        error('detectTestlineMasksInference:MissingPrior', ...
            'Calibration test-line position prior is missing.');
    end

    if nargin < 9 || isempty(postBlurSigma)
        postBlurSigma = 2;
    end

    if nargin < 10 || isempty(fallbackWidth) || ...
            ~isfinite(fallbackWidth) || fallbackWidth < 1
        fallbackWidth = 5;
    end

    fallbackWidth = max(1, round(fallbackWidth));


    % ---------- Outputs ----------
    scoreMaps     = cell(N,1);
    testlineMasks = cell(N,1);
    profiles      = cell(N,1);
    baselines     = cell(N,1);
    diffs         = cell(N,1);

    peakColumns = nan(N,1);


    for i = 1:N

        Img    = rotatedStrips{i};
        stripM = stripMasks{i};

        if isempty(Img) || isempty(stripM)
            continue;
        end


        % ---------------------------------------------------------
        % 1) Generate score map using CALIBRATION representation
        % ---------------------------------------------------------
        pm = im2double(reshape(Img, [], 3));

        D1 = pm - blankMean;

        % Remove background latent direction
        D2 = D1 - (D1 * blankLatent) * blankLatent';

        % Centre using calibration bright-pixel mean
        D3 = D2 - brightMeanDefl;


        [Hi, Wi, ~] = size(Img);

        scores = reshape( ...
            D3 * testlineLatent, ...
            Hi, Wi);

        smoothMap = imgaussfilt(scores, postBlurSigma);

        scoreMaps{i} = smoothMap;


        % ---------------------------------------------------------
        % 2) Column profile + local baseline
        % ---------------------------------------------------------
        colProf = mean(smoothMap, 1);

        winSize = round(Wi * 0.20);

        if mod(winSize,2) == 0
            winSize = winSize + 1;
        end

        winSize = max(3, winSize);

        baseline = movmedian(colProf, winSize);

        dp = colProf - baseline;

        profiles{i}  = colProf;
        baselines{i} = baseline;
        diffs{i}     = dp;


        % ---------------------------------------------------------
        % 3) Apply spatial prior learned from calibration
        % ---------------------------------------------------------
        relPos = linspace(0, 1, Wi);

        priorVec = interp1( ...
            priorBins, ...
            priorRel, ...
            relPos, ...
            'linear', ...
            0);


        % Because CalTestlineLatent was already signed during the
        % calibration run, a real test line should normally be
        % a positive excursion.
        L = max(dp, 0);


        % If there is no positive excursion at all, fall back to
        % absolute magnitude rather than completely failing.
        if ~any(L > 0)
            L = abs(dp);
        end


        % Light smoothing, same general scale as training detector
        sw = max(3, round(0.01 * Wi));

        if mod(sw,2) == 0
            sw = sw + 1;
        end

        L = smoothdata(L, 'movmean', sw);


        % Restrict search to the detected strip
        detCols = find(any(stripM,1));

        if ~isempty(detCols)

            span = false(1, Wi);

            span(min(detCols):max(detCols)) = true;

            L(~span) = 0;

        end


        posterior = priorVec(:) .* L(:);


        % Ignore extreme image edges
        cS = round(0.05 * Wi);
        cE = round(0.95 * Wi);

        if cE <= cS + 1
            cS = 1;
            cE = Wi;
        end


        searchPosterior = posterior(cS:cE);


        % If posterior became completely empty/zero,
        % fall back to the calibration prior itself.
        if isempty(searchPosterior) || ~any(searchPosterior > 0)

            searchPosterior = priorVec(cS:cE);

        end


        [~, localPeak] = max(searchPosterior);

        pk = cS + localPeak - 1;

        peakColumns(i) = pk;


        % ---------------------------------------------------------
        % 4) Estimate detector span around the peak
        % ---------------------------------------------------------
        amp = dp(pk);

        useValleyBounds = isfinite(amp) && amp > 0;

        if useValleyBounds

            valleyFrac = 0.80;
            thrVal = valleyFrac * amp;


            leftHit = find( ...
                dp(1:pk) < thrVal, ...
                1, ...
                'last');

            if isempty(leftHit)
                leftHit = max(1, ...
                    pk - floor(fallbackWidth/2));
            end


            rightHit = find( ...
                dp(pk:end) < thrVal, ...
                1, ...
                'first');

            if isempty(rightHit)

                rightHit = min(Wi, ...
                    pk + floor(fallbackWidth/2));

            else

                rightHit = rightHit + pk - 1;

            end


            Lb = leftHit;
            Rb = rightHit;

        else

            % Weak/no visible positive test line:
            % use calibration-derived width around the most likely
            % position instead of learning a width from test data.

            halfW = floor(fallbackWidth / 2);

            Lb = max(1, pk - halfW);
            Rb = min(Wi, Lb + fallbackWidth - 1);

            % Correct left edge when close to right image boundary
            Lb = max(1, Rb - fallbackWidth + 1);

        end


        % Guard against an unrealistically narrow detector span
        detectedWidth = Rb - Lb + 1;

        if detectedWidth < fallbackWidth

            halfW = floor(fallbackWidth / 2);

            Lb = max(1, pk - halfW);
            Rb = min(Wi, Lb + fallbackWidth - 1);
            Lb = max(1, Rb - fallbackWidth + 1);

        end


        % ---------------------------------------------------------
        % 5) Construct detector mask
        % ---------------------------------------------------------
        band = false(Hi, Wi);

        band(:, Lb:Rb) = true;

        testlineMasks{i} = band & stripM;

    end

end