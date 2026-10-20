function handles = plot_test_data(ax, T, includeOutliers)
% Shared test-marker styles and row mappings for LFAnalytics and exported figures.
    if nargin < 3, includeOutliers = true; end
    handles = matlab.graphics.chart.primitive.Line.empty;
    if isempty(T), return; end
    wasHold = ishold(ax);
    hold(ax, 'on');
    holdCleanup = onCleanup(@() restoreHold(ax, wasHold)); %#ok<NASGU>
    plottable = isfinite(T.plotted_concentration) & T.plotted_concentration >= 0 & ...
        isfinite(T.testline_int);
    for isPredicted = [false true]
        if isPredicted
            marker = 'd';
            source = "predicted";
            label = 'Test (predicted)';
        else
            marker = '^';
            source = "actual";
            label = 'Test';
        end
        for excluded = [false true]
            if excluded && ~includeOutliers, continue; end
            rows = find(plottable & T.concentration_source == source & ...
                T.outlier_flag == excluded);
            if isempty(rows), continue; end
            color = [0.494 0.184 0.556];
            displayName = label;
            if excluded
                color = [0.8 0.8 0.8];
                if isPredicted
                    displayName = 'Test outlier (predicted)';
                else
                    displayName = 'Test outlier';
                end
            end
            h = plot(ax, log10(T.plotted_concentration(rows) + 1), ...
                T.testline_int(rows), marker, 'LineStyle','none', ...
                'MarkerSize',6, 'LineWidth',0.5, 'MarkerFaceColor',color, ...
                'MarkerEdgeColor','k', 'DisplayName',displayName, ...
                'Tag','LFAnalyticsTestPoints');
            h.UserData = struct('globalIdx',T.strip_index(rows), ...
                'testType',source, 'outlier',excluded);
            handles(end+1) = h; %#ok<AGROW>
        end
    end
end

function restoreHold(ax, wasHold)
    if isgraphics(ax) && ~wasHold, hold(ax, 'off'); end
end
