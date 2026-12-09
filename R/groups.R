# Political groups of 2018 and 2025, shared by the slide figure scripts.
library(data.table)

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
