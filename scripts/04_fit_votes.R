# Fit the LBM-MNAR (or MAR) model on the Assembly votes of one year.
#
#   Rscript scripts/04_fit_votes.R <year> <K> <L> [mnar|mar] [n_ballots] [seed] [tol]
#   Rscript scripts/04_fit_votes.R 2018 14 14            # paper's selected model
#   Rscript scripts/04_fit_votes.R 2025 14 14 mnar 1256   # 1256 random 2025 ballots
#
# n_ballots: number of ballots drawn at random (fixed seed 2025, so every fit on
# a year uses the same ballots); default 1256, the size of the 2018 data.
# tol: stop when J changes by less than tol * |J| (default 1e-6, about 0.25 on 2018).
#
# The fit is saved to results/fits/<year>_<model>_K<K>_L<L>.rds after EVERY
# iteration (field `converged` says whether it finished). So the run can be
# killed at any time and the file analysed; running the same command again
# resumes from that file instead of starting over.

source("R/lbm_mnar.R")
source("R/load_votes.R")

args <- commandArgs(TRUE)
year  <- if (length(args) >= 1) args[1] else "2018"
K     <- if (length(args) >= 2) as.integer(args[2]) else 3L
L     <- if (length(args) >= 3) as.integer(args[3]) else 5L
model <- if (length(args) >= 4) args[4] else "mnar"
n_bal <- if (length(args) >= 5) as.integer(args[5]) else 1256L
seed  <- if (length(args) >= 6) as.integer(args[6]) else 1L
tol   <- if (length(args) >= 7) as.numeric(args[7]) else 1e-6

dir <- if (year == "2018") file.path("data", "raw", "2018") else file.path("data", "processed", year)
v <- load_votes(dir)

if (ncol(v$X) > n_bal) {
  set.seed(2025)
  keep <- sort(sample(ncol(v$X), n_bal))
  v$X <- v$X[, keep]; v$cols <- v$cols[keep, , drop = FALSE]
}
cat(sprintf("%s: %d MPs x %d ballots | yes %.1f%% no %.1f%% missing %.1f%% (of applicable cells)\n",
            year, nrow(v$X), ncol(v$X), 100 * mean(v$X == 1, na.rm = TRUE),
            100 * mean(v$X == -1, na.rm = TRUE), 100 * mean(v$X == 0, na.rm = TRUE)))

out <- file.path("results", "fits")
dir.create(out, recursive = TRUE, showWarnings = FALSE)
f <- file.path(out, sprintf("%s_%s_K%d_L%d.rds", year, model, K, L))

resume <- NULL
if (file.exists(f)) {
  resume <- readRDS(f)
  if (isTRUE(resume$converged)) {
    cat("Already converged:", f, "- delete it to refit.\n"); quit(save = "no")
  }
  cat(sprintf("Resuming from %s (iteration %d, J = %.3f)\n", f, resume$iterations, resume$J))
}

extra <- list(year = year,
              ballots = if (!is.null(v$cols$uid)) v$cols$uid else seq_len(ncol(v$X)),
              mps = v$rows)
fit <- fit_lbm_mnar(v$X, K, L, mnar = model == "mnar", seed = seed, tol = tol,
                    checkpoint = f, resume = resume, extra = extra)

cat(sprintf("\n%s in %.1f min, %d iterations. J = %.2f, ICL = %.2f\n",
            if (fit$converged) "Converged" else "Stopped (max_iter)",
            fit$seconds / 60, fit$iterations, fit$J, fit$icl))
cat("\nMP classes x political groups:\n")
print(table(class = fit$rows, groupe = v$rows$groupe))
cat("\nBallot class sizes:\n"); print(table(fit$cols))
cat("\nEstimated pi (probability of 'yes' per block):\n"); print(round(fit$par$pi, 2))
cat("\nSaved", f, "\n")
