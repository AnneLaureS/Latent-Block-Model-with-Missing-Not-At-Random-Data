# Figures for the slides on the fitted LBM-MNAR models (French labels), 2018 vs 2025.
# Run from the repo root:  Rscript scripts/07_slide_figures_model.R [K] [L] [K2025] [L2025]
# Uses results/fits/<year>_mnar_K<K>_L<L>.rds (default 14 x 14, the paper's choice);
# K2025 L2025 give another size for 2025 only (e.g. 14 14 18 18). Any size other than
# 14 x 14 is added to the file names (matrice_2025_18x18.png, classes_groupes_18x18.png...).
# Writes results/figures/slides/:
#   matrice_2018.png, matrice_2025.png   votes reordered by MP class and ballot class (paper Fig. 11)
#   classes_groupes.png                  political groups inside each MP class
#   propensions.png                      MP propensities nu_A vs nu_B (paper Fig. 12)
# and prints the numbers quoted on the slides (variances, ARI, ANOVA).

source("R/load_votes.R")
source("R/groups.R")
library(ggplot2)

args <- commandArgs(TRUE)
K <- if (length(args) >= 1) as.integer(args[1]) else 14L
L <- if (length(args) >= 2) as.integer(args[2]) else 14L
size <- list(`2018` = c(K, L),
             `2025` = c(if (length(args) >= 3) as.integer(args[3]) else K,
                        if (length(args) >= 4) as.integer(args[4]) else L))
tag <- function(y) if (all(size[[y]] == 14L)) "" else sprintf("_%dx%d", size[[y]][1], size[[y]][2])
tag_all <- paste0(unique(c(tag("2018"), tag("2025"))), collapse = "")

out <- file.path("results", "figures", "slides")
dir.create(out, recursive = TRUE, showWarnings = FALSE)

ink <- "#191919"; ink2 <- "#666666"; grid_col <- "#e7e7e7"
theme_set(theme_minimal(base_size = 12) + theme(
  text = element_text(colour = ink), axis.text = element_text(colour = ink2),
  axis.title = element_text(colour = ink2), plot.subtitle = element_text(colour = ink2, hjust = 0.5),
  plot.caption = element_text(colour = ink2, hjust = 0, size = 9),
  panel.grid.major = element_line(colour = grid_col, linewidth = 0.3),
  panel.grid.minor = element_blank(), strip.text = element_text(colour = ink, face = "bold"),
  legend.position = "top", legend.title = element_blank(),
  plot.title = element_text(face = "bold", hjust = 0.5), plot.title.position = "plot"))
save_fig <- function(p, name, w, h) {
  ggsave(file.path(out, name), p, width = w, height = h, dpi = 300, bg = "white")
}

# ---- Fits and the matching vote matrices ---------------------------------------
years <- c("2018", "2025")
fits <- setNames(lapply(years, function(y) {
  readRDS(file.path("results", "fits", sprintf("%s_mnar_K%d_L%d.rds", y, size[[y]][1], size[[y]][2])))
}), years)
X <- setNames(lapply(years, function(y) {
  v <- load_votes(if (y == "2018") file.path("data", "raw", "2018") else file.path("data", "processed", y))
  f <- fits[[y]]
  stopifnot(identical(v$rows$groupe, f$mps$groupe))
  if (!is.null(v$cols$uid)) v$X[, match(f$ballots, v$cols$uid)] else v$X
}), years)
for (y in years) stopifnot(!anyNA(colSums(!is.na(X[[y]]))), ncol(X[[y]]) == length(fits[[y]]$cols))

# ---- MP classes, ordered left to right ----------------------------------------
# A class's position = mean seating position of its MPs (non-attached MPs left out).
mp <- rbindlist(lapply(years, function(y) {
  f <- fits[[y]]
  data.table(year = y, i = seq_along(f$rows), groupe = f$mps$groupe, classe = f$rows,
             nuA = f$par$mA, nuB = f$par$mB)
}))
mp <- groups[mp, on = .(year, groupe)]
cls <- mp[, .(pos = if (any(groupe != "NI")) mean(ordre[groupe != "NI"]) else 99, n = .N),
          by = .(year, classe)][order(year, pos)]
