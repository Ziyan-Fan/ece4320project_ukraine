function D = corrected_contingency_data(D, resDir)
% Corrected contingency data ("solved" in rescore_with_resolved.m): cases
% that converged with other MIPS settings get their load shed, cases that
% solve only with generator reactive limits relaxed get that load shed,
% and cases that never solve keep zero, as in the course data. The
% re-solved cases are read from analysis/results/resolved/*.csv
% (resolve_failed_cases.m).
if nargin < 2
    resDir = fullfile(fileparts(mfilename('fullpath')), 'analysis', 'results');
end
files = dir(fullfile(resDir, 'resolved', '*.csv'));
R = [];
for f = 1:numel(files)
    R = [R; readmatrix(fullfile(files(f).folder, files(f).name))]; %#ok<AGROW>
end
col = R(:, 1); conv = R(:, 2) == 1; q = ~conv & R(:, 6) == 1;
assert(~any(D.success(col)), 're-solved cases must be non-converged in the course data');
assert(numel(unique(col)) == numel(col), 'a case was re-solved twice');
D.loadshed(col(conv)) = R(conv, 3); D.success(col(conv)) = true;
D.loadshed(col(q)) = R(q, 7); D.success(col(q)) = true;
D.resolved = R;
end
