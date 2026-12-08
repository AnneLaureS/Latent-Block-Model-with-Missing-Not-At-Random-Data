# Install the R packages used by the project.
# Run once:  Rscript scripts/00_setup.R

pkgs <- c(
  "jsonlite",   # read the deputes/texts metadata
  "Matrix",     # sparse matrices
  "data.table", # fast tabular manipulation
  "ggplot2",    # figures
  "aricode"     # ARI for comparing partitions (synthetic experiments)
)

missing <- setdiff(pkgs, rownames(installed.packages()))
if (length(missing)) {
  install.packages(missing, repos = "https://cloud.r-project.org")
}

for (p in pkgs) {
  cat(sprintf("%-12s %s\n", p, as.character(packageVersion(p))))
}
