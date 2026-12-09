# Where to Place Missile Defenses on a Synthetic Model of Ukraine's Transmission Grid

**Ziyan Fan and Sawyer Faulkner**<br>
ECE 4320 · Fall 2026 · Course Project, Task 1: Best Defense Locations<br>
December 8, 2026

## Executive Summary

Russia's campaign against Ukraine's power system has made the placement of scarce air defenses a central question for grid security. Acting as advisors to Ukraine's defense ministry, we used the course's synthetic 32-bus model of Ukraine's grid to decide where to place 4*k* missile-defense units on transmission lines against an attacker who sees the defenses and then targets up to *k* lines, for *k* = 1 to 6.

- **Recommendation.** The recommended placements (Table 1) hold the expected load shed to 3.26%, 6.65%, 8.70%, 9.98%, 10.75% and 10.95% of demand for *k* = 1 to 6, compared with 5.06% to 35.74% without defenses: a reduction of up to 69%. All values were confirmed with the unmodified course simulator in MATLAB.[^code]
- **Where to defend.** Two lines are protected at every budget: the sole connection to the Kharkiv-area load (line 13) and the sole connection to southern Crimea (line 4). The placements for *k* = 2 to 6 share a broader set that adds the line from the largest generator to the largest load in the Donbas (line 12), a feeder into the Kyiv area (line 11), the Odesa generator connection (line 2), the Dnipro–Kryvyi Rih link (line 28), and a line in the west (line 21). Additional units spread to secondary lines in the west and south as the attacker grows stronger, with at most three units per line.
- **How we found them.** We wrote an exact, much faster MATLAB version of the course simulator and ran a local search with random restarts from several heuristic starting plans, scoring more than 330,000 placements. The search improves on our status-update plans by up to 1.26 percentage points and on simple rules by up to 18.5 points. For *k* = 1, checking all 135,751 possible placements in MATLAB proves the recommendation is the unique optimum.
- **Sensitivity.** A few alternatives perform within 0.1 points, differing in one or two units, but moving any unit typically costs about 1 point, and placements designed for an attacker with three or more lines still cut the damage of a six-line attack by more than half.
- **Limitation found, and a fix.** The course data count the 4.3% of power-flow cases that did not converge as harmless. Re-solving the 70,094 such cases that matter showed that most are islands that cannot be operated. Counting them raises the expected load shed of our placements by up to 5.3 points, because the attacker then targets lines 5 and 15 in the north-west. Searching again on the corrected data gave *data-robust* placements (Table 6) that move two to five units, mainly onto line 5. They cost 0.2 to 0.9 points by the course simulator's measure but hold the corrected expected load shed to 3.26% to 11.85%, 1.6 to 4.4 points below the placements of Table 1. We recommend them for an actual deployment.

[^code]: Code and results: <https://github.com/Ziyan-Fan/ece4320project_ukraine.git>

## 1. Introduction: Ukraine's Energy Crisis

Russia's strikes on Ukraine's power system intensified again in November 2026. On the night of November 8, attacks on energy facilities in Dnipropetrovsk region left more than 600,000 residents without power, and about 850,000 people lost power nationwide; President Zelenskyy reported that Russia had fired 115 missiles and more than 3,000 attack drones at Ukraine in the preceding week [1]. Two weeks later, repeated strikes seriously damaged the network serving Odesa, forcing schools into remote instruction and halting the city's electric public transit [2]. These outages matter far beyond the lights: heat, water pumping, hospitals, and transportation all depend on electricity, and during winter a prolonged outage is a humanitarian emergency.

The transmission network is a central part of this problem. The International Energy Agency's 2026 pre-winter assessment finds that internal network bottlenecks leave Ukraine's eastern regions most exposed, that few local generators or batteries can keep operating in island mode when the grid is cut, and that critical substation equipment takes six to nine months to deliver [3]. It recommends physical protection of key substations, dispersed stocks of transformers and switchgear, and batteries and inverters that can keep islanded areas running [3]. Ukrenergo has identified 18 priority substations that are critical for nuclear output, cross-border trade, and black-start capability, and is equipping them with active and passive defenses; the IEA cautions, however, that many assets remain partially or fully unprotected because retrofitting is complex and costly [3]. Protection resources are therefore scarce, and the attacker adapts. Data from the Centre for Information Resilience show that strikes on small substations rose from 31% of verified attacks on the energy system in October 2024 through April 2025 to 58% in the same months of 2025–26, as Russia used inexpensive drones to hit targets that air defenses concentrated on large plants could not cover [4]. Ukraine has 115 to 120 high-voltage substations to protect but more than 3,000 smaller transformer sites [4].

These conditions raise questions that apply to energy infrastructure in any war. Should a defender concentrate protection on the few assets whose loss is most damaging, or spread it so that no cheap attack succeeds? How should the defender account for an attacker who observes the defenses and then chooses targets? How much resilience comes from protecting the grid itself versus from decentralizing generation so that any single strike matters less [3]? Operations researchers have studied these questions as attacker–defender games. Salmeron, Wood, and Baldick formulated grid interdiction as a bilevel optimization problem that identifies the most disruptive coordinated attacks on lines, transformers, and generators [5]. Brown et al. extended such models to defender–attacker–defender problems for planning protection of critical infrastructure [6], and Yuan, Zhao, and Zeng solved a tri-level power-grid protection model exactly and showed that it outperforms heuristic protection plans [7].

