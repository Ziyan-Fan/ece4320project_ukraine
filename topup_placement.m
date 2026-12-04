function plan = topup_placement(data, k, base, power)
% Add units to the placement base, by the multi-line tail rule with the
% given power, until it has 4*k units: used to start the search for k from
% the best placement found for k - 1.
[incidence, risk] = tail_scenarios(data, k, false);
opts = setParameters;
residual = 1 - opts.defend;
weights = (risk / max(risk)) .^ power .* residual .^ (power * (incidence * base(:)));
plan = base(:);
while sum(plan) < 4 * k
    [~, line] = max(incidence.' * weights);
    plan(line) = plan(line) + 1;
    hit = logical(incidence(:, line));
    weights(hit) = weights(hit) * residual ^ power;
end
end
