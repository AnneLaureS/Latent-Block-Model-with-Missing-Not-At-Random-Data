# Latent Block Model with MNAR missingness (Frisch, Leger & Grandvalet 2022).
#
# Data: matrix X with 1 = yes (X_ij = 1 observed), -1 = no (X_ij = 0 observed),
# 0 = missing (NA in the paper), NA = not applicable (cell left out entirely).
#
# Model: Y_i ~ M(alpha), Z_j ~ M(beta), A_i, B_i, C_j, D_j centred Gaussians,
#   P(yes) = pi_kl     expit(mu + A_i + B_i + C_j + D_j)
#   P(no)  = (1-pi_kl) expit(mu + A_i - B_i + C_j - D_j)
#   P(missing) = 1 - P(yes) - P(no).
# A, C drive the MAR part (propensity to vote), B, D the MNAR part (extra
# propensity to vote when the answer is yes). mnar = FALSE gives the MAR model
# (B = D = 0).
#
# Inference maximises the variational criterion J of the paper (Appendix A),
# with the same second-order Taylor approximations as the authors' code. The
# optimisation is block-coordinate ascent on J:
#   1. Gaussian variational parameters, mu and pi: L-BFGS-B with exact gradients
#   2. sigma^2, alpha, beta: closed form
#   3. tau (rows) and eta (columns): closed-form mean-field updates
# (the authors run L-BFGS on everything; each step here increases the same J).

library(Matrix)

.kernel_env <- new.env()
load_kernel <- function() {
  if (!is.null(.kernel_env$f)) return(invisible(.kernel_env$f))
  cache <- file.path(Sys.getenv("LOCALAPPDATA", tempdir()), "lbm_mnar_rcpp")
  Rcpp::sourceCpp(file.path("src", "lbm_mnar.cpp"), cacheDir = cache, env = .kernel_env)
  .kernel_env$f <- .kernel_env$mnar_missing_kernel
  invisible(.kernel_env$f)
}

# ---- Data -------------------------------------------------------------------

prepare_lbm_data <- function(X) {
  X <- as.matrix(X)
  n1 <- nrow(X); n2 <- ncol(X)
  yes <- which(X == 1, arr.ind = TRUE)
  no  <- which(X == -1, arr.ind = TRUE)
  mis <- which(X == 0, arr.ind = TRUE)
  mis <- mis[order(mis[, 1], mis[, 2]), , drop = FALSE]
  inc <- function(idx, n, by) sparseMatrix(i = idx[, by], j = seq_len(nrow(idx)), x = 1,
                                           dims = c(n, nrow(idx)))
  list(
    n1 = n1, n2 = n2, X = X,
    yes = yes, no = no,
    P = sparseMatrix(i = yes[, 1], j = yes[, 2], x = 1, dims = c(n1, n2)),
    N = sparseMatrix(i = no[, 1],  j = no[, 2],  x = 1, dims = c(n1, n2)),
    # incidence matrices: cell-level vectors -> row / column sums
    Ry = inc(yes, n1, 1), Cy = inc(yes, n2, 2), Rn = inc(no, n1, 1), Cn = inc(no, n2, 2),
    row_ptr = c(0L, cumsum(tabulate(mis[, 1], n1))),
    col_idx = as.integer(mis[, 2] - 1L),
    n_mis = nrow(mis),
    n_cells = sum(!is.na(X))
  )
}

# ---- Criterion ----------------------------------------------------------------

xlogx <- function(p) ifelse(p > 0, p * log(p), 0)

kernel_call <- function(par, d, grad_cont = FALSE, grad_pi = FALSE, s_tau = FALSE,
                        s_nu = FALSE, threads = 0L) {
  # 0 = physical cores (logical cores bring nothing on this kernel)
  if (threads <= 0) threads <- getOption("lbm.threads", parallel::detectCores(logical = FALSE))
  load_kernel()(d$row_ptr, d$col_idx,
                par$mu + par$mA, par$mC, par$mB, par$mD,
                par$vA, par$vC, par$vB, par$vD,
                par$pi, par$tau, par$eta,
                grad_cont, grad_pi, s_tau, s_nu, as.integer(threads))
}

