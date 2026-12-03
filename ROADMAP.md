# Repository Roadmap — Forecast Dashboard (hosted app)

This roadmap covers the **repository and the hosted Shiny app**: deployment, reliability, UX, testing,
CI and documentation. It deliberately leaves out new forecasting features and changes to the
`forecastsuite` package's internals. Those belong in `forecastsuite/ROADMAP.md`. It supersedes
[`ROADMAP_v0.7.md`](ROADMAP_v0.7.md) as the statement of this repository's priorities.

The evidence for the v0.7 items is in
[`docs/audit/2026-11-03-deployment-ui-audit.md`](docs/audit/2026-11-03-deployment-ui-audit.md).
The finding IDs (H1, F2, …) refer to that report.

Guiding rules:

- Package code is stable and protected. `forecastsuite` is released on CRAN; a package change needs a
  confirmed defect, plus evidence that a repository-level fix can't solve it.
- A working Posit Connect Cloud deployment comes before new features.
- The hosted app stays **bare basics**. Anything heavier belongs in `forecastsuite`, which the app's
  About tab points to.
- Never hand-edit generated files (`manifest.json`, `renv.lock`).

---

## ✅ Completed in v0.8.0 — bare-basics hosted app

`forecastsuite` 1.0.3 is on CRAN, so the hosted app no longer needs to carry the full workflow.

- [x] **Replaced the multi-tab Prophet app with a single-file app** (`app.R`): Forecast tab (bundled
      demo data or CSV upload, date/value column pickers, seasonal period, Auto ARIMA or ETS, horizon,
      plot with 80%/95% intervals, model summary with training accuracy, forecast table, CSV download)
      and an **About tab** with the forecastsuite install code (`install.packages("forecastsuite")`,
      `forecastsuite::run_app()`), CRAN and GitHub links, and the development-version install line.
- [x] **Dependencies cut to shiny, bslib and forecast.** Prophet/rstan/StanHeaders are gone from the
      deploy, removing the slow Stan compile behind the earlier start-up timeouts.
- [x] **Removed the old app's code**: `helpers/`, `module/`, `server/`, `ui/`, `www/`,
      `data/example_holidays.csv` (kept in git history).
- [x] **Kept the sepia theme**: Noto Serif (fetched by the browser, `local = FALSE`), cream background,
      tan navbar, dark-brown accents, plot colours to match.
- [x] **Carried the v0.7 robustness work into the new app**: UTF-8 locale guard, plain `library()` calls,
      `[forecast-dashboard ...]` stderr logging (start-up versions, session start/end, each fit with
      duration, fit errors), user-facing `validate()` messages instead of silent failures.
- [x] **Tests rewritten for the new app**: `tests/testthat/test-server.R` (`shiny::testServer()`: ARIMA
      and ETS fits, forecast dates, period index without a date column, seasonal-period check, CSV
      upload, non-numeric file message) and `tests/testthat/test-app-smoke.R` (headless browser: both
      models, CSV download, About-tab install link). 22 expectations, all passing locally.
- [x] **Hosted-app CI kept** (`.github/workflows/hosted-app.yaml`), with its triggers trimmed to the files
      that still exist; it reads the package list from `app.R`.
- [x] `manifest.json` trimmed to the new app's dependency closure (52 packages, same R 4.5.3 / P3M
      2026-11-03 pins as the CI-generated manifest) and its 3 bundle files. CI regenerates it properly on
      the next push to `main` (see Immediate).
- [x] README rewritten for the new app (requirements, tests, deploy and logging notes).

---

## Immediate (High Priority)

### Launch v0.8.0 on Posit Connect Cloud
- [ ] After merging to `main`, **confirm the *Hosted app CI* run is green** and that it committed a
      regenerated `manifest.json` (or reported it unchanged). Deploy from that commit, not before.
- [ ] Deploy, then check the Connect Cloud log for the `[forecast-dashboard ... start-up:` line (R 4.5.x,
      UTF-8=TRUE) and one successful `fit done` line.
- [ ] Manual check on the live URL: demo fit, CSV upload, CSV download, About links open CRAN/GitHub,
      phone-width layout.
- [ ] Update any links that pointed at the old app's tabs (e.g. the forecastsuite README/vignette, if
      they mention the hosted app's Prophet/Holidays tabs).

### Deployment stability (carried over)
- [ ] *(Needs Connect Cloud access.)* **Deploy from a `deploy` branch or tag**, promoted only after CI is
      green, so a bad manifest can't take the live app down. Roll back by reverting one commit.
