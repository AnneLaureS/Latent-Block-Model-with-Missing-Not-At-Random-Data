# Reordered vote matrix laid out like the paper's Fig. 11 (French labels).
# Run from the repo root:  Rscript scripts/10_matrice_article.R [year] [K] [L]
# Writes results/figures/slides/matrice_<year>_article.png: votes reordered by MP class
# (rows) and ballot class (columns), black class lines, MP classes numbered from 0 at the
# top with their group composition, ballot classes lettered A, B, ...
# Row order follows the paper: left-wing opposition, right-wing opposition, others,
# then the classes supporting the government (LaREM / MODEM in 2018, EPR / DEM / HOR in 2025).
# Column order: see below (government-approved ballots first, as the paper's A and B).

source("R/load_votes.R")
source("R/groups.R")
library(ggplot2)

args <- commandArgs(TRUE)
y <- if (length(args) >= 1) args[1] else "2018"
K <- if (length(args) >= 2) as.integer(args[2]) else 14L
L <- if (length(args) >= 3) as.integer(args[3]) else 14L

f <- readRDS(file.path("results", "fits", sprintf("%s_mnar_K%d_L%d.rds", y, K, L)))
v <- load_votes(if (y == "2018") file.path("data", "raw", "2018") else file.path("data", "processed", y))
stopifnot(identical(v$rows$groupe, f$mps$groupe))
X <- if (!is.null(v$cols$uid)) v$X[, match(f$ballots, v$cols$uid)] else v$X

gouv  <- list(`2018` = c("LaREM", "MODEM"), `2025` = c("EPR", "DEM", "HOR"))[[y]]
gauche <- groups[year == y & famille == "Gauche", groupe]
droite <- groups[year == y & famille %in% c("Droite", "Extrême droite"), groupe]

mp <- groups[year == y][data.table(i = seq_along(f$rows), groupe = f$mps$groupe, classe = f$rows,
                                   nuA = f$par$mA), on = "groupe"]
cls <- mp[, .(n = .N, g = mean(groupe %in% gouv), l = mean(groupe %in% gauche),
              d = mean(groupe %in% droite), pos = mean(ordre)), by = classe]
cls[, bloc := fifelse(g > 0.5, 4L, fifelse(l > 0.5, 1L, fifelse(d > 0.5, 2L, 3L)))]
setorder(cls, bloc, pos)
cls[, rang := seq_len(.N) - 1L]                       # numbered from 0, as in the paper
mp <- cls[, .(classe, rang)][mp, on = "classe"]

# ballot classes: government side yes minus opposition yes, decreasing
pi <- f$par$pi
w_g <- cls[order(classe), bloc == 4L]
score <- colMeans(pi[w_g, , drop = FALSE]) - colMeans(pi[!w_g, , drop = FALSE])
# as in the paper: the two classes the government side approves most (A, B), then the
# class the opposition approves and the government side rejects most (paper's C), then
# the others by decreasing score
o <- order(-score)
ord_l <- c(o[1:2], o[L], o[3:(L - 1)])
crank <- integer(L); crank[ord_l] <- seq_len(L)       # 1 = A
lettre <- LETTERS[seq_len(L)]

ro <- mp[order(rang, ordre, -nuA), i]
co <- order(crank[f$cols], -f$par$mC)
M <- X[ro, co]
vote_col <- c(manquant = "#ececec", oui = "#2a6fbb", non = "#d6452f")   # same colours as script 07
dt <- data.table(r = rep(seq_len(nrow(M)), ncol(M)), c = rep(seq_len(ncol(M)), each = nrow(M)),
                 v = as.vector(M))[!is.na(v)]
dt[, fill := vote_col[c("non", "manquant", "oui")[v + 2]]]
rcut <- cumsum(table(factor(mp$rang, levels = cls$rang)))
ccut <- cumsum(table(factor(crank[f$cols], levels = seq_len(L))))

# class labels as in the paper: "0: SOC(25) FI(12) ..."
desc <- mp[, .N, by = .(rang, groupe)][order(rang, -N)][
  , .(txt = paste(sapply(split(sprintf("%s(%d)", groupe, N), (seq_len(.N) - 1) %/% 5),
                            paste, collapse = " "), collapse = "
"), n = sum(N)), by = rang]   # 5 groups a line
desc[, mid := rcut[as.character(rang)] - n / 2]
cmid <- data.table(x = ccut - diff(c(0, ccut)) / 2, lab = lettre)

ink <- "#191919"; ink2 <- "#666666"; red <- "#e0201b"
p1 <- ggplot(dt, aes(c, r)) +
  geom_raster(aes(fill = fill)) +
  annotate("segment", x = 0.5, xend = ncol(M) + 0.5, y = head(rcut, -1) + 0.5,
           yend = head(rcut, -1) + 0.5, colour = ink, linewidth = 0.3) +
  geom_vline(xintercept = head(ccut, -1) + 0.5, colour = ink, linewidth = 0.3) +
  geom_text(data = desc, aes(x = -25, y = mid, label = sprintf("%d: %s", rang, txt)),
            hjust = 1, size = 2.3, colour = ink, lineheight = 0.9) +
  geom_text(data = cmid, aes(x = x, y = -10, label = lab), size = 2.8, colour = ink) +
  annotate("rect", xmin = 0.5, xmax = ncol(M) + 0.5, ymin = 0.5, ymax = nrow(M) + 0.5,
           fill = NA, colour = ink, linewidth = 0.4) +
  scale_fill_identity(guide = "legend", breaks = vote_col,
                      labels = c("vote manquant", "vote pour", "vote contre"), name = NULL) +
  scale_y_reverse(expand = c(0, 0)) +
  scale_x_continuous(expand = c(0, 0)) +
  coord_cartesian(xlim = c(-560, ncol(M) + 0.5), clip = "off") +   # left part of the panel holds the class labels
  labs(x = NULL, y = NULL) +
  theme_void(base_size = 11) +
  theme(legend.position = "bottom", legend.key = element_rect(colour = ink, linewidth = 0.3),
        plot.margin = margin(10, 10, 8, 10))

p <- p1 + labs(
    title = sprintf("%s : votes réordonnés, modèle MNAR %d × %d (ordre de la fig. 11 de l'article)", y, K, L),
    subtitle = "Lignes = députés, colonnes = scrutins ; traits noirs = frontières des classes") +
  theme(plot.title = element_text(face = "bold", hjust = 0.5, colour = ink, margin = margin(b = 4)),
        plot.subtitle = element_text(hjust = 0.5, colour = ink2, size = 9, margin = margin(b = 14)))
out <- file.path("results", "figures", "slides", sprintf("matrice_%s_article.png", y))
ggsave(out, p, width = 11, height = 6.5, dpi = 300, bg = "white")

cat("MP classes (paper order):\n"); print(desc[, .(classe = rang, n, txt)])
cat("Ballot classes:\n")
print(data.table(lettre, n = as.integer(table(factor(crank[f$cols], levels = seq_len(L)))),
                 pi_gouv = round(colMeans(pi[w_g, , drop = FALSE])[order(crank)], 2),
                 pi_opp = round(colMeans(pi[!w_g, , drop = FALSE])[order(crank)], 2)))
cat("Written", out, "\n")
