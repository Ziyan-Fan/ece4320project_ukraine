function make_figures()
% Figures 1, 2 and 4-6 of the report, from the MATLAB results
% (analyze_placements.m writes analysis/results/report_results.mat).
% Each figure is drawn at its printed
% width (6.5 in across both columns of the paper, 3.25 in for one column)
% and saved as a vector PDF for LaTeX and a PNG for the Markdown report.

projectDir = fileparts(mfilename('fullpath'));
addpath(genpath(fullfile(projectDir, 'matpower7.1')));
outDir = fullfile(projectDir, 'figures');
A = load(fullfile(projectDir, 'analysis', 'results', 'report_results.mat'));
G = gridData(projectDir);

% Figure 1: network map with line and bus numbers
fig = newFigure(6.5, 3.75);
ax = axes(fig, 'Position', [0 0 1 1]);
drawGrid(ax, G, [], true);
hold(ax, 'on');
h1 = scatter(ax, nan, nan, 30, G.orange, 's', 'filled');
h2 = scatter(ax, nan, nan, 30, G.gray, 'o', 'filled');
legend(ax, [h1 h2], {'Generator bus (area scales with capacity)', 'Load bus (area scales with demand)'}, ...
    'Location', 'southwest', 'Box', 'off', 'FontSize', 8);
save_figure(fig, fullfile(outDir, 'fig1_network'));

% Figures 2 and 6: placements for each attack budget
drawPlacements(G, A.plans.final, A.scores.final, fullfile(outDir, 'fig2_placements'));
drawPlacements(G, A.plans.robust, A.scores.robustCorrected, fullfile(outDir, 'fig6_robust_placements'));

% Figure 3: the outcome in which every line targeted against the k = 4
% placement fails (outcomes saved by verify_final_placements.m)
S = load(fullfile(projectDir, 'analysis', 'results', 'final_results.mat'));
r = S.results([S.results.numAttack] == 4);
drawOutcome(G, r.plan, r.outcomes, numel(r.outcomes.failures), fullfile(outDir, 'fig3_outcome_k4'));

% Figure 4: expected load shed vs attack budget, by method
% (line style and marker differ by series, so the plot also reads in grayscale)
fig = newFigure(3.25, 2.75);
ax = axes(fig); hold(ax, 'on');
K = 1:6;
series = {'No defense', A.table2.none, G.red, '-', 'o'; ...
          'Single-outage rule', A.table2.single, G.orange, '--', 's'; ...
          'Random spread', A.table2.random, G.yellow, ':', '^'; ...
          'Draft (tail rule)', A.table2.draft, G.purple, '-.', 'd'; ...
          'Recommended', A.table2.final, G.blue, '-', 'v'};
for s = 1:size(series, 1)
    plot(ax, K, 100 * series{s, 2}, 'LineStyle', series{s, 4}, 'Marker', series{s, 5}, ...
        'Color', series{s, 3}, 'LineWidth', 1.3, 'MarkerSize', 3.5, ...
        'MarkerFaceColor', series{s, 3}, 'MarkerEdgeColor', series{s, 3}, ...
        'DisplayName', series{s, 1});
end
styleAxes(ax, G);
xlim(ax, [0.7 6.3]); xticks(ax, K); ylim(ax, [0 40]);
xlabel(ax, 'Lines the attacker can target, k');
ylabel(ax, 'Expected load shed (%)');
legend(ax, 'Location', 'northoutside', 'NumColumns', 2, 'Box', 'off', 'FontSize', 7);
save_figure(fig, fullfile(outDir, 'fig4_methods'));

% Figure 5: one-unit move sensitivity of the recommended placements
fig = newFigure(3.25, 2.4);
ax = axes(fig); hold(ax, 'on');
stream = RandStream('mt19937ar', 'Seed', 0);
for k = K
    d = 100 * (A.oneMove{k}(:, 3) - A.scores.final(k));
    % light opaque dots (transparency does not survive vector export)
    scatter(ax, k + 0.5 * (rand(stream, numel(d), 1) - 0.5), d, 5, G.lightBlue, 'filled', ...
        'MarkerEdgeColor', 'none');
    plot(ax, k + [-0.32 0.32], median(d) * [1 1], 'Color', G.text, 'LineWidth', 1.6);
