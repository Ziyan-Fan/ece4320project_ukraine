function plan = tail_rule_placement(data, k, power, budget)
% Multi-line tail rule of the status update (study_defense_placements.m):
% take the 500 most damaging converged contingencies of each size up to k,
% weight each by its load shed times the probability that all its lines
% fail, and add units one at a time to the line that most reduces the sum
% of the weights raised to the given power. power = 1 with only one-line
% contingencies gives the single-outage rule (see single_outage_placement).
if nargin < 4, budget = 4 * k; end
[incidence, risk] = tail_scenarios(data, k, false);
opts = setParameters;
plan = greedy_placement(incidence, risk, 1 - opts.defend, budget, power);
end