# Taylor terms of the observed (yes / no) cells and their derivatives
obs_terms <- function(par, d) {
  term <- function(idx, sign) {
    i <- idx[, 1]; j <- idx[, 2]
    s <- par$mu + par$mA[i] + par$mC[j] + sign * (par$mB[i] + par$mD[j])
    V <- par$vA[i] + par$vB[i] + par$vC[j] + par$vD[j]
    e <- plogis(s); e1 <- e * (1 - e)
    list(value = sum(plogis(s, log.p = TRUE) - 0.5 * e1 * V),
         ds = (1 - e) - 0.5 * e1 * (1 - 2 * e) * V,
         dV = -0.5 * e1)
  }
  list(yes = term(d$yes, 1), no = term(d$no, -1))
}

entropy_q <- function(par, mnar) {
  n_gauss <- length(par$vA) + length(par$vC)
  h <- -sum(xlogx(par$tau)) - sum(xlogx(par$eta)) +
    0.5 * n_gauss * (log(2 * pi) + 1) + 0.5 * (sum(log(par$vA)) + sum(log(par$vC)))
  if (mnar) h <- h + 0.5 * n_gauss * (log(2 * pi) + 1) +
    0.5 * (sum(log(par$vB)) + sum(log(par$vD)))
  h
}

gauss_prior <- function(m, v, s2) -length(m) / 2 * (log(2 * pi) + log(s2)) - sum(m^2 + v) / (2 * s2)

criterion <- function(par, d, mnar, kern = NULL, obs = NULL) {
  if (is.null(kern)) kern <- kernel_call(par, d)
  if (is.null(obs)) obs <- obs_terms(par, d)
  Py <- crossprod(par$tau, d$P %*% par$eta); Pn <- crossprod(par$tau, d$N %*% par$eta)
  J <- entropy_q(par, mnar) +
    sum(colSums(par$tau) * log(par$alpha)) + sum(colSums(par$eta) * log(par$beta)) +
    gauss_prior(par$mA, par$vA, par$s2A) + gauss_prior(par$mC, par$vC, par$s2C) +
    sum(as.matrix(Py) * log(par$pi)) + sum(as.matrix(Pn) * log1p(-par$pi)) +
    obs$yes$value + obs$no$value + kern$value
  if (mnar) J <- J + gauss_prior(par$mB, par$vB, par$s2B) + gauss_prior(par$mD, par$vD, par$s2D)
  J
}

# ---- Step 1: continuous parameters ------------------------------------------

pack_cont <- function(par, mnar) {
  th <- c(par$mA, log(par$vA), par$mC, log(par$vC))
  if (mnar) th <- c(th, par$mB, log(par$vB), par$mD, log(par$vD))
  c(th, par$mu, qlogis(par$pi))
}

unpack_cont <- function(th, par, mnar) {
  n1 <- length(par$mA); n2 <- length(par$mC); o <- 0
  take <- function(n) { x <- th[o + seq_len(n)]; o <<- o + n; x }
  par$mA <- take(n1); par$vA <- exp(take(n1)); par$mC <- take(n2); par$vC <- exp(take(n2))
  if (mnar) {
    par$mB <- take(n1); par$vB <- exp(take(n1)); par$mD <- take(n2); par$vD <- exp(take(n2))
  }
  par$mu <- take(1)
  par$pi[] <- plogis(take(length(par$pi)))
  par
}

