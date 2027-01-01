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
# Shown on the About tab and in this start-up log line, so a live deploy can
# be matched to a release. Bump it with each release (and README's version).
app_version <- "0.8.2"

app_log("start-up: app ", app_version, "; ", R.version.string, "; UTF-8=", isTRUE(l10n_info()[["UTF-8"]]), "; ",
        paste(sprintf("%s %s", c("shiny", "bslib", "forecast"),
                      vapply(c("shiny", "bslib", "forecast"), function(p) as.character(utils::packageVersion(p)), "")),
              collapse = ", "))

example_path <- "data/daily-total-female-births.csv"
cran_url     <- "https://cran.r-project.org/package=forecastsuite"
github_url   <- "https://github.com/SpaRroW410/Forecast_dashboard/tree/main/forecastsuite"

# ---- Dates -------------------------------------------------------------------
date_formats <- c("%Y-%m-%d", "%d/%m/%Y", "%m/%d/%Y", "%Y/%m/%d", "%d-%m-%Y")

# Parse with whichever format reads the most values of the whole column as a
# plausible date (year >= 1000). as.Date()'s own tryFormats only looks at the
# first value and accepts partial matches, so "01/01/2024" came out as the
# year 0001 under "%Y/%m/%d". Ties go to the earlier format (day-first).
parse_dates <- function(x) {
  x <- as.character(x)
  best <- as.Date(rep(NA_character_, length(x)))
  best_ok <- 0
  for (f in date_formats) {
    d <- suppressWarnings(as.Date(x, format = f))
    d[!is.na(d) & as.integer(format(d, "%Y")) < 1000] <- NA
    ok <- sum(!is.na(d))
    if (ok > best_ok) {
      best <- d
      best_ok <- ok
    }
  }
  best
}

# Pick the column that parses as dates for most rows; NULL if none do.
guess_date_col <- function(df) {
  ok <- vapply(df, function(x) mean(!is.na(parse_dates(x))), numeric(1))
  if (max(ok) > 0.5) names(df)[which.max(ok)] else NULL
}

# The calendar step between observations, from the median gap in days:
# "day", "week", "month", "quarter" or "year", else a number of days.
# NULL if it can't be told.
date_step <- function(d) {
  d <- sort(unique(d[!is.na(d)]))
  if (length(d) < 2) return(NULL)
  gap <- as.numeric(stats::median(diff(d)))
  if (gap == 1) "day" else if (gap == 7) "week" else if (gap >= 28 && gap <= 31) "month"
  else if (gap >= 89 && gap <= 92) "quarter" else if (gap >= 365 && gap <= 366) "year" else gap
}

# The h dates after the last one, stepping by calendar unit, so monthly data
# lands on the same day of each month and month-end data on month-ends.
future_dates <- function(d, h) {
  step <- date_step(d)
  if (is.null(step)) return(NULL)
  last <- max(d, na.rm = TRUE)
  if (is.numeric(step)) return(last + step * seq_len(h))
  if (step %in% c("month", "quarter") && format(last + 1, "%d") == "01") {
    by <- if (step == "month") "month" else "3 months"
    return(seq(last + 1, by = by, length.out = h + 1)[-1] - 1)  # month-ends
  }
  seq(last, by = if (step == "quarter") "3 months" else step, length.out = h + 1)[-1]
}

# A sensible seasonal period for the step, with the reason shown to the user.
suggested_period <- function(step) {
  switch(if (is.character(step)) step else "",
         day     = list(period = 7,  why = "daily data: weekly cycle"),
         week    = list(period = 52, why = "weekly data: yearly cycle"),
         month   = list(period = 12, why = "monthly data: yearly cycle"),
         quarter = list(period = 4,  why = "quarterly data: yearly cycle"),
         year    = list(period = 1,  why = "yearly data: no seasonal cycle"),
         NULL)
}

# ---- Uploads -------------------------------------------------------------------
# Read a delimited text file whatever its separator: comma, semicolon (as
# exported by Excel in many European locales, where the decimal mark is often
# a comma too) or tab. read.csv() alone read semicolon/tab files as a single
# text column, which then failed with "no numeric column".
read_upload <- function(path) {
  first <- readLines(path, n = 1, warn = FALSE)
  if (!length(first)) stop("the file is empty")
  counts <- vapply(c(",", ";", "\t"), function(s) lengths(regmatches(first, gregexpr(s, first, fixed = TRUE))), 0L)
  sep <- if (max(counts) == 0) "," else names(counts)[which.max(counts)]
  read <- function(dec) utils::read.csv(path, sep = sep, dec = dec, stringsAsFactors = FALSE, check.names = FALSE)
  df <- read(".")
  if (sep == ";" && nrow(df) > 0 && !any(vapply(df, is.numeric, logical(1)))) df <- read(",")
  df
}

