function [ldr_conc, ldr_x, idx_range, info] = estimate_LDR(xx, y_hat, var_y, varargin)
% ESTIMATE_LDR  Linear Dynamic Range with built-in tightening.
% 1) Fit BIC-selected piecewise-linear model (K=1..3) over full grid.
% 2) Choose the segment containing the max-slope anchor.
% 3) Tighten that window only if statistics say it isn't linear yet:
%       - slope > 0 (one-sided t, α=0.05)
%       - no detectable curvature (two-sided t on quadratic term, α=0.05)
%       - max standardized residual < 1.96
%
% Inputs
%   xx     : Mx1 grid in log10(conc+1)
%   y_hat  : Mx1 model mean evaluated on xx
%   var_y  : Mx1 predictive variance on xx ([] -> equal weights)
%
% Name–Value (all optional; conservative defaults)
%   'Monotone'  : logical, default true (LDR slope must be > 0)
%   'Smooth'    : integer (pts) used ONLY to find anchor (default 0)
%   'MinPoints' : minimum #points in returned LDR (default max(5, ceil(0.05*M)))
%   'Tighten'   : logical, default true (run the adequacy-based tightening)
%   'Alpha'     : significance for tests in tightening (default 0.05)
%   'AlphaSlope': accepted but ignored (back-compat)
%
% Outputs
%   ldr_conc  : [C_lo, C_hi] in concentration units (10.^x - 1)
%   ldr_x     : [x_lo, x_hi] on the xx grid
%   idx_range : [iL, iH] indices into xx
%   info      : diagnostics (anchor, K, breakpoints, slopes, pre/post stats)

if nargin < 3 || isempty(var_y), var_y = []; end

% ---------- options ----------
ip = inputParser;
addParameter(ip, 'Monotone', true);
addParameter(ip, 'Smooth', 0);
addParameter(ip, 'MinPoints', []);
addParameter(ip, 'Tighten', true);
addParameter(ip, 'Alpha', 0.05);
addParameter(ip, 'AlphaSlope', []); % accepted but unused
addParameter(ip, 'LoD_x', -Inf);   % LoD on the xx scale (log10(conc+1))
parse(ip, varargin{:});
opt = ip.Results;

% ---------- data ----------
xx = xx(:); yy = y_hat(:);
M  = numel(xx);
if numel(yy) ~= M, error('xx and y_hat must have same length'); end
if isempty(var_y), w = ones(M,1);
else,              w = 1 ./ max(var_y(:), 1e-12);
end
if isempty(opt.MinPoints), opt.MinPoints = max(5, ceil(0.05*M)); end
opt.MinPoints = max(3, min(M, round(opt.MinPoints)));

% ---------- anchor (max slope on lightly smoothed curve) ----------
y_for_anchor = yy;
if opt.Smooth > 0
    k = max(1, round(opt.Smooth));
    y_for_anchor = movmean(yy, [k k], 'Endpoints','shrink');
end
dx  = mean(diff(xx));
dy  = gradient(y_for_anchor, dx);
[~, i0] = max(dy);
i0 = clamp_idx(i0, M);

% ---------- prefix sums for O(1) interval stats ----------
Sw  = cumsum(w);
Sx  = cumsum(w .* xx);
Sxx = cumsum(w .* xx.^2);
Sy  = cumsum(w .* yy);
Sxy = cumsum(w .* (xx .* yy));
Syy = cumsum(w .* (yy.^2));

% sums on [i..j] (safe)
    function [S,Sx_,Sxx_,Sy_,Sxy_,Syy_] = sums_ij(i,j)
        i = clamp_idx(i,M); j = clamp_idx(j,M);
        if j < i
            [S,Sx_,Sxx_,Sy_,Sxy_,Syy_] = deal(0,0,0,0,0,0); return;
        end
        if i == 1
            S   = Sw(j);   Sx_ = Sx(j);   Sxx_ = Sxx(j);
            Sy_ = Sy(j);   Sxy_= Sxy(j);  Syy_ = Syy(j);
        else
            S   = Sw(j)-Sw(i-1);   Sx_ = Sx(j)-Sx(i-1);    Sxx_ = Sxx(j)-Sxx(i-1);
            Sy_ = Sy(j)-Sy(i-1);   Sxy_= Sxy(j)-Sxy(i-1);  Syy_ = Syy(j)-Syy(i-1);
        end
    end

