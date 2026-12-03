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
