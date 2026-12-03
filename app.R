# Forecast Dashboard -- bare-basics hosted app for Posit Connect.
#
# Deliberately minimal: load a series, fit ARIMA or ETS, see the forecast.
# Only three packages (shiny, bslib, forecast), so it starts quickly on
# Connect's free tier. For the full toolkit (Prophet, TBATS, NNETAR,
# Holt-Winters, LSTM, ensembles, cross-validation, grouping, ...) install
# the forecastsuite package from CRAN -- see the About tab.

# Switch to a UTF-8 character locale if the host started R without one, so
# the emoji in the UI never render as raw bytes like "<f0><9f><93><88>".
if (!isTRUE(l10n_info()[["UTF-8"]])) {
  for (utf8_locale in c("C.UTF-8", "C.utf8", "en_US.UTF-8", "en_US.utf8")) {
    if (nzchar(suppressWarnings(Sys.setlocale("LC_CTYPE", utf8_locale)))) break
  }
  rm(utf8_locale)
}

# Plain library() calls: a missing package fails with a clear error instead
# of an install at start-up. CI (.github/workflows/hosted-app.yaml) and
# generate_manifest.R read this list, so keep one package per line.
library(shiny)
library(bslib)
library(forecast)

options(shiny.maxRequestSize = 30 * 1024^2)

`%||%` <- function(a, b) if (is.null(a)) b else a

# One timestamped line per key event on stderr, which Posit Connect captures
# in the app's log; search it for "[forecast-dashboard".
app_log <- function(..., session = NULL) {
  token <- if (!is.null(session$token)) substr(session$token, 1, 6) else "app"
  message(sprintf("[forecast-dashboard %s %s] %s",
                  format(Sys.time(), "%Y-%m-%d %H:%M:%S"), token, paste0(...)))
}
app_log("start-up: ", R.version.string, "; UTF-8=", isTRUE(l10n_info()[["UTF-8"]]), "; ",
        paste(sprintf("%s %s", c("shiny", "bslib", "forecast"),
                      vapply(c("shiny", "bslib", "forecast"), function(p) as.character(utils::packageVersion(p)), "")),
              collapse = ", "))

example_path <- "data/daily-total-female-births.csv"
cran_url     <- "https://cran.r-project.org/package=forecastsuite"
github_url   <- "https://github.com/SpaRroW410/Forecast_dashboard/tree/main/forecastsuite"

# Pick the column that parses as dates for most rows; NULL if none do.
guess_date_col <- function(df) {
  ok <- vapply(df, function(x) {
    d <- suppressWarnings(as.Date(as.character(x), tryFormats = c("%Y-%m-%d", "%d/%m/%Y", "%m/%d/%Y"), optional = TRUE))
    mean(!is.na(d))
  }, numeric(1))
  if (max(ok) > 0.5) names(df)[which.max(ok)] else NULL
}

# Sepia theme (same palette and font as the previous dashboard).
# local = FALSE: the browser fetches Noto Serif from Google Fonts; Connect
# Cloud's container can't reach fonts.googleapis.com at startup, so a
# server-side download would time out and crash the app.
sepia_theme <- bs_theme(
  version = 5,
  bg = "#f4ecd8",
  fg = "#4b3621",
  primary = "#4b3621",
  secondary = "#a67c52",
  base_font = font_google("Noto Serif", local = FALSE),
  "navbar-bg" = "#a67c52",
  "card-bg" = "#fbf6ea",
  "card-cap-bg" = "#efe3c8"
)

