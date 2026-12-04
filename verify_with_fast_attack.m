function T = verify_with_fast_attack()
% Check the k = 6 results in MATLAB with fast_attack, a vectorized version
% of simulate_attack, after first checking fast_attack against the course
% code itself:
%   1. k = 1-4: fast_attack vs simulate_attack (course data) and
%      simulate_attack_with_data (corrected data) on the recommended and
%      data-robust placements, no defense, and random placements
%   2. k = 5-6: fast_attack vs the values saved by earlier MATLAB runs
%      of the course code (verify_final_placements, rescore_with_resolved)
%   3. k = 6: the values not yet computed with the course code
% Prints one line per check and returns them as a table.

projectDir = fileparts(mfilename('fullpath'));
addpath(genpath(fullfile(projectDir, 'matpower7.1')));
resDir = fullfile(projectDir, 'analysis', 'results');
nl = 41;

course = load(fullfile(projectDir, 'contingency_data6.mat'), 'samples', 'loadshed', 'success');
corr = corrected_data(course, resDir);
plans.final = readmatrix(fullfile(resDir, 'final_plans.csv'));
plans.robust = readmatrix(fullfile(resDir, 'robust_plans.csv'));

t = tic;
F = fast_attack_prepare(course, 6);
fprintf('subset table built in %.0f s\n', toc(t));

rows = {};
    function check(stage, k, planName, dataName, plan, ref, refTargets, source)
        if strcmp(dataName, 'course'), D = course; else, D = corr; end
        [v, tg] = fast_attack(D, plan, k, F);
        tol = 1e-12;
        if strcmp(stage, 'new'), tol = 5e-6; end   % the report rounds to 4-6 digits
        ok = abs(v - ref) < tol && (isempty(refTargets) || isequal(tg(:), refTargets(:)));
        rows(end + 1, :) = {stage, k, planName, dataName, 100 * v, 100 * ref, abs(v - ref), ...
            mat2str(tg(:).'), source, ok};
        fprintf('%-9s k=%d %-8s %-9s fast %9.6f%%  reference %9.6f%%  diff %.1e  targets %-22s %s  [%s]\n', ...
            stage, k, planName, dataName, 100 * v, 100 * ref, abs(v - ref), mat2str(tg(:).'), ...
            string(ok), source);
    end

% 1. against the course code, k = 1-4
rng(4320);
for k = 1:4
    cand = {'final', plans.final(:, k); 'robust', plans.robust(:, k); 'none', zeros(nl, 1)};
    for r = 1:5
        x = zeros(nl, 1);
        idx = randi(nl, 4 * k, 1);
        for i = idx.', x(i) = x(i) + 1; end
        cand(end + 1, :) = {sprintf('random%d', r), x}; %#ok<AGROW>
    end
    for c = 1:size(cand, 1)
        [ref, tg] = simulate_attack(cand{c, 2}, k, false);
        check('course', k, cand{c, 1}, 'course', cand{c, 2}, ref, tg, 'simulate_attack');
        [ref, tg] = simulate_attack_with_data(corr, cand{c, 2}, k, false);
        check('course', k, cand{c, 1}, 'corrected', cand{c, 2}, ref, tg, 'simulate_attack_with_data');
    end
end

% 2. against saved results of earlier MATLAB runs of the course code
V = load(fullfile(resDir, 'final_results.mat'));
for r = V.results(:).'
    if r.numAttack >= 5
        check('saved', r.numAttack, 'final', 'course', r.plan, r.expectedLoadShed, r.targetedLines, ...
            'verify_final_placements');
        check('saved', r.numAttack, 'none', 'course', zeros(nl, 1), r.noDefenseLoadShed, [], ...
            'verify_final_placements');
    end
end
V = load(fullfile(resDir, 'robust_plans_results.mat'));
for r = V.results(:).'
    if r.numAttack >= 5
        check('saved', r.numAttack, 'robust', 'course', r.plan, r.expectedLoadShed, r.targetedLines, ...
            'verify_final_placements');
    end
end
for name = {'final', 'robust'}
    V = load(fullfile(resDir, sprintf('resolved_scores_%s_plans_solved.mat', name{1})));
    for s = V.S(:).'
        if s.numAttack >= 5
            check('saved', s.numAttack, name{1}, 'corrected', plans.(name{1})(:, s.numAttack), ...
                s.solved, s.solved_targets, 'rescore_with_resolved');
        end
    end
end

% 3. k = 6 values not yet computed with the course code (reference = report)
check('new', 6, 'robust', 'course', plans.robust(:, 6), 0.118550, [], 'report (Python)');
check('new', 6, 'robust', 'corrected', plans.robust(:, 6), 0.118550, [], 'report (Python)');
check('new', 6, 'final', 'corrected', plans.final(:, 6), 0.162403, [], 'report (Python)');
check('new', 6, 'none', 'corrected', zeros(nl, 1), 0.361031, [], 'report (Python)');

T = cell2table(rows, 'VariableNames', {'stage', 'numAttack', 'plan', 'data', 'fast_pct', ...
    'reference_pct', 'abs_diff', 'targets', 'reference_source', 'match'});
new = strcmp(T.stage, 'new');
save(fullfile(resDir, 'fast_attack_check.mat'), 'T');
fprintf('\n%d of %d checks match (course code: %d of %d)\n', sum(T.match), height(T), ...
    sum(T.match(~new)), sum(~new));
end

function D = corrected_data(D, resDir)
% the "solved" data of rescore_with_resolved.m
files = dir(fullfile(resDir, 'resolved', '*.csv'));
R = [];
for f = 1:numel(files)
    R = [R; readmatrix(fullfile(files(f).folder, files(f).name))]; %#ok<AGROW>
end
col = R(:, 1); conv = R(:, 2) == 1; q = ~conv & R(:, 6) == 1;
D.loadshed(col(conv)) = R(conv, 3); D.success(col(conv)) = true;
D.loadshed(col(q)) = R(q, 7); D.success(col(q)) = true;
end
