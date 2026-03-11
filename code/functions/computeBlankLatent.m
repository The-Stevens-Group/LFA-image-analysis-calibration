function [blankLatent, blankMean] = computeBlankLatent(rotatedStrips, stripMasks, x, preBlurSigma, maskThreshold, minArea)
% computeBlankLatent  Extracts a background (“blank”) latent vector via SVD on zero‐conc strips.

    % Validate required inputs
    if nargin < 3
        error('Insufficient inputs. Provide rotatedStrips, stripMasks, and x.');
    end

    N = numel(rotatedStrips);
    if numel(stripMasks) ~= N || numel(x) ~= N
        error('Input size mismatch: rotatedStrips (%d), stripMasks (%d), x (%d) must match.', ...
              N, numel(stripMasks), numel(x));
    end

    % Set default values if not provided
    if nargin < 4 || isempty(preBlurSigma),  preBlurSigma  = 2;    end
    if nargin < 5 || isempty(maskThreshold), maskThreshold = 30;   end
    if nargin < 6 || isempty(minArea),       minArea       = 1000; end

    % Find indices of strips with zero concentration
    zeroIdx = find(x == 0);
    if isempty(zeroIdx)
        error('No zero-concentration strips found in x.');
    end

    % Accumulate blank-strip pixels (use cell to avoid repeated realloc)
    blankPixelCells = cell(numel(zeroIdx), 1);
    nKeep = 0;

    for ii = zeroIdx(:).'
        Img       = rotatedStrips{ii};
        maskStrip = stripMasks{ii};
        if isempty(Img) || isempty(maskStrip)
            continue
        end

        % 1) Pre-blur grayscale and refine mask for this strip
        grayImg     = imgaussfilt(rgb2gray(Img), preBlurSigma);
        maskRefined = (grayImg > maskThreshold) & maskStrip;
        maskRefined = imfill(maskRefined, 'holes');
        maskRefined = bwareaopen(maskRefined, minArea);

        if ~any(maskRefined(:))
            continue
        end

        % 2) Extract RGB pixels under the refined mask
        pixelMat     = reshape(Img, [], 3);                 % (h*w)×3
        maskedPixels = pixelMat(maskRefined(:), :);         % K×3

        % 3) Accumulate
        nKeep = nKeep + 1;
        blankPixelCells{nKeep} = maskedPixels;
    end

    if nKeep == 0
        error('No blank pixels collected: check blank strips, thresholds, or masks.');
    end

    blankPixels = vertcat(blankPixelCells{1:nKeep});

    % Convert to double in [0,1] range
    blankMat = im2double(blankPixels);  % (totalBlankPixels)×3
    if isempty(blankMat) || size(blankMat,2) ~= 3
        error('Blank pixel matrix is empty or malformed.');
    end

    % 4) Mean RGB across all blank pixels
    blankMean = mean(blankMat, 1);      % 1×3

    % 5) Center data
    centered = blankMat - blankMean;    % (totalBlankPixels)×3

    % 6) SVD on centered blank data
    [~, ~, V] = svd(centered, 'econ');
    blankLatent = V(:, 1);             % 3×1
end
