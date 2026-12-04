function results = verify_final_placements(attackBudgets, plansFile)
% Score the recommended defense placements with the course simulator.
% The placements are read from analysis/results/final_plans.csv, a 41-by-6
% matrix whose column k is the recommended plan for num_attack = k. The
% function checks the budget rule (at most 4*num_attack units), prints the
% expected load shed and targeted lines, saves the results, and exports
% the course map of the all-fail outcome for num_attack = 4.
%
% Example: results = verify_final_placements;        % budgets 1 to 6
%          results = verify_final_placements(1:5);   % skip the slow case
%          results = verify_final_placements(1:6, 'robust_plans.csv');
% plansFile: another plan file in analysis/results (the results are then
% saved as <name>_results.mat and no figure is exported).
if nargin == 0 || isempty(attackBudgets)
    attackBudgets = 1:6;
end
if nargin < 2
    plansFile = 'final_plans.csv';
end
isMain = strcmp(plansFile, 'final_plans.csv');

projectDir = fileparts(mfilename('fullpath'));
originalDir = pwd;
originalPath = path;
restoreDir = onCleanup(@() cd(originalDir));
restorePath = onCleanup(@() path(originalPath));
cd(projectDir);
addpath(genpath(fullfile(projectDir, 'matpower7.1')));
addpath(fullfile(projectDir, 'borders'));

plans = readmatrix(fullfile(projectDir, 'analysis', 'results', plansFile));
assert(isequal(size(plans), [41 6]), 'The plan file must be 41-by-6.');
assert(all(plans(:) >= 0) && all(plans(:) == round(plans(:))));

results = struct([]);
for i = 1:numel(attackBudgets)
    k = attackBudgets(i);
    plan = plans(:, k);
    assert(sum(plan) <= 4 * k, 'Plan for num_attack = %d exceeds the budget.', k);
    timer = tic;
    [shed, targets, outcomes] = simulate_attack(plan, k, false);
    seconds = toc(timer);
    noDefense = simulate_attack(zeros(41, 1), k, false);
    assert(abs(sum(outcomes.probability) - 1) < 1e-12);
    assert(abs(outcomes.probability.' * outcomes.loadshed - shed) < 1e-12);

    defended = find(plan);
    fprintf('\nnum_attack = %d, %d of %d units used\n', k, sum(plan), 4 * k);
    fprintf('  No defense:            %8.4f%%\n', 100 * noDefense);
    fprintf('  Recommended placement: %8.4f%%  (%.1f s)\n', 100 * shed, seconds);
    fprintf('  Branch rows x units:  ');
    fprintf(' %dx%d', [defended.'; plan(defended).']);
    fprintf('\n  Attacker targets:     ');
    fprintf(' %d', targets);
    fprintf('\n');

    results(i).numAttack = k;
    results(i).plan = plan;
    results(i).expectedLoadShed = shed;
    results(i).noDefenseLoadShed = noDefense;
    results(i).targetedLines = targets;
    results(i).outcomes = outcomes;
    results(i).seconds = seconds;
end
if isMain
    save(fullfile(projectDir, 'analysis', 'results', 'final_results.mat'), 'results');
else
    [~, name] = fileparts(plansFile);
    save(fullfile(projectDir, 'analysis', 'results', [name '_results.mat']), 'results');
    return
end

% Course map of the outcome in which every targeted line fails (k = 4)
showIndex = find([results.numAttack] == 4, 1);
if ~isempty(showIndex)
    r = results(showIndex);
    set(0, 'DefaultFigureVisible', 'off');
    set(0, 'DefaultFigurePosition', [0 0 1500 1000]);
    evalc('displayOutcome(r.plan, r.outcomes, numel(r.outcomes.failures))');
    theme(gcf, 'light');   % MATLAB may follow a dark desktop theme
    if ~exist(fullfile(projectDir, 'figures'), 'dir')
        mkdir(fullfile(projectDir, 'figures'));
    end
    exportgraphics(gcf, fullfile(projectDir, 'figures', 'fig3_outcome_k4.png'), ...
        'Resolution', 150);
    close(gcf);
end
end
