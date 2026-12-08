# Describe the format of the 2018 votes dataset.
# Run from the repo root:  Rscript scripts/02_explore_2018.R

dir <- file.path("data", "raw", "2018")

# votes.txt: one row per MP, one column per ballot, ';'-separated, no header.
# 1 = yes, -1 = no, 0 = missing (abstained OR absent merged).
X <- as.matrix(read.table(file.path(dir, "votes.txt"), sep = ";"))
dimnames(X) <- NULL
cat("Vote matrix:", nrow(X), "MPs x", ncol(X), "ballots\n")
print(table(value = X))
cat(sprintf("Share missing: %.1f%%\n", 100 * mean(X == 0)))

# deputes.json: list of {nom, prenom, groupe}; i-th entry = i-th row of X.
dep <- jsonlite::fromJSON(file.path(dir, "deputes.json"))
cat("\ndeputes.json:", nrow(dep), "entries, fields:", names(dep), "\n")
print(sort(table(dep$groupe), decreasing = TRUE))

# texts.json: list of {demandeur, titre, date, type{codeTypeVote, ...}};
# j-th entry = j-th column of X.
tx <- jsonlite::fromJSON(file.path(dir, "texts.json"), simplifyVector = FALSE)
cat("\ntexts.json:", length(tx), "entries, fields:", names(tx[[1]]), "\n")
dates <- as.Date(vapply(tx, function(t) t$date, ""))
cat("Date range:", format(range(dates)), "\n")
print(table(type = vapply(tx, function(t) t$type$codeTypeVote, "")))
cat("Columns in date order?", !is.unsorted(dates), "\n")

# Per-MP and per-ballot participation
part_mp <- rowMeans(X != 0)
part_ballot <- colMeans(X != 0)
cat("\nMP participation (share of ballots voted):\n"); print(summary(part_mp))
cat("Ballot participation (share of MPs voting):\n"); print(summary(part_ballot))
cat("MPs who never voted:", sum(part_mp == 0), "\n")
