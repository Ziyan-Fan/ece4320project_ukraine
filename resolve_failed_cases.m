function T = resolve_failed_cases(chunk, nChunks, maxCases, checkDefault, listName)
% Re-solve contingencies for which the course's AC OPF did not converge.
%
% The course data (contingency_data6.mat) set the load shed of every
% non-converged contingency to zero. This function re-solves the cases
% listed in analysis/results/failed_cases.csv (made by
% analysis/failed_cases.py: the failed cases that could change the scores
% of our recommended placements, most important first) with the same
% island-aware AC OPF (runopf_with_islands), but with other MIPS settings
% and starting points:
%   1. MIPS with step-size control, up to 500 iterations
%   2. MIPS started from the base-case (no outage) OPF solution
%   3. both of the above
% The model itself (network, limits, load shedding) is unchanged.
%
% Many cases fail for a physical reason: the outage creates an island whose
% line charging produces more reactive power than its generators can
% absorb, so no operating point satisfies the voltage limits. For cases
% that still fail, two bounding estimates are recorded:
%   qrelax:   load shed with generator reactive limits removed (as if
%             enough reactive compensation were available)
%   blackout: load shed if every island without a solution blacks out
%             (what runopf_with_islands computes before the course data
%             discard it)
%
% chunk, nChunks: this process handles cases chunk, chunk+nChunks, ...
%   so several MATLAB processes can share the work (default 1, 1).
% maxCases: stop after this many cases of this chunk (default all).
% checkDefault: also re-run the default settings first, to confirm the
%   case still fails as in the course data (default false).
% listName: the case list analysis/results/<listName>.csv (default
%   'failed_cases'). Other lists are made by analysis/corrected_data.py.
%
% Results go to analysis/results/resolved/resolved_<chunk>.csv (for another
% list, resolved/<listName>_<chunk>.csv) with
% columns col, success, loadshed (fraction of total demand), attempt
% (0 = default settings, 1-3 as above, -1 = none converged), blackout,
% qrelax_success, qrelax, seconds.
% The file is written every 100 cases, and a rerun resumes where it stopped.

if nargin < 1, chunk = 1; end
if nargin < 2, nChunks = 1; end
if nargin < 3 || isempty(maxCases), maxCases = inf; end
if nargin < 4, checkDefault = false; end
if nargin < 5, listName = 'failed_cases'; end

projectDir = fileparts(mfilename('fullpath'));
addpath(genpath(fullfile(projectDir, 'matpower7.1')));
define_constants;
warning('off', 'all');

list = readtable(fullfile(projectDir, 'analysis', 'results', [listName '.csv']));
mine = chunk:nChunks:height(list);
mine = mine(1:min(numel(mine), maxCases));
outDir = fullfile(projectDir, 'analysis', 'results', 'resolved');
if ~exist(outDir, 'dir'), mkdir(outDir); end
if strcmp(listName, 'failed_cases')
    outFile = fullfile(outDir, sprintf('resolved_%d.csv', chunk));
else
    outFile = fullfile(outDir, sprintf('%s_%d.csv', listName, chunk));
end

% resume
done = zeros(0, 8);
if exist(outFile, 'file')
    done = readmatrix(outFile);
    if isempty(done), done = zeros(0, 8); end
end
results = [done; nan(numel(mine) - size(done, 1), 8)];

mpc0 = ukraine;
PdTotal = sum(mpc0.bus(:, PD));

% base-case OPF solution, used as a starting point
base = runopf_with_islands(mpc0, mpoption);
assert(base.success == 1);
warm = mpc0;
warm.bus(:, [VM VA]) = base.bus(:, [VM VA]);
warm.gen(:, [PG QG VG]) = base.gen(:, [PG QG VG]);

opt0 = mpoption;
opt1 = mpoption(opt0, 'mips.step_control', 1, 'mips.max_it', 500);
opt2 = mpoption(opt0, 'opf.start', 2, 'mips.max_it', 500);
opt3 = mpoption(opt1, 'opf.start', 2);
attempts = {{mpc0, opt1}, {warm, opt2}, {warm, opt3}};
relaxed = mpc0;
relaxed.gen(:, QMIN) = -1e4;
relaxed.gen(:, QMAX) = 1e4;
if checkDefault
    attempts = [{{mpc0, opt0}}, attempts];
end
firstAttempt = 1 - checkDefault;

fprintf('chunk %d of %d: %d cases, %d already done\n', chunk, nChunks, numel(mine), size(done, 1));
t0 = tic;
for n = size(done, 1) + 1:numel(mine)
    row = list(mine(n), :);
    lines = [row.l1 row.l2 row.l3 row.l4 row.l5 row.l6];
    lines = lines(lines > 0);
    t = tic;
    res = [row.col, 0, 0, -1, nan, 0, nan, 0];
    blackout = [];
    for a = 1:numel(attempts)
        mpc = attempts{a}{1};
        mpc.branch(lines, BR_STATUS) = 0;
        try
            sol = runopf_with_islands(mpc, attempts{a}{2});
        catch
            continue
        end
        if sol.success
            res(2:4) = [1, sol.loadshed / PdTotal, a - 1 + firstAttempt];
            break
        end
        blackout(end + 1) = sol.loadshed / PdTotal; %#ok<AGROW>
    end
    if res(2) == 1
        res([5 7]) = res(3);   % converged: all estimates agree
        res(6) = 1;
    else
        res(5) = min(blackout);
        mpc = relaxed;
        mpc.branch(lines, BR_STATUS) = 0;
        try
            sol = runopf_with_islands(mpc, opt1);
            res(6:7) = [sol.success, sol.loadshed / PdTotal];
        catch
        end
    end
    res(8) = toc(t);
    results(n, :) = res;
    if mod(n, 100) == 0 || n == numel(mine)
        writematrix(results(1:n, :), outFile);
        fprintf('  %d/%d done, %.0f s elapsed, %.2f s per case, %d converged\n', ...
            n, numel(mine), toc(t0), toc(t0) / (n - size(done, 1)), sum(results(1:n, 2) == 1));
    end
end
T = array2table(results, 'VariableNames', {'col', 'success', 'loadshed', 'attempt', ...
    'blackout', 'qrelax_success', 'qrelax', 'seconds'});
end
