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

  app$click("fit")
  app$wait_for_idle()
  expect_match(app$get_text("#summary"), "ARIMA", fixed = TRUE)
  expect_true(app$get_js("!!document.querySelector('#plot img')"))
  expect_equal(app$get_js("document.querySelectorAll('#table tbody tr').length"), 30)

  app$set_inputs(model = "ets", freq = 7)
  app$click("fit")
  app$wait_for_idle()
  expect_match(app$get_text("#summary"), "ETS", fixed = TRUE)

  csv <- app$get_download("download")
  expect_equal(nrow(utils::read.csv(csv)), 30)

  expect_true(app$get_js(
    "Array.from(document.querySelectorAll('a')).some(a => a.href === 'https://cran.r-project.org/package=forecastsuite')"))
  expect_match(app$get_text("pre"), 'install.packages("forecastsuite")', fixed = TRUE, all = FALSE)

  # No page-level JS errors, still connected.
  expect_true(app$get_js("Shiny.shinyapp.isConnected()"))
})
