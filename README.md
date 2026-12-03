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
```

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

- `votes.txt`: 616 x 4422 (MPs x ballots). `1` yes, `-1` no, `0` abstained / did not vote /
  absent, `NA` not in office. 72.8% of in-office cells are `0`.
- `deputes.json`: `{acteur, nom, prenom, groupe, seat, departement, periodes}` per row.
- `texts.json`: `{uid, numero, date, type, sort, demandeur, titre}` per column, sorted by date.
- `votes_seat.txt` + `seats.json`: alternative with one row per seat (577 rows), each cell taken
  from whoever held the seat that day (`NA` while vacant).
- `results/seat_changes_2025.csv`: the 39 seats that changed hands in 2025, with causes
  (mostly ministers handing their seat to a substitute and coming back; 5 by-elections).
