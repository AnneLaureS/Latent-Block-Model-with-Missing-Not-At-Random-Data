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
  p <- ggplot(d, aes(factor(L), factor(K), fill = ecart)) +
    geom_tile(colour = "white", linewidth = 1) +
    geom_text(aes(label = ifelse(ecart == 0, "max", sprintf("%.0f", ecart)),
                  colour = ecart < 0.5 * min(ecart)), size = 3.4) +
    scale_colour_manual(values = c(`TRUE` = "white", `FALSE` = ink), guide = "none") +
    scale_fill_gradient(low = "#0e3d7e", high = "#cce3fd", name = "ICL − ICL max") +
    facet_wrap(~ model) +
    labs(title = sprintf("%s : quel nombre de classes ? (ICL)", y),
         subtitle = sprintf("Meilleur modèle : %s, K = %d, L = %d (ICL = %.0f)", best$model, best$K, best$L, best$ICL),
         x = "L (classes de scrutins)", y = "K (classes de députés)") +
    theme_minimal(base_size = 12) +
    theme(panel.grid = element_blank(), legend.position = "right",
          plot.title = element_text(face = "bold", hjust = 0.5, colour = ink),
          plot.subtitle = element_text(hjust = 0.5, colour = ink2),
          strip.text = element_text(face = "bold", colour = ink))
  ggsave(file.path(out, sprintf("icl_%s.png", y)), p, width = 9, height = 4.5, dpi = 300, bg = "white")
}