% closed-form weighted line on [i..j] (no inverses)
    function [SSE, slope, ok, a, b] = sse_line(i,j)
        [S,Sx_,Sxx_,Sy_,Sxy_,Syy_] = sums_ij(i,j);
        ok = S > 0;
        if ~ok, SSE = Inf; slope = NaN; a = NaN; b = NaN; return; end
        denom = S*Sxx_ - Sx_*Sx_;
        if denom <= 1e-12
            ok = false; SSE = Inf; slope = NaN; a = NaN; b = NaN; return;
        end
        b = (S*Sxy_ - Sx_*Sy_) / denom;         % slope
        a = (Sy_ - b*Sx_) / S;                  % intercept
        SSE = Syy_ - 2*a*Sy_ - 2*b*Sxy_ + a^2*S + 2*a*b*Sx_ + b^2*Sxx_;
        SSE = max(SSE, 0);
        slope = b;
    end

% ---------- model selection: K = 1, 2, 3 segments ----------
n_tot = M;
seg_min = max(3, ceil(0.05*M));
seg_min = min(seg_min, max(3, floor(M/3))); % keep K=3 feasible when possible

% K=1
[SSE1, slope1, ok1] = sse_line(1, M);
if ~ok1, SSE1 = Inf; slope1 = NaN; end
BIC1 = bic_from_sse(SSE1, n_tot, 2);

% K=2
best2.SSE = Inf; best2.t = NaN; best2.slopes = [NaN NaN];
if (M >= 2*seg_min)
    for t = seg_min : (M - seg_min)
        [SSEa, ma, okA] = sse_line(1,   t);
        [SSEb, mb, okB] = sse_line(t+1, M);
        if ~(okA && okB), continue; end
        SSE2 = SSEa + SSEb;
        if SSE2 < best2.SSE
            best2.SSE    = SSE2;
            best2.t      = t;
            best2.slopes = [ma mb];
        end
    end
end
if isfinite(best2.SSE), BIC2 = bic_from_sse(best2.SSE, n_tot, 4); else, BIC2 = Inf; end

% K=3
best3.SSE = Inf; best3.t1 = NaN; best3.t2 = NaN; best3.slopes = [NaN NaN NaN];
if (M >= 3*seg_min)
    for t1 = seg_min : (M - 2*seg_min)
        [SSEa, m1, okA] = sse_line(1, t1);
        if ~okA, continue; end
        jStart = t1 + seg_min;
        for t2 = jStart : (M - seg_min)
            [SSEb, m2, okB] = sse_line(t1+1, t2);
            [SSEc, m3, okC] = sse_line(t2+1, M);
            if ~(okB && okC), continue; end
            SSE3 = SSEa + SSEb + SSEc;
            if SSE3 < best3.SSE
                best3.SSE    = SSE3;
                best3.t1     = t1;
                best3.t2     = t2;
                best3.slopes = [m1 m2 m3];
            end
        end
    end
end
if isfinite(best3.SSE), BIC3 = bic_from_sse(best3.SSE, n_tot, 6); else, BIC3 = Inf; end

% choose K
[~, K] = min([BIC1, BIC2, BIC3]);

% bounds & slopes for chosen K
switch K
    case 1
        segs = [1, M]; slopes = slope1;
        breaks = [];
    case 2
        if ~isfinite(best2.t)
            segs = [1,M]; slopes = slope1; K=1; breaks = [];
        else
            segs = [1, best2.t; best2.t+1, M];
            slopes = best2.slopes; breaks = best2.t;
        end
    case 3
        if ~isfinite(best3.t1) || ~isfinite(best3.t2)
            if isfinite(best2.t)
                segs = [1, best2.t; best2.t+1, M];
                slopes = best2.slopes; K=2; breaks = best2.t;
            else
                segs = [1,M]; slopes = slope1; K=1; breaks = [];
            end
        else
            segs = [1, best3.t1; best3.t1+1, best3.t2; best3.t2+1, M];
            slopes = best3.slopes; breaks = [best3.t1 best3.t2];
        end
