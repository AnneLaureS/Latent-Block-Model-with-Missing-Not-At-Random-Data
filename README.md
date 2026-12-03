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
```

## 2018 data format

- `votes.txt`: 576 x 1256 matrix (MPs x ballots), `;`-separated, no header.
  `1` = yes, `-1` = no, `0` = missing ("abstained" and "absent" merged). 85.5% missing.
- `deputes.json`: one `{nom, prenom, groupe}` per row of the matrix.
- `texts.json`: one `{demandeur, titre, date, type}` per column. Dates 2018-01-18 to 2018-12-20;
  columns are not in date order.
- Source: public ballots ("scrutins") of the 15th legislature, http://data.assemblee-nationale.fr/travaux-parlementaires/votes