# Forecast plot on a real date axis (base graphics, same colours as
# forecast's own plot): history, 95% and 80% bands, forecast line.
plot_dated_forecast <- function(fc, hist_dates, future, ylab) {
  y <- as.numeric(fc$x)
  lo <- fc$lower
  hi <- fc$upper
  plot(hist_dates, y, type = "l", xlim = range(c(hist_dates, future)),
       ylim = range(c(y, lo, hi), na.rm = TRUE),
       xlab = "Date", ylab = ylab, main = fc$method, col.main = "#4b3621", col.lab = "#4b3621")
  polygon(c(future, rev(future)), c(lo[, 2], rev(hi[, 2])), col = "#d9c4a0", border = NA)
  polygon(c(future, rev(future)), c(lo[, 1], rev(hi[, 1])), col = "#c4a77d", border = NA)
  lines(future, as.numeric(fc$mean), col = "#8B4513", lwd = 2)
}

# Sepia theme (same palette and font as the previous dashboard).
# Accessibility (WCAG 2 AA, checked with axe-core): the tan was darkened from
# #a67c52 to #866442 and the muted text from bslib's default to #716454. White
# navbar text on the old tan was 3.73:1, and tan/muted text on the cream
# background 3.2-4.0:1, all under the 4.5:1 minimum for normal text.
# local = FALSE: the browser fetches Noto Serif from Google Fonts; Connect
# Cloud's container can't reach fonts.googleapis.com at startup, so a
# server-side download would time out and crash the app.
sepia_theme <- bs_theme(
  version = 5,
  bg = "#f4ecd8",
  fg = "#4b3621",
  primary = "#4b3621",
  secondary = "#866442",
  base_font = font_google("Noto Serif", local = FALSE),
  "navbar-bg" = "#866442",
  "card-bg" = "#fbf6ea",
  "card-cap-bg" = "#efe3c8"
)

