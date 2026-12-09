# ECE 4320 Defend Ukraine: Task 1, Best Defense Locations

Ziyan Fan and Sawyer Faulkner. The recorded searches and all
scoring ran in MATLAB R2025a. Some of the starting plans came from an earlier
exploratory Python prototype of the search (the "earlier Python search" starts
in `run_matlab_search.m` and its logs); the prototype is not in this
repository. Python is otherwise used only to turn the Markdown report into PDF.

## Report

| File | What it is |
|---|---|
| `ECE4320_Final_Report_Fan_Faulkner.pdf` | **Standard final report** (the main deliverable) |
| `option1_final_report.md` | Source of the standard report |
| `ECE4320_Final_Report_Fan_Faulkner_ACL.pdf` | Alternate version of the report in ACL conference format |
| `ECE4320_Final_Report_Fan_Faulkner.tex` | Source of the ACL version, edited by hand; uses the vector figures `figures/*.pdf` |
| `references.bib`, `acl.sty`, `acl_natbib.bst` | Bibliography and the official ACL style files ([acl-org/acl-style-files](https://github.com/acl-org/acl-style-files)) used by the `.tex` |
| `option1_status_update.md` | Earlier status update |
| `figures/` | Report figures (`.pdf` vector for LaTeX, `.png` for the Markdown PDF), all drawn by `make_figures.m` |

### Building the PDFs

Both PDFs are in the repository, so building them is optional.

**ACL version.** Every file it needs is tracked. With
[Tectonic](https://tectonic-typesetting.github.io) (it downloads LaTeX packages
on first use), from the project folder:

```sh
mkdir -p build
tectonic --outdir build ECE4320_Final_Report_Fan_Faulkner.tex
cp build/ECE4320_Final_Report_Fan_Faulkner.pdf ECE4320_Final_Report_Fan_Faulkner_ACL.pdf
```

Use a separate output folder: the `.tex` has the same base name as the
standard report, so compiling in place would overwrite that PDF.

**Standard report.** The PDF is made from the Markdown by
`analysis/build_report.py`, a local-only helper that is no longer tracked, so a
fresh clone does not contain it. A full clone can restore it from the Git
history (a shallow clone cannot). It needs Python 3 with `mistune` 3 and Google
Chrome in `/Applications` (macOS), and it overwrites
`ECE4320_Final_Report_Fan_Faulkner.pdf`:

```sh
git show 6d19422:analysis/build_report.py > analysis/build_report.py
python3 -m pip install "mistune>=3,<4"
python3 analysis/build_report.py
```

The version in the Git history predates the page numbers and the page 1 footnote
with the repository link, so a PDF built with it lacks the page numbers and shows
the footnote as plain text.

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