end

% segment containing anchor
seg_idx = find(i0 >= segs(:,1) & i0 <= segs(:,2), 1, 'first');
if isempty(seg_idx), seg_idx = 1; end

% require positive slope if Monotone
if opt.Monotone && slopes(seg_idx) <= 0
    leftOK  = seg_idx > 1              && slopes(seg_idx-1) > 0 ...
        && i0 >= segs(seg_idx-1,1) && i0 <= segs(seg_idx-1,2);
    rightOK = seg_idx < size(segs,1)   && slopes(seg_idx+1) > 0 ...
        && i0 >= segs(seg_idx+1,1) && i0 <= segs(seg_idx+1,2);
    if leftOK && ~rightOK, seg_idx = seg_idx - 1;
    elseif rightOK,        seg_idx = seg_idx + 1;
    end
end

iL = clamp_idx(segs(seg_idx,1), M);
iH = clamp_idx(segs(seg_idx,2), M);

% ensure minimum #points by soft expansion
while (iH - iL + 1) < opt.MinPoints
    grew = false;
    if iL > 1, iL = iL - 1; grew = true; end
    if iH < M, iH = iH + 1; grew = true; end
    if ~grew, break; end
end

% ---- optional tightening (adequacy checks inside the window) ----
pre_idx = [iL iH];
if opt.Tighten
    [iL, iH, stats_tight] = tighten_window(iL, iH, i0, xx, yy, w, opt.Alpha);
else
    stats_tight = struct('did_shrink',false,'p_curvature',NaN,'p_slope_gt0',NaN, ...
        'max_std_resid',NaN,'n_points',iH-iL+1);
end

% ---- enforce LDR_low >= LoD_x (if provided) ----
if isfinite(opt.LoD_x)
    idx_lod = find(xx >= opt.LoD_x, 1, 'first');   % first grid index at/above LoD
    if ~isempty(idx_lod)
        % If current window is entirely left of LoD, shift it right preserving span
        if iH < idx_lod
            span = iH - iL;                   % keep current width in indices
            iL = idx_lod;
            iH = min(M, iL + span);
        end
        % Clamp left edge to LoD index
        if iL < idx_lod
            iL = idx_lod;
        end
        % Ensure at least MinPoints by growing to the right if needed
        need = opt.MinPoints - (iH - iL + 1);
        if need > 0
            iH = min(M, iH + need);
            % If still short (near the right boundary), backfill from the left but never < LoD
            if (iH - iL + 1) < opt.MinPoints
                iL = max(idx_lod, iH - opt.MinPoints + 1);
            end
        end
    end
end


% outputs
ldr_x     = [xx(iL) xx(iH)];
ldr_conc  = 10.^ldr_x - 1;
idx_range = [iL iH];

info = struct();
info.anchor_idx       = i0;
info.K                = K;
info.breakpoints      = breaks;
info.segment_bounds   = segs;
info.segment_slopes   = slopes;
info.returned_bounds  = [iL iH];
info.pre_tight_bounds = pre_idx;
info.tighten          = stats_tight;
info.BICs             = [BIC1 BIC2 BIC3];
info.n_points         = iH - iL + 1;

