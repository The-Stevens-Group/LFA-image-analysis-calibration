%% Figure S7 - experimental assessment near the 40 nm AuNP LoD
% Run from the project root after process_empirical_lod_40nm_AuNP.m.
% This script only loads processed results, plots and exports. It does not
% read raw images, refit a distribution/model or recalculate LC.
% The saved normal fit uses maximum-likelihood SD (divisor n).
clear; close all; clc;

root = pwd;
processedFile = fullfile(root,'data','processed_data','40nm_AuNP', ...
    'LoD_validation','empirical_lod_40nm_AuNP.mat');
D = load(processedFile,'empiricalSummary', ...
    'densityCurves','calibrationInfo');

summary = D.empiricalSummary;
nLevels = height(summary);

FONT = 'Helvetica';
FS = 8;
col.test = [0.494 0.184 0.556];
col.tail = [0.75 0.55 0.80];
col.black = [0.10 0.10 0.10];

fig = figure('Color','w','Renderer','painters');
set(fig,'Units','inches','Position',[1 1 3.25*nLevels 2.8]);
layout = tiledlayout(fig,1,nLevels,'TileSpacing','compact','Padding','compact');

for j = 1:nLevels
    curve = D.densityCurves(j);
    ax = nexttile(layout);
    hold(ax,'on'); box(ax,'on');
    set(ax,'FontName',FONT,'FontSize',FS, ...
        'TickLabelInterpreter','none','LineWidth',0.75);
    tail = curve.LeftTailGrid;
    hTail = fill(ax,[tail fliplr(tail)], ...
        [curve.LeftTailDensity zeros(size(tail))],col.tail, ...
        'FaceAlpha',0.4,'EdgeColor','none');
    hFit = plot(ax,curve.ResponseGrid,curve.NormalDensity, ...
        'Color',col.test,'LineWidth',1.5);
    hLC = xline(ax,D.calibrationInfo.LC,':','Color',col.black,'LineWidth',1.2);
    text(ax,D.calibrationInfo.LC-0.06*range(curve.ResponseGrid), ...
        0.55*max(curve.LeftTailDensity), ...
        sprintf('%.1f%%',100*summary.BetaNormal(j)), ...
        'HorizontalAlignment','right','VerticalAlignment','bottom', ...
        'FontName',FONT,'FontSize',FS,'Color',col.test,'Interpreter','none');

    xlabel(ax,'Test-line intensity [a.u.]','Interpreter','none');
    ylabel(ax,'Probability density','Interpreter','none');
    xlim(ax,[min(curve.ResponseGrid) max(curve.ResponseGrid)]);
    ylim(ax,[0 1.08*max(curve.NormalDensity(:))]);
    lgd = legend(ax,[hFit hLC hTail], ...
        {'Empirical response distribution','LC','Below LC'}, ...
        'Location','southoutside','NumColumns',2,'Box','off','Interpreter','none');
    set(lgd,'FontName',FONT,'FontSize',7);
    lgd.ItemTokenSize = [12 6];
end

outdir = fullfile(root,'figures','Supplementary_Figure_S7','raw_figure');
if ~isfolder(outdir), mkdir(outdir); end
print(fig,fullfile(outdir,'Figure_S7.svg'),'-dsvg');
exportgraphics(fig,fullfile(outdir,'Figure_S7.png'),'Resolution',300);
fprintf('Figure S7 exported to:\n%s\n',outdir);
