# Descriptive comparison of the 2018 and 2025 Assembly votes, using the MPs'
# political groups. Uses all ballots of each year (1256 in 2018, 4422 in 2025).
# Run from the repo root:  Rscript scripts/05_compare_2018_2025.R
# Writes figures to results/figures/ and tables to results/tables/.

source("R/load_votes.R")
library(data.table)
library(ggplot2)

fig_dir <- file.path("results", "figures"); tab_dir <- file.path("results", "tables")
dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(tab_dir, recursive = TRUE, showWarnings = FALSE)

# ---- Style (reference palette of the dataviz guidelines) ---------------------
ink <- "#191919"; ink2 <- "#666666"; grid_col <- "#e7e7e7"; axis_col <- "#c2c2c2"
year_col <- c("2018" = "#257de0", "2025" = "#f47230")   # validated pair
highlight <- "#257de0"; backdrop <- "#d9d9d9"
theme_set(theme_minimal(base_size = 11) + theme(
  text = element_text(colour = ink), axis.text = element_text(colour = ink2),
  axis.title = element_text(colour = ink2), plot.subtitle = element_text(colour = ink2),
  plot.caption = element_text(colour = ink2, hjust = 0),
  panel.grid.major = element_line(colour = grid_col, linewidth = 0.3),
  panel.grid.minor = element_blank(), strip.text = element_text(colour = ink, face = "bold"),
  legend.position = "top", legend.title = element_blank(),
  plot.title = element_text(face = "bold"), plot.title.position = "plot"))
save_fig <- function(p, name, w = 8, h = 5) {
  ggsave(file.path(fig_dir, name), p, width = w, height = h, dpi = 200, bg = "white")
}

# ---- Data ---------------------------------------------------------------------
bloc_of <- c(
  # 2018 (15th legislature)
  FI = "Left", GDR = "Left", SOC = "Left", LaREM = "Centre", MODEM = "Centre",
  `UDI-AGIR` = "Right", LR = "Right", LT = "Other", NI = "Other",
  # 2025 (17th legislature)
  `LFI-NFP` = "Left", ECOS = "Left", EPR = "Centre", DEM = "Centre", HOR = "Centre",
  DR = "Right", RN = "Far right", UDR = "Far right", LIOT = "Other")
bloc_levels <- c("Left", "Centre", "Right", "Far right", "Other")

years <- list(`2018` = load_votes(file.path("data", "raw", "2018")),
              `2025` = load_votes(file.path("data", "processed", "2025")))
for (y in names(years)) {
  years[[y]]$rows$bloc <- factor(bloc_of[years[[y]]$rows$groupe], bloc_levels)
  stopifnot(!anyNA(years[[y]]$rows$bloc))
}

# ---- Per-MP and per-group statistics ----------------------------------------------
mp_stats <- rbindlist(lapply(names(years), function(y) {
  X <- years[[y]]$X; r <- years[[y]]$rows
  data.table(year = y, groupe = r$groupe, bloc = r$bloc,
             applicable = rowSums(!is.na(X)),
             yes = rowSums(X == 1, na.rm = TRUE), no = rowSums(X == -1, na.rm = TRUE))
}))
mp_stats[, participation := (yes + no) / applicable]

grp_stats <- mp_stats[, .(mps = .N, participation = sum(yes + no) / sum(applicable),
                          yes_share = sum(yes) / sum(yes + no)), by = .(year, groupe, bloc)]

# Rice cohesion index: |yes - no| / (yes + no) per ballot, averaged over ballots
# where at least 2 members of the group voted
group_ballot <- function(X, g) {
  list(Y = rowsum((X == 1) * 1, g, na.rm = TRUE), N = rowsum((X == -1) * 1, g, na.rm = TRUE))
}
cohesion <- rbindlist(lapply(names(years), function(y) {
  gb <- group_ballot(years[[y]]$X, years[[y]]$rows$groupe)
  tot <- gb$Y + gb$N; rice <- abs(gb$Y - gb$N) / tot; rice[tot < 2] <- NA
  data.table(year = y, groupe = rownames(gb$Y), rice = rowMeans(rice, na.rm = TRUE))
}))
grp_stats <- cohesion[grp_stats, on = .(year, groupe)]