This report applies the same reasoning to the course's synthetic model of Ukraine's transmission grid [8], [9]. Acting as advisors to Ukraine's defense ministry, we recommend where to place a limited number of missile-defense units on transmission lines for attackers who can target one to six lines, estimate the expected load shedding that results, measure how sensitive the recommendations are, and extract rules of thumb that a planner could apply to other networks.

## 2. Attack and Defense Model

**Network.** The test case has 32 buses, 10 generators with 3,309 MW of total capacity, and 41 transmission lines serving 2,875 MW of demand at a single point in time [8], [9]. Buses are placed at locations in Ukraine and generation roughly matches the country's major plants, but the network is synthetic and does not reproduce the real grid. Figure 1 shows the network with the line numbers used throughout this report; line numbers are the rows of `mpc.branch` in `ukraine.m`.

![Figure 1. The synthetic 32-bus network. Squares are generator buses and circles are load buses; marker area grows with capacity or demand. Boxed numbers are line (branch) numbers.](figures/fig1_network.png)

**Grid response.** After a set of lines fails, the system operator redispatches generators by solving an AC optimal power flow that minimizes load shedding; loads may be curtailed if no feasible operating point serves them all [9]. The course precomputed the resulting load shed, as a fraction of total demand, for every combination of up to six line outages (5,358,577 cases) [9].

**Defense.** The defender has 4 × `num_attack` defense units and may place any number of them on each line. Each attack misses with probability 0.20, and each defense unit on the targeted line independently intercepts it with probability 0.33. An attack on a line with *d* units therefore destroys it with probability 0.80 × 0.67^*d*: 80% with no units, 54% with one, 36% with two, 24% with three, and 16% with four [9].

**Attack.** The attacker sees the defenses and then chooses up to `num_attack` distinct lines. For each candidate target set the simulator enumerates every combination of successful and failed attempts, weights each combination's load shed by its probability, and keeps the target set with the largest expected load shed. To save time it skips target sets whose load shed when every targeted line fails does not exceed the best expected value found so far. Because the load shed does not always increase as more lines fail, this makes the attacker near-optimal rather than exactly optimal [9]. The defender's score for a placement is the expected load shed of the attack the simulator selects. We kept every parameter in `setParameters.m` fixed, as Task 1 requires.

## 3. Methodology

Our goal was to find, for each attacker capability `num_attack` = *k* from 1 to 6, a placement of 4*k* units with the smallest expected load shed reported by the course simulator. We approached this in five stages.

**Stage 1: Screening heuristics.** We first built five candidate plans for each *k* (the status-update stage, `study_defense_placements.m`):

- *Random spread:* 4*k* distinct lines chosen at random, one unit each (a single random draw for each *k*).
- *Single-outage rule:* each unit goes to the line with the largest remaining expected loss from a one-line attack.
- *Multi-line tail rule (p = 2, 8, 24):* take the 500 most damaging converged contingencies of each size up to *k*, weight each by its load shed times the probability that all its lines fail, and add units one at a time to the line that most reduces the sum of these weights raised to the power *p*. Larger *p* focuses on the most severe remaining contingencies.

**Stage 2: A fast, exact version of the simulator.** The course simulator takes from a fraction of a second (*k* ≤ 4) to several minutes (277 s for one *k* = 5 placement on our laptop) or hours (about 2.6 h for *k* = 6) per placement, because it looks up each outcome in the 5.4-million-case table one at a time. This limits how many placements can be compared. We rewrote its calculation as vectorized MATLAB (`fast_attack.m`). The rewrite precomputes, for every target set, the table entries of each of its possible outcomes (`fast_attack_prepare.m`) and evaluates all target sets at once. It reproduces the simulator's search order and pruning rule exactly, so it returns the same attack and the same number. It also uses one exact shortcut: the data are ordered by outage size, so after scoring all target sets with fewer than *k* lines, any *k*-line set whose all-fail load shed is below the running best will always be skipped by the simulator and need not be evaluated. We checked the rewrite against the course code on 71 values (no defense, the recommended and data-robust placements, and random placements, on both data sets; `verify_with_fast_attack.m`), and all 71 match to within 10⁻¹⁶. It scores a 6-line placement in under a second instead of hours.

**Stage 3: Local search with restarts.** Starting from each heuristic plan, from the previous budget's best plan with four units added by the tail rule, and from the best plan of an earlier exploratory search, we repeatedly made the single move of one defense unit from one line to another that lowered the expected load shed the most, until no single move helped (`search_defense.m`, driven by `run_matlab_search.m`). We then perturbed the best plan by moving between two and a third of its units at random and searched again, keeping any improvement: 100 times for *k* ≤ 4, 10 times for *k* = 5, and 6 times for *k* = 6. For *k* = 5 and 6, a move only changes the attack sets that contain the two lines involved, so we rescored only those sets (`AttackScorer.m`, about 0.15 s per move). Every placement scored during the search was saved, which provides thousands of alternatives for the sensitivity analysis.

