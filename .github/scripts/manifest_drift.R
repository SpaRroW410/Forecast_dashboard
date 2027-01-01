# Compare two manifest.json files and write a Markdown report of package
# version changes. Used by .github/workflows/snapshot-drift.yaml.
#
# Usage: Rscript .github/scripts/manifest_drift.R <old manifest> <new manifest> [<report.md>]

args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 2) stop("usage: manifest_drift.R <old manifest> <new manifest> [<report.md>]")
report <- if (length(args) >= 3) args[[3]] else ""

versions <- function(path) {
  m <- jsonlite::read_json(path)
  v <- vapply(m$packages, function(p) p$description$Version, character(1))
  list(r = m$platform, v = v[order(names(v))],
       repo = unique(vapply(m$packages, function(p) p$Repository %||% "", character(1))))
}
`%||%` <- function(a, b) if (is.null(a)) b else a

old <- versions(args[[1]])
new <- versions(args[[2]])
all_pkgs <- sort(union(names(old$v), names(new$v)))
rows <- data.frame(
  package = all_pkgs,
  pinned  = unname(old$v[all_pkgs]),
  fresh   = unname(new$v[all_pkgs]),
  stringsAsFactors = FALSE
)
rows$change <- ifelse(is.na(rows$pinned), "added",
               ifelse(is.na(rows$fresh), "removed",
               ifelse(rows$pinned == rows$fresh, "", "updated")))
changed <- rows[rows$change != "", ]

lines <- c(
  "## Package snapshot drift",
  "",
  sprintf("- Pinned manifest: R %s, %d packages, %s", old$r, length(old$v), paste(old$repo, collapse = ", ")),
  sprintf("- Fresh snapshot:  R %s, %d packages, %s", new$r, length(new$v), paste(new$repo, collapse = ", ")),
  sprintf("- **%d** package(s) differ (%d updated, %d added, %d removed).",
          nrow(changed), sum(changed$change == "updated"), sum(changed$change == "added"),
          sum(changed$change == "removed")),
  ""
)
if (nrow(changed)) {
  key <- c("prophet", "rstan", "StanHeaders", "shiny", "bslib", "forecast")
  lines <- c(lines, "| Package | Pinned | Fresh snapshot | Change |", "|---|---|---|---|",
             sprintf("| %s%s | %s | %s | %s |", changed$package,
                     ifelse(changed$package %in% key, " (key)", ""),
                     ifelse(is.na(changed$pinned), "", changed$pinned),
                     ifelse(is.na(changed$fresh), "", changed$fresh), changed$change), "")
} else {
  lines <- c(lines, "Nothing has changed: the pinned snapshot is still current.", "")
}

cat(lines, sep = "\n")
if (nzchar(report)) cat(lines, sep = "\n", file = report, append = TRUE)
