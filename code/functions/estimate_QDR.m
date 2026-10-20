function [qdr_conc, qdr_x, idx_range, metrics] = estimate_QDR(xx, y_hat, var_y, varargin)
% ESTIMATE_QDR  Quantifiable Dynamic Range (QDR) via inverse-precision + Monotonicity,
%               using horizontal slices through the GP band.
%
% QDR is defined as the largest contiguous range where:
%   1) Precision:  CV_c(x) = sigma_c / c_hat <= MaxCV   (1σ, worst side)
%   2) Monotonicity: dy/dx > 0
%   3) Above LoD: xx >= LoD_x
%
% NOTE (important): We also compute the *interval-based* relative bound at level (1-Alpha):
%   RelHalfWidth(x) = max(c_hat-c_low, c_high-c_hat) / c_hat
% where [c_low, c_high] comes from slicing the (1-Alpha) band in signal space.
% This is returned in metrics.RelHalfWidth_Profile without changing outputs.
% Crossings are sought on the contiguous increasing-mean branch containing
% c_hat. If the lower crossing is missing, c_low = 0 is imposed and flagged;
% existing calculated lower limits are retained. A missing upper crossing
% still leaves CV undetermined. This boundary convention does not establish
% a globally unique inverse or an estimated lower confidence limit of zero.
% Inf is a flag for undetermined CV, not an estimated infinite CV.
%
% Inputs
%   xx     : Mx1 grid in log10(conc+1)
%   y_hat  : Mx1 model mean (signal)
%   var_y  : Mx1 either predictive variance on y (InputIsCI=false) or CI half-width on y (InputIsCI=true)
%
% Name–Value pairs
%   'MaxCV'      : Max allowed CV_c (1σ SD/mean on concentration). Default 0.80.
%   'LoD_x'      : LoD on log10-scale; QDR must start at or above. Default -Inf.
%   'MinPoints'  : Minimum grid points in QDR. Default 3.
%   'Alpha'      : Alpha for the y-band (e.g. 0.05 -> 95% band). Default 0.05.
%   'InputIsCI'  : If true, var_y is CI half-width on y at level 1-Alpha. Default false.
%
% Outputs (unchanged)
%   qdr_conc, qdr_x, idx_range, metrics

    % --- 1. Parse inputs ---
    p = inputParser;
    addParameter(p, 'MaxCV',     0.8);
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

    assert(M >= 2 && numel(y_hat) == M && numel(var_y) == M && ...
        all(isfinite(xx)) && all(diff(xx) > 0) && all(isfinite(y_hat)), ...
        'estimate_QDR:InvalidGrid', ...
        'Inputs must have equal lengths and a finite, strictly increasing xx grid.');
    if ~all(isfinite(var_y))
        error('var_y contains non-finite values (NaN/Inf); cannot calculate precision profile.');
    end
    assert(all(var_y >= 0), 'estimate_QDR:NegativeUncertainty', ...
        'Predictive variances or CI half-widths must be nonnegative.');

    % --- 2. Monotonicity on log10-scale ---
    dy = gradient(y_hat, xx);
    mask_monotonicity = dy > 0;
    branchChanges = diff([false; mask_monotonicity; false]);
    branchStarts = find(branchChanges == 1);
    branchEnds = find(branchChanges == -1) - 1;
    branchLeft = zeros(M,1);
    branchRight = zeros(M,1);
    for b = 1:numel(branchStarts)
        branchLeft(branchStarts(b):branchEnds(b)) = branchStarts(b);
        branchRight(branchStarts(b):branchEnds(b)) = branchEnds(b);
    end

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

    cv_c          = Inf(M,1);   % 1σ CV on concentration (worst side)  [USED FOR QDR]
    relHalfWidth  = Inf(M,1);   % (1-Alpha) relative half-width bound  [DIAGNOSTIC]
    concentrationBounds = nan(M,2);
    lowerLimitAtZero = false(M,1);
    lowerLimitImposed = false(M,1);
    lowerLimitUndetermined = false(M,1);
    upperLimitUndetermined = false(M,1);

    for i = 1:M
        if ~(mask_monotonicity(i) && conc(i) > 0 && isfinite(sigma_y_1(i)))
            continue;
        end

        y0    = y_hat(i);
        c_hat = conc(i);

        % Walk outward in concentration order to the first bounding crossing.
        % Inverting an entire nonmonotonic edge with interp1 can sort signal
        % samples from different branches together and create false limits.
        leftIdx = i:-1:branchLeft(i);
        rightIdx = i:branchRight(i);
        x_left = first_slice_crossing(xx(leftIdx), y_upper(leftIdx) - y0);
        x_right = first_slice_crossing(xx(rightIdx), y0 - y_lower(rightIdx));

        % Explicit boundary convention: any missing lower crossing is
        % replaced by physical zero, even when the branch/grid stops above
        % zero. Record that this is imposed, not a model-derived crossing.
        lowerLimitUndetermined(i) = ~isfinite(x_left);
        if lowerLimitUndetermined(i)
            x_left = 0;  % log10(0 + 1)
            lowerLimitImposed(i) = true;
        end
        if isfinite(x_left)
            concentrationBounds(i,1) = 10.^x_left - 1;
            lowerLimitAtZero(i) = concentrationBounds(i,1) == 0;
        end
        if isfinite(x_right)
            concentrationBounds(i,2) = 10.^x_right - 1;
        else
            % No arbitrary upper endpoint is substituted into the CV/QDR.
            upperLimitUndetermined(i) = true;
        end
        if ~isfinite(x_left) || ~isfinite(x_right)
            continue;
        end

        c_left  = concentrationBounds(i,1);
        c_right = concentrationBounds(i,2);

        if c_left < 0 || c_right <= 0
            continue;
        end

        w_down = c_hat  - c_left;
        w_up   = c_right - c_hat;

        if w_down < 0 || w_up < 0
            continue;
        end
        concentrationBounds(i,:) = [c_left c_right];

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
            warning(['No contiguous region met CV_c <= %.0f%% AND monotonicity AND LoD. ', ...
                     'Returning best single point in valid region (CV_c = %.0f%%).'], ...
                    opt.MaxCV*100, min_cv*100);
        else
            [min_cv, idx_best] = min(cv_c);
            warning(['No points met CV_c <= %.0f%% AND monotonicity AND LoD. ', ...
                     'Returning global best single point (CV_c = %.0f%%).'], ...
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
    qdr_x     = [xx(iL) xx(iH)];
    qdr_conc  = 10.^qdr_x - 1;

    metrics = struct();
    metrics.MaxCV_Used  = opt.MaxCV;
    metrics.CV_Profile  = cv_c;                 % 1σ CV profile (as before)
    metrics.Avg_CV      = mean(cv_c(iL:iH));
    metrics.Range_Ratio = qdr_conc(2) / max(1e-12, qdr_conc(1));
    metrics.Lower_Limit = qdr_conc(1);
    metrics.Upper_Limit = qdr_conc(2);
    metrics.Alpha_Used  = opt.Alpha;

    % Additional (non-breaking) diagnostics:
    metrics.RelHalfWidth_Profile = relHalfWidth;      % (1-Alpha) relative half-width bound
    metrics.ConcentrationBounds = concentrationBounds;
    metrics.LowerLimitAtZero = lowerLimitAtZero;
    metrics.LowerLimitImposed = lowerLimitImposed;
    metrics.LowerLimitUndetermined = lowerLimitUndetermined;
    metrics.UpperLimitUndetermined = upperLimitUndetermined;
    metrics.CVAvailable = isfinite(cv_c);
    metrics.InverseMethod = 'increasing_branch_missing_lower_zero_v3';
    metrics.InverseInterpretation = 'Increasing-branch crossings; missing lower crossing replaced by imposed zero; missing upper remains undetermined; not a globally unique inverse';
    metrics.ConfidenceLevel      = 1 - opt.Alpha;
    metrics.RelBound_Interpretation = 'RelHalfWidth = max(|c_hat-c_low|,|c_high-c_hat|)/c_hat from slicing (1-Alpha) y-band';

end

% Grid points are ordered outward from the candidate, initially inside the
% band (residual >= 0). Interpolate only across the first adjacent exit pair.
function x_cross = first_slice_crossing(x_ordered, residual)
    x_cross = NaN;
    j = find(residual <= 0, 1, 'first');
    if isempty(j)
        return;
    elseif j == 1
        x_cross = x_ordered(1);
    else
        fraction = residual(j-1) / (residual(j-1) - residual(j));
        x_cross = x_ordered(j-1) + fraction * (x_ordered(j) - x_ordered(j-1));
    end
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
