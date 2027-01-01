# forecastsuite (development version)

* Prophet forecasts now step at the series' own frequency (the `date_agg`
  passed to `fit()`). Previously the future dates stepped by week whenever
  weekly seasonality was on (the default), while the horizon is counted in the
  data's own periods: a 24-month forecast of daily data (720 periods) ran about
  14 years ahead in weekly steps, and monthly data got weekly steps. With
  weekly seasonality off, it always stepped by day, so weekly data got daily
  steps. Models fitted by an older version infer the step from their training
  dates. New regression tests fail on the old behaviour.
* Population normalisation in `process_uploaded_data()` no longer uses
  `dplyr::case_when()` with scalar conditions and per-row results, a pattern
  deprecated in dplyr 1.2.0 that will become an error. Results are unchanged:
  checked for all 24 time step / population frequency / key combinations
  against 1.0.3.
* README: the description of the hosted app and of the two projects' shared
  history was out of date.

# forecastsuite 1.0.3

* Manually specified ARIMA/SARIMA orders now fall back to maximum likelihood
  ("ML") and then conditional sum of squares ("CSS") estimation when the
  default "CSS-ML" optimisation fails, instead of stopping with an `optim()`
  error. This could happen on some platforms (seen on macOS) for seasonal fits.
* The seasonal manual-order test now uses a fixed random seed.

# forecastsuite 1.0.2

* First CRAN release.
