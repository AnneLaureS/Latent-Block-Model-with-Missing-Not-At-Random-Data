# Fit the model on a grid of (K, L), one fit after the other, to compare them with the ICL.
#
#   Rscript scripts/08_fit_grid.R <year> [Ks] [Ls] [models]
#   Rscript scripts/08_fit_grid.R 2025                         # default grid below
#   Rscript scripts/08_fit_grid.R 2025 8,11,14,17 8,11,14,17 mnar,mar
#
# Each fit goes through scripts/04_fit_votes.R, so it is saved after every
# iteration, skipped if already converged and resumed if interrupted: the grid
# can be stopped (Ctrl+C) and relaunched with the same command at any time.
# Fits run on the same ballots (seed 2025), so their ICL are comparable.
# Cost: about 70 min for 14 x 14 on 4 cores; smaller grids are faster.
# Then draw the ICL with:  Rscript scripts/09_icl_figure.R

args <- commandArgs(TRUE)
year   <- if (length(args) >= 1) args[1] else "2025"
Ks     <- if (length(args) >= 2) as.integer(strsplit(args[2], ",")[[1]]) else c(10L, 14L, 18L)
Ls     <- if (length(args) >= 3) as.integer(strsplit(args[3], ",")[[1]]) else c(10L, 14L, 18L)
models <- if (length(args) >= 4) strsplit(args[4], ",")[[1]] else c("mnar", "mar")

rscript <- file.path(R.home("bin"), "Rscript")
dir.create(file.path("results", "logs"), recursive = TRUE, showWarnings = FALSE)
grid <- expand.grid(K = Ks, L = Ls, model = models, stringsAsFactors = FALSE)
grid <- grid[order(grid$K * grid$L), ]   # small models first: results arrive sooner

for (g in seq_len(nrow(grid))) {
  K <- grid$K[g]; L <- grid$L[g]; model <- grid$model[g]
  log <- file.path("results", "logs", sprintf("%s_%s_K%d_L%d.log", year, model, K, L))
  cat(sprintf("[%s] %d/%d  %s K=%d L=%d  (log: %s)\n", format(Sys.time(), "%H:%M"),
              g, nrow(grid), model, K, L, log))
  status <- system2(rscript, c("scripts/04_fit_votes.R", year, K, L, model),
                    stdout = log, stderr = log)
  if (status != 0) cat("  failed, see the log\n")
}
cat("Done. Rscript scripts/09_icl_figure.R\n")