ui <- page_navbar(
  title = "📈 Forecast Dashboard",
  lang = "en",
  fillable = FALSE,
  theme = sepia_theme,
  header = tags$head(tags$style(HTML("
    nav.navbar, nav.navbar.navbar-default, nav.navbar.navbar-inverse { background-color: #866442 !important; border-color: #866442 !important; }
    .navbar .navbar-brand { color: #fff !important; }
    .navbar .nav-link { color: #fff !important; font-weight: bold; }
    .navbar .nav-link.active { color: #f4ecd8 !important; background-color: #4b3621; border-radius: 4px; }
    .navbar .nav-link:hover { color: #f4ecd8 !important; }
    h4, .card-header { color: #5c4033; font-weight: bold; }
    .form-text, .text-muted { color: #716454 !important; }
  "))),

  nav_panel(
    "Forecast",
    layout_sidebar(
      sidebar = sidebar(
        width = 300,
        # No drag-to-resize handle: bslib's handle lacks a required ARIA
        # attribute (aria-valuenow), the one accessibility failure left after
        # the colour fixes. The sidebar can still be collapsed.
        resizable = FALSE,
        radioButtons("source", "Data", c("Example: daily female births" = "example", "Upload a CSV or TSV file" = "upload")),
        conditionalPanel(
          "input.source == 'upload'",
          fileInput("file", NULL, accept = c(".csv", ".tsv", ".txt", "text/csv", "text/tab-separated-values", "text/plain")),
          div(class = "form-text mb-2", "Comma, semicolon or tab separated, with a header row.")
        ),
        uiOutput("col_pickers"),
        numericInput("freq", "Seasonal period (1 = none, 7 = weekly on daily data, 12 = monthly)", 1, min = 1, step = 1),
        uiOutput("freq_hint"),
        selectInput("model", "Model", c("Auto ARIMA" = "arima", "ETS (exponential smoothing)" = "ets")),
        numericInput("h", "Forecast horizon (periods)", 30, min = 1, max = 1000, step = 1),
        checkboxInput("holdout", "Check accuracy on held-out data", FALSE),
        conditionalPanel(
          "input.holdout",
          numericInput("holdout_n", "Hold out the last ... points", 30, min = 1, step = 1),
          div(class = "form-text mb-2",
              "The model is refitted without these points, then scored on how well it forecasts them. ",
              "The forecast itself still uses all the data.")
        ),
        actionButton("fit", "Fit forecast", class = "btn-primary w-100")
      ),
      card(card_header("Forecast"), plotOutput("plot", height = "420px")),
      layout_columns(
        # tabindex: scrollable regions must be reachable by keyboard (axe-core).
        card(card_header("Model summary"),
             tagAppendAttributes(verbatimTextOutput("summary"), tabindex = "0", `aria-label` = "Model summary")),
        card(
          card_header("Forecast values"),
          downloadButton("download", "Download CSV", class = "btn-sm mb-2"),
          div(style = "max-height: 360px; overflow-y: auto;", tabindex = "0", role = "region",
              `aria-label` = "Forecast values", tableOutput("table"))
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
      p(class = "text-muted small", id = "app-version",
        sprintf("Forecast Dashboard v%s · R %s · forecast %s · shiny %s",
                app_version, getRversion(), utils::packageVersion("forecast"), utils::packageVersion("shiny"))),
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
        read_upload(input$file$datapath),
        error = function(e) validate(need(FALSE, paste("Could not read the file:", conditionMessage(e))))
      )
    }
  })

  output$col_pickers <- renderUI({
    df <- raw_data()
    validate(need(nrow(df) > 0, "The file has a header row but no data rows."))
    num_cols <- names(df)[vapply(df, is.numeric, logical(1))]
    validate(need(length(num_cols) > 0, "The file has no numeric column to forecast."))
    tagList(
      selectInput("date_col", "Date column (optional, for the x-axis)", c("(none)" = "", names(df)),
                  selected = guess_date_col(df) %||% ""),
      selectInput("value_col", "Value column", num_cols, selected = tail(num_cols, 1))
    )
  })

  # The chosen date column, parsed row by row; NULL without a usable column.
  row_dates <- reactive({
    df <- raw_data()
    col <- input$date_col %||% ""
    if (!nzchar(col) || !col %in% names(df)) return(NULL)
    parse_dates(df[[col]])
  })

  # Suggest a seasonal period from the date step when the data or the date
  # column changes (e.g. 7 for daily data). Typing another value afterwards
  # is kept: this only runs again on the next data/date-column change.
  observeEvent(row_dates(), {
    s <- suggested_period(date_step(row_dates()))
    if (!is.null(s)) updateNumericInput(session, "freq", value = s$period)
  })

  output$freq_hint <- renderUI({
    d <- row_dates()
    s <- if (is.null(d)) NULL else suggested_period(date_step(d))
    if (is.null(s)) return(NULL)
    div(class = "form-text mb-2", sprintf("Suggested: %d (%s).", s$period, s$why))
  })

  fit <- eventReactive(input$fit, {
    df <- raw_data()
    req(input$value_col %in% names(df))

    # Sidebar numbers can be left blank (NA) or typed as fractions. A blank
    # horizon used to fail with "negative length vectors are not allowed".
    num_in <- function(x) if (length(x) != 1 || !is.finite(x)) NA_real_ else round(x)
    freq <- num_in(input$freq)
    h    <- num_in(input$h)
    validate(
      need(!is.na(freq) && freq >= 1, "Enter a seasonal period of 1 or more (1 = no seasonality)."),
      need(!is.na(h) && h >= 1, "Enter a forecast horizon of at least 1 period.")
    )

    y <- df[[input$value_col]]
    notes <- character()  # shown at the top of the model summary

    # Dates are used only when the chosen column's dates are distinct.
    # Repeated dates (e.g. hourly timestamps, which parse to their day) used to
    # label every forecast step as a whole day.
    d <- row_dates()
    if (!is.null(d)) {
      known <- d[!is.na(d)]
      if (!length(known)) {
        d <- NULL
      } else if (anyDuplicated(known)) {
        notes <- c(notes, "The date column repeats dates (e.g. several rows per day), so forecast steps are numbered, not dated.")
        d <- NULL
      } else if (!anyNA(d) && is.unsorted(d)) {
        # Fit in date order. Rows used to be fitted in file order, so a file
        # sorted newest-first was forecast onwards from its OLDEST value.
        ord <- order(d)
        y <- y[ord]
        d <- d[ord]
        notes <- c(notes, "The rows weren't in date order, so they were sorted by date before fitting.")
      }
    }

    validate(need(sum(!is.na(y)) >= 10, "Need at least 10 non-missing values to fit a model."))
    validate(need(freq == 1 || length(y) >= 2 * freq, "Need at least two full seasonal periods for that seasonal period."))
    if (input$model == "ets" && freq > 24) {
      notes <- c(notes, sprintf("ETS can't model a seasonal period above 24, so the period of %d was ignored. Auto ARIMA can use it.", freq))
    }
    y_ts <- ts(y, frequency = freq)

    # Optional hold-out check: validated before any fitting.
    use_holdout <- isTRUE(input$holdout)
    if (use_holdout) {
      n_test  <- num_in(input$holdout_n)
      validate(need(!is.na(n_test) && n_test >= 1, "Enter how many points to hold out (at least 1)."))
      n_train <- length(y) - n_test
      validate(
        need(n_train > 0 && sum(!is.na(y[seq_len(n_train)])) >= 10,
             "The hold-out leaves fewer than 10 points to fit on: hold out fewer points."),
        need(freq == 1 || n_train >= 2 * freq,
             "The hold-out leaves less than two full seasonal periods to fit on: hold out fewer points.")
      )
    }

    # Fits the chosen model; the summary shows the value column's name as the
    # series (it used to show an internal variable name).
    fit_model <- function(x) tryCatch(
      {
        m <- if (input$model == "arima") auto.arima(x) else ets(x)
        m$series <- input$value_col
        m
      },
      error = function(e) {
        app_log("ERROR fit ", input$model, ": ", conditionMessage(e), session = session)
        validate(need(FALSE, paste("Model failed:", conditionMessage(e))))
      }
    )

    t0 <- Sys.time()
    app_log("fit ", input$model, ": n=", length(y), ", period=", freq, ", h=", h,
            if (use_holdout) paste0(", hold-out=", n_test) else "", session = session)
    holdout <- NULL
    model <- withProgress(message = "Fitting model...", {
      if (use_holdout) {
        m_train <- fit_model(ts(y[seq_len(n_train)], frequency = freq))
        holdout <- list(n_train = n_train, n_test = n_test,
                        accuracy = accuracy(forecast(m_train, h = n_test), y[n_train + seq_len(n_test)]))
      }
      fit_model(y_ts)
    })
    app_log("fit done in ", round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 1), "s",
            if (length(notes)) paste0("; notes: ", paste(notes, collapse = " | ")) else "", session = session)
    fc <- forecast(model, h = h)

    # Dates, if usable (see above): calendar-stepped future dates for the
    # table, and -- when every row has a date, in increasing order -- the
    # observed dates for a date x-axis on the plot.
    dates <- if (is.null(d)) NULL else future_dates(d, h)
    hist_dates <- if (!is.null(d) && !is.null(dates) && length(d) == length(y) &&
                      !anyNA(d) && all(diff(d) > 0)) d else NULL

    out <- data.frame(
      period = if (is.null(dates)) seq_len(h) else format(dates),
      forecast = round(as.numeric(fc$mean), 3),
      lo80 = round(as.numeric(fc$lower[, 1]), 3), hi80 = round(as.numeric(fc$upper[, 1]), 3),
      lo95 = round(as.numeric(fc$lower[, 2]), 3), hi95 = round(as.numeric(fc$upper[, 2]), 3),
      check.names = FALSE
    )
    list(model = model, fc = fc, table = out, future = dates, hist_dates = hist_dates, holdout = holdout,
         notes = notes)
  })

  output$plot <- renderPlot({
    validate(need(input$fit > 0, "Pick your data and click \"Fit forecast\"."))
    res <- fit()
    if (is.null(res$hist_dates)) {
      plot(res$fc, main = res$fc$method, xlab = "Period", ylab = input$value_col,
           col.main = "#4b3621", col.lab = "#4b3621", fcol = "#8B4513", shadecols = c("#d9c4a0", "#c4a77d"))
    } else {
      plot_dated_forecast(res$fc, res$hist_dates, res$future, ylab = input$value_col)
    }
  }, bg = "transparent")

  output$summary <- renderPrint({
    req(fit())
    m <- fit()$model
    for (note in fit()$notes) cat("Note:", note, "\n\n")
    print(m)
    cat("\nTraining-set accuracy:\n")
    print(t(round(accuracy(m), 3)))
    ho <- fit()$holdout
    if (!is.null(ho)) {
      cat(sprintf("\nHold-out check: fitted on the first %d points,\nscored on forecasting the last %d.\n",
                  ho$n_train, ho$n_test))
      cat("A Test set much worse than Training set means\nthe model fits the past better than it forecasts.\n")
      print(t(round(ho$accuracy, 3)))
    }
  })

  output$table <- renderTable(fit()$table, striped = TRUE, spacing = "xs")

  output$download <- downloadHandler(
    filename = function() paste0("forecast-", Sys.Date(), ".csv"),
    content = function(file) write.csv(fit()$table, file, row.names = FALSE)
  )
}

shinyApp(ui, server)