**Stage 4: Verification with the course code.** The final placements were scored with the unmodified course function `simulate_attack` in MATLAB (`verify_final_placements.m`), which also checks the budget and confirms that the outcome probabilities sum to one and reproduce the reported expected value. All values in Table 1 come from that verification run, and they match `fast_attack.m` to within 10⁻¹⁶.

**Stage 5: Checking the data.** Finally, we re-solved, with MATPOWER [10] in MATLAB, the non-converged contingencies that could change our results, re-scored the placements with the corrected values (Section 6.3), and repeated the search on the corrected data (Section 6.4).

## 4. Recommended Defense Locations

Table 1 lists the recommended placement for each attacker capability and the expected load shed reported by the course simulator. Figure 2 shows the same placements on the map. With the recommended placements, the expected load shed grows only from 3.26% to 10.95% as the attacker's capability grows from one to six lines, while without defenses it grows from 5.06% to 35.74%. Against the strongest attacker, the 24 defense units remove more than two thirds of the expected damage.

**Table 1.** Recommended placements (line number × number of units) and expected load shed from the course simulator, `simulate_attack`. "Targets" are the lines the attacker selects against the recommended placement.

| *k* | Units | Recommended placement (line × units) | No defense | Recommended | Reduction | Targets |
|---|---|---|---|---|---|---|
| 1 | 4 | 4×1, 13×2, 29×1 | 5.06% | 3.26% | 36% | 3 |
| 2 | 8 | 2×2, 4×1, 11×1, 12×1, 13×1, 21×1, 28×1 | 15.30% | 6.65% | 57% | 12, 36 |
| 3 | 12 | 2×3, 4×1, 11×2, 12×2, 13×1, 21×1, 26×1, 28×1 | 25.77% | 8.70% | 66% | 4, 17, 28 |
| 4 | 16 | 2×3, 4×1, 11×3, 12×3, 13×1, 17×1, 21×1, 26×1, 27×1, 28×1 | 28.82% | 9.98% | 65% | 2, 3, 11, 30 |
| 5 | 20 | 2×3, 3×1, 4×1, 11×2, 12×3, 13×2, 21×1, 25×1, 26×1, 28×2, 29×1, 30×1, 33×1 | 32.71% | 10.75% | 67% | 4, 19, 21, 27, 29 |
| 6 | 24 | 2×2, 3×2, 4×2, 11×3, 12×3, 13×2, 21×2, 25×1, 26×1, 28×3, 29×1, 30×1, 33×1 | 35.74% | 10.95% | 69% | 19, 21, 26, 27, 29, 33 |

![Figure 2. Recommended placements for each attacker capability. Blue lines are defended; the number on each defended line is its number of units, and darker blue means more units. Orange squares are generators and gray circles are loads (area grows with capacity or demand).](figures/fig2_placements.png)

The placements share a common core. Five lines are defended for every *k* ≥ 2, and they protect the largest loads and the generators that serve them:

- **Line 13** (bus 6 to bus 30) is the only connection to bus 30, a 182 MW load in the Kharkiv area. Its loss is the most damaging single outage in the data (6.33% load shed), so it is defended at every *k*, with two units when *k* = 1.
- **Line 12** (bus 6 to bus 15) connects the largest generator in the system (674 MW, Donbas area) to the largest load (422 MW). Bus 15 has only one other feeder, line 36, so losing both lines 12 and 36 sheds 14.7% of demand.
- **Line 11** (bus 5 to bus 20) is one of the two feeders into the Kyiv-area load of 415 MW; the other is line 30. Losing lines 2 and 11 together sheds 23.8% of demand, the worst pair in the data.
- **Line 2** (bus 1 to bus 23) carries the 464 MW generator near Odesa into the southern network.
- **Line 28** (bus 18 to bus 19) links the Dnipro-area load (237 MW) to the Kryvyi Rih area and, with line 17, forms a pair whose loss sheds 14.9%.

Line 4, the only connection to the 123 MW load at bus 24 in southern Crimea, is also defended at every *k*. As the attacker grows stronger, the plan does not add many units to these core lines (no line ever receives more than three units). Instead, it spreads units to secondary lines in the west (lines 21, 26, 27 and 33, around the Rivne, Ivano-Frankivsk and Lviv areas) and to southern and central lines (lines 3, 25 and 29, and line 30, the second Kyiv feeder). With *k* = 1 the defenses cover 3 lines, and with *k* = 6 they cover 13.

The attacker's choice also changes character. Against the recommended *k* = 4 placement, the attacker targets lines 2, 3, 11 and 30 (Figure 3). Lines 2 and 11 carry three units each, so all four attacks succeed together with probability of only 3.7%, and most of the expected damage comes from partial successes. In general, a good placement leaves the attacker choosing among many attacks of similar, moderate value instead of a few attacks of high value.

![Figure 3. The outcome in which every line targeted against the recommended *k* = 4 placement fails: lines 2, 3, 11 and 30 are destroyed (dashed red), and 39.5% of demand is shed. Buses that lose load are red, and the list gives the load each still serves; the outcome was recomputed with the course function `runopf_with_islands` and matches the course data. This outcome has probability 3.7%; averaged over all 16 outcomes, the expected load shed is 9.98%.](figures/fig3_outcome_k4.png)

## 5. Comparison with Alternative Approaches

