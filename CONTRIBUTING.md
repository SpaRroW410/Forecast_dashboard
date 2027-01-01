# Contributing

This repository holds two separate things:

- **The hosted app**: `app.R` at the root, deployed to Posit Connect Cloud from `main`.
- **The `forecastsuite` R package**: `forecastsuite/`, released on CRAN and versioned on its own.

## Ground rules

1. **The package is protected.** `forecastsuite/` is a released CRAN package. Change it only for a
   confirmed defect, with evidence that no repository-level change can fix it, and keep package
   changes in their own pull request (never mixed with app changes). Its docs ship in the CRAN
   tarball, so even README edits wait for the next package release.
2. **The hosted app stays bare basics.** It depends on exactly `shiny`, `bslib` and `forecast`.
   Anything heavier (Prophet, grouping, ensembles, ...) belongs in `forecastsuite`, which the
   app's About tab points to. A new dependency needs a strong reason: it grows every deploy.
3. **Never hand-edit generated files.** CI generates `manifest.json` (see below); `renv.lock`, if
   used, comes from `generate_renv_lock.R`.
4. **A working deployment comes before new features.**

## Local setup

```r
install.packages(c("shiny", "bslib", "forecast"))     # the app
install.packages(c("testthat", "shinytest2", "withr")) # the tests
shiny::runApp()
```

`app.R` loads its packages with one `library()` call per line. CI and `generate_manifest.R`
read that list, so keep that format when adding or removing a package.

## Tests

```bash
cd tests && NOT_CRAN=true Rscript testthat.R
```

- `tests/testthat/test-server.R`: server logic with `shiny::testServer()`: fits, dates,
  uploads, validation messages, the hold-out check, awkward files (unsorted, repeated dates,
  semicolon/tab separated).
- `tests/testthat/test-app-smoke.R`: a headless-browser run of the whole app (`shinytest2`,
  needs Chrome or Chromium). Locally it is skipped if Chrome is missing. CI sets
  `REQUIRE_SMOKE_TEST=true`, so there it fails instead of skipping. If chromote can't find
  your browser, set `CHROMOTE_CHROME=/path/to/chrome`.

Add a test with every bug fix. A good one fails on the old code and passes on the new.

## CI

- **Hosted app CI** (`.github/workflows/hosted-app.yaml`) runs on every push or pull request that
  touches the app. On Linux with R 4.5 it installs packages from one dated Posit Package Manager
  snapshot (`P3M_SNAPSHOT`) and runs the tests. On pushes (not PRs) it then regenerates
  `manifest.json` and commits it back if it changed. Check both jobs are green and the test job
  shows `SKIP 0`.
- **Package snapshot drift** (`.github/workflows/snapshot-drift.yaml`) runs monthly, or from the
  Actions tab, and tests the app against a fresh snapshot. It never commits. To move to newer
  packages, set `P3M_SNAPSHOT` in `hosted-app.yaml` and the default in `generate_manifest.R` to
  the date it reports, then push.
- **forecastsuite R CMD check** (`.github/workflows/forecastsuite-check.yaml`) runs for changes
  under `forecastsuite/`.

## The deploy bundle (`.rscignore`)

Only `app.R` and `data/` should be deployed. `.rscignore` lists what to leave out, and rsconnect
matches **exact names, one per line, per directory: no globs, no trailing `/`, no comments**. A
gitignore-style `forecastsuite/` line silently matches nothing. When you add a top-level file or
folder that the app doesn't need at run time, add its name to `.rscignore`.

## Line endings

`.gitattributes` stores and checks out text files with LF line endings on every OS. Don't
override it locally: CRLF files on Windows used to make a locally generated manifest's checksums
differ from the repository.

## Releasing the hosted app

1. Bump `app_version` in `app.R`, the version and badge in `README.md`, and add the release to
   `NEWS.md`.
2. Open a pull request. Wait for *Hosted app CI* to pass with `SKIP 0`, then merge.
3. After the merge, wait for CI on `main`: the manifest job either commits a regenerated
   `manifest.json` or reports it unchanged.
4. Deploy from that commit, then follow the release checklist in the README (the start-up log
   line, the About tab's version, a few manual checks).

## Branches

Work on a branch and merge through a pull request; `main` is what gets deployed. Delete a branch
once it is merged (or enable *Automatically delete head branches* in the repository settings).
