classdef AttackScorer < handle
% Scores defense placements exactly as simulate_attack does (same data
% order, pruning rule and treatment of non-converged cases), fast enough
% for a search: see fast_attack.m for the method.
%
% For num_attack >= 5, the target sets of the largest size are kept in
% memory with the load shed of all their outcomes, and a one-unit move
% re-scores only the sets that contain one of the two lines involved
% (setBase, then scoreMove). If a placement could visit sets that were not
% kept, the full calculation (fast_attack) is used instead, so the result
% is always exact.
%
% Example:
%   S = AttackScorer(load('contingency_data6.mat'), 6);
%   v = S.score(plan);

    properties
        k               % num_attack
        data            % samples, loadshed, success
        F               % subset table from fast_attack_prepare
        loadshed        % with non-converged cases set to 0
        thr = 0         % largest-size sets kept: all-fail load shed > thr
        rows            % kept rows of the largest size (data order)
        Lfull           % their all-fail load shed
        Lsub            % load shed of each of their outcomes
        lines           % their lines
        withLine        % withLine{l}: positions in rows of sets containing l
        baseE           % expected load shed of kept sets for the base plan
        basePlan
        nScored = 0
    end

    methods
        function S = AttackScorer(data, k, F, thr)
            S.k = k;
            S.data = data;
            if nargin < 3 || isempty(F)
                F = fast_attack_prepare(data, k);
            end
            S.F = F;
            S.loadshed = data.loadshed(:);
            S.loadshed(~data.success(:)) = 0;
            if k >= 5
                if nargin < 4, thr = 0.07; end
                S.thr = thr;
                Lf = S.loadshed(F.cols{k});
                S.rows = find(Lf > thr);
                S.Lfull = Lf(S.rows);
                S.Lsub = S.loadshed(F.sub{k}(S.rows, :));
                S.lines = F.lines{k}(S.rows, :);
                nl = size(data.samples, 1);
                S.withLine = cell(nl, 1);
                for l = 1:nl
                    S.withLine{l} = find(any(S.lines == l, 2));
                end
            end
        end

        function v = score(S, plan)
            v = S.evaluate(plan(:), []);
        end

        function setBase(S, plan)
            S.basePlan = plan(:);
            if S.k >= 5
                S.baseE = S.expectedKept(plan(:), (1:numel(S.rows)).');
            end
        end

        function v = scoreMove(S, plan, changedLines)
            % plan differs from the base plan only on changedLines
            v = S.evaluate(plan(:), changedLines);
        end
    end

    methods (Access = private)
        function v = evaluate(S, plan, changedLines)
            S.nScored = S.nScored + 1;
            if S.k < 5
                v = fast_attack(S.data, plan, S.k, S.F);
                return
            end
            p = S.prob(plan);
            best = 0;
            for m = 1:S.k - 1
                best = S.scanSize(m, p, best);
            end
            if best <= S.thr           % sets below thr might be visited
                v = fast_attack(S.data, plan, S.k, S.F);
                return
            end
            if isempty(changedLines)
                E = S.expectedKept(plan, (1:numel(S.rows)).');
            else
                E = S.baseE;
                idx = unique(vertcat(S.withLine{changedLines}));
                E(idx) = S.expectedKept(plan, idx);
            end
            v = scan(S.Lfull, E, best);
        end

        function best = scanSize(S, m, p, best)
            cols = S.F.cols{m};
            Lf = S.loadshed(cols);
            r = find(Lf > best);
            if isempty(r), return; end
            E = expectedLoadShed(p(S.F.lines{m}(r, :)), S.loadshed(S.F.sub{m}(r, :)), m);
            best = scan(Lf(r), E, best);
        end

        function E = expectedKept(S, plan, idx)
            p = S.prob(plan);
            E = expectedLoadShed(p(S.lines(idx, :)), S.Lsub(idx, :), S.k);
        end
    end

    methods (Static)
        function p = prob(plan)
            p = (1 - 0.2) * (1 - 0.33) .^ plan(:);   % setParameters: miss, defend
        end
    end
end

function E = expectedLoadShed(pl, L, m)
% pl: probability that each targeted line fails (rows = target sets);
% L: load shed of outcomes 1 .. 2^m - 1 (bit j-1 set = j-th line fails)
if m == 1, pl = pl(:); end
P = ones(size(pl, 1), 1);
for j = 1:m
    P = [P .* (1 - pl(:, j)), P .* pl(:, j)]; %#ok<AGROW>
end
E = sum(P(:, 2:end) .* L, 2);
end

function best = scan(Lr, E, best)
% data-order visit with the course simulator's pruning rule
cur = 1;
while true
    i = find(Lr(cur:end) > best & E(cur:end) > best, 1);
    if isempty(i), return; end
    i = cur + i - 1;
    best = E(i);
    cur = i + 1;
end
end