# Agreement between groups: share of ballots where the two group majorities agree
group_agreement <- function(v) {
  gb <- group_ballot(v$X, v$rows$groupe)
  M <- sign(gb$Y - gb$N); M[gb$Y + gb$N < 2 | M == 0] <- NA
  G <- rownames(M); A <- matrix(NA, length(G), length(G), dimnames = list(G, G))
  for (a in G) for (b in G) {
    ok <- !is.na(M[a, ]) & !is.na(M[b, ]); A[a, b] <- mean(M[a, ok] == M[b, ok])
  }
  A
}

# MP x MP agreement on co-voted ballots, shrunk towards 0.5 when few co-votes
mp_distance <- function(X, min_votes = 20, m = 5) {
  Yv <- (X == 1) * 1; Nv <- (X == -1) * 1; Yv[is.na(Yv)] <- 0; Nv[is.na(Nv)] <- 0
  keep <- rowSums(Yv + Nv) >= min_votes
  Yv <- Yv[keep, ]; Nv <- Nv[keep, ]; E <- Yv + Nv
  agree <- tcrossprod(Yv) + tcrossprod(Nv); co <- tcrossprod(E)
  list(D = 1 - (agree + 0.5 * m) / (co + m), keep = keep)
}

# ---- Overview table ----------------------------------------------------------------
enp <- function(sizes) 1 / sum((sizes / sum(sizes))^2)   # Laakso-Taagepera
overview <- rbindlist(lapply(names(years), function(y) {
  X <- years[[y]]$X; r <- years[[y]]$rows
  data.table(year = y, mps = nrow(X), ballots = ncol(X),
             yes_pct = 100 * mean(X == 1, na.rm = TRUE), no_pct = 100 * mean(X == -1, na.rm = TRUE),
             missing_pct = 100 * mean(X == 0, na.rm = TRUE),
             groups = uniqueN(r$groupe), effective_groups = enp(table(r$groupe)))
}))

# ---- Figure 1: group sizes -------------------------------------------------------------
gs <- copy(grp_stats)[order(year, bloc, -mps)]
gs[, label := factor(paste(year, groupe), levels = rev(paste(year, groupe)))]
p <- ggplot(gs, aes(mps, label)) +
  geom_col(fill = highlight, width = 0.7) +
  geom_text(aes(label = mps), hjust = -0.2, size = 3, colour = ink2) +
  scale_y_discrete(labels = function(x) sub("^\\d{4} ", "", x)) +
  facet_grid(bloc ~ year, scales = "free_y", space = "free_y", switch = "y") +
  scale_x_continuous(expand = expansion(mult = c(0, 0.12))) +
  labs(title = "Political groups and their size",
       subtitle = sprintf("2018: %d groups, %.1f effective groups | 2025: %d groups, %.1f effective groups",
                          overview$groups[1], overview$effective_groups[1],
                          overview$groups[2], overview$effective_groups[2]),
       x = "MPs (incl. replaced MPs in 2025)", y = NULL,
       caption = "Effective number of groups = 1 / sum of squared seat shares (Laakso-Taagepera).") +
  theme(strip.placement = "outside", strip.text.y.left = element_text(angle = 0),
        panel.grid.major.y = element_blank())
save_fig(p, "fig1_group_sizes.png", h = 6.5)

# ---- Figure 2: how often MPs vote ----------------------------------------------------------
med <- mp_stats[, .(m = median(participation)), by = year]
p <- ggplot(mp_stats, aes(participation, colour = year)) +
  geom_density(linewidth = 0.8, adjust = 0.8) +
  geom_vline(data = med, aes(xintercept = m, colour = year), linetype = 2, linewidth = 0.4) +
  geom_text(data = med, aes(x = m, y = Inf, label = sprintf("median %s: %.0f%%", year, 100 * m)),
            colour = ink2, hjust = -0.05, vjust = c(1.5, 3.2), size = 3.2) +
  scale_colour_manual(values = year_col) +
  scale_x_continuous(labels = scales::percent) +
  labs(title = "MPs vote far more often in 2025",
       subtitle = "Share of ballots on which each MP voted yes or no (out of the ballots where they were an MP)",
       x = "Participation", y = "Density of MPs")