end
styleAxes(ax, G);
xlim(ax, [0.5 6.5]); xticks(ax, K);
xlabel(ax, 'Lines the attacker can target, k');
ylabel(ax, 'Increase over plan (pp)');
save_figure(fig, fullfile(outDir, 'fig5_sensitivity'));
fprintf('figures written to %s\n', outDir);
end

function drawPlacements(G, plans, scores, file)
fig = newFigure(6.5, 5.3);
t = tiledlayout(fig, 3, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
for k = 1:6
    ax = nexttile(t);
    drawGrid(ax, G, plans(:, k), false);
    title(ax, sprintf('(%c) k = %d, %d units: %.2f%%', 'a' + k - 1, k, 4 * k, 100 * scores(k)), ...
        'FontWeight', 'normal', 'FontSize', 8.5, 'Color', G.text, 'HorizontalAlignment', 'left', ...
        'Units', 'normalized', 'Position', [0 1.0 0]);
end
save_figure(fig, file);
end

function drawOutcome(G, plan, outcomes, index, file)
% Map of one attack outcome: the attacked lines are switched off and the
% course's runopf_with_islands gives the load served at each bus, exactly as
% in the course function displayOutcome. Buses that lose load are labeled.
define_constants;
mpc = ukraine;
failed = outcomes.failures{index};
mpc.branch(failed, BR_STATUS) = 0;
w = warning('off', 'all');
res = runopf_with_islands(mpc, mpoption('verbose', 0, 'out.all', 0));
warning(w);
assert(res.success, 'The OPF for this outcome did not converge.');
served = res.bus(:, PD); demand = G.pd;
shed = (sum(demand) - sum(served)) / sum(demand);
assert(abs(shed - outcomes.loadshed(index)) < 1e-6, 'Load shed differs from simulate_attack.');

fig = newFigure(6.5, 3.75);
ax = axes(fig, 'Position', [0 0 1 1]);
drawGrid(ax, G, plan, false);
for i = failed(:).'
    x = G.xy(G.branch(i, :), 1); y = G.xy(G.branch(i, :), 2);
    plot(ax, x, y, '--', 'Color', G.red, 'LineWidth', 2);
    if plan(i) > 0                 % keep the unit count visible on top
        m = mean([x y], 1);
        scatter(ax, m(1), m(2), 48, G.seq(min(3 + plan(i), 7), :), 'o', 'filled', ...
            'MarkerEdgeColor', 'w', 'LineWidth', 0.6);
        text(ax, m(1), m(2), sprintf('%d', plan(i)), 'FontSize', 6, 'FontWeight', 'bold', ...
            'Color', 'w', 'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle');
    end
end
lost = find(demand - served > 0.5);
% short bus tags on the map (offsets in degrees, chosen to clear the lines)
% and the served and total demand in a list in the empty lower right
place = containers.Map('KeyType', 'double', 'ValueType', 'any');
place(15) = {0.3, 0.25, 'left'};
place(18) = {-0.25, 0.3, 'right'};
place(20) = {-0.3, 0.1, 'right'};
place(30) = {0.3, 0.1, 'left'};
place(32) = {0.25, -0.3, 'left'};
rows = {};
for b = lost(:).'
    scatter(ax, G.xy(b, 1), G.xy(b, 2), 6 + demand(b) / 5, G.red, 'o', 'filled', ...
        'MarkerEdgeColor', 'w', 'LineWidth', 0.8);
    pos = {0.3, -0.2, 'left'};
    if isKey(place, b), pos = place(b); end
    text(ax, G.xy(b, 1) + pos{1}, G.xy(b, 2) + pos{2}, sprintf('B%d', b), 'FontSize', 7.5, ...
        'Color', G.red, 'FontWeight', 'bold', 'HorizontalAlignment', pos{3});
    rows{end + 1} = sprintf('B%d: %.0f of %.0f', b, max(0, round(served(b))), demand(b)); %#ok<AGROW>
end
% white panel so the coastline does not run through the list
rectangle(ax, 'Position', [36.15 45.0 2.45 1.7], 'FaceColor', 'w', 'EdgeColor', 'none');
text(ax, 36.3, 46.6, 'Load served (MW)', 'FontSize', 7.5, 'FontWeight', 'bold', ...
    'Color', G.text, 'VerticalAlignment', 'top', 'Interpreter', 'none');
text(ax, 36.3, 46.25, rows, 'FontSize', 7.5, 'Color', G.text, 'VerticalAlignment', 'top', ...
    'Interpreter', 'none');
h1 = plot(ax, nan, nan, '--', 'Color', G.red, 'LineWidth', 2.2);
h2 = plot(ax, nan, nan, '-', 'Color', G.seq(5, :), 'LineWidth', 3);
h3 = scatter(ax, nan, nan, 30, G.red, 'o', 'filled');
h4 = scatter(ax, nan, nan, 30, G.orange, 's', 'filled');
legend(ax, [h1 h2 h3 h4], {'Destroyed line', 'Defended line (number = units)', ...
    'Bus that loses load', 'Generator bus'}, ...
    'Location', 'southwest', 'Box', 'on', 'EdgeColor', 'w', 'Color', 'w', 'FontSize', 8);
save_figure(fig, file);
end

function G = gridData(projectDir)
define_constants;
mpc = ukraine;
G.branch = mpc.branch(:, [F_BUS T_BUS]);
G.pd = mpc.bus(:, PD);
G.gen = zeros(size(mpc.bus, 1), 1);
G.gen(mpc.gen(:, GEN_BUS)) = mpc.gen(:, PMAX);
G.xy = readmatrix(fullfile(projectDir, 'ukraine_coordinates.csv'));
B = load(fullfile(projectDir, 'borders', 'borderdata.mat'));
i = find(strcmp(B.places, 'Ukraine'));
G.lat = B.lat{i}; G.lon = B.lon{i};
G.text = [25 25 25] / 255; G.text2 = [102 102 102] / 255; G.grid = [228 228 228] / 255;
G.blue = hex('#257de0'); G.orange = hex('#f47230'); G.yellow = hex('#f2a600');
G.purple = hex('#6a4ce2'); G.red = hex('#ec4647'); G.gray = G.text2;
G.lightBlue = hex('#9dc8f7');
% Figure 1 label positions in crowded areas (offsets in degrees)
G.busLabel = containers.Map('KeyType', 'double', 'ValueType', 'any');
G.busLabel(1) = {-0.15, 0.05, 'right'};
G.busLabel(3) = {0, -0.32, 'center'};
G.busLabel(4) = {-0.1, 0.3, 'right'};
G.busLabel(5) = {0.15, -0.3, 'left'};
G.busLabel(6) = {0, 0.32, 'center'};
G.busLabel(8) = {-0.15, 0.15, 'right'};
G.busLabel(7) = {-0.15, 0, 'right'};
G.busLabel(21) = {-0.15, 0.05, 'right'};
G.busLabel(10) = {-0.12, -0.25, 'right'};
G.busLabel(19) = {0.22, -0.12, 'left'};
G.busLabel(22) = {-0.15, 0, 'right'};
G.busLabel(23) = {-0.12, 0.25, 'right'};
G.busLabel(26) = {0, 0.28, 'center'};
G.busLabel(27) = {0.2, -0.05, 'left'};
G.busLabel(32) = {0, -0.32, 'center'};
G.lineLabel = containers.Map('KeyType', 'double', 'ValueType', 'any');
G.lineLabel(7) = [-0.5 0.15];
G.lineLabel(8) = [0.3 0.35];
G.lineLabel(41) = [0.05 -0.4];
G.seq = [hex('#cce3fd'); hex('#9dc8f7'); hex('#6aabf1'); hex('#338ced'); hex('#2370cd'); ...
         hex('#1757ac'); hex('#0e3d7e')];
end

function drawGrid(ax, G, plan, labels)
hold(ax, 'on');
fill(ax, G.lon, G.lat, hex('#f3f6f0'), 'EdgeColor', hex('#9aa79a'), 'LineWidth', 0.8);
for i = 1:size(G.branch, 1)
    x = G.xy(G.branch(i, :), 1); y = G.xy(G.branch(i, :), 2);
    d = 0; if ~isempty(plan), d = plan(i); end
    if d > 0
        c = G.seq(min(3 + d, 7), :);
        plot(ax, x, y, '-', 'Color', c, 'LineWidth', 1.0 + 1.0 * d);
    else
        plot(ax, x, y, '-', 'Color', [140 140 140] / 255, 'LineWidth', 0.8);
    end
end
for b = 1:size(G.xy, 1)
    if G.gen(b) > 0
        scatter(ax, G.xy(b, 1), G.xy(b, 2), 8 + G.gen(b) / 8, G.orange, 's', 'filled', ...
            'MarkerEdgeColor', 'w', 'LineWidth', 0.8);
    else
        scatter(ax, G.xy(b, 1), G.xy(b, 2), 6 + G.pd(b) / 5, G.gray, 'o', 'filled', ...
            'MarkerEdgeColor', 'w', 'LineWidth', 0.8);
    end
    if labels
        % default: upper right; buses in crowded areas have their own place
        pos = {0.15, 0.18, 'left'};
        if isKey(G.busLabel, b), pos = G.busLabel(b); end
        text(ax, G.xy(b, 1) + pos{1}, G.xy(b, 2) + pos{2}, sprintf('B%d', b), 'FontSize', 6.5, ...
            'Color', G.text2, 'HorizontalAlignment', pos{3});
    end
end
for i = 1:size(G.branch, 1)
    m = mean(G.xy(G.branch(i, :), :), 1);
    if ~isempty(plan) && plan(i) > 0
        c = G.seq(min(3 + plan(i), 7), :);
        scatter(ax, m(1), m(2), 48, c, 'o', 'filled', 'MarkerEdgeColor', 'w', 'LineWidth', 0.6);
        text(ax, m(1), m(2), sprintf('%d', plan(i)), 'FontSize', 6, 'FontWeight', 'bold', ...
            'Color', 'w', 'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle');
    elseif labels
        if isKey(G.lineLabel, i)     % short lines: label moved off the line, with a leader
            d = G.lineLabel(i);
            plot(ax, [m(1) m(1) + d(1)], [m(2) m(2) + d(2)], '-', 'Color', [150 150 150] / 255, ...
                'LineWidth', 0.4);
            m = m + d;
        end
        text(ax, m(1), m(2), sprintf('%d', i), 'FontSize', 7, 'Color', G.text, ...
            'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', ...
            'BackgroundColor', 'w', 'EdgeColor', [187 187 187] / 255, 'Margin', 0.5, 'LineWidth', 0.5);
    end
end
daspect(ax, [1 cosd(48.5) 1]);
xlim(ax, [22 40.3]); ylim(ax, [44.3 52.5]);
axis(ax, 'off');
end

function styleAxes(ax, G)
set(ax, 'Box', 'off', 'FontSize', 8, 'XColor', G.text2, 'YColor', G.text2, 'TickDir', 'out', ...
    'YGrid', 'on', 'GridColor', G.grid, 'GridAlpha', 1, 'LineWidth', 0.6);
ax.XLabel.FontSize = 8; ax.YLabel.FontSize = 8;
ax.XLabel.Color = G.text; ax.YLabel.Color = G.text;
end

function fig = newFigure(w, h)
fig = figure('Visible', 'off', 'Units', 'inches', 'Position', [0 0 w h], 'Color', 'w');
theme(fig, 'light');
set(fig, 'DefaultAxesFontName', 'Helvetica', 'DefaultTextFontName', 'Helvetica');
end

function save_figure(fig, file)
% vector PDF for the LaTeX paper, PNG for the Markdown report
exportgraphics(fig, [file '.pdf'], 'ContentType', 'vector', 'BackgroundColor', 'white');
exportgraphics(fig, [file '.png'], 'Resolution', 300, 'BackgroundColor', 'white');
close(fig);
end

function c = hex(s)
c = sscanf(s(2:end), '%2x%2x%2x').' / 255;
end