grad_cont <- function(par, d, mnar, kern, obs) {
  y <- obs$yes; n <- obs$no
  rs <- function(Rm, x) as.vector(Rm %*% x)
  dV_r <- rs(d$Ry, y$dV) + rs(d$Rn, n$dV)
  dV_c <- rs(d$Cy, y$dV) + rs(d$Cn, n$dV)
  gmA <- kern$gA + rs(d$Ry, y$ds) + rs(d$Rn, n$ds) - par$mA / par$s2A
  gmC <- kern$gC + rs(d$Cy, y$ds) + rs(d$Cn, n$ds) - par$mC / par$s2C
  gvA <- (kern$gRA + dV_r + 0.5 / par$vA - 0.5 / par$s2A) * par$vA
  gvC <- (kern$gRC + dV_c + 0.5 / par$vC - 0.5 / par$s2C) * par$vC
  g <- c(gmA, gvA, gmC, gvC)
  if (mnar) {
    gmB <- kern$gB + rs(d$Ry, y$ds) - rs(d$Rn, n$ds) - par$mB / par$s2B
    gmD <- kern$gD + rs(d$Cy, y$ds) - rs(d$Cn, n$ds) - par$mD / par$s2D
    gvB <- (kern$gRB + dV_r + 0.5 / par$vB - 0.5 / par$s2B) * par$vB
    gvD <- (kern$gRD + dV_c + 0.5 / par$vD - 0.5 / par$s2D) * par$vD
    g <- c(g, gmB, gvB, gmD, gvD)
  }
  gmu <- sum(kern$gA) + sum(y$ds) + sum(n$ds)
  Py <- as.matrix(crossprod(par$tau, d$P %*% par$eta))
  Pn <- as.matrix(crossprod(par$tau, d$N %*% par$eta))
  gpi <- (kern$Gpi + Py / par$pi - Pn / (1 - par$pi)) * par$pi * (1 - par$pi)
  c(g, gmu, as.vector(gpi))
}

step_cont <- function(par, d, mnar, maxit, threads) {
  cache <- new.env()
  eval_at <- function(th) {
    if (!identical(cache$th, th)) {
      p <- unpack_cont(th, par, mnar)
      kern <- kernel_call(p, d, grad_cont = TRUE, grad_pi = TRUE, threads = threads)
      obs <- obs_terms(p, d)
      cache$th <- th
      cache$J <- criterion(p, d, mnar, kern, obs)
      cache$g <- grad_cont(p, d, mnar, kern, obs)
    }
    cache
  }
  th0 <- pack_cont(par, mnar)
  n_g <- length(th0) - 1 - length(par$pi)
  # bounds keep variances and pi away from degenerate values
  is_logv <- rep(FALSE, length(th0))
  blocks <- if (mnar) 8 else 4
  sizes <- rep(c(length(par$mA), length(par$mA), length(par$mC), length(par$mC)), blocks / 4)
  ends <- cumsum(sizes); starts <- ends - sizes + 1
  for (b in seq(2, blocks, by = 2)) is_logv[starts[b]:ends[b]] <- TRUE
  lower <- rep(-Inf, length(th0)); upper <- rep(Inf, length(th0))
  lower[is_logv] <- log(1e-8); upper[is_logv] <- log(25)
  ip <- (n_g + 2):length(th0); lower[ip] <- -12; upper[ip] <- 12
  th0 <- pmin(pmax(th0, lower), upper)
  opt <- optim(th0, function(th) -eval_at(th)$J, function(th) -eval_at(th)$g,
               method = "L-BFGS-B", lower = lower, upper = upper,
               control = list(maxit = maxit, factr = 1e5, lmm = 20))
  unpack_cont(opt$par, par, mnar)
}

# ---- Steps 2-3: closed-form updates -------------------------------------------

step_closed <- function(par, mnar) {
  par$s2A <- mean(par$mA^2 + par$vA); par$s2C <- mean(par$mC^2 + par$vC)
  if (mnar) { par$s2B <- mean(par$mB^2 + par$vB); par$s2D <- mean(par$mD^2 + par$vD) }
  par$alpha <- pmax(colMeans(par$tau), 1e-10); par$beta <- pmax(colMeans(par$eta), 1e-10)
  par
}

softmax_rows <- function(M) {
  M <- M - apply(M, 1, max)
  E <- exp(M)
  P <- E / rowSums(E)
  P <- pmax(P, 1e-12)
  P / rowSums(P)
}

