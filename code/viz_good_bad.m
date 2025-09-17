% choose examples
idx_good = 4;   % where it worked
idx_bad  = 26;   % where it failed

figure;

% --- GOOD strip ---
subplot(2,1,1);
hProf = plot(profiles{idx_good}, 'b'); hold on;
hBase = plot(baselines{idx_good}, '--r');

% mask region
maskCols = find(any(testlineMasks{idx_good},1));
x1 = maskCols(1); x2 = maskCols(end);
yl = ylim;
patch([x1 x2 x2 x1], [yl(1) yl(1) yl(2) yl(2)], [0 1 0], ...
      'FaceAlpha',0.15, 'EdgeColor','none');

legend([hProf, hBase], 'colProf','baseline','Location','best');
title(sprintf('Strip %d (GOOD) — baseline vs. profile', idx_good));
xlabel('Column index'); ylabel('Score value');

% --- BAD strip ---
subplot(2,1,2);
hProf2 = plot(profiles{idx_bad}, 'b'); hold on;
hBase2 = plot(baselines{idx_bad}, '--r');

% mask region
maskCols = find(any(testlineMasks{idx_bad},1));
x1 = maskCols(1); x2 = maskCols(end);
yl = ylim;
patch([x1 x2 x2 x1], [yl(1) yl(1) yl(2) yl(2)], [0 1 0], ...
      'FaceAlpha',0.15, 'EdgeColor','none');

legend([hProf2, hBase2], 'colProf','baseline','Location','best');
title(sprintf('Strip %d (BAD) — baseline vs. profile', idx_bad));
xlabel('Column index'); ylabel('Score value');