save_fig(p, "fig2_participation.png")

# ---- Figure 3: participation vs share of yes, by group -------------------------------
p <- ggplot(grp_stats, aes(participation, yes_share, colour = year)) +
  geom_point(aes(size = mps), alpha = 0.9) +
  ggrepel::geom_text_repel(aes(label = groupe), colour = ink, size = 3, seed = 1,
                           min.segment.length = 0.2, box.padding = 0.4) +
  scale_colour_manual(values = year_col) + scale_size_area(max_size = 9, guide = "none") +
  scale_x_continuous(labels = scales::percent) + scale_y_continuous(labels = scales::percent) +
  labs(title = "Who turns up, and how they vote",
       subtitle = "Each point is a political group; size = number of MPs",
       x = "Participation (votes cast / ballots)", y = "Share of 'yes' among votes cast")
save_fig(p, "fig3_participation_vs_yes.png", h = 5.5)

# ---- Figure 4: cohesion --------------------------------------------------------------------------
cs <- copy(grp_stats)[order(year, rice)]
cs[, label := factor(paste(year, groupe), levels = paste(year, groupe))]
p <- ggplot(cs, aes(rice, label)) +
  geom_segment(aes(x = min(rice) - 0.02, xend = rice, yend = label), colour = grid_col, linewidth = 0.8) +
  geom_point(colour = highlight, size = 2.6) +
  geom_text(aes(label = sprintf("%.2f", rice)), hjust = -0.4, size = 3, colour = ink2) +
  scale_y_discrete(labels = function(x) sub("^\\d{4} ", "", x)) +
  facet_wrap(~year, scales = "free_y") +
  scale_x_continuous(limits = c(NA, 1.04), breaks = seq(0.7, 1, 0.1)) +
  labs(title = "Group cohesion", subtitle = "Rice index: 1 = the group always votes as one, 0 = split in half",
       x = "Mean Rice index over ballots", y = NULL) +
  theme(panel.grid.major.y = element_blank())
save_fig(p, "fig4_cohesion.png")

# ---- Figure 5: agreement between groups ---------------------------------------------------------
for (y in names(years)) {
  A <- group_agreement(years[[y]])
  ord <- hclust(as.dist(1 - A), "average")$order
  dt <- as.data.table(as.table(A)); setnames(dt, c("g1", "g2", "agree"))
  dt[, g1 := factor(g1, rownames(A)[ord])][, g2 := factor(g2, rownames(A)[ord])]
  p <- ggplot(dt, aes(g1, g2, fill = agree)) +
    geom_tile(colour = "white", linewidth = 1) +
    geom_text(aes(label = round(100 * agree), colour = agree > 0.6), size = 3) +
    scale_colour_manual(values = c(`TRUE` = "white", `FALSE` = ink), guide = "none") +
    scale_fill_gradient(low = "#cce3fd", high = "#0e3d7e", labels = scales::percent,
                        limits = c(0, 1), name = "Agreement") +
    coord_equal() +
    labs(title = sprintf("%s: how often group majorities vote the same way", y),
         subtitle = "Percentage of ballots where both groups' majorities agree; groups ordered by similarity",
         x = NULL, y = NULL) +
    theme(panel.grid = element_blank(), legend.position = "right", legend.title = element_text(colour = ink2))
  save_fig(p, sprintf("fig5_group_agreement_%s.png", y), w = 7.5, h = 6.5)
  fwrite(as.data.table(A, keep.rownames = "groupe"), file.path(tab_dir, sprintf("group_agreement_%s.csv", y)))
}

