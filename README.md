# 📈 Forecast Dashboard

**Current Version:** `v0.8.0`

A bare-basics Shiny app hosted on Posit Connect: load a time series (the bundled
Daily Female Births example, or your own CSV), fit an automatic **ARIMA** or **ETS**
model with the [`forecast`](https://cran.r-project.org/package=forecast) package, and
view/download the forecast with 80%/95% intervals. It depends only on `shiny`, `bslib`
and `forecast`, so it starts quickly on a small hosting tier.

The app's **About** tab links to the full toolkit, the
[`forecastsuite`](https://cran.r-project.org/package=forecastsuite) package on CRAN
(Prophet, TBATS, NNETAR, Holt-Winters, LSTM, ensembles, cross-validation, grouping, and
more, runnable locally):

```r
install.packages("forecastsuite")
forecastsuite::run_app()
```

`forecastsuite/` in this repository is that package's source. It is versioned and
released separately and is not part of the hosted app.

---

## 📂 Folder Structure

```text
Forecast_dashboard/
├── app.R                   # the whole hosted app (Forecast + About tabs)
├── data/
│   └── daily-total-female-births.csv
├── manifest.json           # Posit Connect deploy descriptor
├── generate_manifest.R     # regenerates manifest.json
├── generate_renv_lock.R    # renv.lock generator
└── forecastsuite/          # CRAN package source -- see forecastsuite/README.md
```

---

## 📦 Requirements

- R (≥ 4.4)
- Packages: shiny, bslib, forecast

```r
install.packages(c("shiny", "bslib", "forecast"))
shiny::runApp()
```

---

## 🔒 Reproducible environment (renv)

`renv.lock` pins every package above to an exact, reproducible version. **It's
generated, never hand-edited**, from an R session that already has this app's real
dependencies installed:

```r
Rscript generate_renv_lock.R
```

(or `source("generate_renv_lock.R")`). The first run also scaffolds renv's own project
files (`.Rprofile`, `renv/activate.R`, `renv/settings.json`); `.renvignore` excludes the
`forecastsuite/` package subdirectory from the dependency scan, for the same reason
`.rscignore` does below. Commit the resulting `renv.lock` (and the scaffolded files, if
this is the first run). Anyone else on the project can then get the exact same package
versions with `renv::restore()`.

**Re-run it and commit the update whenever `app.R`'s package list changes** -- same
trigger as `manifest.json` below. The two files are independent and complementary:
`renv.lock` is for local/CI reproducibility via `renv::restore()`, `manifest.json` is
Connect Cloud's own deploy descriptor -- neither depends on the other.

---

## ☁️ Deploying to Posit Connect Cloud

Connect Cloud requires a `manifest.json` in the repository for any Shiny-for-R
deployment from GitHub -- it tells Connect Cloud which R version and which package
versions to install. **It's generated, never hand-edited**, from an R session that
already has this app's real dependencies installed (shiny, bslib, forecast):

```r
Rscript generate_manifest.R
```

(or `source("generate_manifest.R")` from an R session where those packages are already
installed). Commit the resulting `manifest.json`. `.rscignore` excludes the
`forecastsuite/` package subdirectory from the scan, since it's a separate, independently
versioned package with its own dependency set, not part of this app.

The script points `options(repos = ...)` at Posit Package Manager's binary CRAN mirror
before generating the manifest, so each package records a repository Connect Cloud can
pull a precompiled binary from instead of compiling from source, which keeps the deploy
inside Connect Cloud's worker-startup timeout.

**Re-run it and commit the update whenever `app.R`'s package list changes** -- a stale
manifest is a common cause of Connect Cloud deploy failures.

---

🙌 Acknowledgments
- The `forecast` package by Rob Hyndman et al.
- Daily Female Births dataset by Jason Brownlee

![Version](https://img.shields.io/badge/version-v0.8.0-blue?style=flat-square)

