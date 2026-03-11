function [rotatedStrips, rotatedMasks] = deskewStrips(rawStrips, maskThreshold, minArea, erosionRadius)
% deskewStrips  Deskews each LFIA strip and builds a mask for the rotated image
%
%   [rotatedStrips, rotatedMasks] = deskewStrips(rawStrips, maskThreshold, minArea, erosionRadius)
%
%   Inputs:
%     rawStrips      – N×1 cell array of RGB images (possibly empty cells)
%     maskThreshold  – scalar (0–255) threshold for initial grayscale masking
%     minArea        – minimum area (in pixels) for connected‐component cleanup
%     erosionRadius  – radius (in pixels) of the disk used for erosion (e.g. 10)
%
%   Outputs:
%     rotatedStrips  – N×1 cell array of deskewed RGB images (empty entries preserved)
%     rotatedMasks   – N×1 cell array of binary masks corresponding to each rotated strip
%
%   For each nonempty raw strip:
%     1) Build a preliminary mask to compute orientation.
%     2) Compute orientation from that mask, rotate the RGB image by –Orientation.
%     3) On the rotated image, rebuild the mask (threshold → fill → remove small → erode).

    N = numel(rawStrips);
    rotatedStrips = cell(N, 1);
    rotatedMasks  = cell(N, 1);

    seErode = strel('disk', erosionRadius);

    for i = 1:N
        Img = rawStrips{i};
        if isempty(Img)
            rotatedStrips{i} = [];
            rotatedMasks{i}  = [];
            continue
        end

        % STEP 1: Preliminary mask on the raw image to get orientation
        grayRaw   = rgb2gray(Img);
        maskRaw   = grayRaw > maskThreshold;
        maskRaw   = imfill(maskRaw, 'holes');
        maskRaw   = bwareaopen(maskRaw, minArea);
        maskRaw   = imerode(maskRaw, seErode);

        % Keep only the largest connected component to ensure scalar Orientation
        maskRaw = bwareafilt(maskRaw, 1);

        props = regionprops(maskRaw, 'Orientation');
        if isempty(props)
            thetaDeg = 0;
        else
            thetaDeg = props.Orientation;  % scalar degrees from horizontal
        end

        % STEP 2: Rotate the RGB image by –thetaDeg to deskew
        rotImg = imrotate(Img, -thetaDeg, 'bicubic', 'crop');
        rotatedStrips{i} = rotImg;

        % STEP 3: On the rotated image, build its own mask
        grayRot   = rgb2gray(rotImg);
        maskRot   = grayRot > maskThreshold;
        maskRot   = imfill(maskRot, 'holes');
        maskRot   = bwareaopen(maskRot, minArea);
        maskRot   = imerode(maskRot, seErode);

        % Keep only the largest component for a clean strip mask
        maskRot = bwareafilt(maskRot, 1);

        rotatedMasks{i} = maskRot;
    end
end
