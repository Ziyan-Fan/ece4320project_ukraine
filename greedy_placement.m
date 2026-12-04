function placement = greedy_placement(incidence, risk, residual, budget, power)
% Adding a defense reduces the joint failure probability in each scenario
% containing that branch. Choose the largest reduction in pooled tail risk.
% (Moved unchanged from study_defense_placements.m.)
weights = (risk / max(risk)).^power;
placement = zeros(size(incidence, 2), 1);
for i = 1:budget
    [~, line] = max(incidence.' * weights);
    placement(line) = placement(line) + 1;
    weights(logical(incidence(:, line))) = ...
        weights(logical(incidence(:, line))) * residual^power;
end
end
