function [ldr_conc, ldr_x, idx_range, metrics] = estimate_LDR(xx, y_hat, var_y, varargin)
% ESTIMATE_LDR  Quantifiable Dynamic Range (QDR/LDR) via inverse-precision + Monotonicity,
%               using horizontal slices through the GP band.
%
% LDR is defined as the largest contiguous range where:
%   1) Precision:  CV_c(x) = sigma_c / c_hat <= MaxCV   (1σ, worst side)
%   2) Monotonicity: dy/dx > 0
%   3) Above LoD: xx >= LoD_x
%
% NOTE (important): We also compute the *interval-based* relative bound at level (1-Alpha):
%   RelHalfWidth(x) = max(c_hat-c_low, c_high-c_hat) / c_hat
% where [c_low, c_high] comes from slicing the (1-Alpha) band in signal space.
% This is returned in metrics.RelHalfWidth_Profile without changing outputs.
%
% Inputs
%   xx     : Mx1 grid in log10(conc+1)
%   y_hat  : Mx1 model mean (signal)
%   var_y  : Mx1 either predictive variance on y (InputIsCI=false) or CI half-width on y (InputIsCI=true)
%
% Name–Value pairs
%   'MaxCV'      : Max allowed CV_c (1σ SD/mean on concentration). Default 0.20.
%   'LoD_x'      : LoD on log10-scale; LDR must start at or above. Default -Inf.
%   'MinPoints'  : Minimum grid points in LDR. Default 3.
%   'Alpha'      : Alpha for the y-band (e.g. 0.05 -> 95% band). Default 0.05.
%   'InputIsCI'  : If true, var_y is CI half-width on y at level 1-Alpha. Default false.
%
% Outputs (unchanged)
%   ldr_conc, ldr_x, idx_range, metrics

    % --- 1. Parse inputs ---
    p = inputParser;
    addParameter(p, 'MaxCV',     0.20);
    addParameter(p, 'LoD_x',     -Inf);
    addParameter(p, 'MinPoints', 3);
    addParameter(p, 'Alpha',     0.05);
    addParameter(p, 'InputIsCI', false);
    parse(p, varargin{:});
    opt = p.Results;

    xx    = xx(:);
    y_hat = y_hat(:);
    var_y = var_y(:);
    M     = numel(xx);

    if ~all(isfinite(var_y))
        error('var_y contains non-finite values (NaN/Inf); cannot calculate precision profile.');
    end

    % --- 2. Monotonicity on log10-scale ---
    dy = gradient(y_hat, xx);
    mask_monotonicity = dy > 0;

    % --- 3. Build (1-Alpha) band in signal space ---
    z = norminv(1 - opt.Alpha/2);  % e.g. 1.96 for 95%

    if opt.InputIsCI
        CI_y      = var_y;                    % half-width at level 1-Alpha
        sigma_y_1 = CI_y ./ max(z, eps);      % back to 1σ
    else
        sigma_y_1 = sqrt(var_y);              % 1σ on y
    end

    y_lower = y_hat - z * sigma_y_1;
    y_upper = y_hat + z * sigma_y_1;

    % --- 4. Inverse precision profile from horizontal slices ---
    conc = 10.^xx - 1;

    cv_c          = Inf(M,1);   % 1σ CV on concentration (worst side)  [USED FOR LDR]
    relHalfWidth  = Inf(M,1);   % (1-Alpha) relative half-width bound  [DIAGNOSTIC]

    for i = 1:M
        if ~(mask_monotonicity(i) && conc(i) > 0 && isfinite(sigma_y_1(i)))
            continue;
        end

        y0    = y_hat(i);
        c_hat = conc(i);

        % Intersections of y0 with the band edges (conservative construction)
        try
            x_left = interp1(y_upper(1:i), xx(1:i), y0, 'linear');
        catch
            x_left = NaN;
        end

        try
            x_right = interp1(y_lower(i:end), xx(i:end), y0, 'linear');
        catch
            x_right = NaN;
        end

        if ~isfinite(x_left) || ~isfinite(x_right)
            continue;
        end

        c_left  = 10.^x_left  - 1;
        c_right = 10.^x_right - 1;

        if c_left <= 0 || c_right <= 0
            continue;
        end

        w_down = c_hat  - c_left;
        w_up   = c_right - c_hat;

        if w_down < 0 || w_up < 0
            continue;
        end

        w_worst = max(w_down, w_up);

        % (1-Alpha) relative half-width bound (diagnostic / user-facing)
        relHalfWidth(i) = w_worst / c_hat;

        % Convert half-width at (1-Alpha) to 1σ-equivalent, then CV (USED)
        sigma_c_worst = w_worst / max(z, eps);
        cv_c(i) = sigma_c_worst / c_hat;
    end

    % --- 5. LoD filter ---
    mask_LoD = true(M,1);
    if isfinite(opt.LoD_x)
        mask_LoD(xx < opt.LoD_x) = false;
    end

    % --- 6. Final mask and longest contiguous block ---
    mask_precision = cv_c <= opt.MaxCV;
    final_mask     = mask_precision & mask_monotonicity & mask_LoD & isfinite(cv_c);

    [iL, iH] = find_longest_block(final_mask);

    % Fallback: best single point
    if isempty(iL)
        mask_valid_for_fallback = mask_monotonicity & mask_LoD & isfinite(cv_c);

        if any(mask_valid_for_fallback)
            cv_temp = cv_c;
            cv_temp(~mask_valid_for_fallback) = Inf;
            [min_cv, idx_best] = min(cv_temp);
            warning(['No contiguous region met CV_c <= %.0f%%%% AND monotonicity AND LoD. ', ...
                     'Returning best single point in valid region (CV_c = %.0f%%%%).'], ...
                    opt.MaxCV*100, min_cv*100);
        else
            [min_cv, idx_best] = min(cv_c);
            warning(['No points met CV_c <= %.0f%%%% AND monotonicity AND LoD. ', ...
                     'Returning global best single point (CV_c = %.0f%%%%).'], ...
                    opt.MaxCV*100, min_cv*100);
        end

        iL = idx_best;
        iH = idx_best;
    end

    % --- 7. Enforce MinPoints within final_mask ---
    while (iH - iL + 1) < opt.MinPoints
        grew = false;

        if iL > 1 && final_mask(iL - 1)
            iL = iL - 1;
            grew = true;
        end

        if (iH - iL + 1) < opt.MinPoints && iH < M && final_mask(iH + 1)
            iH = iH + 1;
            grew = true;
        end

        if ~grew
            break;
        end
    end

    % Clamp indices
    iL = max(1, min(M, round(iL)));
    iH = max(iL, min(M, round(iH)));

    % --- 8. Outputs & metrics ---
    idx_range = [iL iH];
    ldr_x     = [xx(iL) xx(iH)];
    ldr_conc  = 10.^ldr_x - 1;

    metrics = struct();
    metrics.MaxCV_Used  = opt.MaxCV;
    metrics.CV_Profile  = cv_c;                 % 1σ CV profile (as before)
    metrics.Avg_CV      = mean(cv_c(iL:iH));
    metrics.Range_Ratio = ldr_conc(2) / max(1e-12, ldr_conc(1));
    metrics.Lower_Limit = ldr_conc(1);
    metrics.Upper_Limit = ldr_conc(2);
    metrics.Alpha_Used  = opt.Alpha;

    % Additional (non-breaking) diagnostics:
    metrics.RelHalfWidth_Profile = relHalfWidth;      % (1-Alpha) relative half-width bound
    metrics.ConfidenceLevel      = 1 - opt.Alpha;
    metrics.RelBound_Interpretation = 'RelHalfWidth = max(|c_hat-c_low|,|c_high-c_hat|)/c_hat from slicing (1-Alpha) y-band';

end

% --- Helper: longest contiguous true block ---
function [start_idx, end_idx] = find_longest_block(mask)
    if ~any(mask)
        start_idx = [];
        end_idx   = [];
        return;
    end
    d      = diff([0; mask(:); 0]);
    starts = find(d == 1);
    ends   = find(d == -1) - 1;
    [~, k] = max(ends - starts);
    start_idx = starts(k);
    end_idx   = ends(k);
end
