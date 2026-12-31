# Server logic of app.R, without a browser (shiny::testServer).

test_that("ARIMA and ETS fit the bundled demo data and produce dated forecasts", {
  shiny::testServer(shiny::shinyAppDir(app_dir), {
    session$setInputs(source = "example", date_col = "Date", value_col = "Births",
                      freq = 1, model = "arima", h = 14, fit = 1)
    res <- fit()
    expect_s3_class(res$fc, "forecast")
    expect_equal(nrow(res$table), 14)
    expect_named(res$table, c("period", "forecast", "lo80", "hi80", "lo95", "hi95"))
    # The demo data ends on 1959-12-31 and is daily.
    expect_equal(res$table$period[1:2], c("1960-01-01", "1960-01-02"))
    expect_true(all(res$table$lo95 <= res$table$forecast & res$table$forecast <= res$table$hi95))

    session$setInputs(model = "ets", freq = 7, h = 10, fit = 2)
    expect_match(fit()$fc$method, "^ETS")
    expect_equal(nrow(fit()$table), 10)
  })
})

test_that("without a date column the forecast is indexed by period number", {
  shiny::testServer(shiny::shinyAppDir(app_dir), {
    session$setInputs(source = "example", date_col = "", value_col = "Births",
                      freq = 1, model = "arima", h = 5, fit = 1)
    expect_equal(fit()$table$period, 1:5)
  })
})

test_that("a seasonal period longer than half the series is rejected with a message", {
  shiny::testServer(shiny::shinyAppDir(app_dir), {
    session$setInputs(source = "example", date_col = "Date", value_col = "Births",
                      freq = 200, model = "arima", h = 5, fit = 1)
    expect_error(fit(), "two full seasonal periods")
  })
})

test_that("uploaded CSVs are read, and a non-numeric file gives a clear message", {
  tmp <- tempfile(fileext = ".csv")
  writeLines(c("month,sales", sprintf("2024-%02d-01,%d", 1:12, 100 + (1:12) * 3),
               sprintf("2025-%02d-01,%d", 1:12, 140 + (1:12) * 3)), tmp)
  shiny::testServer(shiny::shinyAppDir(app_dir), {
    session$setInputs(source = "upload", file = list(datapath = tmp, name = "sales.csv"),
                      date_col = "month", value_col = "sales", freq = 1, model = "ets", h = 3, fit = 1)
    expect_equal(nrow(raw_data()), 24)
    expect_equal(nrow(fit()$table), 3)
    expect_equal(fit()$table$period[1], "2026-01-01")
  })

  bad <- tempfile(fileext = ".csv")
  writeLines(c("a,b", "x,y", "z,w"), bad)
  shiny::testServer(shiny::shinyAppDir(app_dir), {
    session$setInputs(source = "upload", file = list(datapath = bad, name = "bad.csv"))
    expect_error(output$col_pickers, "no numeric column")
  })
})

# ---- v0.8.1: dates, seasonal-period suggestion, hold-out check ---------------

app_env <- local({
  env <- new.env()
  owd <- setwd(app_dir)
  on.exit(setwd(owd))
  suppressMessages(sys.source("app.R", envir = env))
  env
})

test_that("dates parse by the format that fits the whole column", {
  pd <- app_env$parse_dates
  expect_equal(format(pd(c("01/01/2024", "01/02/2024"))), c("2024-01-01", "2024-02-01"))   # day-first
  expect_equal(format(pd(c("12/25/2024", "12/26/2024"))), c("2024-12-25", "2024-12-26"))   # US
  expect_equal(format(pd(c("2024/01/05", "2024/01/06"))), c("2024-01-05", "2024-01-06"))
  # Used to come out as the year 0001 under "%Y/%m/%d".
  expect_false(any(format(pd("01/01/2024"), "%Y") == "0001"))
  expect_true(all(is.na(pd(c("Republic Day", "x")))))
})

test_that("future dates follow the calendar step, and periods are suggested from it", {
  fd <- app_env$future_dates
  sp <- function(d) app_env$suggested_period(app_env$date_step(d))$period
  daily   <- seq(as.Date("1959-12-29"), by = "day", length.out = 3)
  monthly <- seq(as.Date("2025-10-01"), by = "month", length.out = 3)
  m_end   <- seq(as.Date("2024-02-01"), by = "month", length.out = 4) - 1
  qtr     <- seq(as.Date("2024-01-01"), by = "3 months", length.out = 4)
  expect_equal(format(fd(daily, 2)), c("1960-01-01", "1960-01-02"))
  expect_equal(format(fd(monthly, 2)), c("2026-01-01", "2026-02-01"))
  expect_equal(format(fd(m_end, 3)), c("2024-05-31", "2024-06-30", "2024-07-31"))
  expect_equal(format(fd(qtr, 2)), c("2025-01-01", "2025-04-01"))
  expect_equal(c(sp(daily), sp(monthly), sp(qtr)), c(7, 12, 4))
  expect_null(app_env$suggested_period(app_env$date_step(seq(as.Date("2024-01-01"), by = 3, length.out = 5))))
})

test_that("a date column gives the plot real dates; without one it uses periods", {
  shiny::testServer(shiny::shinyAppDir(app_dir), {
    session$setInputs(source = "example", date_col = "Date", value_col = "Births",
                      freq = 7, model = "ets", h = 10, fit = 1)
    expect_s3_class(fit()$hist_dates, "Date")
    expect_equal(length(fit()$hist_dates), 365)
    expect_equal(format(fit()$future[1]), "1960-01-01")

    session$setInputs(date_col = "", fit = 2)
    expect_null(fit()$hist_dates)
  })
})

test_that("the hold-out check refits without the last points and scores them", {
  shiny::testServer(shiny::shinyAppDir(app_dir), {
    session$setInputs(source = "example", date_col = "Date", value_col = "Births",
                      freq = 7, model = "ets", h = 10, holdout = TRUE, holdout_n = 30, fit = 1)
    ho <- fit()$holdout
    expect_equal(c(ho$n_train, ho$n_test), c(335, 30))
    expect_equal(rownames(ho$accuracy), c("Training set", "Test set"))
    expect_true(is.finite(ho$accuracy["Test set", "RMSE"]))
    # The forecast itself still uses all 365 points.
    expect_equal(length(fit()$fc$x), 365)
    expect_match(paste(output$summary, collapse = "\n"), "Hold-out check", fixed = TRUE)

    session$setInputs(holdout_n = 360, fit = 2)
    expect_error(fit(), "fewer than 10 points")
  })
})
