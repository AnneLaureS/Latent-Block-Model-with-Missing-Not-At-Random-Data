# Latent Block Model with Missing Not At Random Data, in R

Reproduction in R of Frisch, Leger & Grandvalet (2022), *Learning from missing data with the
Latent Block Model*, Statistics and Computing 32:9 (original Python/PyTorch code:
https://github.com/gfrisch/LBM-MNAR).

Goals:
1. Reproduce the synthetic experiments.
2. Reproduce the 2018 French National Assembly analysis.
3. Run the same analysis on 2025 votes and compare.

## Layout

```
R/               model functions
scripts/         numbered scripts, run from the repo root
data/raw/2018/   paper's preprocessed 2018 votes (downloaded, not committed)
data/raw/2025/   2025 votes (to collect)
data/processed/  preprocessed matrices
results/         figures and fitted models
```

## Setup

R 4.5 (on this machine `C:/Program Files/R/R-4.5.0/bin/Rscript.exe`).

```
Rscript scripts/00_setup.R          # install packages
Rscript scripts/01_get_data_2018.R  # download 2018 data
Rscript scripts/02_explore_2018.R   # summarise its format
Rscript scripts/03_build_2025.R     # build 2025 data (needs the zips below)
Rscript scripts/04_fit_votes.R 2018 14 14       # fit LBM-MNAR (year K L [mnar|mar] [n_ballots] [seed] [tol])
Rscript scripts/05_compare_2018_2025.R          # descriptive comparison, figures
Rscript scripts/06_slide_figures_data.R         # slide figures on the raw data
Rscript scripts/07_slide_figures_model.R 14 14  # slide figures on the fits (K L [K2025 L2025])
Rscript scripts/08_fit_grid.R 2025              # fits on a K x L grid, MNAR and MAR
Rscript scripts/09_icl_figure.R                 # ICL of all fits (choice of K, L, MNAR vs MAR)
Rscript scripts/10_matrice_article.R 2018 14 14 # vote matrix ordered like the paper's Fig. 11
Rscript tests/test_lbm_mnar.R                   # gradient check + simulated recovery
```

The model is in `R/lbm_mnar.R` (variational EM, spectral initialisation, ICL, simulator)
with the expensive missing-cell computation in C++ (`src/lbm_mnar.cpp`, compiled on first
use with Rcpp; needs Rtools on Windows). It maximises the paper's variational criterion with
the same Taylor approximations as the authors' code, by block-coordinate ascent (L-BFGS-B
for continuous parameters, closed-form updates for the rest) instead of a single L-BFGS.
For 2025, `04_fit_votes.R` uses 1,256 ballots drawn at random (seed 2025) to match 2018.
The fit is saved to `results/fits/` after every iteration: a run can be killed at any time
and the file analysed (`converged` says whether it finished); the same command resumes it.

In R, `source("R/load_votes.R")` then `load_votes("data/raw/2018")` or
`load_votes("data/processed/2025")` returns `list(X, rows, cols)`.

## 2018 data format

- `votes.txt`: 576 x 1256 matrix (MPs x ballots), `;`-separated, no header.
  `1` = yes, `-1` = no, `0` = missing ("abstained" and "absent" merged). 85.5% missing.
- `deputes.json`: one `{nom, prenom, groupe}` per row of the matrix.
- `texts.json`: one `{demandeur, titre, date, type}` per column. Dates 2018-01-18 to 2018-12-20;
  columns are not in date order.
- Source: public ballots ("scrutins") of the 15th legislature, http://data.assemblee-nationale.fr/travaux-parlementaires/votes

## 2025 data

Raw files from data.assemblee-nationale.fr, saved in `data/raw/2025/`:
- `scrutins_L17.json.zip`: all ballots of the 17th legislature (Scrutins, JSON).
- `amo30_historique.json.zip`: all actors, mandates and bodies, with history (AMO30).

`scripts/03_build_2025.R` keeps the 4,422 ballots of 2025 and writes `data/processed/2025/`
in the same format as 2018, with one addition: `NA` marks cells where the person was not an MP
on that day, so they can be left out of the likelihood rather than counted as missing votes.

- `votes.txt`: 614 x 4422 (MPs x ballots). `1` yes, `-1` no, `0` abstained / did not vote /
  absent, `NA` not applicable: not an MP that day, or member of the government (ministers keep
  their seat for a month after appointment but cannot vote; the Assembly lists them as
  non-voting). Two MPs in government for their whole 2025 term are dropped. Vote corrections
  ("mises au point") are ignored, as in the paper. 72.7% of applicable cells are `0`.
- `deputes.json`: `{acteur, nom, prenom, groupe, seat, departement, periodes}` per row.
- `texts.json`: `{uid, numero, date, type, sort, demandeur, titre}` per column, sorted by date.
- `votes_seat.txt` + `seats.json`: alternative with one row per seat (577 rows), each cell taken
  from whoever held the seat that day (`NA` while vacant).
- `results/seat_changes_2025.csv`: the 39 seats that changed hands in 2025, with causes
  (mostly ministers handing their seat to a substitute and coming back; 5 by-elections).

## Results

- `results/RESULTATS_POUR_SLIDES.md`: summary of every result (in French), figures and how
  to read them.
- `results/figures/`: descriptive figures (`05`); `results/figures/slides/`: slide figures
  (`06`, `07`, `09`, `10`).
- `results/tables/`: CSV tables (group statistics, agreement, ICL).
- `results/fits/`: fitted models (`<year>_<mnar|mar>_K<K>_L<L>.rds`), with their logs in
  `results/logs/`.
