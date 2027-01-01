# Repository Roadmap — Forecast Dashboard (hosted app)

This roadmap covers the **repository and the hosted Shiny app**: deployment, reliability, UX, testing,
CI and documentation. It deliberately leaves out new forecasting features and changes to the
`forecastsuite` package's internals. Those belong in `forecastsuite/ROADMAP.md`. It supersedes
[`docs/history/ROADMAP_v0.7.md`](docs/history/ROADMAP_v0.7.md) as the statement of this repository's priorities.

The evidence for the v0.7 items is in
[`docs/audit/2026-11-03-deployment-ui-audit.md`](docs/audit/2026-11-03-deployment-ui-audit.md).
The finding IDs (H1, F2, …) refer to that report.

*Last updated: 2027-01-01, for v0.8.2 (in review).*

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
- [x] `manifest.json` cut to the new app's dependency closure: **53 packages** (no Prophet, rstan or
      StanHeaders), pinned to R 4.5.3 and P3M snapshot 2026-11-03. Verified by CI on `main` (see below).
      Bundle: `app.R` and the example CSV; `README.md` was excluded via `.rscignore` on 2026-12-05 so
      that docs edits never make the manifest's checksums stale.
- [x] README rewritten for the new app (requirements, tests, deploy and logging notes), then updated
      with a release checklist, a roadmap/history section and an accurate note that no `renv.lock` is
      committed.
- [x] **Merged to `main`** (PR #4, 2026-12-03). *Hosted app CI* on the merge commit `d879d1a`: tests
      **22 passed, 0 skipped** (including the headless browser smoke test), and the manifest job
      regenerated and verified `manifest.json` and found it **unchanged**, so the committed manifest is
      exactly what CI produces.
- [x] All three `claude/*` work branches confirmed fully merged into `main` (no commits outside it).

---

## ✅ v0.8.2 — robustness, accessibility, drift check (in review, not yet merged)

- [x] **Three silently wrong results fixed**: newest-first files were fitted in file order; repeated
      dates (e.g. hourly) got whole-day labels; ETS silently dropped seasonal periods above 24.
- [x] **Uploads**: semicolon (with decimal commas) and tab-separated files are read; blank sidebar
      numbers and header-only files give clear messages.
- [x] **Accessibility**: WCAG 2 A/AA audit with axe-core went from 6 issue types to 0 (contrast,
      page language, keyboard-reachable scroll areas, sidebar resize handle).
- [x] **Package snapshot drift** workflow (monthly or on demand, never commits). A dry run against the
      2026-12-30 snapshot found 11 changed packages, including shiny 1.14.0 → 1.16.1 and
      forecast 9.0.2 → 9.1.0, and the app's full test suite (66 tests, headless browser included)
      passed on them (locally, R 4.3). So moving `P3M_SNAPSHOT` forward looks safe; the monthly CI
      run will confirm it on R 4.5. Owner decision.
- [x] `NEWS.md`, `CONTRIBUTING.md`, known deploy failure signatures in the README; the v0.6/v0.7
      history files moved to `docs/history/`.
- [x] Tests: 66 passing (was 48).

---

## ✅ Completed in v0.8.1 — small UX improvements and housekeeping

- [x] **Real dates on the plot's x-axis** when a date column is chosen and every row has a date in
      increasing order (otherwise period numbers, as before).
- [x] **Seasonal period suggested from the date step** (7 daily, 52 weekly, 12 monthly, 4 quarterly, 1
      yearly), with a "Suggested: … (why)" hint. Applied when the data or date column changes; a value
      typed afterwards is kept.
- [x] **Calendar-aware future dates**: monthly data stays on the same day of the month and month-end data
      on month-ends (previously a fixed number of days was added, which drifts).
- [x] **Date parsing fixed**: the format is chosen by how many values of the whole column it reads as a
      plausible date. `01/01/2024` was read as the year 0001; US `12/25/2024` dates now parse too.
- [x] **Optional hold-out check**: refits without the last *n* points and shows Training vs Test set
      accuracy in the model summary; the forecast itself still uses all the data. Validated so the
      remaining data can still be fitted.
- [x] **App version on the About tab** and in the start-up log line (`app 0.8.1`). The git SHA isn't
      shown: `.git` isn't part of the deploy bundle, so it would need CI to stamp a file at deploy time.
- [x] The model summary names the value column as the series ("Series: Births", was an internal name).
- [x] **Housekeeping**: `.Rhistory` and `.Rproj.user/` untracked again; `.gitattributes` keeps text files
      LF on every OS (and is kept out of the deploy bundle).
- [x] Tests: 48 passing (was 22), including date parsing/steps, the date axis, the hold-out check, the
      suggested period and the About-tab version in the browser smoke test.

---

## Immediate (High Priority)

### Launch v0.8.0 on Posit Connect Cloud
- [x] ~~After merging to `main`, confirm the *Hosted app CI* run is green and that it committed a
      regenerated `manifest.json` (or reported it unchanged).~~ Done: green, manifest unchanged (see above).
      Deploy from `d879d1a` or later.
- [x] Deploy, then check the Connect Cloud log for the `[forecast-dashboard ... start-up:` line (R 4.5.x,
      UTF-8=TRUE) and one successful `fit done` line. *(Done by the owner, Dec 2026.)*
- [x] Manual check on the live URL: demo fit, CSV upload, CSV download, About links open CRAN/GitHub,
      phone-width layout. *(Done by the owner, Dec 2026.)*
- [ ] Deploy v0.8.1 (or v0.8.2 once merged) the same way, and check the About tab shows that version.
- [ ] *(Proposed in PR #8, together with the Prophet forecast-length fix and a dplyr deprecation fix; owner
      decision.)* **Package docs still describe the old hosted app** (checked 2026-12-05):
      `forecastsuite/README.md` line 4 says the hosted app "sticks to Prophet + ARIMA to fit a ~1GB-RAM
      free hosting tier", and its "Relationship to the hosted app" section says package functions were
      "adapted from the parent repo's `helpers/` files", which no longer exist. `forecastsuite/ROADMAP.md`
      also refers to the hosted app's old features. These files ship with the CRAN package, so under the
      "package is protected" rule they should change only in the **next forecastsuite release**, not in a
      hosted-app change. Owner decision.

### Repository housekeeping (found after the v0.8.0 merge)
- [ ] **Delete the merged branches** `claude/nifty-pascal-1u9nya`, `claude/deploy-ui-audit-roadmap`,
      `claude/docs-v0.8.0` and `claude/dataset-display-loading-k58pvg` (still present on 2026-12-31) (all verified fully merged; deleting them loses nothing). The
      Claude session's GitHub access was refused permission to delete branches, so this needs the owner
      (GitHub → Branches).
- [ ] Turn on **Settings → General → Pull Requests → "Automatically delete head branches"** so merged
      branches are removed automatically.
- [x] *(done in v0.8.1)* **Stop tracking RStudio state again:** `.Rhistory` and `.Rproj.user/` (30 files) are back in git
      after the PR #4 merge, although `.gitignore` excludes them. Fix with
      `git rm -r --cached .Rhistory .Rproj.user` (files stay on disk). They are already kept out of the
      deploy bundle by rsconnect's built-in ignore list.

### Deployment stability (carried over)
- [ ] *(Needs Connect Cloud access.)* **Deploy from a `deploy` branch or tag**, promoted only after CI is
      green, so a bad manifest can't take the live app down. Roll back by reverting one commit.
- [ ] *(Needs Connect Cloud access.)* **Collect the Connect Cloud build/runtime log** of the first v0.8.0
      deploy and attach it to the deploy runbook.

---

## Next Release (v0.8.x)

### Small UX improvements (stay bare basics)
- [x] *(v0.8.1)* Use real dates on the plot's x-axis when a date column is chosen (currently period numbers; the
      table already shows dates).
