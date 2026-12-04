function make_figures()
% Figures 1, 2 and 4-6 of the report, from the MATLAB results
% (analyze_placements.m writes analysis/results/report_results.mat).
% Figure 3 is exported by verify_final_placements.m.

projectDir = fileparts(mfilename('fullpath'));
addpath(genpath(fullfile(projectDir, 'matpower7.1')));
outDir = fullfile(projectDir, 'figures');
A = load(fullfile(projectDir, 'analysis', 'results', 'report_results.mat'));
G = gridData(projectDir);

% Figure 1: network map with line and bus numbers
fig = newFigure(7.5, 4.6);
ax = axes(fig, 'Position', [0 0 1 1]);
drawGrid(ax, G, [], true);
hold(ax, 'on');
h1 = scatter(ax, nan, nan, 40, G.orange, 's', 'filled');
h2 = scatter(ax, nan, nan, 40, G.gray, 'o', 'filled');
legend(ax, [h1 h2], {'Generator bus (area scales with capacity)', 'Load bus (area scales with demand)'}, ...
    'Location', 'southwest', 'Box', 'off', 'FontSize', 8);
save_png(fig, fullfile(outDir, 'fig1_network.png'));

% Figures 2 and 6: placements for each attack budget
drawPlacements(G, A.plans.final, A.scores.final, fullfile(outDir, 'fig2_placements.png'));
drawPlacements(G, A.plans.robust, A.scores.robustCorrected, fullfile(outDir, 'fig6_robust_placements.png'));

% Figure 4: expected load shed vs attack budget, by method
fig = newFigure(6.8, 3.6);
ax = axes(fig); hold(ax, 'on');
K = 1:6;
series = {'No defense', A.table2.none, G.red; ...
          'Single-outage rule', A.table2.single, G.orange; ...
          'Random spread', A.table2.random, G.yellow; ...
          'Draft (tail rule)', A.table2.draft, G.purple; ...
          'Recommended (Table 1)', A.table2.final, G.blue};
for s = 1:size(series, 1)
    plot(ax, K, 100 * series{s, 2}, '-o', 'Color', series{s, 3}, 'LineWidth', 2, ...
        'MarkerSize', 5, 'MarkerFaceColor', series{s, 3}, 'MarkerEdgeColor', 'w', ...
        'DisplayName', series{s, 1});
end
styleAxes(ax, G);
xlim(ax, [0.8 6.2]); xticks(ax, K); ylim(ax, [0 40]);
xlabel(ax, 'Lines the attacker can target (num\_attack)');
ylabel(ax, 'Expected load shed (% of demand)');
legend(ax, 'Location', 'northwest', 'Box', 'off', 'FontSize', 8);
save_png(fig, fullfile(outDir, 'fig4_methods.png'));

% Figure 5: one-unit move sensitivity of the recommended placements
fig = newFigure(6.8, 3.3);
ax = axes(fig); hold(ax, 'on');
stream = RandStream('mt19937ar', 'Seed', 0);
for k = K
    d = 100 * (A.oneMove{k}(:, 3) - A.scores.final(k));
    scatter(ax, k + 0.5 * (rand(stream, numel(d), 1) - 0.5), d, 8, G.blue, 'filled', ...
        'MarkerFaceAlpha', 0.35, 'MarkerEdgeColor', 'none');
    plot(ax, k + [-0.3 0.3], median(d) * [1 1], 'Color', G.text, 'LineWidth', 2);
end
styleAxes(ax, G);
xlim(ax, [0.5 6.5]); xticks(ax, K);
xlabel(ax, 'Lines the attacker can target (num\_attack)');
ylabel(ax, {'Increase over selected plan', '(percentage points)'});
save_png(fig, fullfile(outDir, 'fig5_sensitivity.png'));
fprintf('figures written to %s\n', outDir);
end

function drawPlacements(G, plans, scores, file)
fig = newFigure(7.5, 7.6);
t = tiledlayout(fig, 3, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
for k = 1:6
    ax = nexttile(t);
    drawGrid(ax, G, plans(:, k), false);
    s = ''; if k > 1, s = 's'; end
    title(ax, sprintf('%d target%s, %d units: %.2f%%', k, s, 4 * k, 100 * scores(k)), ...
        'FontWeight', 'normal', 'FontSize', 10, 'Color', G.text, 'HorizontalAlignment', 'left', ...
        'Units', 'normalized', 'Position', [0 1.0 0]);
end
save_png(fig, file);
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
        plot(ax, x, y, '-', 'Color', c, 'LineWidth', 1.2 + 1.3 * d);
    else
        plot(ax, x, y, '-', 'Color', [140 140 140] / 255, 'LineWidth', 0.8);
    end
end
for b = 1:size(G.xy, 1)
    if G.gen(b) > 0
        scatter(ax, G.xy(b, 1), G.xy(b, 2), 12 + G.gen(b) / 6, G.orange, 's', 'filled', ...
            'MarkerEdgeColor', 'w', 'LineWidth', 0.8);
    else
        scatter(ax, G.xy(b, 1), G.xy(b, 2), 10 + G.pd(b) / 4, G.gray, 'o', 'filled', ...
            'MarkerEdgeColor', 'w', 'LineWidth', 0.8);
    end
    if labels
        text(ax, G.xy(b, 1) + 0.15, G.xy(b, 2) + 0.15, sprintf('B%d', b), 'FontSize', 6, 'Color', G.text2);
    end
end
for i = 1:size(G.branch, 1)
    m = mean(G.xy(G.branch(i, :), :), 1);
    if ~isempty(plan) && plan(i) > 0
        c = G.seq(min(3 + plan(i), 7), :);
        scatter(ax, m(1), m(2), 70, c, 'o', 'filled', 'MarkerEdgeColor', 'w', 'LineWidth', 0.8);
        text(ax, m(1), m(2), sprintf('%d', plan(i)), 'FontSize', 7, 'FontWeight', 'bold', ...
            'Color', 'w', 'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle');
    elseif labels
        text(ax, m(1), m(2), sprintf('%d', i), 'FontSize', 6.5, 'Color', G.text, ...
            'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', ...
            'BackgroundColor', 'w', 'EdgeColor', [187 187 187] / 255, 'Margin', 0.5, 'LineWidth', 0.5);
    end
end
daspect(ax, [1 cosd(48.5) 1]);
xlim(ax, [22 40.3]); ylim(ax, [44.3 52.5]);
axis(ax, 'off');
end

function styleAxes(ax, G)
set(ax, 'Box', 'off', 'FontSize', 9, 'XColor', G.text2, 'YColor', G.text2, 'TickDir', 'out', ...
    'YGrid', 'on', 'GridColor', G.grid, 'GridAlpha', 1, 'LineWidth', 0.6);
ax.XLabel.Color = G.text; ax.YLabel.Color = G.text;
end

function fig = newFigure(w, h)
fig = figure('Visible', 'off', 'Units', 'inches', 'Position', [0 0 w h], 'Color', 'w');
theme(fig, 'light');
set(fig, 'DefaultAxesFontName', 'Helvetica', 'DefaultTextFontName', 'Helvetica');
end

function save_png(fig, file)
exportgraphics(fig, file, 'Resolution', 200, 'BackgroundColor', 'white');
close(fig);
end

function c = hex(s)
c = sscanf(s(2:end), '%2x%2x%2x').' / 255;
end
