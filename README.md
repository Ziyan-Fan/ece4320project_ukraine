# ECE 4320 Defend Ukraine: Task 1, Best Defense Locations

Ziyan Fan and Sawyer Faulkner. All analysis runs in MATLAB R2025a; Python is
used only to turn the Markdown report into PDF.

## Report

| File | What it is |
|---|---|
| `option1_final_report.md` | Final report (source) |
| `ECE4320_Final_Report_Fan_Faulkner.pdf` | Final report, built with `python3 analysis/build_report.py` |
| `ECE4320_Final_Report_Fan_Faulkner.tex` | ACL-format paper. Generated once by `analysis/build_tex.py`, now edited by hand (the script will not overwrite it); compile with pdfLaTeX + BibTeX. Uses the vector figures `figures/*.pdf` |
| `references.bib`, `acl.sty`, `acl_natbib.bst` | Bibliography and the official ACL style files ([acl-org/acl-style-files](https://github.com/acl-org/acl-style-files)) used by the `.tex` |
| `option1_status_update.md` | Earlier status update |
| `figures/` | Report figures (`.pdf` vector for LaTeX, `.png` for the Markdown PDF), all drawn by `make_figures.m` |

## Course files (unchanged)

`simulate_attack.m`, `setParameters.m`, `ukraine.m`, `ukraine_coordinates.csv`,
`contingency_data6.mat`, `displayOutcome.m`, `runopf_with_islands.m`, the
examples (`demo.m`, `defend_example.m`, `full_example.m`,
`runopf_with_islands_example.m`), `matpower7.1/`, `borders/`, and the project
handout `ECE 4320 Ukraine Project.pdf`.

## Our MATLAB code

| Step | Files |
|---|---|
| Fast exact scoring | `fast_attack.m`, `fast_attack_prepare.m`, `AttackScorer.m`; checked against `simulate_attack` by `verify_with_fast_attack.m` |
| Starting rules | `study_defense_placements.m` (status update), `tail_rule_placement.m`, `single_outage_placement.m`, `topup_placement.m`, `greedy_placement.m`, `tail_scenarios.m` |
| Search | `search_defense.m`, driven by `run_matlab_search.m` |
| Proof for one attacked line | `prove_k1_optimal.m` |
| Official scoring | `verify_final_placements.m` (course `simulate_attack`) |
| Non-converged cases | `resolve_failed_cases.m` (re-solve with MATPOWER), `corrected_contingency_data.m`, `list_failed_cases.m`, `simulate_attack_with_data.m`, `rescore_with_resolved.m` |
| Tables and figures | `analyze_placements.m`, `make_figures.m` |

## Reproducing the results

```matlab
results = study_defense_placements(1:6, 'fast');           % status-update rules
save('analysis/results/status_update_fast.mat', 'results');
run_matlab_search('course', 1:6);                          % Table 1 placements
run_matlab_search('corrected', 1:6);                       % data-robust placements (Table 6)
A = analyze_placements;                                    % all tables
make_figures;                                              % Figures 1-6
results = verify_final_placements;                         % official scores
T = verify_with_fast_attack;                               % fast scoring vs course code
```

Re-solving the non-converged cases (several hours) uses
`resolve_failed_cases(c, n, [], false, listName)` for each case list
`analysis/results/failed_cases*.csv`; its output is in
`analysis/results/resolved/`.

## Results folder (`analysis/results/`)

| File | Contents |
|---|---|
| `final_plans.csv`, `robust_plans.csv` | Placements (41 lines x 6 attack sizes) |
| `matlab_search/` | Search results and logs for each attack size and data set |
| `report_results.mat` | Every number in the report tables |
| `final_results.mat`, `robust_plans_results.mat`, `verify*_log.txt` | Official `simulate_attack` runs |
| `failed_cases*.csv`, `resolved/` | Re-solved non-converged cases |
| `resolved_scores_*.mat`, `rescore_both_log.txt` | `simulate_attack_with_data` re-scores |
| `fast_attack_check.mat`, `fast_attack_check_log.txt` | Fast scoring vs course code (75 of 75 match) |
| `status_update_fast.mat` | Status-update rules for 1-6 lines |
