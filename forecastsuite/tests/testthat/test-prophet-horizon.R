# Regression tests: Prophet forecasts must step at the series' own frequency.
# Before 1.0.3.9000 the future dataframe stepped by "week" whenever weekly
# seasonality was on (the default), while the horizon is counted in the data's
# own periods, so a 24-month daily request (720 periods) produced 720 weekly
# steps, a forecast ~14 years long.

future_part <- function(fc_obj, train_df) {
  ds <- as.Date(fc_obj$ds)
  ds[ds > max(as.Date(train_df$ds))]
}

test_that("daily data with weekly seasonality forecasts in daily steps", {
  skip_if_not_installed("prophet")
  df <- make_synthetic_series(n = 200)
  m <- get_model("prophet")
  fit_obj <- m$fit(df, date_agg = "day", exclude_sundays = FALSE,
                   yearly = FALSE, weekly = TRUE, daily = FALSE)
  h <- convert_months_to_horizon(2, "day")
  fut <- future_part(m$forecast(fit_obj, h), df)
  expect_length(fut, h)
  expect_true(all(diff(fut) == 1))
  expect_equal(fut[1], max(df$ds) + 1)
  expect_equal(max(fut), max(df$ds) + h)
})

test_that("weekly and monthly data forecast in weekly and monthly steps", {
  skip_if_not_installed("prophet")
  set.seed(1)
  weekly <- tibble::tibble(ds = seq.Date(as.Date("2022-01-02"), by = "week", length.out = 104),
                           y = 100 + cumsum(stats::rnorm(104)))
  monthly <- tibble::tibble(ds = seq.Date(as.Date("2018-01-01"), by = "month", length.out = 60),
                            y = 100 + cumsum(stats::rnorm(60)))
  m <- get_model("prophet")

  fit_w <- m$fit(weekly, date_agg = "week", exclude_sundays = FALSE,
                 yearly = FALSE, weekly = FALSE, daily = FALSE)
  fut_w <- future_part(m$forecast(fit_w, 8), weekly)
  expect_length(fut_w, 8)
  expect_true(all(diff(fut_w) == 7))

  # Weekly seasonality switched on for monthly data used to give weekly steps.
  fit_m <- m$fit(monthly, date_agg = "month", exclude_sundays = FALSE,
                 yearly = TRUE, weekly = TRUE, daily = FALSE)
  fut_m <- future_part(m$forecast(fit_m, 6), monthly)
  expect_equal(format(fut_m), format(seq.Date(as.Date("2023-01-01"), by = "month", length.out = 6)))
})

test_that("a model fitted without the stored aggregation infers the step", {
  skip_if_not_installed("prophet")
  df <- make_synthetic_series(n = 120)
  m <- get_model("prophet")
  fit_obj <- m$fit(df, date_agg = "day", exclude_sundays = FALSE,
                   yearly = FALSE, weekly = TRUE, daily = FALSE)
  attr(fit_obj, "fs_date_agg") <- NULL   # as saved by an older version
  fut <- future_part(m$forecast(fit_obj, 10), df)
  expect_length(fut, 10)
  expect_true(all(diff(fut) == 1))
})
