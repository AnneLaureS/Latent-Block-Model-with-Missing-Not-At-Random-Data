# Results

LBM-MNAR fitted on the votes of the French National Assembly, 2018 (the paper's data,
576 MPs x 1,256 ballots) and 2025 (614 MPs x 1,256 ballots drawn at random among 4,422,
seed 2025). One spectral initialisation per fit.

| | 2018 | 2025 |
|---|---|---|
| MPs | 576 | 614 |
| Ballots | 1,256 (all) | 1,256 of 4,422 |
| Yes / no / missing | 5.9% / 8.5% / 85.5% | 12.5% / 14.7% / 72.8% |
| Political groups | 9 | 12 |

## Model choice (2025, ICL, higher is better)

| Model | ICL | Gap to best | Iterations | Time |
|---|---|---|---|---|
| MNAR 18 x 18 | -370,111 | best | 19 | 50 min |
| MNAR 14 x 14 | -371,113 | -1,002 | 22 | 71 min |
| MNAR 10 x 10 | -375,203 | -5,092 | 21 | 17 min |
| MAR 19 x 23 (best MAR in the paper) | -379,344 | -9,233 | 24 | 78 min |
| MAR 14 x 14 | -380,462 | -10,351 | 40 | 118 min |

MNAR beats MAR at every size. The ICL still rises at 18 x 18, but by much less than the
MNAR/MAR gap; figures use 14 x 14, the size selected in the paper, for both years.
2018: only MNAR 14 x 14 (ICL -252,710) and a 3 x 5 test (-261,580) were fitted.

## 2018 vs 2025

| | 2018 (14 x 14) | 2025 (14 x 14) | 2025 (18 x 18) |
|---|---|---|---|
| mu | -2.55 | -1.34 | -1.33 |
| sigma2_A (MP propensity to vote) | 1.46 | 0.88 | 0.87 |
| sigma2_B (MP MNAR effect) | 1.42 | 0.017 | 0.019 |
| sigma2_C (ballot attractiveness) | 1.17 | 0.84 | 0.83 |
| sigma2_D (ballot MNAR effect) | 1.87 | 0.46 | 0.44 |
| ARI, MP classes vs groups | 0.11 | 0.67 | 0.72 |
| R² of nu_B by group (ANOVA) | 78% (F = 255) | 6% (F = 3.7) | 15% (F = 9.7) |
| R² of nu_A by group (ANOVA) | 8% (F = 6.1) | 28% (F = 21.4) | 27% (F = 20.7) |

All F tests have p < 1e-4. ARI of the other 2025 fits: MNAR 10 x 10 0.67, MAR 14 x 14 0.70,
MAR 19 x 23 0.69.

- **2018:** the MNAR effect of MPs is a group effect. Mean nu_B is positive in the opposition
  (LR +0.64, UDI-AGIR +0.60, GDR +0.47, SOC +0.46, FI +0.42) and negative in the majority
  (MODEM -0.94, LaREM -1.36): the opposition turns out to vote for its amendments, the
  majority to reject them. LaREM is split into 9 classes that differ mainly by attendance,
  hence the low ARI.
- **2025:** with no absolute majority, the MP MNAR effect almost vanishes (all group means of
  nu_B within ±0.06). Groups differ by attendance (nu_A: RN +0.58, LFI +0.38; LIOT -1.10,
  GDR -1.13, NI -1.17) and classes follow the groups, except in the centre (EPR, DEM, HOR).
  18 x 18 mainly separates UDR from RN and splits ECOS/GDR, LIOT and EPR in two.

## Comparison with the paper (2018, Fig. 11)

Same structure, not the same partition. Left-wing opposition in 1 class (2 in the paper),
LR in 3 classes (2), UDI-AGIR in 1, LaREM/MODEM in 9 (8). Ballot classes A and B are passed
by the majority alone (yes probability 0.99 / 0.98 in the majority, 0.02 / 0.24 in the
opposition), C is opposition amendments (0.26 / 0.83). Differences come from the local
optimum (one initialisation) and the optimiser (block-coordinate ascent instead of a single
L-BFGS). `figures/slides/matrice_2018_article.png` shows our 2018 fit in the paper's layout.

## Files

| Path | Content | Script |
|---|---|---|
| `fits/<year>_<mnar\|mar>_K<K>_L<L>.rds`, `logs/` | fitted models and their logs | `04`, `08` |
| `tables/icl.csv`, `figures/slides/icl_<year>.png` | ICL of every fit | `09` |
| `figures/slides/matrice_<year>.png` | votes reordered by MP and ballot class (paper's Fig. 11) | `07` |
| `figures/slides/propensions.png` | nu_A vs nu_B by MP and group (paper's Fig. 12) | `07` |
| `figures/slides/classes_groupes.png` | group composition of each MP class | `07` |
| `*_18x18.png` | same with 2025 in 18 x 18 | `07 14 14 18 18` |
| `figures/slides/matrice_2018_article.png` | 2018 matrix in the paper's layout | `10` |
| `figures/slides/hemicycles_2018_2025.png`, `participation_*.png` | raw data | `06` |
| `figures/fig*.png`, other `tables/` | descriptive comparison | `05` |
