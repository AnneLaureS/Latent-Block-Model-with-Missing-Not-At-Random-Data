# Checks of the LBM-MNAR implementation.
# Run from the repo root:  Rscript tests/test_lbm_mnar.R

source("R/lbm_mnar.R")
set.seed(42)

eps <- 0.15
pi_true <- matrix(c(eps, eps, 1 - eps,
                    eps, 1 - eps, 1 - eps,
                    1 - eps, 1 - eps, eps), 3, 3, byrow = TRUE)
sim <- simulate_lbm_mnar(40, 30, rep(1 / 3, 3), rep(1 / 3, 3), pi_true)
X <- sim$X
X[sample(length(X), 20)] <- NA          # a few "not applicable" cells
d <- prepare_lbm_data(X)
cat(sprintf("Simulated 40 x 30: %.0f%% missing\n", 100 * mean(X == 0, na.rm = TRUE)))

# 1. Analytic gradient of J vs central finite differences ----------------------
for (mnar in c(TRUE, FALSE)) {
  par <- init_params(d, 3, 3, mnar, "random")
  par$vA <- runif(d$n1, 0.05, 0.5); par$vC <- runif(d$n2, 0.05, 0.5)
  if (mnar) { par$vB <- runif(d$n1, 0.05, 0.5); par$vD <- runif(d$n2, 0.05, 0.5) }
  th <- pack_cont(par, mnar)
  f <- function(t) { p <- unpack_cont(t, par, mnar); criterion(p, d, mnar) }
  p <- unpack_cont(th, par, mnar)
  g <- grad_cont(p, d, mnar, kernel_call(p, d, grad_cont = TRUE, grad_pi = TRUE), obs_terms(p, d))
  idx <- unique(c(1, 45, 75, 100, sample(length(th), 40), length(th) - 0:9))
  h <- 1e-5
  num <- vapply(idx, function(k) {
    e <- numeric(length(th)); e[k] <- h
    (f(th + e) - f(th - e)) / (2 * h)
  }, 0)
  rel <- max(abs(num - g[idx]) / pmax(1, abs(num)))
  cat(sprintf("[%s] gradient check: max relative error %.2e over %d coordinates\n",
              if (mnar) "MNAR" else "MAR", rel, length(idx)))
  stopifnot(rel < 1e-5)
}

# 2. Each block step increases J ----------------------------------------------------
par <- init_params(d, 3, 3, TRUE, "spectral")
J <- criterion(par, d, TRUE)
for (it in 1:3) {
  par <- step_cont(par, d, TRUE, 30, 0); J1 <- criterion(par, d, TRUE)
  par <- step_closed(par, TRUE);          J2 <- criterion(par, d, TRUE)
  par <- step_classes(par, d, 0);         J3 <- criterion(par, d, TRUE)
  cat(sprintf("iter %d: J %.4f -> cont %.4f -> closed %.4f -> classes %.4f\n", it, J, J1, J2, J3))
  stopifnot(J1 >= J - 1e-8, J2 >= J1 - 1e-8, J3 >= J2 - 1e-8)
  J <- J3
}

# 3. Class recovery on a larger simulated matrix ------------------------------------
sim <- simulate_lbm_mnar(200, 200, rep(1 / 3, 3), rep(1 / 3, 3), pi_true)
fit <- fit_lbm_mnar(sim$X, 3, 3, mnar = TRUE, verbose = FALSE)
fit_mar <- fit_lbm_mnar(sim$X, 3, 3, mnar = FALSE, verbose = FALSE)
ari <- function(f) c(rows = aricode::ARI(f$rows, sim$Y), cols = aricode::ARI(f$cols, sim$Z))
cat(sprintf("200 x 200, %.0f%% missing\n", 100 * mean(sim$X == 0)))
cat(sprintf("MNAR: ARI rows %.3f cols %.3f | ICL %.1f | cor(B, B_hat) %.2f | mu_hat %.2f (true 1)\n",
            ari(fit)[1], ari(fit)[2], fit$icl, cor(sim$B, fit$par$mB), fit$par$mu))
cat(sprintf("MAR : ARI rows %.3f cols %.3f | ICL %.1f\n", ari(fit_mar)[1], ari(fit_mar)[2], fit_mar$icl))
cat("ICL prefers", if (fit$icl > fit_mar$icl) "MNAR (correct)" else "MAR (wrong)", "\n")
cat("All checks passed.\n")
