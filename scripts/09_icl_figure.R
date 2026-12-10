# ICL of every converged fit in results/fits/ (French labels), to choose K, L and MAR vs MNAR.
# Run from the repo root:  Rscript scripts/09_icl_figure.R
# Writes results/figures/slides/icl_<year>.png for each year with at least 2 fits,
# and results/tables/icl.csv.

library(data.table)
library(ggplot2)

files <- list.files(file.path("results", "fits"), "^\\d{4}_(mnar|mar)_K\\d+_L\\d+\\.rds$", full.names = TRUE)
tab <- rbindlist(lapply(files, function(f) {
  x <- readRDS(f)
  data.table(year = sub("_.*", "", basename(f)), model = toupper(if (x$mnar) "mnar" else "mar"),
             K = x$K, L = x$L, ICL = x$icl, J = x$J, converged = !isFALSE(x$converged),   # fits saved before checkpointing have no flag: they ran to the end
             minutes = if (is.null(x$seconds)) NA_real_ else x$seconds / 60)
}))
setorder(tab, year, -ICL)
fwrite(tab, file.path("results", "tables", "icl.csv"))
print(tab, digits = 8)

ink <- "#191919"; ink2 <- "#666666"
out <- file.path("results", "figures", "slides")
for (y in unique(tab$year)) {
  d <- tab[year == y & converged == TRUE]
  if (nrow(d) < 2) next
  best <- d[which.max(ICL)]
  d[, ecart := ICL - best$ICL]
  d[, nom := sprintf("%s %d × %d", model, K, L)]
  d[, nom := factor(nom, levels = nom[order(ecart)])]
  p <- ggplot(d, aes(ecart, nom, colour = model)) +
    geom_vline(xintercept = 0, colour = "#cccccc", linewidth = 0.5) +
    geom_segment(aes(x = 0, xend = ecart, yend = nom), linewidth = 2) +
    geom_point(size = 4) +
    geom_text(aes(label = ifelse(ecart == 0, "meilleur", sprintf("%.0f", ecart))),
              hjust = 1.35, colour = ink, size = 3.6) +
    scale_colour_manual(values = c(MNAR = "#2a6fbb", MAR = "#e08a1e"), name = NULL) +
    scale_x_continuous(expand = expansion(mult = c(0.18, 0.05))) +
    labs(title = sprintf("%s : comparaison des modèles (ICL)", y),
         subtitle = sprintf("Écart au meilleur modèle (%s %d × %d) ; plus proche de 0 = meilleur", best$model, best$K, best$L),
         x = "ICL − ICL du meilleur modèle", y = NULL) +
    theme_minimal(base_size = 13) +
    theme(panel.grid.major.y = element_blank(), panel.grid.minor = element_blank(),
          legend.position = "top", axis.text.y = element_text(colour = ink, size = 12),
          plot.title = element_text(face = "bold", hjust = 0.5, colour = ink),
          plot.subtitle = element_text(hjust = 0.5, colour = ink2))
  ggsave(file.path(out, sprintf("icl_%s.png", y)), p, width = 9, height = 1.6 + 0.55 * nrow(d), dpi = 300, bg = "white")
}
