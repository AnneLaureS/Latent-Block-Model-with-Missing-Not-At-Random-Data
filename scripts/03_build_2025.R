# Build the 2025 vote matrix in the same format as the paper's 2018 data.
#
# Input (data/raw/2025/, downloaded from data.assemblee-nationale.fr):
#   scrutins_L17.json.zip     ballots of the 17th legislature
#   amo30_historique.json.zip all actors, mandates and bodies (history)
#
# Output (data/processed/2025/):
#   votes.txt       MPs x ballots, ';'-separated, no header
#                   1 = yes, -1 = no, 0 = abstained / did not vote / absent,
#                   NA = not an MP on that day (seat held by someone else)
#   deputes.json    one entry per row of votes.txt
#   texts.json      one entry per column of votes.txt (sorted by date)
#   votes_seat.txt  same ballots, one row per seat (577): each cell comes from
#                   whoever held the seat that day; NA if the seat was vacant
#   seats.json      one entry per row of votes_seat.txt
# and results/seat_changes_2025.csv (seats that changed hands in 2025).
#
# Only 2025 ballots are kept; extracted files are deleted at the end.
# Run from the repo root:  Rscript scripts/03_build_2025.R

source("R/read_an.R")

raw  <- file.path("data", "raw", "2025")
out  <- file.path("data", "processed", "2025")
year <- c(as.Date("2025-01-01"), as.Date("2025-12-31"))
dir.create(out, recursive = TRUE, showWarnings = FALSE)
dir.create("results", showWarnings = FALSE)

# ---- 1. Ballots of 2025 ---------------------------------------------------
sc_dir <- file.path(raw, "scrutins_L17")
unzip_once(file.path(raw, "scrutins_L17.json.zip"), sc_dir)
sc <- read_scrutins(sc_dir)
ballots <- sc$ballots[date >= year[1] & date <= year[2]][order(date, numero)]
votes   <- sc$votes[uid %in% ballots$uid]
rm(sc)
cat("Ballots in 2025:", nrow(ballots), "\n")
print(ballots[, .N, by = type])

# ---- 2. Everyone who held a seat during 2025 -----------------------------
amo_dir <- file.path(raw, "amo30")
unzip_once(file.path(raw, "amo30_historique.json.zip"), amo_dir)
amo <- file.path(amo_dir, "json")

# Cheap text filter before parsing: actors with a 17th-legislature seat
files <- list.files(file.path(amo, "acteur"), full.names = TRUE)
has_l17 <- vapply(files, function(f) {
  txt <- readChar(f, file.size(f), useBytes = TRUE)
  grepl("\"ASSEMBLEE\"", txt, fixed = TRUE) && grepl("\"legislature\": ?\"17\"", txt)
}, TRUE)
ids <- sub("\\.json$", "", basename(files[has_l17]))
seats <- rbindlist(lapply(ids, function(id) acteur_seats(read_acteur(amo, id))))
seats <- seats[debut <= year[2] & (is.na(fin) | fin >= year[1])]
seats[, seat := paste0(num_dep, "-", num_circo)]

cat("MPs with a seat in 2025:", uniqueN(seats$acteur),
    "| recorded in a 2025 ballot:", uniqueN(votes$acteur),
    "| never recorded:", length(setdiff(seats$acteur, votes$acteur)), "\n")
stopifnot(all(votes$acteur %in% seats$acteur), uniqueN(seats$seat) == 577)

# One row per MP: an MP can have several periods (minister leaving and coming back)
grp <- votes[, .N, by = .(acteur, groupe)][order(-N)][, .SD[1], by = acteur]
grp <- read_organe_labels(amo, grp$groupe)[grp, on = .(organe = groupe)][, .(acteur, groupe = sigle)]
seats <- grp[seats, on = "acteur"]
# MPs never recorded in a ballot (brief substitutes): use the seat's other holder's group
seats[, groupe := fifelse(is.na(groupe), na.omit(groupe)[1], groupe), by = seat]
setorder(seats, num_dep, num_circo, debut)

