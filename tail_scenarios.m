function [incidence, risk] = tail_scenarios(data, k, singlesOnly)
% Scenarios used by the status-update rules: the 500 most damaging
% converged contingencies of each size up to k (one row each), and their
% risk = load shed x probability that all their lines fail undefended.
outageCount = full(sum(data.samples, 1)).';
opts = setParameters;
eligible = [];
for m = 1:k
    valid = find(outageCount == m & data.success(:) & data.loadshed(:) > 0);
    [~, rank] = maxk(data.loadshed(valid), min(500, numel(valid)));
    eligible = [eligible; valid(rank)]; %#ok<AGROW>
end
if singlesOnly
    eligible = eligible(outageCount(eligible) == 1);
end
incidence = double(data.samples(:, eligible).');
risk = data.loadshed(eligible) .* (1 - opts.miss) .^ outageCount(eligible);
end
