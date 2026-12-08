# Parsers for the French National Assembly open data (data.assemblee-nationale.fr).
# Files are read with simplifyVector = FALSE: a JSON object is a named list,
# a JSON array an unnamed list. The AN export writes a one-element array as a
# bare object, so `as_items()` normalises both to a list of items.

library(data.table)

as_items <- function(x) {
  if (is.null(x)) list() else if (!is.null(names(x))) list(x) else x
}

`%||%` <- function(a, b) if (is.null(a)) b else a
chr <- function(x) if (is.null(x)) NA_character_ else as.character(x)

unzip_once <- function(zipfile, exdir) {
  if (!dir.exists(exdir)) utils::unzip(zipfile, exdir = exdir)
  invisible(exdir)
}

# ---- Ballots (scrutins) ---------------------------------------------------

# One ballot file -> list(ballot = 1-row data.table, votes = long data.table)
parse_scrutin <- function(path) {
  s <- jsonlite::read_json(path, simplifyVector = FALSE)$scrutin
  ballot <- data.table(
    uid       = s$uid,
    numero    = as.integer(s$numero),
    date      = as.Date(s$dateScrutin),
    type      = chr(s$typeVote$codeTypeVote),
    sort      = chr(s$sort$code),
    demandeur = chr(s$demandeur$texte),
    titre     = chr(s$titre)
  )
  rows <- list()
  for (g in as_items(s$ventilationVotes$organe$groupes$groupe)) {
    dn <- g$vote$decompteNominatif
    # L16 files use singular keys (pour), L17 files plural ones (pours)
    for (pos in c("pour", "contre", "abstention", "nonVotant")) {
      vs <- as_items((dn[[paste0(pos, "s")]] %||% dn[[pos]])$votant)
      if (!length(vs)) next
      rows[[length(rows) + 1]] <- data.table(
        uid        = s$uid,
        acteur     = vapply(vs, function(v) chr(v$acteurRef), ""),
        position   = pos,
        groupe     = chr(g$organeRef),
        delegation = vapply(vs, function(v) identical(v$parDelegation, "true"), TRUE)
      )
    }
  }
  list(ballot = ballot, votes = rbindlist(rows))
}

# All ballot files in a folder -> list(ballots, votes)
read_scrutins <- function(dir) {
  files <- list.files(dir, pattern = "\\.json$", recursive = TRUE, full.names = TRUE)
  parsed <- lapply(files, parse_scrutin)
  list(
    ballots = rbindlist(lapply(parsed, `[[`, "ballot")),
    votes   = rbindlist(lapply(parsed, `[[`, "votes"))
  )
}

# ---- Actors and bodies (acteurs, organes) ---------------------------------

read_acteur <- function(amo_dir, id) {
  jsonlite::read_json(file.path(amo_dir, "acteur", paste0(id, ".json")),
                      simplifyVector = FALSE)$acteur
}

# Seat mandates (typeOrgane ASSEMBLEE) of one actor for a given legislature
acteur_seats <- function(a, legislature = "17") {
  ms <- Filter(function(m) identical(m$typeOrgane, "ASSEMBLEE") &&
                 identical(chr(m$legislature), legislature),
               as_items(a$mandats$mandat))
  if (!length(ms)) return(NULL)
  rbindlist(lapply(ms, function(m) data.table(
    acteur         = chr(a$uid$`#text` %||% a$uid),
    prenom         = chr(a$etatCivil$ident$prenom),
    nom            = chr(a$etatCivil$ident$nom),
    mandat         = chr(m$uid),
    # dateDebut is the election date even for substitutes; the day the MP
    # actually took the seat is datePriseFonction
    debut          = as.Date(chr(m$mandature$datePriseFonction %||% m$dateDebut)),
    fin            = as.Date(chr(m$dateFin)),
    cause_debut    = chr(m$election$causeMandat),
    cause_fin      = chr(m$mandature$causeFin),
    remplace       = chr(m$mandature$mandatRemplaceRef),
    departement    = chr(m$election$lieu$departement),
    num_dep        = chr(m$election$lieu$numDepartement),
    num_circo      = chr(m$election$lieu$numCirco),
    circo_ref      = chr(m$election$refCirconscription)
  )))
}

# Periods as a member of the government (typeOrgane GOUVERNEMENT)
acteur_gov <- function(a) {
  ms <- Filter(function(m) identical(m$typeOrgane, "GOUVERNEMENT"), as_items(a$mandats$mandat))
  if (!length(ms)) return(NULL)
  rbindlist(lapply(ms, function(m) data.table(
    acteur = chr(a$uid$`#text` %||% a$uid),
    debut  = as.Date(chr(m$dateDebut)),
    fin    = as.Date(chr(m$dateFin))
  )))
}

read_organe_labels <- function(amo_dir, ids) {
  rbindlist(lapply(unique(ids), function(id) {
    o <- jsonlite::read_json(file.path(amo_dir, "organe", paste0(id, ".json")),
                             simplifyVector = FALSE)$organe
    data.table(organe = id, sigle = chr(o$libelleAbrev), libelle = chr(o$libelle))
  }))
}
