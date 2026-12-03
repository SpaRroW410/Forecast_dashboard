# Shared setup for the hosted-app tests. The working directory is
# tests/testthat/ while these run.
app_dir <- normalizePath(file.path("..", ".."))

# Chrome can be slow to start on a busy CI runner; chromote's default 10 s
# start-up timeout made shinytest2 SKIP the smoke test there (green run, key
# test not run). Allow a minute.
options(chromote.timeout = 60)

# chromote can't use Chrome's sandbox when running as root (containers, some CI).
if (requireNamespace("chromote", quietly = TRUE) && .Platform$OS.type == "unix" &&
    identical(unname(Sys.info()[["user"]]), "root")) {
  chromote::set_chrome_args(c(chromote::default_chrome_args(), "--no-sandbox"))
}