- [x] *(v0.8.1)* Optional hold-out check: hold back the last *n* points and show test-set accuracy next to the
      training accuracy.
- [x] *(v0.8.1)* Suggest the seasonal period from the detected date step (7 for daily, 12 for monthly, 4 for
      quarterly) instead of defaulting to 1.
- [ ] Accept Excel uploads only if users ask for it (would add `readxl`; weigh against the
      three-package rule).
- [x] *(v0.8.1, version only)* Show the app version and git SHA on the About tab, so a live deploy can be
      matched to a commit.
- [ ] Git SHA on the About tab: have CI write the commit SHA into a small file in the bundle at deploy
      time (`.git` isn't deployed). Only worth it if version numbers prove too coarse.

### Accessibility
- [x] *(v0.8.2: axe-core, 0 violations)* Contrast check of the sepia palette (white navbar text on tan `#a67c52`, muted footer text),
      labelled inputs, keyboard navigation of the sidebar.

---

## Medium-Term

### Dependency management
- [x] ~~Trim app dependencies to what the code uses; decide the plotly question~~ — done in v0.8.0
      (shiny, bslib, forecast only; plotly removed).
- [ ] Use `renv` for local/CI parity only; keep `manifest.json` as Connect Cloud's single source of truth.
- [x] *(v0.8.2: `snapshot-drift.yaml`)* Scheduled monthly CI run: regenerate the manifest against a fresh snapshot, run the tests, and
      report drift before it reaches a deploy.

### Documentation
- [x] ~~A deploy runbook in README~~: how the manifest is produced, promotion and rollback, reading the
      Connect Cloud log and a release checklist are now in the README's deploy section.
- [x] *(v0.8.2)* Add the known deploy failure signatures and their fixes to that README section (start-up timeout
      from source compiles, font download at start-up, raw-byte emoji from a non-UTF-8 locale).
- [x] *(v0.8.2)* Merge `UPDATE_LOG_v0.6.md` and `ROADMAP_v0.7.md` into one `NEWS.md` and this file; record v0.8.0
      there.
- [x] *(v0.8.2)* `CONTRIBUTING.md`: the "package is protected" and "app stays bare basics" rules, how to run the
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

Forecasting-engine features from `docs/history/ROADMAP_v0.7.md` (manual/hybrid changepoints, auto-highlighting the
best prior, custom evaluation windows, `data.table`/`arrow` migration, time-zone adjustment for hourly
data, smarter frequency detection, standalone binaries) belong in `forecastsuite/ROADMAP.md`, not in
the bare-basics hosted app.
