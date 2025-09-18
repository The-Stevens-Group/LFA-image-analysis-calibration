function a = not_so_tight(ax_tight, h_ax)
% not_so_tight  Loosen axis limits slightly to leave margin around data.
%
% This function sets the axis limits such that there is a little space
% around the plotted data. It first applies `axis tight` to capture the
% true data limits, and then expands the chosen axis ranges by a fixed
% percentage (default = 5%).
%
% Usage:
%   a = not_so_tight()             % loosens both X and Y axes
%   a = not_so_tight('X', gca)     % loosen only X axis (Y stays tight)
%   a = not_so_tight('Y', gca)     % loosen only Y axis (X stays tight)
%   a = not_so_tight('none', gca)  % keep tight axes (just returns limits)
%
% Inputs:
%   ax_tight : string specifying which axis should remain "tight"
%              - 'X'    → only X axis is tight, Y is loosened
%              - 'Y'    → only Y axis is tight, X is loosened
%              - 'none' → both axes are loosened
%              Default = 'none'
%
%   h_ax     : axis handle (optional). Default = current axes (gca).
%
% Output:
%   a        : 1x4 vector of new axis limits [xmin xmax ymin ymax]
%
% Author:
%   Carl Emil Eskildsen

    % --- Handle input arguments ---
    if nargin < 1 || isempty(ax_tight)
        ax_tight = 'none';   % default: loosen both axes
    end
    if nargin < 2 || isempty(h_ax)
        h_ax = gca;          % default: current axes
    end

    ax_tight = upper(ax_tight);

    % --- Step 1: Start with tight axes ---
    axis(h_ax, 'tight');      % shrink to data limits
    a = axis(h_ax);           % get current limits [xmin xmax ymin ymax]

    dx = a(2) - a(1);         % range of X
    dy = a(4) - a(3);         % range of Y

    % Percentage padding to add around the data
    w = 0.05;  % 5% of the data range

    % --- Step 2: Adjust X limits unless user requested 'Y' tight ---
    if ~strcmp(ax_tight, 'Y')
        a(1) = a(1) - w*dx;
        a(2) = a(2) + w*dx;
    end

    % --- Step 3: Adjust Y limits unless user requested 'X' tight ---
    if ~strcmp(ax_tight, 'X')
        a(3) = a(3) - w*dy;
        a(4) = a(4) + w*dy;
    end

    % --- Step 4: Apply new axis limits ---
    axis(h_ax, a);
end
