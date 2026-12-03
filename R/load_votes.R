# Load a processed vote dataset as list(X, rows, cols).
#   load_votes("data/raw/2018")                       paper's 2018 data
#   load_votes("data/processed/2025")                 one row per MP (NA = not in office)
#   load_votes("data/processed/2025", unit = "seat")  one row per seat (NA = vacant)
# X codes: 1 = yes, -1 = no, 0 = missing (abstained / absent), NA = not applicable.

load_votes <- function(dir, unit = c("mp", "seat")) {
  unit <- match.arg(unit)
  vfile <- if (unit == "mp") "votes.txt" else "votes_seat.txt"
  rfile <- if (unit == "mp") "deputes.json" else "seats.json"
  X <- as.matrix(data.table::fread(file.path(dir, vfile), sep = ";", header = FALSE,
                                   na.strings = "NA"))
  dimnames(X) <- NULL
  rows <- jsonlite::fromJSON(file.path(dir, rfile))
  cols <- jsonlite::fromJSON(file.path(dir, "texts.json"))
  stopifnot(nrow(X) == nrow(rows), ncol(X) == NROW(cols))
  list(X = X, rows = rows, cols = cols)
}
