function S = rescore_with_resolved(attackBudgets, variants, plansFile)
% Re-score the recommended placements after correcting the load shed of
% non-converged contingencies (see resolve_failed_cases.m).
%
% Four versions of the contingency data are compared:
%   course:    contingency_data6.mat as provided (failed cases count as 0)
%   resolved:  cases that converged with other MIPS settings get their
%              solved load shed; the rest stay at 0
%   solved:    as resolved, plus the load shed of cases that solve with
%              generator reactive limits relaxed; cases that never solve
%              stay at 0 (recommended estimate)
%   qrelax:    as solved, and cases that never solve get the blackout value
%              (too pessimistic: many of these fail only numerically)
%   blackout:  as resolved, and in the remaining cases every island
%              without a solution blacks out
% Only re-solved cases are changed: those in the case lists
% analysis/results/failed_cases*.csv, re-solved by resolve_failed_cases.m
% (every non-converged case with at most 5 lines, and the 6-line cases
% that could affect the k = 6 placement found on the corrected data).
%
% plansFile: placements to score, one column per num_attack (default
% analysis/results/final_plans.csv).
%
% The attack is computed by simulate_attack_with_data, a copy of the
% course's simulate_attack that takes the data as an input.

if nargin < 1 || isempty(attackBudgets)
    attackBudgets = 1:6;
end
if nargin < 2 || isempty(variants)
    variants = {'course', 'resolved', 'solved', 'qrelax', 'blackout'};
end
if nargin < 3
    plansFile = 'final_plans.csv';
end
projectDir = fileparts(mfilename('fullpath'));
addpath(genpath(fullfile(projectDir, 'matpower7.1')));
resDir = fullfile(projectDir, 'analysis', 'results');

plans = readmatrix(fullfile(resDir, plansFile));
files = dir(fullfile(resDir, 'resolved', '*.csv'));
R = [];
for f = 1:numel(files)
    R = [R; readmatrix(fullfile(files(f).folder, files(f).name))]; %#ok<AGROW>
end
fprintf('%d re-solved cases\n', size(R, 1));
col = R(:, 1); conv = R(:, 2) == 1;

D = load(fullfile(projectDir, 'contingency_data6.mat'), 'samples', 'loadshed', 'success');
assert(all(~D.success(col)), 'listed cases should all be non-converged in the course data');

q = ~conv & R(:, 6) == 1;
b = ~conv & R(:, 6) ~= 1;
V = struct('name', {'course', 'resolved', 'solved', 'qrelax', 'blackout'}, 'data', []);
V(1).data = D;
V(2).data = D;
V(2).data.loadshed(col(conv)) = R(conv, 3);
V(2).data.success(col(conv)) = true;
V(3).data = V(2).data;
V(3).data.loadshed(col(q)) = R(q, 7);
V(3).data.success(col(q)) = true;
V(4).data = V(3).data;
V(4).data.loadshed(col(b)) = R(b, 5);
V(4).data.success(col(b)) = true;
V(5).data = V(2).data;
V(5).data.loadshed(col(~conv)) = R(~conv, 5);
V(5).data.success(col(~conv)) = true;
V = V(ismember({V.name}, variants));

S = struct([]);
for i = 1:numel(attackBudgets)
    k = attackBudgets(i);
    fprintf('\nnum_attack = %d\n', k);
    for v = 1:numel(V)
        [shed, targets] = simulate_attack_with_data(V(v).data, plans(:, k), k, false);
        fprintf('  %-9s %8.4f%%   targets %s\n', V(v).name, 100 * shed, mat2str(targets.'));
        S(i).numAttack = k;
        S(i).(V(v).name) = shed;
        S(i).([V(v).name '_targets']) = targets.';
    end
end
fprintf('\nRe-solved cases: %d converged with other MIPS settings; of the rest, %d solve with relaxed reactive limits.\n', ...
    sum(conv), sum(q));
[~, plansName] = fileparts(plansFile);
save(fullfile(resDir, sprintf('resolved_scores_%s_%s.mat', plansName, strjoin(variants, '_'))), 'S', 'R');
end