% ======= nested helpers =======
    function [iL2,iH2,stats] = tighten_window(iL2,iH2,i0_,X,YY,W,alpha)
        % Shrink only if any test fails; keep at least 5 pts if possible.
        MIN_N = min(5, numel(X));
        did_shrink = false;
        z = norminv(1 - alpha/2);      % 1.96 for alpha=0.05

        while (iH2 - iL2 + 1) >= MIN_N
            x = X(iL2:iH2); y = YY(iL2:iH2); ww = W(iL2:iH2);
            n = numel(x);

            % line fit
            S  = sum(ww);  Sx = sum(ww.*x);  Sxx = sum(ww.*x.^2);
            Sy = sum(ww.*y); Sxy = sum(ww.*x.*y); Syy = sum(ww.*y.^2);
            denom = S*Sxx - Sx*Sx;
            if denom <= 1e-12, break; end
            b = (S*Sxy - Sx*Sy) / denom;
            a = (Sy - b*Sx) / S;
            SSE_lin = max(Syy - (a^2*S + 2*a*b*Sx + b^2*Sxx - 2*a*Sy - 2*b*Sxy), 0);
            dof_lin = max(n - 2, 1);
            sigma2  = SSE_lin / dof_lin;
            se_b    = sqrt(max(sigma2 * (S / denom), 0));  % var(b) = sigma2 * S/denom

            % slope test (one-sided; require >0 only if Monotone)
            if opt.Monotone
                t_b = b / max(se_b, eps);
                pass_slope = (t_b >= tinv(1 - alpha, dof_lin));
                p_slope = 1 - tcdf(t_b, dof_lin);  % one-sided
            else
                pass_slope = true; p_slope = NaN;
            end

            % standardized residuals
            r  = y - (a + b*x);
            sr = abs(r) .* sqrt(ww);
            pass_res = (max(sr) <= z);
            max_sr   = max(sr);

            % quadratic curvature test
            Sxxx = sum(ww.*x.^3); Sxxxx = sum(ww.*x.^4); Sxxy = sum(ww.*x.^2.*y);
            Mq = [S, Sx,  Sxx;
                Sx, Sxx, Sxxx;
                Sxx,Sxxx,Sxxxx];
            tq = [Sy; Sxy; Sxxy];
            % robust solve + covariance
            if rcond(Mq) < 1e-10, Mq = Mq + 1e-10*eye(3); end
            betaq = Mq \ tq;                    % [a;b;c]
            SSE_q = max(Syy - (betaq' * tq), 0);
            dof_q = max(n - 3, 1);
            sigma2_q = SSE_q / dof_q;
            Minv = pinv(Mq);                    % stable 3x3 inverse
            se_c  = sqrt(max(sigma2_q * Minv(3,3), 0));
            t_c   = betaq(3) / max(se_c, eps);
            p_curv = 2 * (1 - tcdf(abs(t_c), dof_q));
            pass_curv = (p_curv >= alpha);

            % all good? done
            if pass_slope && pass_curv && pass_res
                break;
            end
            did_shrink = true;

            % decide which end to trim
            left_bad  = sr(1);
            right_bad = sr(end);
            if ~pass_curv && abs(left_bad - right_bad) < 1e-6
                % tie: trim side farther from anchor
                if abs(iL2 - i0_) >= abs(iH2 - i0_), left_bad = left_bad + 1e-3;
                else,                                right_bad = right_bad + 1e-3;
                end
            end
            if left_bad >= right_bad && iL2 < iH2
                iL2 = iL2 + 1;
            elseif iH2 > iL2
                iH2 = iH2 - 1;
            else
                break;
            end
        end

        stats = struct('did_shrink', did_shrink, ...
            'p_curvature', p_curvIfExist(pass_curv, p_curv), ...
            'p_slope_gt0', p_slopeIfExist(opt.Monotone, p_slope), ...
            'max_std_resid', max_srIfExist(pass_res, max_sr), ...
            'n_points', iH2 - iL2 + 1);
    end
end

% ---------- small helpers ----------
function idx = clamp_idx(idx, M)
idx = round(idx);
if ~isfinite(idx), idx = 1; end
idx = max(1, min(M, idx));
end

function BIC = bic_from_sse(SSE, n, k)
SSE = max(SSE, eps); n = max(n,1);
BIC = n * log(SSE / n) + k * log(n);
end

function v = p_curvIfExist(pass, p)
if nargin==0 || ~exist('p','var'), v = NaN; return; end
v = p; if ~isfinite(v), v = NaN; end
end
function v = p_slopeIfExist(monotone, p)
if ~monotone, v = NaN; else, v = p; end
end
function v = max_srIfExist(pass, m)
if nargin==0 || ~exist('m','var'), v = NaN; return; end
v = m; if ~isfinite(v), v = NaN; end
end