cls[, rang := seq_len(.N), by = year]
mp <- cls[, .(year, classe, rang)][mp, on = .(year, classe)]

# Short description of a class: its main groups (>= 10 % of the class)
compo <- mp[, .N, by = .(year, rang, groupe, ordre)][order(year, rang, -N)]
desc <- compo[, .(txt = paste(sprintf("%s %d", groupe[N >= 0.1 * sum(N)], N[N >= 0.1 * sum(N)]),
                              collapse = ", "), n = sum(N)), by = .(year, rang)]

# ---- 1. Reordered vote matrices (paper Fig. 11) ---------------------------------
vote_col <- c(oui = "#2a6fbb", non = "#d6452f", manquant = "#ececec")
for (y in years) {
  f <- fits[[y]]; m <- mp[year == y]
  # rows: class (left to right), then group, then propensity to vote
  ro <- m[order(rang, ordre, -nuA), i]
  # ballot classes ordered by how much the left-hand MP classes vote yes on them
  pos <- cls[year == y][order(classe), pos]
  score <- apply(f$par$pi, 2, function(p) cor(p, -pos))
  crank <- rank(-score, ties.method = "first")
  co <- order(crank[f$cols], -f$par$mC)
  M <- X[[y]][ro, co]
  dt <- data.table(r = rep(seq_len(nrow(M)), ncol(M)), c = rep(seq_len(ncol(M)), each = nrow(M)),
                   v = as.vector(M))[!is.na(v)]
  dt[, fill := vote_col[c("non", "manquant", "oui")[v + 2]]]
  rcut <- cumsum(table(m$rang))
  ccut <- cumsum(table(crank[f$cols]))
  strip <- data.table(r = seq_along(ro), fill = m$col[match(ro, m$i)])
  lab <- desc[year == y][, `:=`(mid = rcut[rang] - n / 2)][n >= 5]   # tiny classes: no label (they would overlap)
  p <- ggplot(dt, aes(c, r)) +
    geom_raster(aes(fill = fill)) +
    geom_tile(data = strip, aes(x = -12, y = r, fill = fill), width = 18, height = 1) +
    geom_hline(yintercept = head(rcut, -1) + 0.5, colour = ink, linewidth = 0.25) +
    geom_vline(xintercept = head(ccut, -1) + 0.5, colour = ink, linewidth = 0.25) +
    geom_text(data = lab, aes(x = ncol(M) + 15, y = mid, label = txt), hjust = 0,
              size = 3.3, colour = ink) +
    scale_fill_identity(guide = "legend", breaks = vote_col, labels = names(vote_col)) +
    scale_y_reverse(expand = c(0, 0)) +
    scale_x_continuous(expand = c(0, 0)) +
    coord_cartesian(clip = "off") +
    labs(title = sprintf("%s, %d × %d", y, size[[y]][1], size[[y]][2]),
         x = sprintf("%d scrutins, par classe", ncol(M)),
         y = sprintf("%d députés, par classe", nrow(M))) +
    theme(panel.grid = element_blank(), axis.text = element_blank(),
          plot.title = element_text(size = 18),
          axis.title = element_text(colour = ink, size = 13), legend.text = element_text(size = 15),
          legend.key.size = unit(0.7, "cm"), plot.margin = margin(8, 210, 8, 8))
  save_fig(p, sprintf("matrice_%s%s.png", y, tag(y)), w = 10, h = 6.5)
}