# ---- 3. MP x ballot matrix -----------------------------------------------
mps <- seats[, .(nom = nom[1], prenom = prenom[1], groupe = groupe[1], seat = seat[1],
                 departement = departement[1],
                 periodes = paste(debut, ifelse(is.na(fin), "", as.character(fin)),
                                  sep = "/", collapse = ";")),
             by = acteur]
n1 <- nrow(mps); n2 <- nrow(ballots)

# In office? (TRUE if the ballot date falls in one of the MP's periods)
in_office <- matrix(FALSE, n1, n2)
for (k in seq_len(nrow(seats))) {
  i <- match(seats$acteur[k], mps$acteur)
  fin <- if (is.na(seats$fin[k])) year[2] else seats$fin[k]
  in_office[i, ballots$date >= seats$debut[k] & ballots$date <= fin] <- TRUE
}

X <- matrix(NA_integer_, n1, n2)
X[in_office] <- 0L
code <- c(pour = 1L, contre = -1L, abstention = 0L, nonVotant = 0L)
ij <- cbind(match(votes$acteur, mps$acteur), match(votes$uid, ballots$uid))
recorded_out <- sum(!in_office[ij])
X[ij] <- code[votes$position]
cat("Recorded votes outside the MP's seat period:", recorded_out, "\n")

# ---- 4. Seat x ballot matrix ---------------------------------------------
seat_ids <- unique(seats$seat)
Xs <- matrix(NA_integer_, length(seat_ids), n2)
for (k in seq_len(nrow(seats))) {
  fin <- if (is.na(seats$fin[k])) year[2] else seats$fin[k]
  cols <- ballots$date >= seats$debut[k] & ballots$date <= fin
  Xs[match(seats$seat[k], seat_ids), cols] <- X[match(seats$acteur[k], mps$acteur), cols]
}
seat_tab <- seats[, .(departement = departement[1],
                      groupe  = paste(unique(groupe), collapse = "/"),
                      titulaires = paste(prenom, nom, collapse = " ; ")),
                  by = seat]

# ---- 5. Write --------------------------------------------------------------
write_matrix <- function(M, path) {
  fwrite(as.data.table(M), path, sep = ";", col.names = FALSE, na = "NA")
}
write_matrix(X,  file.path(out, "votes.txt"))
write_matrix(Xs, file.path(out, "votes_seat.txt"))
jsonlite::write_json(mps, file.path(out, "deputes.json"), na = "null", auto_unbox = TRUE)
jsonlite::write_json(seat_tab, file.path(out, "seats.json"), na = "null", auto_unbox = TRUE)
jsonlite::write_json(ballots[, .(uid, numero, date = as.character(date), type, sort, demandeur, titre)],
                     file.path(out, "texts.json"), na = "null", auto_unbox = TRUE)

chg <- seats[seat %in% seats[, .N, by = seat][N > 1, seat]]
fwrite(chg[, .(seat, departement, prenom, nom, groupe, debut, fin, cause_debut, cause_fin)],
       file.path("results", "seat_changes_2025.csv"))

# ---- 6. Summary ------------------------------------------------------------
cat("\nvotes.txt:", n1, "MPs x", n2, "ballots\n")
print(table(value = X, useNA = "ifany"))
cat(sprintf("Missing among in-office cells: %.1f%%\n", 100 * mean(X[!is.na(X)] == 0)))
cat("votes_seat.txt:", nrow(Xs), "seats x", n2, "ballots; vacant cells:", sum(is.na(Xs)), "\n")
print(sort(table(mps$groupe, useNA = "ifany"), decreasing = TRUE))
cat("Seats that changed hands:", uniqueN(chg$seat), "\n")
print(chg[!is.na(cause_debut) & debut >= year[1], .N, by = cause_debut])

# ---- 7. Remove extracted files (they contain other years) ----------------
unlink(c(sc_dir, amo_dir), recursive = TRUE)
cat("\nDone. Files in", out, ":\n"); print(file.info(list.files(out, full.names = TRUE))[, "size", drop = FALSE])
