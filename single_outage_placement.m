function plan = single_outage_placement(data, k, budget)
% Single-outage rule of the status update: each unit goes to the line with
% the largest remaining expected loss from a one-line attack.
if nargin < 3, budget = 4 * k; end
[incidence, risk] = tail_scenarios(data, k, true);
opts = setParameters;
plan = greedy_placement(incidence, risk, 1 - opts.defend, budget, 1);
end