# ---- 2. Groups inside each MP class -------------------------------------------------
cg <- groups[compo, on = .(year, groupe, ordre)]
cg[, classe := factor(sprintf("%s-%02d", year, rang))]
setorder(cg, year, rang, ordre)
cg[, mid := cumsum(N) - N / 2, by = .(year, rang)]   # segments in seating order
p <- ggplot(cg, aes(mid, classe)) +
  geom_tile(aes(width = N, fill = col), height = 0.8, colour = "white", linewidth = 0.3) +
  geom_text(data = cg[N >= 12], aes(label = groupe), size = 2.7, colour = "white", fontface = "bold") +
  scale_fill_identity() +
  scale_y_discrete(limits = rev, labels = function(x) paste("classe", as.integer(sub(".*-", "", x)))) +
  scale_x_continuous(expand = expansion(mult = c(0, 0.03))) +
  facet_wrap(~ year, scales = "free_y") +
  labs(title = "Ce que contiennent les classes de députés",
       subtitle = "Classes triées de gauche à droite (position moyenne de leurs députés dans l'hémicycle)",
       x = "Nombre de députés", y = NULL,
       caption = "Groupes de moins de 12 députés dans une classe : non étiquetés (couleurs de l'hémicycle).") +
  theme(panel.grid.major.y = element_blank())
save_fig(p, sprintf("classes_groupes%s.png", tag_all), w = 10, h = 5.5)

# ---- 3. MP propensities (paper Fig. 12) ------------------------------------------------
s2 <- rbindlist(lapply(years, function(y) with(fits[[y]]$par,
  data.table(year = y, mu = mu, s2A = s2A, s2B = s2B, s2C = s2C, s2D = s2D))))
strip <- setNames(sprintf("%s : variance de A = %.2f, de B = %.2f", s2$year, s2$s2A, s2$s2B), s2$year)
# group labels only in 2018: in 2025 all groups sit on top of each other around nu_B = 0
cent <- mp[year == "2018", .(nuA = median(nuA), nuB = median(nuB), n = .N), by = .(year, groupe)][n >= 5]
p <- ggplot(mp, aes(nuA, nuB)) +
  geom_hline(yintercept = 0, colour = "#c2c2c2", linewidth = 0.4) +
  geom_point(aes(colour = col), size = 1.3, alpha = 0.75) +
  ggrepel::geom_label_repel(data = cent, aes(label = groupe), size = 3, colour = ink, seed = 1,
                            fill = alpha("white", 0.8), label.size = 0, box.padding = 0.4,
                            min.segment.length = 0) +
  scale_colour_identity() +
  facet_wrap(~ year, labeller = as_labeller(strip)) +
  labs(title = "Propensions des députés à voter",
       subtitle = "Un point par député (couleur de son groupe) ; étiquette = médiane du groupe (2018)",
       x = expression(nu^{(A)}*" : propension à voter, quel que soit le vote"),
       y = expression(nu^{(B)}*" : effet MNAR (> 0 : vient surtout voter oui)"))
save_fig(p, sprintf("propensions%s.png", tag_all), w = 10, h = 5)

# ---- Numbers for the slides ----------------------------------------------------------------
ari <- function(a, b) {   # adjusted Rand index
  t <- table(a, b); c2 <- function(x) sum(choose(x, 2))
  e <- c2(rowSums(t)) * c2(colSums(t)) / choose(sum(t), 2)
  (c2(t) - e) / ((c2(rowSums(t)) + c2(colSums(t))) / 2 - e)
}
num <- rbindlist(lapply(years, function(y) {
  m <- mp[year == y]; f <- fits[[y]]
  r2 <- function(v) summary(lm(v ~ groupe, m))$r.squared
  data.table(year = y, J = f$J, ICL = f$icl, iterations = f$iterations, minutes = f$seconds / 60,
             ARI_classes_groupes = ari(m$classe, m$groupe),
             R2_nuA_groupe = r2(m$nuA), R2_nuB_groupe = r2(m$nuB))
}))
cat("\nVariances and mu:\n"); print(s2, digits = 3)
cat("\nFit summary (R2 = share of the variance of nu explained by the group, ANOVA):\n"); print(num, digits = 3)
cat("\nMP classes:\n"); print(desc[, .(year, classe = rang, n, txt)])
cat("Written to", out, "\n")