step_classes <- function(par, d, threads) {
  lp <- log(par$pi); lq <- log1p(-par$pi)
  k <- kernel_call(par, d, s_tau = TRUE, threads = threads)
  S <- as.matrix(d$P %*% (par$eta %*% t(lp)) + d$N %*% (par$eta %*% t(lq))) + k$Stau
  par$tau <- softmax_rows(sweep(S, 2, log(par$alpha), "+"))
  k <- kernel_call(par, d, s_nu = TRUE, threads = threads)
  S <- as.matrix(crossprod(d$P, par$tau %*% lp) + crossprod(d$N, par$tau %*% lq)) + k$Snu
  par$eta <- softmax_rows(sweep(S, 2, log(par$beta), "+"))
  par
}

# ---- Initialisation (paper, Appendix B) ----------------------------------------

spectral_clusters <- function(W, k, nstart = 20) {
  dg <- rowSums(abs(W)); dg[dg == 0] <- 1
  Lm <- W / sqrt(dg) / rep(sqrt(dg), each = nrow(W))
  e <- eigen(Lm, symmetric = TRUE)
  U <- e$vectors[, order(abs(e$values), decreasing = TRUE)[seq_len(k)], drop = FALSE]
  stats::kmeans(U, k, nstart = nstart, iter.max = 100)$cluster
}

one_hot_soft <- function(cl, k, eps = 0.1) {
  M <- matrix(eps / k, length(cl), k)
  M[cbind(seq_along(cl), cl)] <- M[cbind(seq_along(cl), cl)] + 1 - eps
  M
}

init_params <- function(d, K, L, mnar, init = c("spectral", "random")) {
  init <- match.arg(init)
  X0 <- d$X; X0[is.na(X0)] <- 0
  if (init == "spectral") {
    tau <- one_hot_soft(spectral_clusters(tcrossprod(X0), K), K)
    eta <- one_hot_soft(spectral_clusters(crossprod(X0), L), L)
  } else {
    tau <- softmax_rows(matrix(rnorm(d$n1 * K, sd = 2), d$n1, K))
    eta <- softmax_rows(matrix(rnorm(d$n2 * L, sd = 2), d$n2, L))
  }
  Py <- as.matrix(crossprod(tau, d$P %*% eta)); Pn <- as.matrix(crossprod(tau, d$N %*% eta))
  obs_rate <- (nrow(d$yes) + nrow(d$no)) / d$n_cells
  # MAR effects start from row / column observation rates (log-odds deviations)
  nn_r <- rowSums(!is.na(d$X)); nn_c <- colSums(!is.na(d$X))
  ob_r <- (tabulate(d$yes[, 1], d$n1) + tabulate(d$no[, 1], d$n1) + 0.5) / (nn_r + 1)
  ob_c <- (tabulate(d$yes[, 2], d$n2) + tabulate(d$no[, 2], d$n2) + 0.5) / (nn_c + 1)
  mu <- qlogis(obs_rate)
  par <- list(
    tau = tau, eta = eta,
    alpha = colMeans(tau), beta = colMeans(eta),
    pi = (Py + 1) / (Py + Pn + 2),
    mu = mu,
    mA = 0.5 * (qlogis(ob_r) - mu), vA = rep(0.01, d$n1),
    mC = 0.5 * (qlogis(ob_c) - mu), vC = rep(0.01, d$n2),
    mB = rep(0, d$n1), vB = rep(0, d$n1), mD = rep(0, d$n2), vD = rep(0, d$n2),
    s2A = runif(1), s2C = runif(1), s2B = 0, s2D = 0
  )
  if (mnar) {
    par$mB <- runif(d$n1, -0.1, 0.1); par$vB <- rep(0.01, d$n1)
    par$mD <- runif(d$n2, -0.1, 0.1); par$vD <- rep(0.01, d$n2)
    par$s2B <- runif(1); par$s2D <- runif(1)
  }
  par
}

# ---- Fit ----------------------------------------------------------------------