- [ ] *(Needs Connect Cloud access.)* **Collect the Connect Cloud build/runtime log** of the first v0.8.0
      deploy and attach it to the deploy runbook.

---

## Next Release (v0.8.x)

### Small UX improvements (stay bare basics)
- [ ] Use real dates on the plot's x-axis when a date column is chosen (currently period numbers; the
      table already shows dates).
- [ ] Optional hold-out check: hold back the last *n* points and show test-set accuracy next to the
      training accuracy.
- [ ] Suggest the seasonal period from the detected date step (7 for daily, 12 for monthly, 4 for
      quarterly) instead of defaulting to 1.
- [ ] Accept Excel uploads only if users ask for it (would add `readxl`; weigh against the
      three-package rule).
- [ ] Show the app version and git SHA on the About tab, so a live deploy can be matched to a commit.

### Accessibility
- [ ] Contrast check of the sepia palette (white navbar text on tan `#a67c52`, muted footer text),
      labelled inputs, keyboard navigation of the sidebar.

---

## Medium-Term

### Dependency management
- [x] ~~Trim app dependencies to what the code uses; decide the plotly question~~ — done in v0.8.0
      (shiny, bslib, forecast only; plotly removed).
- [ ] Use `renv` for local/CI parity only; keep `manifest.json` as Connect Cloud's single source of truth.
- [ ] Scheduled monthly CI run: regenerate the manifest against a fresh snapshot, run the tests, and
      report drift before it reaches a deploy.

### Documentation
- [ ] A deploy runbook in README: how the manifest is produced, how to promote and roll back, how to
      read the Connect Cloud logs, the known failure signatures and their fixes.
- [ ] Merge `UPDATE_LOG_v0.6.md` and `ROADMAP_v0.7.md` into one `NEWS.md` and this file; record v0.8.0
      there.
- [ ] `CONTRIBUTING.md`: the "package is protected" and "app stays bare basics" rules, how to run the
      tests locally, line-ending policy (`.gitattributes` with `* text=auto`).
- [ ] Move or archive `docs/audit/2026-11-03-deployment-ui-audit.md` as historical: most of its
      findings were about the removed tabs.

---

## Long-Term

- [ ] Load test with `shinyloadtest` to size the Connect Cloud tier and set per-session memory
      expectations.
- [ ] Consider a "Try it in forecastsuite" export: download the uploaded series plus a short R script
      that reproduces the fit with `forecastsuite`.

---

## Completed in v0.7.x (old multi-tab app, since replaced)

Kept as history. Most of this code was removed in v0.8.0; the deployment, CI, logging and testing
approach carried over.

- [x] Regenerate `manifest.json` on Linux in CI from one dated P3M snapshot with R 4.5
      (`hosted-app.yaml` + `generate_manifest.R`).
- [x] Bundle hygiene: `.rscignore` rewritten in rsconnect's exact-name syntax.
- [x] Holidays session crash (H1/H2), plain `library()` calls instead of `pacman`, UTF-8 locale guard
      (G1), hold-out ≥ data-length message (F2), Prophet horizon/frequency fix (F1).
- [x] Holidays, Data Import, Forecast/ARIMA/SARIMA and global UX clean-ups (H3–H19, D1–D7, F3–F7,
      A1–A4, G2–G4, M1/M2); `shinyBS` and the tab-fade CSS removed.
- [x] Silent buttons replaced with messages; ARIMA/SARIMA fits wrapped in `tryCatch()`.
- [x] Stderr logging of key steps and start-up versions.
- [x] Headless-browser smoke test and CI test job.

### Superseded by v0.8.0 (no longer applicable)
- Helper unit tests for holiday windows, empty-holiday path and hourly aggregation; a CI divergence
  check between `helpers/*.R` and `forecastsuite/R/*` (the helpers are gone).
- Load-demo-data button (demo data is now the default selection), holidays flow diagram, namespacing
  Holiday/Forecast inputs into modules.
- Depending on a CRAN release of `forecastsuite` instead of copied helpers: resolved by removing the
  helpers and pointing users to the CRAN package from the About tab.

---

## Deferred / out of scope for this repository roadmap

Forecasting-engine features from `ROADMAP_v0.7.md` (manual/hybrid changepoints, auto-highlighting the
best prior, custom evaluation windows, `data.table`/`arrow` migration, time-zone adjustment for hourly
data, smarter frequency detection, standalone binaries) belong in `forecastsuite/ROADMAP.md`, not in
the bare-basics hosted app.
