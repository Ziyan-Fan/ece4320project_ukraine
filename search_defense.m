function R = search_defense(scorer, starts, restarts, seed)
% Iterated local search for a defense placement (Section 3, Stage 3).
%
% scorer:   AttackScorer for the data and num_attack to optimize
% starts:   struct array with fields name, plan (each with 4*k units)
% restarts: number of random restarts from the best placement found
% seed:     random seed
%
% From each starting placement, the search repeatedly makes the best move
% of one unit from one line to another, until no move lowers the expected
% load shed. A restart moves 2 to max(3, budget/3) random units of the best
% placement (2 to 6 for num_attack >= 5) and searches again. Every
% placement scored is kept, for the sensitivity analysis.

k = scorer.k;
nl = size(scorer.data.samples, 1);
budget = 4 * k;
stream = RandStream('mt19937ar', 'Seed', seed);
cache = containers.Map('KeyType', 'char', 'ValueType', 'double');
key = @(plan) sprintf('%d,', plan);
t0 = tic;

R.k = k;
R.noDefense = scorer.score(zeros(nl, 1));
R.log = struct('name', {}, 'start', {}, 'result', {}, 'plan', {});
best = inf; bestPlan = [];
for s = 1:numel(starts)
    plan = starts(s).plan(:);
    assert(sum(plan) == budget, 'start %s has %d units', starts(s).name, sum(plan));
    v0 = value(plan);
    [plan, v] = localSearch(plan);
    R.log(end + 1) = struct('name', starts(s).name, 'start', v0, 'result', v, 'plan', plan);
    fprintf('  k=%d %-22s %8.4f%% -> %8.4f%%  (%.0f s)\n', k, starts(s).name, 100 * v0, 100 * v, toc(t0));
    if v < best
        best = v; bestPlan = plan;
    end
end
if k <= 4
    maxMoved = max(3, floor(budget / 3));
else
    maxMoved = 6;
end
for it = 1:restarts
    plan = bestPlan;
    for u = 1:randi(stream, [2, maxMoved])
        defended = find(plan);
        a = defended(randi(stream, numel(defended)));
        plan(a) = plan(a) - 1;
        b = randi(stream, nl);
        plan(b) = plan(b) + 1;
    end
    [plan, v] = localSearch(plan);
    if v < best - 1e-15
        best = v; bestPlan = plan;
        R.log(end + 1) = struct('name', sprintf('restart %d', it), 'start', NaN, 'result', v, 'plan', plan);
        fprintf('  k=%d restart %d improved to %8.4f%%\n', k, it, 100 * v);
    end
end
R.bestPlan = bestPlan;
R.bestValue = best;
R.restarts = restarts;

% sensitivity of the best placement
if k >= 5, scorer.setBase(bestPlan); end
oneMove = [];
for a = find(bestPlan).'
    for b = setdiff(1:nl, a)
        q = bestPlan; q(a) = q(a) - 1; q(b) = q(b) + 1;
        oneMove(end + 1, :) = [a, b, value(q, [a b])]; %#ok<AGROW>
    end
end
R.oneMove = oneMove;               % from, to, expected load shed
removeOne = [];
for a = find(bestPlan).'
    q = bestPlan; q(a) = q(a) - 1;
    removeOne(end + 1, :) = [a, scorer.score(q)]; %#ok<AGROW>
end
R.removeOne = removeOne;           % line, expected load shed
R.values = cell2mat(values(cache)).';
R.nEvaluated = cache.Count;
R.seconds = toc(t0);
fprintf('  k=%d best %.4f%% (%d placements scored, %.0f s)\n', k, 100 * best, R.nEvaluated, R.seconds);

    function v = value(plan, changed)
        kk = key(plan);
        if isKey(cache, kk)
            v = cache(kk);
        elseif nargin > 1 && k >= 5
            v = scorer.scoreMove(plan, changed);
            cache(kk) = v;
        else
            v = scorer.score(plan);
            cache(kk) = v;
        end
    end

    function [plan, cur] = localSearch(plan)
        cur = value(plan);
        while true
            if k >= 5, scorer.setBase(plan); end
            bestMove = []; bestVal = cur;
            for a = find(plan).'
                for b = 1:nl
                    if a == b, continue; end
                    q = plan; q(a) = q(a) - 1; q(b) = q(b) + 1;
                    v = value(q, [a b]);
                    if v < bestVal - 1e-15
                        bestVal = v; bestMove = [a b];
                    end
                end
            end
            if isempty(bestMove), return; end
            plan(bestMove(1)) = plan(bestMove(1)) - 1;
            plan(bestMove(2)) = plan(bestMove(2)) + 1;
            cur = bestVal;
        end
    end
end
