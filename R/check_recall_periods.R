# Optional check of the recall period of each spending item p416xx, by year, with INEI's own annualized amounts:
# d416xx is the amount deflated and annualized by INEI, so the median ratio d416/p416 (among persons who paid) is about
# annualization multiplier x deflator and separates four-week (x12), three-month (x4) and twelve-month (x1) items.
# It is compared with the multiplier used in R/01_build_analysis_file.R (by item number, the same in every year).
# Output: outputs/recall_periods_by_year.csv. Usage: Rscript R/check_recall_periods.R
suppressPackageStartupMessages({library(dplyr); library(haven)})
raiz <- Sys.getenv("ENAHO_RAW", "Data/raw/enaho")
mult_usado <- function(k) ifelse(k <= 5, 12, ifelse(k <= 12, 4, 1))

res <- list()
for (anio in 2007:2022) {
  zip <- list.files(file.path(raiz, anio), pattern = "Modulo04\\.zip$", full.names = TRUE)
  lst <- zip::zip_list(zip)$filename
  obj <- lst[grepl("-400[.]dta$", lst, ignore.case = TRUE, useBytes = TRUE)]
  td <- tempfile(); dir.create(td); zip::unzip(zip, files = obj, exdir = td, junkpaths = TRUE)
  f <- list.files(td, full.names = TRUE)[1]
  nm <- tolower(names(read_dta(f, n_max = 0)))
  items <- sprintf("%02d", 1:16)
  keep <- names(read_dta(f, n_max = 0))[nm %in% c(paste0("p416", items), paste0("d416", items))]
  d <- read_dta(f, col_select = all_of(keep)); names(d) <- tolower(names(d))
  for (k in items) {
    p <- paste0("p416", k); dd <- paste0("d416", k)
    if (!p %in% names(d)) next
    lab <- attr(d[[p]], "label"); x <- as.numeric(d[[p]]); y <- if (dd %in% names(d)) as.numeric(d[[dd]]) else NA
    ok <- !is.na(x) & x > 0 & !is.na(y) & y > 0
    res[[length(res) + 1]] <- tibble(anio, item = as.integer(k), etiqueta = sub(".*por (la |los |las |el )?", "", lab),
      n_pagaron = sum(!is.na(x) & x > 0), mediana_razon_inei = if (any(ok)) median(y[ok] / x[ok]) else NA_real_,
      mult_usado = mult_usado(as.integer(k)))
  }
  unlink(td, recursive = TRUE); rm(d); gc(verbose = FALSE)
}
r <- bind_rows(res) |>
  mutate(mult_inei = case_when(mediana_razon_inei > 8 ~ 12, mediana_razon_inei > 2 ~ 4, !is.na(mediana_razon_inei) ~ 1),
         coincide = mult_inei == mult_usado)
dir.create("outputs", showWarnings = FALSE)
write.csv(r, "outputs/recall_periods_by_year.csv", row.names = FALSE)
options(width = 200)
print(r |> filter(anio %in% c(2007, 2011, 2012, 2022)), n = 80)
cat("\nItems whose INEI multiplier differs from the one used:\n")
print(r |> filter(!coincide | is.na(coincide)) |> select(anio, item, etiqueta, mediana_razon_inei, mult_usado, mult_inei), n = 200)
