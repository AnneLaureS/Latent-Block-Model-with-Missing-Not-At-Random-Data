# Figures for the slides on the raw data (French labels), 2018 vs 2025.
# Run from the repo root:  Rscript scripts/06_slide_figures_data.R
# Writes results/figures/slides/:
#   hemicycles_2018_2025.png    composition of the Assembly by group
#   participation_groupes.png   participation rate of each group, both years
#   participation_oui.png       participation vs share of "yes", by group
#
# Definitions (MP i, over the ballots where i was an MP that day):
#   participation(i) = (yes + no) / applicable ballots
#   missing rate(i)  = 1 - participation(i)   (abstained, did not vote, absent)
# A group's rate pools its MPs' ballots: sum(yes + no) / sum(applicable).

source("R/load_votes.R")
library(data.table)
library(ggplot2)

out <- file.path("results", "figures", "slides")
dir.create(out, recursive = TRUE, showWarnings = FALSE)

ink <- "#191919"; ink2 <- "#666666"; grid_col <- "#e7e7e7"
year_col <- c("2018" = "#257de0", "2025" = "#f47230")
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

# Groups in seating order (left to right), the usual party colours, and the
# political family used to compare the two years. Analogous groups share a
# colour across years (LaREM/EPR, MODEM/DEM, LR/DR, LT/LIOT).
groups <- rbindlist(list(
  data.table(year = "2018",
             groupe = c("FI", "GDR", "SOC", "LaREM", "MODEM", "LT", "UDI-AGIR", "LR", "NI"),
             famille = c("Gauche", "Gauche", "Gauche", "Centre", "Centre", "Autres", "Droite", "Droite", "Autres"),
             col = c("#CC2443", "#8B1A1A", "#E8559B", "#F5C400", "#F28C28", "#8C6BB1", "#4FB3E8", "#1F4E9C", "#A6A6A6")),
  data.table(year = "2025",
             groupe = c("LFI-NFP", "GDR", "ECOS", "SOC", "LIOT", "EPR", "DEM", "HOR", "DR", "UDR", "RN", "NI"),
             famille = c("Gauche", "Gauche", "Gauche", "Gauche", "Autres", "Centre", "Centre", "Centre", "Droite", "Extrême droite", "Extrême droite", "Autres"),
             col = c("#CC2443", "#8B1A1A", "#2E9E4F", "#E8559B", "#8C6BB1", "#F5C400", "#F28C28", "#2BB3B1", "#1F4E9C", "#5B3A8E", "#2B2D5B", "#A6A6A6"))))
groups[, nom := c(
  "La France insoumise", "Gauche démocrate et républicaine", "Socialistes et apparentés",
  "La République en marche", "Mouvement démocrate et apparentés", "Libertés et territoires",
  "UDI, Agir et indépendants", "Les Républicains", "Non-inscrits",
  "La France insoumise - Nouveau Front populaire", "Gauche démocrate et républicaine",
  "Écologiste et social", "Socialistes et apparentés", "Libertés, indépendants, outre-mer et territoires",
  "Ensemble pour la République", "Les Démocrates", "Horizons & indépendants", "Droite républicaine",
  "Union des droites pour la République", "Rassemblement national", "Non-inscrits")]
familles <- c("Gauche", "Centre", "Droite", "Extrême droite", "Autres")
groups[, famille := factor(famille, familles)]
groups[, ordre := seq_len(.N), by = year]

v <- list(`2018` = load_votes(file.path("data", "raw", "2018")),
          `2025` = load_votes(file.path("data", "processed", "2025")))
for (y in names(v)) stopifnot(all(v[[y]]$rows$groupe %in% groups[year == y, groupe]))

# ---- Per-MP and per-group rates ---------------------------------------------
mp <- rbindlist(lapply(names(v), function(y) {
  X <- v[[y]]$X
  data.table(year = y, groupe = v[[y]]$rows$groupe, applicable = rowSums(!is.na(X)),
             yes = rowSums(X == 1, na.rm = TRUE), no = rowSums(X == -1, na.rm = TRUE))
}))
grp <- mp[, .(deputes = .N, participation = sum(yes + no) / sum(applicable),
              oui = sum(yes) / sum(yes + no)), by = .(year, groupe)]
grp <- groups[grp, on = .(year, groupe)]
tot <- mp[, .(participation = sum(yes + no) / sum(applicable),
              mediane = median((yes + no) / applicable)), by = year]
