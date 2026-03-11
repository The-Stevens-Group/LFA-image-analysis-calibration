function [testlineLatent, brightMeanDefl] = computeTestlineLatent(rotatedStrips, stripMasks, x, blankLatent, blankMean, preBlurSigma, maskThreshold, minArea)
% computeTestlineLatent  Extracts a “test‐line” latent via SVD on top‐30% strips.
%
%   [testlineLatent, brightMeanDefl] = computeTestlineLatent( ...
%       rotatedStrips, stripMasks, x, blankLatent, blankMean, ...
%       preBlurSigma, maskThreshold, minArea)
%
%   Inputs:
%     rotatedStrips   – N×1 cell array of deskewed RGB images
%     stripMasks      – N×1 cell array of binary masks corresponding to each strip
%     x               – N×1 vector of known concentrations
%     blankLatent     – 3×1 background latent from computeBlankLatent
%     blankMean       – 1×3 mean RGB from computeBlankLatent
%     preBlurSigma    – (optional) Gaussian σ for pre‐blurring before mask refinement (e.g. 2)
%     maskThreshold   – (optional) grayscale threshold for mask (e.g. 30)
%     minArea         – (optional) minimum area for connected‐component cleanup (e.g. 1000)
%
%   Outputs:
%     testlineLatent  – 3×1 principal component vector capturing test‐line color variation
%     brightMeanDefl  – 1×3 mean RGB of deflated “bright” pixels (used for centering later)
%
%   This function selects the top 30% of strips by concentration, refines their masks,
%   collects all masked pixels, centers them by blankMean, deflates out the blankLatent,
%   subtracts the mean of the deflated pixels, and then performs SVD to obtain the
%   dominant test‐line direction.

    % Validate required inputs
    if nargin < 5
        error(['Insufficient inputs. ', ...
               'Provide rotatedStrips, stripMasks, x, blankLatent, and blankMean.']);
    end

    % Set default values if not provided
    if nargin < 6 || isempty(preBlurSigma),  preBlurSigma  = 2;    end
    if nargin < 7 || isempty(maskThreshold), maskThreshold = 30;   end
    if nargin < 8 || isempty(minArea),       minArea       = 1000; end

    N = numel(x);
    if N ~= numel(rotatedStrips) || N ~= numel(stripMasks)
        error('Length of x, rotatedStrips, and stripMasks must all match.');
    end

    % Basic shape checks for blank latent inputs
    if ~isequal(size(blankLatent), [3, 1]) || ~isequal(size(blankMean), [1, 3])
        error('blankLatent must be 3x1 and blankMean must be 1x3.');
    end

    % Determine indices of top 30% highest‐concentration strips
    [~, sortIdx] = sort(x, 'descend');
    brightCount  = ceil(N * 0.30);
    brightIdx    = sortIdx(1:brightCount);

    % Initialize array to accumulate bright‐strip pixels
    brightPixels = [];

    for ii = brightIdx(:).'
        Img       = rotatedStrips{ii};
        maskStrip = stripMasks{ii};
        if isempty(Img) || isempty(maskStrip)
            continue
        end

        % 1) Pre‐blur grayscale and refine mask
        grayImg     = imgaussfilt(rgb2gray(Img), preBlurSigma);
        maskRefined = (grayImg > maskThreshold) & maskStrip;
        maskRefined = imfill(maskRefined, 'holes');
        maskRefined = bwareaopen(maskRefined, minArea);

        if ~any(maskRefined(:))
            continue
        end

        % 2) Extract RGB pixels under the refined mask
        pixelMat     = reshape(Img, [], 3);            % (h*w)×3
        maskedPixels = pixelMat(maskRefined(:), :);    % P×3

        % 3) Accumulate
        brightPixels = [brightPixels; maskedPixels];
    end

    if isempty(brightPixels)
        error('No pixels found in top‐30%% strips. Check inputs or threshold parameters.');
    end

    % Convert to double in [0,1] range
    brightMat = im2double(brightPixels);  % (totalBrightPixels)×3

    % 4) Center by blank mean
    brightCentered = brightMat - blankMean;  % subtract blankMean (1×3)

    % 5) Deflate out the blank latent component
    brightDeflated = brightCentered - (brightCentered * blankLatent) * blankLatent';

    % 6) Compute the mean of the deflated “bright” pixels
    brightMeanDefl = mean(brightDeflated, 1);  % 1×3

    % 7) Subtract the mean of bright‐deflated before SVD
    brightNorm2 = brightDeflated - brightMeanDefl;

    % 8) Perform SVD to obtain the test‐line latent
    [~, ~, V2] = svd(brightNorm2, 'econ');
    testlineLatent = V2(:, 1);  % first principal component (3×1)
end