Table 2 and Figure 4 compare the recommended placements with the alternatives we considered. The two simple rules are only modestly better than no defense once the attacker can target two or more lines. The single-outage rule concentrates units on the lines whose individual loss is most damaging, but a two-line attack simply moves to undefended pairs. Spreading one unit across many lines at random also leaves the most damaging pairs exposed. The random results come from one draw per *k*, so they illustrate this approach rather than measure its average performance. The "draft" plan of our status update is the best Stage 1 plan, or the best of six randomly sampled one-unit moves from it if one scored lower. For *k* ≥ 2 it starts from the multi-line tail rule, and a move improved it at *k* = 2 (from 6.94% to 6.87%) and *k* = 4 (from 11.49% to 10.60%). It already captures most of the benefit, because the tail rule accounts for the damage of multi-line contingencies. The local search improved on it for every *k* ≥ 2, by 0.22 percentage points (pp) at *k* = 2, by 1.26 pp (a 10.5% relative reduction) at *k* = 5, and by 0.60 pp at *k* = 6.

**Table 2.** Expected load shed (% of demand) of each approach. "Random spread" is one draw per *k*; "Draft" is the status-update plan, including its sampled one-unit moves. The *k* = 6 values of the simple rules and the draft were computed with `fast_attack.m`, because the course simulator takes hours per evaluation at *k* = 6; all other values match the course simulator.

| *k* | No defense | Random spread | Single-outage rule | Draft (tail rule) | Recommended |
|---|---|---|---|---|---|
| 1 | 5.06 | 5.06 | 3.26 | 3.26 | 3.26 |
| 2 | 15.30 | 15.30 | 15.30 | 6.87 | 6.65 |
| 3 | 25.77 | 19.29 | 21.35 | 9.37 | 8.70 |
| 4 | 28.82 | 19.16 | 24.19 | 10.60 | 9.98 |
| 5 | 32.71 | 25.88 | 26.54 | 12.01 | 10.75 |
| 6 | 35.74 | 20.03 | 29.48 | 11.55 | 10.95 |

