function A = analyze_placements()
% Compute every result table of the report in MATLAB, from the searches of
% run_matlab_search.m (analysis/results/matlab_search) and the status
% update rules (status_update_fast.mat, from study_defense_placements(1:6,
% 'fast')). Writes analysis/results/report_results.mat, the plan files
% final_plans.csv (Table 1) and robust_plans.csv (Table 6), and prints the
% tables.

projectDir = fileparts(mfilename('fullpath'));
addpath(genpath(fullfile(projectDir, 'matpower7.1')));
resDir = fullfile(projectDir, 'analysis', 'results');
nl = 41; K = 1:6;

course = load(fullfile(projectDir, 'contingency_data6.mat'), 'samples', 'loadshed', 'success');
corr = corrected_contingency_data(course, resDir);
F = fast_attack_prepare(course, 6);

for k = K
    S = load(fullfile(resDir, 'matlab_search', sprintf('course_k%d.mat', k)));
    C(k) = S.R; %#ok<AGROW>
    S = load(fullfile(resDir, 'matlab_search', sprintf('corrected_k%d.mat', k)));
    Q(k) = S.R; %#ok<AGROW>
end
A.search.course = C; A.search.corrected = Q;
A.plans.final = [C.bestPlan];
A.plans.robust = [Q.bestPlan];
% Where the search ends at a different placement with exactly the same
% score as the placement already in the plan file (scored with the course
% simulate_attack by verify_final_placements.m), keep the scored one and
% record the tie.
files = {'final_plans.csv', 'robust_plans.csv'}; fields = {'final', 'robust'};
data = {course, corr}; S = {C, Q};
for n = 1:2
    A.ties.(fields{n}) = {};
    file = fullfile(resDir, files{n});
    if ~isfile(file), continue; end
    old = readmatrix(file);
    for k = K
        if isequal(old(:, k), A.plans.(fields{n})(:, k)), continue; end
        if fast_attack(data{n}, old(:, k), k, F) == S{n}(k).bestValue
            A.ties.(fields{n})(end + 1, :) = {k, A.plans.(fields{n})(:, k)};
            A.plans.(fields{n})(:, k) = old(:, k);
            [S{n}(k).oneMove, S{n}(k).removeOne] = sensitivity(data{n}, old(:, k), k, F);
        end
    end
end
C = S{1}; Q = S{2};
writematrix(A.plans.final, fullfile(resDir, 'final_plans.csv'));
writematrix(A.plans.robust, fullfile(resDir, 'robust_plans.csv'));

% scores and targets on both data sets
names = {'final', 'robust'};
for n = 1:2
    for k = K
        plan = A.plans.(names{n})(:, k);
        [v, t] = fast_attack(course, plan, k, F);
        A.scores.([names{n} 'Course'])(k) = v; A.targets.([names{n} 'Course']){k} = t.';
        [v, t] = fast_attack(corr, plan, k, F);
        A.scores.([names{n} 'Corrected'])(k) = v; A.targets.([names{n} 'Corrected']){k} = t.';
    end
end
A.scores.final = A.scores.finalCourse;
% Table 5, middle column: only the cases that converged with other settings
conv = corr.resolved(:, 2) == 1;
onlyConv = course;
onlyConv.loadshed(corr.resolved(conv, 1)) = corr.resolved(conv, 3);
onlyConv.success(corr.resolved(conv, 1)) = true;
for k = K
    [v, t] = fast_attack(onlyConv, A.plans.final(:, k), k, F);
    A.scores.finalConvergedOnly(k) = v; A.targets.finalConvergedOnly{k} = t.';
end
for k = K
    A.scores.noneCourse(k) = fast_attack(course, zeros(nl, 1), k, F);
    A.scores.noneCorrected(k) = fast_attack(corr, zeros(nl, 1), k, F);
end
assert(isequal(A.scores.finalCourse, [C.bestValue]));
assert(isequal(A.scores.robustCorrected, [Q.bestValue]));

% Table 2: simple rules and the status-update placement
U = load(fullfile(resDir, 'status_update_fast.mat'));
for k = K
    r = U.results(k);
    A.table2.none(k) = r.noDefenseLoadShed;
    A.table2.single(k) = r.candidateLoadShed(strcmp(r.methods, 'Single-outage severity'));
    A.table2.random(k) = r.candidateLoadShed(strcmp(r.methods, 'Random spread'));
    A.table2.draft(k) = r.selectedLoadShed;
end
A.table2.final = A.scores.finalCourse;

