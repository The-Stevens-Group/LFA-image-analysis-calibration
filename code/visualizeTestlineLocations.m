% visualizeTestlineLocations.m
% Script to step through each strip, overlay the standardized test‐line mask,
% display the score map and column profile, and indicate ghost‐line flags.

close all

for idx = 1:numStrips
    % Use the standardized masks
    mask_i = stdTestlineMasks{idx};
    % Skip if mask is empty or all false
    if isempty(mask_i) || ~any(mask_i(:))
        continue
    end

    % Determine if this strip was flagged as a ghost
    isGhost = ghostFlags(idx);

    % Choose a rectangle color and title suffix
    if isGhost
        rectColor   = 'm';      % magenta for ghost
        titleSuffix = '  (GHOST)';
    else
        rectColor   = 'r';      % red for normal
        titleSuffix = '';
    end

    % Compute bounding box of the standardized mask
    [r, c]   = find(mask_i);
    rowMin   = min(r);
    rowMax   = max(r);
    colMin   = min(c);
    colMax   = max(c);
    boxW     = colMax - colMin + 1;
    boxH     = rowMax - rowMin + 1;
    bbox     = [colMin, rowMin, boxW, boxH];  % [x, y, w, h]

    % Subplot 1: deskewed RGB strip
    h1 = subplot(3,1,1);
    imshow(rotatedStrips{idx})
    title(sprintf('Conc = %.3g%s', x(idx), titleSuffix));
    hold(h1, 'on')
    rectangle('Position', bbox, 'EdgeColor', rectColor, 'LineWidth', 2);
    hold(h1, 'off')

    % Subplot 2: smoothed score map
    h2 = subplot(3,1,2);
    imshow(scoreMaps{idx}, []);  % auto‐scale
    title(['Smoothed Score Map' titleSuffix]);
    hold(h2, 'on')
    rectangle('Position', bbox, 'EdgeColor', rectColor, 'LineWidth', 2);
    hold(h2, 'off')

    % Subplot 3: mean‐row profile
    h3 = subplot(3,1,3);
    [Hmap, Wmap] = size(scoreMaps{idx});
    plot(1:Wmap, mean(scoreMaps{idx}), 'LineWidth', 1.2 );
    xlabel('Column Index');
    ylabel('Score Value');
    title(['Mean Row Profile' titleSuffix]);
    grid on
    hold(h3, 'on')
    % Draw the mask rectangle on the profile showing upper/lower bounds
    yl = ylim;
    rectPos = [colMin, yl(1), boxW, yl(2)-yl(1)];
    rectangle('Position', rectPos, 'EdgeColor', rectColor, 'LineWidth', 2);
    hold(h3, 'off')

    % Link x‐axes for all subplots
    linkaxes([h1, h2, h3], 'x');
    drawnow
    pause  % press any key to advance
end
