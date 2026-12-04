function [best, plans, E] = prove_k1_optimal()
% Exhaustive check that no placement of 4 units beats our num_attack = 1
% plan. With one attack, the simulator's attacker simply picks the line with
% the largest 0.8*0.67^d * loadshed(line), so every placement of 4 units on
% 41 lines (135,751 of them) can be scored directly from the data.
projectDir = fileparts(mfilename('fullpath'));
D = load(fullfile(projectDir, 'contingency_data6.mat'), 'samples', 'loadshed', 'success');
opts = setParameters;
one = find(sum(D.samples, 1) == 1);
[line, ~] = find(D.samples(:, one));
L1 = zeros(41, 1);
L1(line) = D.loadshed(one) .* D.success(one);
p = @(d) (1 - opts.miss) * (1 - opts.defend) .^ d;
% enumerate multisets of 4 lines (stars and bars)
C = nchoosek(1:44, 4) - (0:3);           % sorted 4-line multisets
E = zeros(size(C, 1), 1);
for i = 1:size(C, 1)
    d = accumarray(C(i, :).', 1, [41 1]);
    E(i) = max(p(d) .* L1);
end
best = min(E);
idx = find(abs(E - best) < 1e-12);
plans = arrayfun(@(i) accumarray(C(i, :).', 1, [41 1]), idx, 'UniformOutput', false);
fprintf('%d placements checked; minimum expected load shed %.4f%%, reached by %d placement(s)\n', ...
    size(C, 1), 100 * best, numel(idx));
for j = 1:numel(plans)
    d = plans{j}; f = find(d);
    fprintf('  '); fprintf('line %d x%d  ', [f.'; d(f).']); fprintf('\n');
end
fprintf('second-best value %.4f%%\n', 100 * min(E(E > best + 1e-12)));
end
