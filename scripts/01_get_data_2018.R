# Download the preprocessed 2018 French National Assembly votes
# released with the paper (https://github.com/gfrisch/LBM-MNAR, MIT licence).
# Run from the repo root:  Rscript scripts/01_get_data_2018.R

base <- "https://raw.githubusercontent.com/gfrisch/LBM-MNAR/master/data_parliament"
files <- c("votes.txt", "deputes.json", "texts.json", "README.md")
dest <- file.path("data", "raw", "2018")
dir.create(dest, recursive = TRUE, showWarnings = FALSE)

for (f in files) {
  out <- file.path(dest, f)
  if (!file.exists(out)) download.file(file.path(base, f), out, mode = "wb")
}
print(file.info(file.path(dest, files))[, "size", drop = FALSE])