ui <- page_navbar(
  title = "📈 Forecast Dashboard",
  fillable = FALSE,
  theme = sepia_theme,
  header = tags$head(tags$style(HTML("
    nav.navbar, nav.navbar.navbar-default, nav.navbar.navbar-inverse { background-color: #a67c52 !important; border-color: #a67c52 !important; }
    .navbar .navbar-brand { color: #fff !important; }
    .navbar .nav-link { color: #fff !important; font-weight: bold; }
    .navbar .nav-link.active { color: #f4ecd8 !important; background-color: #4b3621; border-radius: 4px; }
    .navbar .nav-link:hover { color: #f4ecd8 !important; }
    h4, .card-header { color: #5c4033; font-weight: bold; }
  "))),

  nav_panel(
    "Forecast",
    layout_sidebar(
      sidebar = sidebar(
        width = 300,
        radioButtons("source", "Data", c("Example: daily female births" = "example", "Upload CSV" = "upload")),
        conditionalPanel(
          "input.source == 'upload'",
          fileInput("file", NULL, accept = c(".csv", "text/csv"))
        ),
        uiOutput("col_pickers"),
        numericInput("freq", "Seasonal period (1 = none, 7 = weekly on daily data, 12 = monthly)", 1, min = 1, step = 1),
        selectInput("model", "Model", c("Auto ARIMA" = "arima", "ETS (exponential smoothing)" = "ets")),
        numericInput("h", "Forecast horizon (periods)", 30, min = 1, max = 1000, step = 1),
        actionButton("fit", "Fit forecast", class = "btn-primary w-100")
      ),
      card(card_header("Forecast"), plotOutput("plot", height = "420px")),
      layout_columns(
        card(card_header("Model summary"), verbatimTextOutput("summary")),
        card(
          card_header("Forecast values"),
          downloadButton("download", "Download CSV", class = "btn-sm mb-2"),
          div(style = "max-height: 360px; overflow-y: auto;", tableOutput("table"))
        )
      )
    )
  ),

  nav_panel(
    "About",
    div(
      class = "container", style = "max-width: 760px; padding-top: 1rem;",
      h2("About"),
      p("A bare-basics hosted forecasting app: load a time series, fit an automatic ARIMA or ETS model with the ",
        a("forecast", href = "https://cran.r-project.org/package=forecast", target = "_blank"),
        " package, and download the predictions."),

      h3("Want the full toolkit? Install forecastsuite"),
      p(strong("forecastsuite"), " is the companion R package, available on CRAN. It runs locally with no hosting limits and adds ",
        "Prophet, SARIMA with manual orders, TBATS, NNETAR, Holt-Winters, optional LSTM, model comparison, ensembles, ",
        "rolling-origin cross-validation, grouped series with reconciliation, residual diagnostics and project save/load."),
      tags$pre(HTML('install.packages("forecastsuite")\nforecastsuite::run_app()')),
      p(
        a("forecastsuite on CRAN", href = cran_url, target = "_blank", class = "btn btn-primary me-2"),
        a("Source on GitHub", href = github_url, target = "_blank", class = "btn btn-outline-secondary")
      ),
      p("Development version: ", code('remotes::install_github("SpaRroW410/Forecast_dashboard", subdir = "forecastsuite")')),

      tags$hr(),
      p(class = "text-muted small", "By Dr. Mukul Maheshwari. Example data: Daily Female Births (Jason Brownlee).")
    )
  )
)

server <- function(input, output, session) {
  app_log("session start", session = session)
  session$onSessionEnded(function() app_log("session end", session = session))

  raw_data <- reactive({
    if (input$source == "example") {
      read.csv(example_path, stringsAsFactors = FALSE)
    } else {
      req(input$file)
      tryCatch(
        read.csv(input$file$datapath, stringsAsFactors = FALSE, check.names = FALSE),
        error = function(e) validate(need(FALSE, paste("Could not read CSV:", conditionMessage(e))))
      )
    }
  })

  output$col_pickers <- renderUI({
    df <- raw_data()
    num_cols <- names(df)[vapply(df, is.numeric, logical(1))]
    validate(need(length(num_cols) > 0, "The file has no numeric column to forecast."))
    tagList(
      selectInput("date_col", "Date column (optional, for the x-axis)", c("(none)" = "", names(df)),
                  selected = guess_date_col(df) %||% ""),
      selectInput("value_col", "Value column", num_cols, selected = tail(num_cols, 1))
    )
  })

  fit <- eventReactive(input$fit, {
    df <- raw_data()
    req(input$value_col %in% names(df))
    y <- df[[input$value_col]]
    validate(need(sum(!is.na(y)) >= 10, "Need at least 10 non-missing values to fit a model."))
    freq <- max(1, round(input$freq %||% 1))
    validate(need(freq == 1 || length(y) >= 2 * freq, "Need at least two full seasonal periods for that seasonal period."))
    y_ts <- ts(y, frequency = freq)
    h <- max(1, round(input$h %||% 30))

    t0 <- Sys.time()
    app_log("fit ", input$model, ": n=", length(y), ", period=", freq, ", h=", h, session = session)
    model <- withProgress(message = "Fitting model...", {
      tryCatch(
        if (input$model == "arima") auto.arima(y_ts) else ets(y_ts),
        error = function(e) {
          app_log("ERROR fit ", input$model, ": ", conditionMessage(e), session = session)
          validate(need(FALSE, paste("Model failed:", conditionMessage(e))))
        }
      )
    })
    app_log("fit done in ", round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 1), "s", session = session)
    fc <- forecast(model, h = h)

    # Future dates for the table, if a date column was chosen and parses.
    dates <- NULL
    if (nzchar(input$date_col %||% "") && input$date_col %in% names(df)) {
      d <- suppressWarnings(as.Date(as.character(df[[input$date_col]]), optional = TRUE))
      d <- d[!is.na(d)]
      if (length(d) >= 2) {
        step <- as.numeric(stats::median(diff(sort(d))))
        dates <- max(d) + step * seq_len(h)
      }
    }

    out <- data.frame(
      period = if (is.null(dates)) seq_len(h) else format(dates),
      forecast = round(as.numeric(fc$mean), 3),
      lo80 = round(as.numeric(fc$lower[, 1]), 3), hi80 = round(as.numeric(fc$upper[, 1]), 3),
      lo95 = round(as.numeric(fc$lower[, 2]), 3), hi95 = round(as.numeric(fc$upper[, 2]), 3),
      check.names = FALSE
    )
    list(model = model, fc = fc, table = out)
  })

  output$plot <- renderPlot({
    validate(need(input$fit > 0, "Pick your data and click \"Fit forecast\"."))
    plot(fit()$fc, main = fit()$fc$method, xlab = "Period", ylab = input$value_col,
         col.main = "#4b3621", col.lab = "#4b3621", fcol = "#8B4513", shadecols = c("#d9c4a0", "#c4a77d"))
  }, bg = "transparent")

  output$summary <- renderPrint({
    req(fit())
    m <- fit()$model
    print(m)
    cat("\nTraining-set accuracy:\n")
    print(t(round(accuracy(m), 3)))
  })

  output$table <- renderTable(fit()$table, striped = TRUE, spacing = "xs")

  output$download <- downloadHandler(
    filename = function() paste0("forecast-", Sys.Date(), ".csv"),
    content = function(file) write.csv(fit()$table, file, row.names = FALSE)
  )
}

shinyApp(ui, server)