% Table 3 and Figure 4: sensitivity of the recommended placements
[~, ~, E1] = prove_k1_optimal();
for k = K
    R = C(k);
    best = R.bestValue;
    if k == 1      % the exhaustive check scored every placement
        vals = E1;
    else
        vals = R.values;
    end
    A.table3.scored(k) = numel(vals);
    A.table3.within01(k) = sum(vals <= best + 0.001) - 1;
    A.table3.within05(k) = sum(vals <= best + 0.005) - 1;
    d = R.oneMove(:, 3) - best;
    A.table3.oneMoveMedian(k) = median(d);
    A.table3.oneMoveMax(k) = max(d);
    A.table3.oneMoveMin(k) = min(d);
    r = R.removeOne(:, 2) - best;
    A.table3.removeMin(k) = min(r); A.table3.removeMax(k) = max(r);
    A.oneMove{k} = R.oneMove;
    dq = Q(k).oneMove(:, 3) - Q(k).bestValue;
    A.robust.oneMoveMedian(k) = median(dq);
    A.robust.within01(k) = sum(Q(k).values <= Q(k).bestValue + 0.001) - 1;
end

% Table 4: each recommended placement against every attacker capability
A.table4 = zeros(7, 6);
for j = K
    A.table4(1, j) = A.scores.noneCourse(j);
    for k = K
        A.table4(k + 1, j) = fast_attack(course, A.plans.final(:, k), j, F);
    end
end

% Section 6.3: non-converged outcomes in the chosen attacks
for n = 1:2
    for k = K
        t = A.targets.([names{n} 'Course']){k};
        A.failedInAttack.([names{n} 'Course'])(k) = countFailed(course, t, F);
        t = A.targets.([names{n} 'Corrected']){k};
        A.failedInAttack.([names{n} 'Corrected'])(k) = countFailed(course, t, F);
    end
end
% non-converged cases not yet re-solved that could change the robust scores
for k = K
    A.openCases(k) = numel(list_failed_cases(corr, A.plans.robust(:, k), k, F));
end
R = corr.resolved;
conv = R(:, 2) == 1; q = ~conv & R(:, 6) == 1;
A.resolve = struct('total', size(R, 1), 'converged', sum(conv), 'qrelax', sum(q), ...
    'never', sum(~conv & ~q), 'medianQrelax', median(R(q, 7)), ...
    'bySize', accumarray(full(sum(course.samples(:, R(:, 1)), 1)).', 1, [6 1]).');

save(fullfile(resDir, 'report_results.mat'), '-struct', 'A');
printTables(A);
end

function [oneMove, removeOne] = sensitivity(D, plan, k, F)
% one-unit moves and removals around a placement, as in search_defense.m
nl = numel(plan);
scorer = AttackScorer(D, k, F);
scorer.setBase(plan);
oneMove = [];
for a = find(plan).'
    for b = setdiff(1:nl, a)
        q = plan; q(a) = q(a) - 1; q(b) = q(b) + 1;
        if k >= 5, v = scorer.scoreMove(q, [a b]); else, v = scorer.score(q); end
        oneMove(end + 1, :) = [a, b, v]; %#ok<AGROW>
    end
end
removeOne = [];
for a = find(plan).'
    q = plan; q(a) = q(a) - 1;
    removeOne(end + 1, :) = [a, scorer.score(q)]; %#ok<AGROW>
end
end

function n = countFailed(D, targets, F)
% number of outcomes of the attack on targets that did not converge
m = numel(targets);
row = find(all(F.lines{m} == sort(targets(:)).', 2));
assert(numel(row) == 1);
n = sum(~D.success(F.sub{m}(row, :)));
end

function printTables(A)
fprintf('\nTable 1 / 6 (expected load shed, %%)\n');
fprintf(' k   final:course corrected   robust:course corrected   none:course corrected\n');
for k = 1:6
    fprintf(' %d   %8.4f %9.4f   %8.4f %9.4f   %8.4f %9.4f\n', k, 100 * A.scores.finalCourse(k), ...
        100 * A.scores.finalCorrected(k), 100 * A.scores.robustCourse(k), ...
        100 * A.scores.robustCorrected(k), 100 * A.scores.noneCourse(k), 100 * A.scores.noneCorrected(k));
end
fprintf('\nTable 2: none / random / single / draft / final\n');
disp(100 * [A.table2.none; A.table2.random; A.table2.single; A.table2.draft; A.table2.final].');
fprintf('Table 3: scored, within 0.1, within 0.5, 1-move median, max, remove min, max (pp)\n');
T3 = A.table3;
disp([T3.scored; T3.within01; T3.within05; 100 * T3.oneMoveMedian; 100 * T3.oneMoveMax; ...
    100 * T3.removeMin; 100 * T3.removeMax].');
fprintf('Table 4 (rows: none, k = 1..6; columns: j = 1..6)\n');
disp(100 * A.table4);
fprintf('robust one-move median (pp): %s\n', mat2str(100 * A.robust.oneMoveMedian, 3));
fprintf('failed outcomes in chosen attacks: %s (final, course), %s (robust, corrected)\n', ...
    mat2str(A.failedInAttack.finalCourse), mat2str(A.failedInAttack.robustCorrected));
fprintf('open cases that could change robust scores: %s\n', mat2str(A.openCases));
disp(A.resolve);
end
