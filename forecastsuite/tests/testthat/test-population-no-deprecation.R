# process_uploaded_data()'s population normalisation used dplyr::case_when()
# with scalar conditions and per-row results, deprecated in dplyr 1.2.0 (it
# will become an error). Every time step / population frequency combination
# must run without lifecycle warnings.

test_that("population normalisation raises no dplyr deprecation warnings", {
  withr::local_options(lifecycle_verbosity = "warning")
  days <- seq(as.Date("2022-01-01"), as.Date("2023-12-31"), by = "day")
  data <- data.frame(when = days, n = rep(1:10, length.out = length(days)))
  pop_year  <- data.frame(key = c("2022", "2023"), people = c(1e5, 1.1e5))
  pop_month <- data.frame(key = format(seq(as.Date("2022-01-01"), by = "month", length.out = 24), "%Y-%m"),
                          people = seq(1e5, 1.2e5, length.out = 24))
  for (agg in c("day", "week", "month")) for (pf in c("year", "month")) {
    pop <- if (agg == "month") pop_month else pop_year
    expect_no_warning(
      process_uploaded_data(data, "agg", "when", "n", pop_df = pop, pop_date_col = "key",
                            pop_value_col = "people", date_agg = agg, pop_freq = pf)
    )
  }
})

test_that("population normalisation keeps its multipliers", {
  days <- seq(as.Date("2022-01-01"), by = "day", length.out = 10)
  data <- data.frame(when = days, n = rep(10, 10))
  pop  <- data.frame(key = "2022", people = 1000)
  out <- process_uploaded_data(data, "agg", "when", "n", pop_df = pop, pop_date_col = "key",
                               pop_value_col = "people", date_agg = "day", pop_freq = "year")
  # daily counts / yearly population, annualised with 365.25 days
  expect_equal(out$y, rep(10 * 365.25 / 1000, 10))
})
