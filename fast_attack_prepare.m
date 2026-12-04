function F = fast_attack_prepare(contingencyData, numAttack)
% Subset table for fast_attack: for every target set of each size m, the
% data columns of all its 2^m - 1 non-empty outcomes. It depends only on
% contingencyData.samples, so it can be reused for corrected data.
%
% F.cols{m}:  data columns of the target sets with m lines (data order)
% F.lines{m}: their lines, one row per set, in increasing order
% F.sub{m}:   column b of row r is the data column of the outcome in which
%             exactly the lines j with bit (j-1) of b set fail

samples = contingencyData.samples;
nLines = size(samples, 1);
sz = full(sum(samples, 1)).';
assert(issorted(sz), 'fast_attack assumes the data are ordered by outage size.');

F.cols = cell(1, numAttack); F.lines = F.cols; F.sub = F.cols;
keyCols = []; keys = [];
for m = 1:numAttack
    cols = find(sz == m);
    [r, ~] = find(samples(:, cols));
    lines = reshape(r, m, []).';
    F.cols{m} = cols;
    F.lines{m} = lines;
    keyCols = [keyCols; cols]; %#ok<AGROW>
    keys = [keys; sum(2 .^ (lines - 1), 2)]; %#ok<AGROW>
end
assert(nLines <= 52, 'keys must be exact in double precision');
[keys, order] = sort(keys);
keyCols = keyCols(order);
assert(all(diff(keys) > 0), 'duplicate target sets in the data');

for m = 1:numAttack
    B = double(dec2bin(1:2^m - 1, m) == '1');
    B = fliplr(B);                          % column j = bit (j-1)
    W = 2 .^ (F.lines{m} - 1);
    n = size(W, 1);
    sub = zeros(n, 2^m - 1, 'uint32');
    chunk = 250000;
    for a = 1:chunk:n
        idx = a:min(n, a + chunk - 1);
        sk = W(idx, :) * B.';
        [found, loc] = ismember(sk, keys);
        assert(all(found(:)), 'an outcome of some target set is missing from the data');
        sub(idx, :) = uint32(keyCols(loc));
    end
    F.sub{m} = sub;
end
end