print(tot)
print(grp[order(year, ordre), .(year, groupe, deputes, participation = round(100 * participation, 1),
                                 oui = round(100 * oui, 1))])

# ---- 1. Hemicycles -------------------------------------------------------------
# Seats at the end of each year. 2018: the 576 MPs of the paper's data.
# 2025: MPs in office on the day of the last 2025 ballot (substitutes in, ministers out).
last_day <- max(as.Date(v$`2025`$cols$date))
in_office <- vapply(strsplit(v$`2025`$rows$periodes, ";"), function(ps) any(vapply(ps, function(p) {
  d <- strsplit(p, "/")[[1]]
  as.Date(d[1]) <= last_day && (length(d) < 2 || d[2] == "" || as.Date(d[2]) >= last_day)
}, TRUE)), TRUE)
compo <- rbind(data.table(year = "2018", groupe = v$`2018`$rows$groupe),
               data.table(year = "2025", groupe = v$`2025`$rows$groupe[in_office]))
compo <- compo[, .(sieges = .N), by = .(year, groupe)]
compo <- groups[compo, on = .(year, groupe)][order(year, ordre)]
print(compo[, .(sieges = sum(sieges)), by = year])

# Seat layout: rows of a half disc, seats per row proportional to the radius;
# seats are sorted by angle (left to right) and filled in seating order.
hemicycle <- function(n, rows = 11, r0 = 0.4) {
  r <- seq(r0, 1, length.out = rows)
  k <- round(n * r / sum(r)); k[rows] <- k[rows] + n - sum(k)
  pts <- rbindlist(lapply(seq_len(rows), function(i) {
    a <- seq(pi, 0, length.out = k[i]); data.table(x = r[i] * cos(a), y = r[i] * sin(a), a = a)
  }))
  pts[order(-a, -sqrt(x^2 + y^2))]
}
seats <- rbindlist(lapply(c("2018", "2025"), function(yr) {
  cy <- compo[year == yr]
  pts <- hemicycle(sum(cy$sieges))
  pts[, `:=`(year = yr, groupe = rep(cy$groupe, cy$sieges))]
}))
seats <- groups[seats, on = .(year, groupe)]
# Legend under each hemicycle: coloured dot + "group seats", 5 per line, seating order
lab <- copy(compo)[, i := seq_len(.N) - 1L, by = year]
lab[, `:=`(x = -1.05 + (i %% 5) * 0.44, y = -0.13 - (i %/% 5) * 0.12)]
# Put whole items on each line (never split "group : name" across lines)
pack_lines <- function(items, width) {
  lines <- character(0); cur <- ""
  for (it in items) {
    nxt <- if (cur == "") it else paste(cur, it, sep = " · ")
    if (nchar(nxt) > width && cur != "") { lines <- c(lines, cur); cur <- it } else cur <- nxt
  }
  paste(c(lines, cur), collapse = "
")
}
noms <- compo[, .(x = -1.08, y = min(lab[year == .BY$year, y]) - 0.1,
                  txt = pack_lines(paste0(groupe, " : ", nom), 100)),
               by = year]
enp <- compo[, .(enp = 1 / sum((sieges / sum(sieges))^2), n = sum(sieges), g = .N), by = year]
strip <- setNames(sprintf("%s : %d députés, %d groupes, %.1f groupes effectifs", enp$year, enp$n, enp$g, enp$enp),
                  enp$year)
p <- ggplot(seats, aes(x, y)) +
  geom_point(aes(colour = col), size = 1.9) +
  geom_point(data = lab, aes(colour = col), size = 3) +
  geom_text(data = lab, aes(x = x + 0.04, label = paste(groupe, sieges)), colour = ink, size = 3.3, hjust = 0) +
  geom_text(data = noms, aes(label = txt), colour = ink2, size = 2.5, hjust = 0, vjust = 1, lineheight = 1.05) +
  scale_colour_identity() +
  facet_wrap(~ year, labeller = as_labeller(strip)) +
  coord_fixed(xlim = c(-1.08, 1.08), ylim = c(-0.8, 1.02), clip = "off") +
  labs(title = "Composition de l'Assemblée nationale",
       caption = paste0("Sources : 2018, données de l'article (Frisch et al., 2022) ; 2025, data.assemblee-nationale.fr, députés en fonction au ",
                        format(last_day, "%d/%m/%Y"), ".")) +
  theme_void(base_size = 12) +
  theme(plot.title = element_text(face = "bold", colour = ink, hjust = 0.5), strip.text = element_text(colour = ink, face = "bold"),
        plot.caption = element_text(colour = ink2, hjust = 0, size = 9),
        plot.margin = margin(8, 8, 8, 8))
save_fig(p, "hemicycles_2018_2025.png", w = 11, h = 5.7)

# ---- 2. Participation by group, both years ---------------------------------------
gp <- rbind(grp[, .(year, groupe, famille = as.character(famille), ordre, participation)],
            tot[, .(year, groupe = "Assemblée", famille = "Ensemble", ordre = 0L, participation)])
gp[, famille := factor(famille, c("Ensemble", familles))]
gp <- gp[order(famille, year, ordre)]
gp[, label := factor(paste(year, groupe), levels = rev(unique(paste(year, groupe))))]
p <- ggplot(gp, aes(participation, label)) +
  geom_segment(aes(x = 0, xend = participation, yend = label), colour = grid_col, linewidth = 0.6) +
  geom_point(aes(colour = year), size = 3.2) +
  geom_text(aes(label = sprintf("%.0f %%", 100 * participation)), hjust = -0.45, size = 3.2, colour = ink2) +
  scale_colour_manual(values = year_col) +
  scale_y_discrete(labels = function(x) sub("^\\d{4} ", "", x)) +
  scale_x_continuous(labels = function(x) paste0(100 * x, " %"), limits = c(0, 0.42),
                     expand = expansion(mult = c(0, 0.02))) +
  facet_grid(famille ~ ., scales = "free_y", space = "free_y", switch = "y") +
  labs(title = "On vote plus souvent en 2025",
       subtitle = sprintf("Participation = part des scrutins où le député a voté oui ou non.
Manquants : %.1f %% en 2018, %.1f %% en 2025 (médiane par député : %.0f %% puis %.0f %% de participation)",
                          100 * (1 - tot$participation[1]), 100 * (1 - tot$participation[2]),
                          100 * tot$mediane[1], 100 * tot$mediane[2]),
       x = "Participation (1 − taux de manquants)", y = NULL,
       caption = "Taux d'un groupe = votes exprimés de ses députés / scrutins où ils étaient députés.
Abstention, non-vote et absence comptent comme manquants.") +
  theme(strip.placement = "outside", strip.text.y.left = element_text(angle = 0, hjust = 1),
        panel.grid.major.y = element_blank(), plot.subtitle = element_text(size = 9.5))
save_fig(p, "participation_groupes.png", w = 9, h = 6.5)

# ---- 3. Participation vs share of yes --------------------------------------------
fam_col <- c("Gauche" = "#CC2443", "Centre" = "#E3A600", "Droite" = "#1F4E9C",
             "Extrême droite" = "#2B2D5B", "Autres" = "#8C8C8C")
p <- ggplot(grp, aes(participation, oui)) +
  geom_hline(yintercept = 0.5, colour = "#c2c2c2", linewidth = 0.4) +
  geom_point(aes(size = deputes, colour = famille), alpha = 0.9) +
  ggrepel::geom_text_repel(aes(label = groupe), colour = ink, size = 3.3, seed = 1,
                           min.segment.length = 0.2, box.padding = 0.45) +
  scale_colour_manual(values = fam_col) + scale_size_area(max_size = 10, guide = "none") +
  scale_x_continuous(labels = function(x) paste0(round(100 * x), " %"), limits = c(0, 0.4)) +
  scale_y_continuous(labels = function(x) paste0(round(100 * x), " %"), limits = c(0.2, 0.75)) +
  facet_wrap(~ year) +
  labs(title = "Qui vient voter, et comment",
       subtitle = "Chaque point est un groupe (taille = nombre de députés)",
       x = "Participation (votes exprimés / scrutins)", y = "Part de « oui » parmi les votes exprimés",
       caption = "En 2018 l'opposition vote surtout « oui » quand elle est présente (ses amendements), la majorité surtout « non ».") +
  guides(colour = guide_legend(override.aes = list(size = 4)))
save_fig(p, "participation_oui.png", w = 10, h = 5)

cat("Written to", out, "\n")
