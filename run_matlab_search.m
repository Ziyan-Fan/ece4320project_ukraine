function run_matlab_search(dataName, ks)
% Search for the best placement for each num_attack in ks, on the course
% data (dataName = 'course') or the corrected data ('corrected'), and save
% the results to analysis/results/matlab_search/<dataName>_k<k>.mat.
%
% Starting placements: the tail rule with p = 2, 8, 24; the status-update
% ("draft") placement; the best placement for k - 1 topped up to 4k units;
% for the corrected data, the course-data placement (Table 1); and, last,
% the placement found by the earlier Python prototype of this search.
if nargin < 2, ks = 1:6; end
projectDir = fileparts(mfilename('fullpath'));
addpath(genpath(fullfile(projectDir, 'matpower7.1')));
resDir = fullfile(projectDir, 'analysis', 'results');
outDir = fullfile(resDir, 'matlab_search');
if ~exist(outDir, 'dir'), mkdir(outDir); end

course = load(fullfile(projectDir, 'contingency_data6.mat'), 'samples', 'loadshed', 'success');
switch dataName
    case 'course'
        D = course;
        earlier = readmatrix(fullfile(resDir, 'final_plans.csv'));
    case 'corrected'
        D = corrected_contingency_data(course, resDir);
        earlier = readmatrix(fullfile(resDir, 'robust_plans.csv'));
        tableOne = readmatrix(fullfile(resDir, 'final_plans.csv'));
end
F = fast_attack_prepare(D, max(ks));
draft = load(fullfile(resDir, 'status_update_fast.mat'));     % make_status_update_plans
restarts = [100 100 100 100 10 6];

prev = [];
prevFile = fullfile(outDir, sprintf('%s_k%d.mat', dataName, min(ks) - 1));
if exist(prevFile, 'file')            % resume after an interrupted run
    P = load(prevFile); prev = P.R.bestPlan;
end
for k = ks
    fprintf('\n%s data, num_attack = %d\n', dataName, k);
    S = AttackScorer(D, k, F);
    starts = struct('name', {}, 'plan', {});
    for p = [2 8 24]
        starts(end + 1) = struct('name', sprintf('tail p=%d', p), 'plan', tail_rule_placement(course, k, p)); %#ok<AGROW>
    end
    starts(end + 1) = struct('name', 'draft (status update)', 'plan', draft.results(k).selectedPlan);
    if ~isempty(prev)
        starts(end + 1) = struct('name', sprintf('k=%d best + 4', k - 1), 'plan', topup_placement(course, k, prev, 8));
    end
    if strcmp(dataName, 'corrected')
        starts(end + 1) = struct('name', 'Table 1 placement', 'plan', tableOne(:, k));
    end
    starts(end + 1) = struct('name', 'earlier Python search', 'plan', earlier(:, k));
    R = search_defense(S, starts, restarts(k), 4320 + k);
    R.data = dataName;
    save(fullfile(outDir, sprintf('%s_k%d.mat', dataName, k)), 'R');
    prev = R.bestPlan;
end
end
