function cols = list_failed_cases(D, plan, numAttack, F)
% Non-converged contingencies that could still change the score of a
% placement on the corrected data D (corrected_contingency_data.m).
%
% A case is listed when it is non-converged in the course data, has not
% been re-solved yet (D.resolved), and is the all-fail outcome of a
% numAttack-line target set whose expected load shed would exceed the
% placement's score if the case had the worst converged load shed of its
% size. Smaller cases are listed by the same rule applied to their own
% target sets. With every case of at most five lines re-solved, only
% six-line cases can be listed.
%
% Returns the data columns of the listed cases (empty when the score
% cannot change). Their lines can be written to a case list for
% resolve_failed_cases.m.

if nargin < 4 || isempty(F)
    F = fast_attack_prepare(D, numAttack);
end
score = fast_attack(D, plan, numAttack, F);
done = false(size(D.loadshed));
done(D.resolved(:, 1)) = true;
open = ~D.success(:) & ~done;            % failed and not re-solved

L = D.loadshed(:); L(~D.success(:)) = 0;
p = (1 - 0.2) * (1 - 0.33) .^ plan(:);
cols = [];
for m = 1:numAttack
    c = F.cols{m};
    r = find(open(c));                   % target sets whose all-fail case is open
    if isempty(r), continue; end
    U = max(L(c(D.success(c))));         % worst converged load shed of size m
    Lsub = L(F.sub{m}(r, :));
    Lsub(:, end) = U;                    % all-fail outcome = this case
    pl = p(F.lines{m}(r, :));
    if m == 1, pl = pl(:); end
    P = ones(numel(r), 1);
    for j = 1:m
        P = [P .* (1 - pl(:, j)), P .* pl(:, j)]; %#ok<AGROW>
    end
    E = sum(P(:, 2:end) .* Lsub, 2);
    cols = [cols; c(r(E > score))]; %#ok<AGROW>
end
fprintf('score %.4f%%: %d non-converged cases not yet re-solved could change it\n', ...
    100 * score, numel(cols));
end