# ---- Figures 6-7: map of MPs and number of voting blocs ------------------------------------------
maps <- list(); sil <- list(); xt <- list()
for (y in names(years)) {
  v <- years[[y]]; md <- mp_distance(v$X)
  r <- v$rows[md$keep, ]
  xy <- cmdscale(as.dist(md$D), k = 2)
  maps[[y]] <- data.table(year = y, x = xy[, 1], y = xy[, 2], groupe = r$groupe, bloc = r$bloc)
  dd <- as.dist(md$D)
  fits <- lapply(2:10, function(k) cluster::pam(dd, k, diss = TRUE))
  sil[[y]] <- data.table(year = y, k = 2:10, silhouette = sapply(fits, function(f) f$silinfo$avg.width))
  best <- fits[[which.max(sil[[y]]$silhouette)]]
  xt[[y]] <- table(cluster = best$clustering, groupe = r$groupe)
  cat(sprintf("\n%s: %d MPs with >= 20 votes. Best number of voting blocs (PAM silhouette): %d\n",
              y, nrow(r), which.max(sil[[y]]$silhouette) + 1))
  print(xt[[y]])
}
maps <- rbindlist(maps); sil <- rbindlist(sil)
overview <- merge(overview, sil[, .(voting_blocs = k[which.max(silhouette)]), by = year], by = "year")

# highlight small multiples: each panel shows one bloc over all MPs of that year
panels <- rbindlist(lapply(bloc_levels, function(b) maps[, .(year, x, y, groupe, bloc, panel = b)]))
panels[, panel := factor(panel, bloc_levels)][, on := bloc == panel]
cent <- maps[, .(x = median(x), y = median(y), n = .N), by = .(year, groupe, bloc)][n >= 5]
cent[, panel := factor(bloc, bloc_levels)]
p <- ggplot(panels, aes(x, y)) +
  geom_point(data = panels[on == FALSE], colour = backdrop, size = 0.6) +
  geom_point(data = panels[on == TRUE], colour = highlight, size = 0.9) +
  ggrepel::geom_text_repel(data = cent, aes(label = groupe), colour = ink, size = 3, seed = 1,
                           fontface = "bold", box.padding = 0.5, min.segment.length = 0) +
  facet_grid(year ~ panel) +
  labs(title = "Map of MPs from their votes",
       subtitle = "Classical MDS on pairwise disagreement (MPs with >= 20 votes); each panel highlights one bloc",
       x = NULL, y = NULL) +
  theme(axis.text = element_blank(), panel.grid.major = element_blank(),
        panel.border = element_rect(colour = grid_col, fill = NA))
save_fig(p, "fig6_mp_map.png", w = 11, h = 5.5)

best <- sil[, .SD[which.max(silhouette)], by = year]
p <- ggplot(sil, aes(k, silhouette, colour = year)) +
  geom_line(linewidth = 0.8) + geom_point(size = 2.5) +
  geom_point(data = best, size = 5, shape = 21, fill = NA, stroke = 1) +
  geom_text(data = sil[k == 10], aes(label = year), hjust = -0.4, size = 3.5, colour = ink) +
  scale_colour_manual(values = year_col, guide = "none") +
  scale_x_continuous(breaks = 2:10, expand = expansion(add = c(0.3, 0.8))) +
  labs(title = "How many voting blocs are there really?",
       subtitle = "Average silhouette of a k-medoids clustering of MPs on their votes (higher = cleaner blocs); circle = best k",
       x = "Number of clusters k", y = "Average silhouette width")
save_fig(p, "fig7_voting_blocs.png")

# ---- Tables ------------------------------------------------------------------------------------
fwrite(overview, file.path(tab_dir, "overview.csv"))
fwrite(grp_stats[order(year, bloc, -mps)], file.path(tab_dir, "group_stats.csv"))
for (y in names(xt)) fwrite(as.data.table(xt[[y]]), file.path(tab_dir, sprintf("voting_blocs_%s.csv", y)))
cat("\nOverview:\n"); print(overview, digits = 3)
cat("\nGroups:\n"); print(grp_stats[order(year, bloc, -mps)], digits = 2)
