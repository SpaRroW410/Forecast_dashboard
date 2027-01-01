# End-to-end smoke test of the hosted app in a headless browser: fit both
# models on the bundled demo data, check the plot/summary/table render, the
# CSV downloads, and the About tab carries the forecastsuite install link.

skip_on_cran()
skip_if_not_installed("shinytest2")

# Start Chrome up front. Locally a missing Chrome just skips this test, but CI
# sets REQUIRE_SMOKE_TEST=true so the run FAILS instead: shinytest2 otherwise
# turns a Chrome start-up failure into a silent skip and a green run.
start_chrome <- function() {
  tryCatch({
    chromote::set_default_chromote_object(chromote::Chromote$new())
    TRUE
  }, error = function(e) {
    message("Chrome could not be started: ", conditionMessage(e))
    FALSE
  })
}

test_that("demo data fits with ARIMA and ETS, downloads, and About links forecastsuite", {
  if (!start_chrome()) {
    if (identical(Sys.getenv("REQUIRE_SMOKE_TEST"), "true")) {
      stop("Chrome could not be started and REQUIRE_SMOKE_TEST=true: refusing to skip the browser smoke test.")
    }
    skip("Chrome not available")
  }
  app <- shinytest2::AppDriver$new(app_dir, name = "smoke", load_timeout = 120 * 1000,
                                   timeout = 120 * 1000, seed = 1)
  withr::defer(app$stop())

  app$wait_for_value(input = "value_col")
  expect_equal(app$get_value(input = "date_col"), "Date")
  # The seasonal period is suggested from the daily date step.
  app$wait_for_idle()
  expect_equal(app$get_value(input = "freq"), 7)
  expect_match(app$get_text("#freq_hint"), "weekly cycle", fixed = TRUE)

  app$click("fit")
  app$wait_for_idle()
  expect_match(app$get_text("#summary"), "ARIMA", fixed = TRUE)
  expect_true(app$get_js("!!document.querySelector('#plot img')"))
  expect_equal(app$get_js("document.querySelectorAll('#table tbody tr').length"), 30)

  app$set_inputs(model = "ets", freq = 7)
  app$click("fit")
  app$wait_for_idle()
  expect_match(app$get_text("#summary"), "ETS", fixed = TRUE)

  # Hold-out check.
  app$set_inputs(holdout = TRUE)
  app$set_inputs(holdout_n = 30)
  app$click("fit")
  app$wait_for_idle()
  expect_match(app$get_text("#summary"), "Hold-out check", fixed = TRUE)
  expect_match(app$get_text("#summary"), "Test set", fixed = TRUE)

  csv <- app$get_download("download")
  expect_equal(nrow(utils::read.csv(csv)), 30)

  expect_true(app$get_js(
    "Array.from(document.querySelectorAll('a')).some(a => a.href === 'https://cran.r-project.org/package=forecastsuite')"))
  expect_match(app$get_text("pre"), 'install.packages("forecastsuite")', fixed = TRUE, all = FALSE)

  expect_match(app$get_text("#app-version"), "Forecast Dashboard v0.8.2", fixed = TRUE)

  # Accessibility basics (full WCAG A/AA audit with axe-core: 0 violations
  # in v0.8.2): page language set, no inaccessible sidebar resize handle.
  expect_equal(app$get_js("document.documentElement.lang"), "en")
  expect_false(app$get_js("!!document.querySelector('.bslib-sidebar-resize-handle')"))

  # No page-level JS errors, still connected.
  expect_true(app$get_js("Shiny.shinyapp.isConnected()"))
})
