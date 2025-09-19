function setNiceLogTicks(ax, xData)
% setNiceLogTicks: Sets x-axis ticks for log-scale (log10(x+1) plotting).
%
% Rules:
%   - Always includes 0
%   - If max(xData) < 1 → ticks = [0, 0.1, 1]
%   - Else → ticks = [0, 1, 10, 100, ... up to 10^k]
%
% INPUT:
%   ax     : axis handle
%   xData  : original concentration values (linear, not log10)

    xmax = max(xData);
    if xmax <= 0
        return
    end

    if xmax < 1
        % Low concentration range
        ticks = [0, 0.1, 1];
    else
        % Decades up to max
        logMax = ceil(log10(xmax));
        decades = 10.^(0:logMax);
        ticks = [0 decades];
    end

    % Apply in log(x+1) space
    xticks(ax, log10(ticks+1));
    xticklabels(ax, string(ticks));
end
