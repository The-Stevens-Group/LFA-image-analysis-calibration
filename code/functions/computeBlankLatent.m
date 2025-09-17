function [blankLatent, blankMean] = computeBlankLatent(rotatedStrips, stripMasks, x, preBlurSigma, maskThreshold, minArea)
% computeBlankLatent  Extracts a background (“blank”) latent vector via SVD on zero‐conc strips.
%
%   [blankLatent, blankMean] = computeBlankLatent(rotatedStrips, stripMasks, x, preBlurSigma, maskThreshold, minArea)
%
%   Inputs:
%     rotatedStrips   – N×1 cell array of deskewed RGB images
%     stripMasks      – N×1 cell array of binary masks corresponding to each strip
%     x               – N×1 vector of known concentrations
%     preBlurSigma    – (optional) Gaussian σ for pre‐blurring before mask refinement (e.g. 2)
%     maskThreshold   – (optional) grayscale threshold for mask (e.g. 30)
%     minArea         – (optional) minimum area for connected‐component cleanup (e.g. 1000)
%
%   Outputs:
%     blankLatent     – 3×1 principal component vector capturing background color variation
%     blankMean       – 1×3 mean RGB values of all “blank” pixels (used for centering)
%
%   This function collects all pixels under the strip mask for strips whose
%   concentration x == 0, subtracts the mean RGB over those pixels, and performs
%   SVD to obtain the dominant 3‐vector (“blank latent”). 

    % Validate required inputs
    if nargin < 3
        error('Insufficient inputs. Provide rotatedStrips, stripMasks, and x.');
    end
    % Set default values if not provided
    if nargin < 4 || isempty(preBlurSigma)
        preBlurSigma = 2;
    end
    if nargin < 5 || isempty(maskThreshold)
        maskThreshold = 30;
    end
    if nargin < 6 || isempty(minArea)
        minArea = 1000;
    end

    % Find indices of strips with zero concentration
    zeroIdx = find(x == 0);
    if isempty(zeroIdx)
        error('No zero‐concentration strips found in x.');
    end

    % Initialize an empty array to accumulate blank‐strip pixels
    blankPixels = [];

    for ii = zeroIdx(:).'
        Img       = rotatedStrips{ii};
        maskStrip = stripMasks{ii};
        if isempty(Img) || isempty(maskStrip)
            continue
        end

        % 1) Pre‐blur grayscale and refine mask for this strip
        grayImg   = imgaussfilt(rgb2gray(Img), preBlurSigma);
        maskRefined = (grayImg > maskThreshold) & maskStrip;
        maskRefined = imfill(maskRefined, 'holes');
        maskRefined = bwareaopen(maskRefined, minArea);

        % 2) Extract RGB pixels under the refined mask
        pixelMat    = reshape(Img, [], 3);           % (h*w)×3
        maskedPixels = pixelMat(maskRefined, :);     % K×3, where K = number of mask pixels

        % 3) Accumulate
        blankPixels = [blankPixels; maskedPixels];
    end

    % Convert to double in [0,1] range
    blankMat   = im2double(blankPixels);  % (totalBlankPixels)×3

    %%%%%%%%%%%%%%%%%%%%%
%     blankMat = blankMat-mean(blankMat,2);
    %%%%%%%%%%%%%%%%%%%%%%%

    % 4) Compute the mean RGB across all blank pixels
    blankMean  = mean(blankMat, 1);        % 1×3

    % 5) Center data by subtracting the mean
    centered  = blankMat - blankMean;      % (totalBlankPixels)×3

    % 6) Perform SVD on the centered blank data
    [~, ~, V] = svd(centered, 'econ');     % returns U*S*V'
    blankLatent = V(:, 1);                 % first principal component (3×1)
end
