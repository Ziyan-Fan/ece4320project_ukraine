# ECE 4320 Project Status Update

November 23, 2026 · Option 1, Best Defense Locations

## Project goal

I’m testing where to place defenses on the course’s 41-line synthetic grid to minimize expected load shedding. The simulator lets the attacker target up to `num_attack` distinct lines, with one attempt per line. The budget is `4 × num_attack` defense units, and several units can protect the same line.

## MATLAB implementation

My MATLAB script, `study_defense_placements.m`, uses load shedding data the course computed in MATPOWER with AC optimal power flow (AC OPF).

1. **Build five plans.** I compare a random spread, a single-line outage method, and three methods that put different emphasis on severe multi-line outages. For each outage size, the script keeps up to 500 cases with the highest load shedding and valid AC OPF solutions. The outage-based methods use the amount of load shed and the probability of failure to place defenses one unit at a time.
2. **Score each plan.** `simulate_attack` weights each outcome’s load shedding by its probability. A plan’s score is the highest expected load shedding found across the target sets the simulator evaluates.
3. **Test nearby placements.** The script tries six one-unit moves from the best initial plan and keeps the lowest-scoring plan. It checks the defense budget and reruns the selected plan to verify its score.

## Progress and results

The table reports expected load shedding as a percentage of total demand.

| `num_attack` | Defense units available | No defenses | Best plan tested |
| ---: | ---: | ---: | ---: |
| 1 | 4 | 5.06% | 3.26% |
| 2 | 8 | 15.30% | 6.87% |
| 3 | 12 | 25.77% | 9.37% |
| 4 | 16 | 28.82% | 10.60% |
| 5 | 20 | 32.71% | 12.01% |
| 6 | 24 | 35.74% | Baseline only |

Plans based on multi-line outages matched or beat the other methods tested in every placement comparison. With four allowed targets, moving one defense unit improved the best initial plan from 11.49% to 10.60%.

## Challenges and next steps

Larger attack budgets take longer to simulate, so I ran the six-target baseline with zero defenses. The simulator assigns zero load shedding when AC OPF fails to converge, which can make its estimates too low. Before December 8, I’ll check the reported placements and explain how the limited search and solver failures affect the conclusions.