![Figure 4. Expected load shed of each approach as the attacker's capability grows.](figures/fig4_methods.png)

The search itself has clear advantages and costs. It is driven by the course simulator's own score, so it accounts for the attacker's response, partial successes, and the pruning rule exactly, which no rule of thumb can. Its costs are computing time and the risk of tailoring the placement to features of the data; Section 6.3 shows that this second risk is real.

## 6. Sensitivity and Robustness

### 6.1 Are there equally good placements?

Because the search scored every placement it visited, we can count how many alternatives perform nearly as well (Table 3). For *k* = 1 the answer is exact: with one attacked line, the simulator's attacker simply chooses the line with the largest probability-weighted single-outage load shed, so we scored all 135,751 ways to place four units on 41 lines in MATLAB (`prove_k1_optimal.m`). The recommended placement is the unique best, and the next best placement is 0.13 pp worse (3.39%).

For *k* ≥ 2, between 3 and 9 other placements score within 0.1 pp of the recommended one, and several tie it exactly. These alternatives differ by moving one or two units between lines of similar importance: for *k* = 4, moving the unit on line 27 to line 33 gives exactly the same value, and for *k* = 6 so does moving a unit from line 28 to line 17. The *k* = 6 search also found a placement that differs by three units (one unit moved from line 3 to line 11, from line 28 to line 17, and from line 30 to line 11) and ties the recommended one exactly, because the attacker chooses the same six lines against both; we kept the placement that was verified with the course code. The recommendation is therefore unique in its structure but not in every unit. Larger changes are costly: moving any single unit raises the expected load shed by a median of 0.7–1.2 pp for *k* ≥ 2 and by up to 3.3 pp (Figure 5), and removing any single unit raises it by 0.13–3.3 pp, so every unit in each plan does useful work. The lines that appear in at least 80% of the best placements found (for example, lines 2, 4, 11, 12, 13, 21, 26 and 28 for *k* = 4) are the core described in Section 4.

**Table 3.** Sensitivity of the recommended placements. "Alternatives within 0.1 pp" counts other placements scored during the search; the one-move statistics cover every move of one unit from a defended line to any other line.

| *k* | Placements scored | Alternatives within 0.1 pp | Alternatives within 0.5 pp | Median one-move increase | Largest one-move increase | Cost of removing one unit |
|---|---|---|---|---|---|---|
| 1 | 135,751 (all) | 0 | 12,340 | 0.17 pp | 0.25 pp | 0.13–0.25 pp |
| 2 | 67,255 | 5 | 2,639 | 0.71 pp | 3.28 pp | 0.29–3.28 pp |
| 3 | 76,973 | 5 | 34 | 0.91 pp | 3.15 pp | 0.55–3.15 pp |
| 4 | 129,581 | 3 | 612 | 1.11 pp | 2.65 pp | 0.20–2.65 pp |
| 5 | 30,894 | 6 | 352 | 1.13 pp | 2.59 pp | 0.52–2.59 pp |
| 6 | 16,602 | 9 | 163 | 1.23 pp | 2.31 pp | 0.49–2.31 pp |

![Figure 5. Increase in expected load shed when one unit of the recommended placement is moved to another line. Each dot is one move; black bars mark the median.](figures/fig5_sensitivity.png)

### 6.2 What if the attacker's capability is misjudged?

A defender rarely knows how many missiles the attacker will use. Table 4 scores each recommended placement against every attacker capability. The four-unit *k* = 1 placement gives almost no protection against a stronger attacker: a two-line attack sheds 15.30%, the same as with no defense. The placements for *k* ≥ 2 degrade more gradually: the *k* = 4 placement (16 units) holds a six-line attack to 15.06%, compared with 35.74% without defenses. Against a weaker attacker, a placement designed for a stronger one usually does better than the placement designed for that attacker, because it has more units; the *k* = 5 and *k* = 6 placements hold a single-line attack to 2.35%. The exception is a single-line attack against the *k* = 2 to 4 placements (3.51% versus 3.26%), because these placements move units off line 29. When the budget is fixed by the units actually available, the defender should therefore plan for the strongest attack that is credible.

**Table 4.** Expected load shed (%) of the placement designed for *k* (rows) against an attacker who targets *j* lines (columns). The diagonal is the recommended case.

| Placement for | *j* = 1 | *j* = 2 | *j* = 3 | *j* = 4 | *j* = 5 | *j* = 6 |
|---|---|---|---|---|---|---|
| No defense | 5.06 | 15.30 | 25.77 | 28.82 | 32.71 | 35.74 |
| *k* = 1 (4 units) | **3.26** | 15.30 | 25.77 | 28.53 | 32.71 | 35.72 |
| *k* = 2 (8 units) | 3.51 | **6.65** | 11.61 | 15.66 | 17.83 | 20.89 |
| *k* = 3 (12 units) | 3.51 | 6.41 | **8.70** | 11.32 | 14.22 | 16.83 |
| *k* = 4 (16 units) | 3.51 | 5.81 | 8.06 | **9.98** | 12.52 | 15.06 |
| *k* = 5 (20 units) | 2.35 | 4.65 | 6.90 | 8.84 | **10.75** | 12.69 |
| *k* = 6 (24 units) | 2.35 | 4.61 | 6.27 | 7.81 | 9.39 | **10.95** |

### 6.3 Do the results depend on contingencies the solver could not evaluate?

The course data record zero load shed for the 4.3% of contingencies in which the AC optimal power flow did not converge. A placement could look good because the attacker's best options pass through these cases. We checked this in three steps.

1. **Chosen attacks.** For every *k*, none of the outcomes of the attack the simulator selects against our placement is a non-converged case, so the reported values in Table 1 do not use any of them.
2. **Re-solving the cases that matter.** We re-solved non-converged cases with the course function `runopf_with_islands` in MATLAB (`resolve_failed_cases.m`, run in four to six MATLAB processes at a time): every one with at most five lines (25,421 cases), and the 44,673 six-line cases that could change the score of a six-line placement studied in Section 6.4, 70,094 cases in all. A six-line case is included when its target set's expected load shed could exceed the placement's score if the case had the worst converged six-line load shed. With MIPS step-size control or a start from the base-case solution, 6,031 cases (9%) converged.
3. **Diagnosing the rest.** Most remaining failures have a physical cause. For example, losing lines 5 and 15 separates eight buses in the north-west (561 MW of demand) that contain only one 189 MW generator. The lines in that island produce 392 MVAr of charging, but the generator can absorb only 95 MVAr, so no operating point satisfies the 0.9–1.1 p.u. voltage limits. If the generators' reactive limits are relaxed, as if reactors were available, 56,076 of the failed cases solve, with a median load shed of 13% instead of the recorded 0%. The other 7,987 cases still fail, some only numerically. Lines 1, 10 and 35 fail together without islanding, but that case solves with wider voltage limits.

We then re-scored each placement with a copy of `simulate_attack` that takes the corrected data as an input (`simulate_attack_with_data.m`, `rescore_with_resolved.m`). Table 5 shows the result.

**Table 5.** Expected load shed (%) of the recommended placements with corrected load shed for non-converged cases. "Solved" adds the cases that converge with other settings and those that solve with relaxed reactive limits; cases that never solve stay at zero.

| *k* | Course data | With newly converged cases | With all solved cases | Attacker's new targets |
|---|---|---|---|---|
| 1 | 3.26 | 3.26 | 3.26 | 3 |
| 2 | 6.65 | 6.65 | 8.44 | 5, 15 |
| 3 | 8.70 | 8.70 | 11.95 | 5, 15, 29 |
| 4 | 9.98 | 9.98 | 14.25 | 4, 5, 15, 29 |
| 5 | 10.75 | 10.75 | 15.34 | 4, 5, 15, 19, 29 |
| 6 | 10.95 | 10.95 | 16.24* | 4, 5, 15, 19, 29, 39 |

\*For *k* = 6, six-line contingencies were corrected only where they could affect the six-line placements of Section 6.4, so this value is a lower bound. Because the course code takes hours per six-line evaluation, it was computed in MATLAB with `fast_attack.m` (Section 3, Stage 2), which matched the course code on all 71 values we compared, including the official *k* = 6 run of Table 1.

The newly converged cases change nothing. The physically infeasible islands do: once they are counted, the attacker's best option for every *k* ≥ 2 includes lines 5 and 15, which our placements leave undefended, and the expected load shed rises by 1.8 to at least 5.3 pp. Under the simulator as provided, our placements are proven optimal only for *k* = 1 and are the best our search found for *k* = 2 to 6, but part of their advantage comes from a gap in its data. Section 6.4 shows that a small change closes most of this gap. The practical lesson is that a defender should treat any pair of lines whose loss cuts off a region with little generation as a high-value target, even when a simulation reports it as harmless (Section 7).

### 6.4 Placements that also cover the data gap

Because the corrected data are a better estimate of the damage, we repeated the search of Section 3 on them, scoring every placement with the corrected load shed (cases that never solve still count as zero). For *k* = 6, searching and re-solving alternated: after each search, we re-solved the six-line cases that could beat the new placement's score, and searched again if its score changed. Two rounds were needed; afterwards, no case that is still unsolved could change the score of any data-robust placement (`list_failed_cases.m`). For *k* = 3 and 5 the search also found placements that tie the data-robust ones exactly; as for Table 1, we kept the placements verified with the course code. Table 6 compares the resulting *data-robust* placements with those of Table 1.

**Table 6.** Expected load shed (%) of the recommended placements (Table 1: proven optimal under the course simulator for *k* = 1, best found by the search for *k* = 2 to 6) and the data-robust placements, with the course data and with the corrected data ("solved" in Table 5). Values for *k* ≤ 5 were computed in MATLAB with `simulate_attack` (course data) and `simulate_attack_with_data` (corrected data); the *k* = 6 values of the corrected-data columns and of the data-robust placement were computed in MATLAB with `fast_attack.m` (see Table 5).

| *k* | Table 1: course data | Table 1: corrected data | Data-robust: course data | Data-robust: corrected data | Units moved | Data-robust placement (line × units) |
|---|---|---|---|---|---|---|
| 1 | 3.26 | 3.26 | 3.26 | 3.26 | 0 | 4×1, 13×2, 29×1 |
| 2 | 6.65 | 8.44 | 6.87 | 6.87 | 3 | 5×1, 11×2, 12×1, 13×1, 21×1, 28×1, 29×1 |
| 3 | 8.70 | 11.95 | 9.25 | 9.25 | 2 | 2×3, 5×1, 11×2, 12×2, 13×1, 26×1, 28×2 |
| 4 | 9.98 | 14.25 | 10.39 | 10.39 | 5 | 2×3, 3×1, 4×1, 5×1, 11×2, 12×2, 13×2, 26×1, 28×2, 29×1 |
| 5 | 10.75 | 15.34 | 11.28 | 11.28 | 4 | 2×3, 3×1, 4×1, 5×2, 11×3, 12×2, 13×2, 17×1, 21×1, 26×1, 28×2, 29×1 |
| 6 | 10.95 | 16.24* | 11.85 | 11.85 | 4 | 2×3, 3×1, 4×2, 5×2, 11×3, 12×3, 13×2, 17×1, 21×1, 26×1, 28×2, 29×1, 30×1, 33×1 |

\*Lower bound (see Table 5).

![Figure 6. Data-robust placements for each attacker capability. Blue lines are defended; the number on each defended line is its number of units, and darker blue means more units. Orange squares are generators and gray circles are loads (area grows with capacity or demand). The percentage is the expected load shed with the corrected data, which equals the value with the course data.](figures/fig6_robust_placements.png)

Three results stand out:

- **One line fixes most of the gap.** Every data-robust placement for *k* ≥ 2 puts one or two units on line 5 and none on line 15. The north-west island forms only if both lines fail, so defending either one breaks the attack. Only two to five units move, and the core lines 11, 12, 13 and 28 stay defended for every *k* ≥ 2; line 2 is undefended at *k* = 2 but has three units in every larger plan.
- **The data-robust placements do not depend on the data gap.** For every *k*, they score the same with the course data and with the corrected data: every outcome of the attack chosen against them, on either data set, is a contingency that converged in the course data. Their reported value is therefore a fair estimate, not an optimistic one.
- **The price is small.** Under the course simulator, the data-robust placements are 0.2 to 0.9 pp worse than those of Table 1. On the corrected data, they are 1.6 pp (*k* = 2) to at least 4.4 pp (*k* = 6) better. Their sensitivity is similar to Table 3: a median one-move increase of 1.1 to 1.6 pp for *k* ≥ 2.

For the task as posed, scored by the course simulator, Table 1 gives the best placements we found. For advice to an actual defense ministry, we recommend the data-robust placements: they give up less than one point in the course's measure in exchange for protection against outages the course data treat as harmless.

## 7. Heuristics for Future Planning

The patterns in Sections 4–6 suggest rules that a planner could apply to other networks or attack scenarios:

1. **Protect sole connections to large loads first.** Radial lines such as line 13 (Kharkiv area) and line 4 (southern Crimea) cannot be bypassed after an attack; both are defended in every placement of Table 1, and they hold three of the four units in the optimal *k* = 1 placement (the fourth is on line 29).
2. **For load centers with two feeders, defend one feeder heavily rather than both lightly.** The largest loads (bus 15, 422 MW, and the Kyiv-area bus 20, 415 MW) each have two feeders. The recommended placements put up to three units on one feeder (lines 12 and 11) and fewer on the other, forcing the attacker to spend missiles on a hard target.
3. **Look at pairs and triples, not single lines.** The most damaging attacks combine two lines that together isolate a load or a generator, such as lines 2 and 11 (23.8%). Ranking lines by their single-outage damage (the single-outage rule) fails as soon as the attacker can target two lines (Table 2).
4. **Spread units as the threat grows, but keep three or fewer units per line.** Each additional unit on a line removes a smaller share of its risk (from 80% to 54%, 36% and 24% success probability). The recommended placements never use a fourth unit on one line and instead extend coverage from 3 to 13 lines.
5. **Prioritize the south and east, then the large load centers.** The core lines serve the Donbas generator and its loads, the Kharkiv and Dnipro areas, Odesa and Crimea, and the Kyiv feeder. This agrees with the IEA's finding that the eastern regions are the most exposed [3].
6. **Watch for islands that cannot be operated.** Outages that cut off a region with little generation and long lines can make that island impossible to operate because of excess reactive power. Such outages deserve defense even if a load-shed model reports them as harmless (Section 6.3). Because the island forms only if every line into it fails, one well-placed unit is often enough: here, one or two units on line 5 remove the threat (Section 6.4).

Being next to a large generator is not enough by itself. Lines 2, 11, 12 and 13 are defended because each is also the main path from a generator to a large load, while the placements of Table 1 defend no line at the 395 MW generator at bus 3 or the 304 MW generator at bus 7. The data-robust placements do defend line 5 at bus 3, but to keep the north-west from being cut off.

## 8. Limitations

**Model limitations.** The simulation represents a single demand snapshot and ignores repair times, sequential waves of attacks, generator ramp limits, and the coupling between pre- and post-attack operation [9]. It models only transmission lines as targets, while real attacks focus on substations, transformers, and generating plants [3], [4]; destroying one substation can disconnect several lines at once, which a line-by-line model treats as independent attacks. Defense units are identical, independent, and line-specific; real air defense covers areas, can be saturated by large drone salvos, and is limited by interceptor supply. The attacker in the model has perfect knowledge of the defenses and a fixed number of missiles, whereas a real attacker learns imperfectly and adapts over many nights. Finally, expected load shed counts every megawatt equally, so it cannot distinguish a hospital from an idle factory, or a short outage from a week-long one in winter.

**Simulator limitations.** The course data assign zero load shed to the 229,489 contingencies (about 4.3%) for which the AC optimal power flow did not converge, and the attacker's pruning rule can skip target sets that would have been more damaging [9]. Both make the reported expected load shed an optimistic estimate of the true worst case. Section 6.3 shows that the placements of Table 1 do partly exploit the first gap: counting the cases we could solve raises their expected load shed by up to 5.3 points. Our correction is itself approximate. It relaxes generator reactive limits as if reactive compensation were available, it leaves 7,987 cases unsolved at zero load shed, and six-line cases were corrected only where they could affect the six-line placements we studied, not across the whole data set.

**Method limitations.** Local search with restarts finds very good placements but cannot prove that they are optimal; only for *k* = 1 did an exhaustive check prove that our 3.26% result cannot be improved (Section 6.1). Most starting plans reached the same best value, but two did not come easily: on the course data for *k* = 4, the heuristic starts stopped at 10.15% and only the restarts reached 9.98%, and on the corrected data for *k* = 6, the heuristic starts and restarts stopped at 11.94% or above, while the start from the earlier search gave 11.85%. The search was limited by computing time for *k* = 5 and 6, so better placements may exist there. The sensitivity results describe the placements our search visited, not every possible placement.

## 9. Conclusion

This report recommended where Ukraine's defense ministry should place 4*k* missile-defense units on the transmission lines of a synthetic 32-bus model of its grid, for attackers who can target one to six lines. A fast, exact MATLAB version of the course simulator made it possible to search hundreds of thousands of placements, and the course simulator confirmed every placement of Table 1. It also confirmed the data-robust placements for *k* up to 5; the one for *k* = 6 was scored only with our fast version. The recommended placements reduce the expected load shed by 36% to 69% relative to no defense and match or beat every simpler rule we tried. They concentrate on a stable core of lines in the south and east and on the Kyiv feeder, then spread to secondary lines as the threat grows. The one-line placement is provably optimal, the others have only a few close alternatives, and the placements for *k* ≥ 2 still limit the damage when the attacker is stronger than planned, while the one-line placement does not.

Our own check of the simulator's data is the most important caution. Outages that cut off a region with too little generation, such as the loss of lines 5 and 15 in the west, create islands that cannot be operated, yet the data record them as harmless. Placements tuned to the simulator leave those lines undefended. Estimated with the corrected contingency data, their expected load shed is 1.8 to at least 5.3 points higher for *k* ≥ 2; the *k* = 6 estimate is a lower bound, because six-line cases were corrected only where they could affect the six-line placements we studied. Searching again on corrected data fixes this at little cost: moving two to five units, mainly onto line 5, costs less than one point in the course simulator's measure and lowers the corrected expected load shed by 1.6 to 4.4 points. We recommend these data-robust placements (Table 6) for an actual deployment. More broadly, the analysis supports three conclusions for wartime energy security: protect the few connections whose loss cannot be bypassed, assume the attacker will combine targets, and judge a defense plan by its worst plausible outcome, not only by the numbers a model reports. Defending the grid also cannot replace making it harder to break, through redundant connections, reactive compensation, and distributed generation that can keep islands running [3].

## Acknowledgments

Throughout this project, we utilized Claude and GPT Codex as supplementary AI-assisted tools to support various aspects of our research and development process. These tools provided assistance with code development, implementation, debugging, and experimental workflows, helping us identify potential issues, explore alternative approaches, and improve the efficiency of our technical work. They were also used to assist in the preparation, refinement, and organization of figures and tables to improve the clarity and presentation of our results. In addition, we leveraged these tools to support the literature review process by identifying potentially relevant academic publications, exploring related research, and checking citation details and consistency. All AI-generated suggestions, code, and outputs were reviewed and evaluated by the authors, who made the final decisions regarding their use and take full responsibility for the accuracy, integrity, and originality of the submitted work.

## References

[1] N. Rennolds, "Russian strikes on Ukraine leave 850,000 without power as Zelenskyy reports drone attack on Komyshuvakha," *Euronews*, Nov. 8, 2026. [Online]. Available: https://www.euronews.com/2026/11/08/russian-strikes-on-ukraine-leave-850000-without-power-as-zelenskyy-reports-drone-attack-on

[2] A. Terajima, "Russian attacks cause 'serious damage' to Odesa power grid as outages disrupt city," *The Kyiv Independent*, Nov. 22, 2026. [Online]. Available: https://kyivindependent.com/russian-attacks-cause-serious-damage-to-odesa-power-grid-as-outages-disrupt-city/

[3] International Energy Agency, "Ukraine's Energy Security 2026: Pre-winter assessment 2026–2027," IEA, Paris, 2026. [Online]. Available: https://www.iea.org/reports/ukraine-s-energy-security-2026

[4] M. Hunder and P. K. Dutta, "Russian drones swarm smaller Ukrainian power stations, data shows," *Reuters*, May 8, 2026. [Online]. Available: https://www.thestar.com.my/news/world/2026/05/08/russian-drones-swarm-smaller-ukrainian-power-stations-data-shows

[5] J. Salmeron, K. Wood, and R. Baldick, "Analysis of electric grid security under terrorist threat," *IEEE Trans. Power Syst.*, vol. 19, no. 2, pp. 905–912, May 2004, doi: 10.1109/TPWRS.2004.825888.

[6] G. Brown, M. Carlyle, J. Salmerón, and K. Wood, "Defending critical infrastructure," *Interfaces*, vol. 36, no. 6, pp. 530–544, Nov.–Dec. 2006, doi: 10.1287/inte.1060.0252.

[7] W. Yuan, L. Zhao, and B. Zeng, "Optimal power grid protection through a defender–attacker–defender model," *Reliab. Eng. Syst. Saf.*, vol. 121, pp. 83–89, Jan. 2014, doi: 10.1016/j.ress.2013.08.003.

[8] R. Harris, A. Banerjee, and D. K. Molzahn, "Synthetic test case for Ukraine's power grid," in *Proc. 55th North American Power Symposium (NAPS)*, 2023. [Online]. Available: https://molzahn.github.io/pubs/harris_banerjee_molzahn-ukraine.pdf

[9] D. K. Molzahn, "ECE 4320 Fall 2026 course project: Defend Ukraine," Georgia Institute of Technology, School of Electrical and Computer Engineering, 2026.

[10] R. D. Zimmerman, C. E. Murillo-Sánchez, and R. J. Thomas, "MATPOWER: Steady-state operations, planning, and analysis tools for power systems research and education," *IEEE Trans. Power Syst.*, vol. 26, no. 1, pp. 12–19, Feb. 2011, doi: 10.1109/TPWRS.2010.2051168.

## Appendix: Reproducing the Results

All code is in the project folder and runs in MATLAB R2025a with the bundled MATPOWER 7.1; `README.md` lists every file. The course files, including `setParameters.m` and `simulate_attack.m`, are unchanged. From the project folder:

- `results = study_defense_placements(1:6, 'fast');` scores the Stage 1 heuristics (Table 2); `save('analysis/results/status_update_fast.mat', 'results')` stores them for `analyze_placements`.
- `run_matlab_search('course', 1:6)` and `run_matlab_search('corrected', 1:6)` run the searches of Stage 3 on the course data (Table 1) and the corrected data (Table 6). The six-line searches take about three hours each.
- `prove_k1_optimal` scores every placement for *k* = 1.
- `results = verify_final_placements;` scores the recommended placements (`analysis/results/final_plans.csv`) with `simulate_attack`; `verify_final_placements(1:6, 'robust_plans.csv')` does the same for the data-robust placements.
- `resolve_failed_cases(c, n, [], false, listName)` re-solves the non-converged cases listed in `analysis/results/failed_cases*.csv` (several hours); `list_failed_cases` finds the cases that could change a placement's score, and `corrected_contingency_data` builds the corrected data from the results in `analysis/results/resolved/`. `rescore_with_resolved` re-scores the placements with `simulate_attack_with_data`, a copy of `simulate_attack` that takes the data as an input.
- `A = analyze_placements;` computes every table of the report, and `make_figures` draws Figures 1–6.
- `T = verify_with_fast_attack;` checks `fast_attack.m` against the course code.