#' Fit the LBM with MNAR (or MAR) missingness.
#' @param X matrix coded 1 / -1 / 0 / NA (see top of file)
#' @param K,L numbers of row and column classes
#' @param checkpoint optional .rds path: the current fit is saved there after
#'   every iteration (with converged = FALSE until the end), so the run can be
#'   killed at any time and the last state analysed or resumed
#' @param resume optional fit object (e.g. readRDS(checkpoint)) to continue from
#' @param extra optional named list stored in the result (e.g. data labels)
#' @return list with parameters, criterion J, ICL, MAP classes, trace
fit_lbm_mnar <- function(X, K, L, mnar = TRUE, init = "spectral", seed = 1,
                         max_iter = 200, cont_maxit = 50, tol = 1e-7,
                         threads = 0L, verbose = TRUE, d = NULL,
                         checkpoint = NULL, resume = NULL, extra = NULL) {
  set.seed(seed)
  if (is.null(d)) d <- prepare_lbm_data(X)
  if (is.null(resume)) {
    par <- init_params(d, K, L, mnar, init); trace <- numeric(0); sec0 <- 0
  } else {
    stopifnot(resume$K == K, resume$L == L, resume$mnar == mnar)
    par <- resume$par; trace <- resume$trace; sec0 <- resume$seconds
  }
  J_old <- if (length(trace)) trace[length(trace)] else -Inf
  t0 <- Sys.time(); converged <- FALSE
  make_fit <- function(J) {
    c(list(par = par, J = J, icl = icl(par, J, d, mnar), K = K, L = L, mnar = mnar,
         rows = max.col(par$tau, "first"), cols = max.col(par$eta, "first"),
         trace = trace, iterations = length(trace), converged = converged,
         seconds = sec0 + as.numeric(difftime(Sys.time(), t0, units = "secs"))), extra)
  }
  for (it in seq_len(max_iter - length(trace))) {
    par <- step_cont(par, d, mnar, cont_maxit, threads)
    par <- step_closed(par, mnar)
    par <- step_classes(par, d, threads)
    par <- step_closed(par, mnar)
    J <- criterion(par, d, mnar, kernel_call(par, d, threads = threads))
    trace <- c(trace, J)
    converged <- abs(J - J_old) < tol * abs(J)
    fit <- make_fit(J)
    if (verbose) cat(sprintf("[K=%d L=%d %s] iter %3d  J = %.3f  (+%.3f, %.0fs)\n", K, L,
                             if (mnar) "MNAR" else "MAR", length(trace), J, J - J_old,
                             fit$seconds))
    if (!is.null(checkpoint)) {  # write then rename, so a kill never leaves a broken file
      tmp <- paste0(checkpoint, ".tmp"); saveRDS(fit, tmp); file.rename(tmp, checkpoint)
    }
    if (converged) break
    J_old <- J
  }
  fit
}

# Asymptotic ICL (paper, Section 5.1): J - H(q) - penalties
icl <- function(par, J, d, mnar) {
  K <- ncol(par$tau); L <- ncol(par$eta); n1 <- d$n1; n2 <- d$n2
  pen <- (K - 1) / 2 * log(n1) + (L - 1) / 2 * log(n2) + (K * L + 1) / 2 * log(n1 * n2) +
    (if (mnar) 1 else 0.5) * log(n1 * n2)
  J - entropy_q(par, mnar) - pen
}

# ---- Simulation (paper, Section 6) ------------------------------------------------

simulate_lbm_mnar <- function(n1, n2, alpha, beta, pi, mu = 1, s2A = 1, s2B = 1,
                              s2C = 1, s2D = 1) {
  Y <- sample(length(alpha), n1, TRUE, alpha); Z <- sample(length(beta), n2, TRUE, beta)
  A <- rnorm(n1, 0, sqrt(s2A)); B <- rnorm(n1, 0, sqrt(s2B))
  C <- rnorm(n2, 0, sqrt(s2C)); D <- rnorm(n2, 0, sqrt(s2D))
  Xc <- matrix(rbinom(n1 * n2, 1, pi[cbind(rep(Y, n2), rep(Z, each = n1))]), n1, n2)
  sgn <- 2 * Xc - 1
  p_obs <- plogis(mu + outer(A, C, "+") + sgn * outer(B, D, "+"))
  M <- matrix(rbinom(n1 * n2, 1, p_obs), n1, n2)
  X <- ifelse(M == 1, sgn, 0L)
  list(X = X, Y = Y, Z = Z, A = A, B = B, C = C, D = D, complete = Xc)
}
