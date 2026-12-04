function [expectedLoadShed, targetedLines] = fast_attack(contingencyData, defenseLocations, numAttack, F)
% Vectorized version of the course's simulate_attack, for checking results
% with num_attack = 6 in minutes instead of hours.
%
% It applies the same rules as simulate_attack: non-converged cases count
% as zero load shed, target sets with more than numAttack lines are
% removed, and target sets are visited in data order, skipping any set
% whose all-fail load shed is no larger than the best expected load shed
% found so far. The difference is only in speed: the expected load shed of
% every target set is computed at once, with all subset lookups done by
% one sorted search instead of one linear scan per outcome.
%
% contingencyData: struct with samples, loadshed and success, as in
%   contingency_data6.mat (or corrected data, see rescore_with_resolved.m)
% F (optional): precomputed subset table from fast_attack_prepare, reused
%   when the same data are scored many times
%
% Check: verify_with_fast_attack.m compares it with simulate_attack.

if nargin < 4 || isempty(F)
    F = fast_attack_prepare(contingencyData, numAttack);
end
loadshed = contingencyData.loadshed(:);
loadshed(~contingencyData.success(:)) = 0;
miss = 0.2; defend = 0.33;               % as in setParameters
p = (1 - miss) * (1 - defend) .^ defenseLocations(:);

best = 0; bestCol = 0;
for m = 1:numAttack
    cols = F.cols{m};
    if isempty(cols), continue; end
    Lfull = loadshed(cols);
    rows = find(Lfull > best);           % only these can ever be visited
    if isempty(rows), continue; end
    % probability of each outcome (bit j set = j-th targeted line fails)
    pl = p(F.lines{m}(rows, :));
    if m == 1, pl = pl(:); end
    P = ones(numel(rows), 1);
    for j = 1:m
        P = [P .* (1 - pl(:, j)), P .* pl(:, j)]; %#ok<AGROW>
    end
    % same bit order as the subset table: column b+1 holds outcome b
    E = sum(P(:, 2:end) .* loadshed(F.sub{m}(rows, :)), 2);
    % visit in data order
    Lr = Lfull(rows);
    cur = 1;
    while true
        i = find(Lr(cur:end) > best & E(cur:end) > best, 1);
        if isempty(i), break; end
        i = cur + i - 1;
        best = E(i); bestCol = cols(rows(i)); cur = i + 1;
    end
end
expectedLoadShed = best;
if bestCol > 0
    targetedLines = find(contingencyData.samples(:, bestCol));
else
    targetedLines = zeros(0, 1);
end
end
