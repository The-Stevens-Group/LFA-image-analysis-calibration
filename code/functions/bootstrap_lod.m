function [LoD_boot_ci, nDone] = bootstrap_lod(x_fit, y_fit, xx, alpha_error, beta_error, nBoot, seed)
%BOOTSTRAP_LOD Stratified bootstrap confidence interval for calibration LoD.
% x_fit and xx are on the log10(concentration + 1) scale. y_fit contains
% only the observations included in the calibration fit.
% Each resample preserves the observed count at every concentration.
% The GP, blank-based LC and LoD are re-estimated for each resample.
% LoD_boot_ci contains concentration-scale 2.5th and 97.5th percentiles.
% nDone counts finite LoD estimates; failed fits or unreached LoDs are omitted.
    n = numel(y_fit);
    lod_x = NaN(nBoot, 1);
    nDone = 0;

    if n < 3 || nBoot < 1
        LoD_boot_ci = [NaN NaN];
        return;
    end

    bootstrapStream = RandStream('mt19937ar', 'Seed', seed + 1);
    levels = unique(x_fit);
    strata = cell(numel(levels), 1);
    for k = 1:numel(levels)
        strata{k} = find(x_fit == levels(k));
    end

    for b = 1:nBoot
        idx = zeros(n, 1);
        for k = 1:numel(strata)
            rows = strata{k};
            idx(rows) = rows(randi(bootstrapStream, numel(rows), numel(rows), 1));
        end
        try
            model_b = GP_heteroscedasticity_fit(x_fit(idx), y_fit(idx), [], ...
                struct('seed', 104729), struct('seed', 130363));
            [yb_hat, ~, ~, ~, vb_total] = ...
                GP_heteroscedasticity_predict(model_b, xx, alpha_error);
            LC_b = yb_hat(1) + norminv(1 - alpha_error) * sqrt(vb_total(1));
            power_b = 1 - normcdf((LC_b - yb_hat) ./ sqrt(vb_total));
            idx_LoD_b = find(power_b >= 1 - beta_error, 1, 'first');
            if ~isempty(idx_LoD_b)
                nDone = nDone + 1;
                lod_x(nDone) = xx(idx_LoD_b);
            end
        catch
        end
    end

    lod_x = lod_x(1:nDone);
    if nDone < 2
        LoD_boot_ci = [NaN NaN];
    else
        LoD_boot_ci = 10.^prctile(lod_x, [2.5 97.5]) - 1;
    end
end
