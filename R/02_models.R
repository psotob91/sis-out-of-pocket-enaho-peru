# Effect of SIS affiliation among affiliates (ATT): propensity score weighting combined with the survey weights.
#   Propensity score: WeightIt, logistic regression, estimand ATT, s.weights = ENAHO population expansion factor.
#   Outcome model: WeightIt::glm_weightit with M-estimation (vcov = "asympt"), which accounts for the estimation of the
#   propensity score; standard errors clustered by six-digit sampling cluster pooled across years.
#   Mean (or risk) with and without SIS among affiliates, difference and ratio: marginaleffects.
# Usage:  Rscript R/02_models.R <scenario> [<scenario> ...]   one or more scenarios of the list E below
#         Rscript R/02_models.R combine                     combines the scenario files into the *_todos.csv files
# Input:  Data/analisis_final.rds (R/01_build_analysis_file.R)
# Output: outputs/models/modelos_<scenario>.csv, pesos_<scenario>.csv, balance_<scenario>.csv;
#         outputs/models/modelos_todos.csv and pesos_todos.csv (read by the manuscript)
suppressPackageStartupMessages({
  library(tidyverse); library(WeightIt); library(marginaleffects); library(rms); library(labelled)
})
DIR <- file.path("outputs", "models"); dir.create(DIR, showWarnings = FALSE, recursive = TRUE)

preparar <- function(archivo) {
  readRDS(archivo) |>
    mutate(id = 1:n(), across(where(is.character), ~ to_character(.)), across(where(is.numeric), ~ unclass(.))) |>
    rename(year = a_no, sex = sexo, seguro_tto = sis, educ = educacion, etnia = etnicidad, wealth = ingreso_fam,
           rique = pobreza, ocup = empleo, comorb = enf_cro, marital = estado_civil, area = estrato,
           region = departamento, estrato = dominio) |>
    mutate(suppsu = paste0(year, conglome), wgn_fin = factor, cong6 = conglome6,
           estrato = factor(estrato),                   # geographic domain as categories
           hogar_id = paste(year, conglome, vivienda, hogar),
           seguro_tto = case_match(as.character(seguro_tto), "Tiene SIS" ~ "Solo Seguro SIS", "No tiene seguro" ~ "Ningún seguro"),
           comorb = case_match(comorb, "No" ~ 0, "Sí" ~ 1),
           crit_nomiss = case_when(is.na(edad) | is.na(sex) | is.na(educ) | is.na(comorb) | is.na(etnia) | is.na(wealth) |
                                     is.na(year) | is.na(seguro_tto) | is.na(ocup) ~ 0, TRUE ~ 1)) |>
    drop_na(suppsu, wgn_fin)
}

HOG <- c("n_miembros_c", "n_men5", "n_5a13", "pared", "piso", "agua", "desague", "electricidad", "hacinamiento")   # household and dwelling
f_ps <- function(extra = character()) {
  as.formula(paste("seguro_tto ~ 1 + rcs(edad, 5) + sex + region + area + educ + etnia + ocup + rcs(wealth, 5) +",
                   "marital + estrato + year", if (length(extra)) paste("+", paste(extra, collapse = " + ")) else ""))
}
BIN <- c("gcs", "sdg10", "sdg25", "gbs_pos")

# ---- one analysis (one period) -------------------------------------------------------------------------------------
estimar <- function(datos, anios, cfg, clave = NULL) {
  extra <- cfg$extra %||% character(); cl <- cfg$cluster %||% "cong6"
  desenlaces <- cfg$desenlaces %||% c("gbs", "gbs_fam", "gcs")
  dwf <- datos |> filter(year %in% as.character(anios), crit_elig == 1, crit_nomiss == 1)
  if (!is.null(cfg$filtro)) dwf <- dwf |> filter(!!rlang::parse_expr(cfg$filtro))
  if (length(extra)) dwf <- dwf |> drop_na(all_of(extra))
  if (isTRUE(cfg$homogeneo)) {                              # households in which all analysed persons share the exposure
    dwf <- dwf |> group_by(hogar_id) |> filter(n_distinct(seguro_tto) == 1) |> ungroup()
  }
  if (isTRUE(cfg$cuest) && n_distinct(dwf$cuest) > 1) extra <- c(extra, "cuest")      # type of questionnaire, when it varies
  if (isTRUE(cfg$winsor)) {                                 # spending capped at the 99th percentile of each year
    dwf <- dwf |> group_by(year) |> mutate(across(any_of(c("gbs", "gbs_fam")), ~ pmin(., quantile(., 0.99, na.rm = TRUE)))) |> ungroup()
  }
  dwf <- droplevels(as.data.frame(dwf))
  fps <- f_ps(extra)
  ps <- function(d) {
    w <- weightit(fps, data = d, method = "glm", link = "logit", estimand = "ATT", s.weights = "wgn_fin")
    if (!is.null(cfg$trunc)) w <- trim(w, at = cfg$trunc)   # weights truncated at the given percentile
    w
  }
  w <- ps(dwf)
  # weights and balance diagnostics (once per period)
  pw <- w$weights * dwf$wgn_fin; tr <- dwf$seguro_tto == "Solo Seguro SIS"
  ess <- function(x) sum(x)^2 / sum(x^2)
  bt <- cobalt::bal.tab(w, stats = c("m", "ks"), s.d.denom = "treated", un = TRUE, binary = "std", continuous = "std")$Balance
  diag <- tibble(n = nrow(dwf), n_sis = sum(tr), n_ninguno = sum(!tr), ess_sis = ess(pw[tr]), ess_ninguno = ess(pw[!tr]),
                 ess_ninguno_solo_ps = ess(w$weights[!tr]), w_ps_max = max(w$weights[!tr]), w_ps_p99 = quantile(w$weights[!tr], 0.99),
                 w_ps_media = mean(w$weights[!tr]), smd_max_cruda = max(abs(bt$Diff.Un), na.rm = TRUE), smd_max_pond = max(abs(bt$Diff.Adj), na.rm = TRUE),
                 n_smd_mayor_01 = sum(abs(bt$Diff.Adj) > 0.1, na.rm = TRUE),
                 ks_edad_cruda = bt["edad", "KS.Un"], ks_edad_pond = bt["edad", "KS.Adj"], ks_wealth_cruda = bt["wealth", "KS.Un"], ks_wealth_pond = bt["wealth", "KS.Adj"],
                 n_cov_ps = sum(bt$Type != "Distance"), n_conglomerados = n_distinct(dwf[[cl]]))
  bal <- as_tibble(bt[, intersect(c("Type", "Diff.Un", "Diff.Adj", "KS.Un", "KS.Adj"), names(bt))], rownames = "covariable")
  res <- list()
  for (y in desenlaces) {
    fam <- if (y %in% BIN) quasibinomial() else gaussian()
    if (anyNA(dwf[[y]])) { d <- dwf[!is.na(dwf[[y]]), ]; wy <- ps(d) } else { d <- dwf; wy <- w }
    # with very large weights IRLS can diverge from the default start: start from a glm with the same (normalized)
    # weights; this changes only the starting values, not the estimator
    fy <- as.formula(paste(y, "~ seguro_tto")); pwy <- wy$weights * d$wgn_fin
    st <- coef(suppressWarnings(glm(fy, data = d, family = fam, weights = pwy / mean(pwy))))
    # with truncated weights the joint M-estimation is not defined: clustered sandwich with fixed weights
    fit <- glm_weightit(fy, data = d, family = fam, weightit = wy, vcov = if (is.null(cfg$trunc)) "asympt" else "HC0",
                        cluster = as.formula(paste0("~", cl)), start = st, control = list(maxit = 100))
    if (y %in% BIN) stopifnot(all(abs(coef(fit)) < 50))     # non-convergence on the logit scale
    nd <- subset(d, seguro_tto == "Solo Seguro SIS"); wt <- "wgn_fin"
    po <- avg_predictions(fit, variables = "seguro_tto", wts = wt, newdata = nd) |> arrange(seguro_tto)
    di <- avg_comparisons(fit, variables = "seguro_tto", wts = wt, comparison = "difference", newdata = nd)
    ra <- avg_comparisons(fit, variables = "seguro_tto", wts = wt, comparison = "lnratioavg", transform = "exp", newdata = nd)
    lr <- avg_comparisons(fit, variables = "seguro_tto", wts = wt, comparison = "lnratioavg", newdata = nd)   # log scale, for tests
    # crude means (expansion factor only), to show crude against adjusted
    cr <- sapply(c("Ningún seguro", "Solo Seguro SIS"), function(g) weighted.mean(d[[y]][d$seguro_tto == g], d$wgn_fin[d$seguro_tto == g]))
    res[[y]] <- tibble(outcome = y,
      medida = c("po_ninguno", "po_sis", "diferencia", "razon", "ln_razon", "cruda_ninguno", "cruda_sis"),
      estimate = c(po$estimate, di$estimate, ra$estimate, lr$estimate, cr), conf.low = c(po$conf.low, di$conf.low, ra$conf.low, lr$conf.low, NA, NA),
      conf.high = c(po$conf.high, di$conf.high, ra$conf.high, lr$conf.high, NA, NA), std.error = c(po$std.error, di$std.error, NA, lr$std.error, NA, NA),
      p.value = c(NA, NA, di$p.value, ra$p.value, lr$p.value, NA, NA),
      n = nrow(d), n_sis = sum(d$seguro_tto == "Solo Seguro SIS"))
    message("  ", clave, " ", y, " ", format(Sys.time(), "%H:%M"))
  }
  list(res = bind_rows(res), diag = diag, bal = bal)
}

# ---- scenarios -------------------------------------------------------------------------------------------------------
P  <- list(conjunto = 2007:2022, p1 = 2007:2011, p2 = 2012:2019, p3 = 2020:2022)
BF <- "Data/analisis_final.rds"
PRINC <- c("comorb", HOG)
COMPLETO <- "cuest == 'Completo'"
E <- list(
  # main analysis: individual (primary), household and catastrophic spending; SDG 3.8.2, any spending and four-week items
  final = list(extra = PRINC, cuest = TRUE, desenlaces = c("gbs", "gbs_fam", "gcs", "sdg10", "sdg25", "gbs_pos", "gbs_4s")),
  # (i) propensity score without household composition and dwelling characteristics
  sens_ps_sin_hogar = list(extra = "comorb", cuest = TRUE),
  # (ii) without chronic disease
  sens_sin_comorb = list(extra = HOG, cuest = TRUE),
  # (iii) excluding women aged 14-49 years
  sens_sin_mujer_14_49 = list(extra = PRINC, cuest = TRUE, filtro = "mujer_14_49 == 0"),
  # (iv) excluding persons interviewed with a reduced questionnaire (2020 and 2021)
  sens_sin_reducido = list(extra = PRINC, filtro = COMPLETO, periodos = P[c("conjunto", "p3")]),
  # (v) spending without item 12 ("other health expenses"), full questionnaire only
  sens_sin_item12 = list(extra = PRINC, filtro = COMPLETO, desenlaces = c("gbs_s12", "gbs_fam_s12")),
  # (vi) households in which all persons of the study population share the insurance status
  sens_hogar_homogeneo = list(extra = PRINC, cuest = TRUE, homogeneo = TRUE, desenlaces = c("gbs_fam", "gcs")),
  # (vii) weights truncated at the 99th percentile; (viii) spending winsorized at the 99th percentile of each year
  sens_trunc99 = list(extra = PRINC, cuest = TRUE, trunc = 0.99),
  sens_winsor99 = list(extra = PRINC, cuest = TRUE, winsor = TRUE, desenlaces = c("gbs", "gbs_fam")),
  # (ix) standard errors clustered by cluster within year
  sens_cluster_anio = list(extra = PRINC, cuest = TRUE, cluster = "suppsu"),
  # (x) 2014-2022, without and with permanent disability (recorded from 2014)
  final_2014_2022 = list(extra = PRINC, cuest = TRUE, periodos = list(p2014_2022 = 2014:2022)),
  sens_discap_2014_2022 = list(extra = c(PRINC, "discap"), cuest = TRUE, periodos = list(p2014_2022 = 2014:2022))
)

args <- commandArgs(trailingOnly = TRUE)
if (sys.nframe() == 0 && length(args)) {           # run only when called with Rscript (R/03_flow_diagram.R sources the definitions)
  for (esc in setdiff(args, "combine")) {
    cfg <- E[[esc]]; if (is.null(cfg)) stop("unknown scenario: ", esc)
    datos <- preparar(BF)
    per <- cfg$periodos %||% P
    out <- list(); dia <- list(); bal <- list()
    for (p in names(per)) {
      t0 <- Sys.time()
      r <- estimar(datos, per[[p]], cfg, clave = paste0(esc, "_", p))
      out[[p]] <- r$res |> mutate(periodo = p, escenario = esc)
      dia[[p]] <- r$diag |> mutate(periodo = p, escenario = esc)
      bal[[p]] <- r$bal |> mutate(periodo = p, escenario = esc)
      message(esc, " ", p, ": ", round(difftime(Sys.time(), t0, units = "mins"), 1), " min")
    }
    write_csv(bind_rows(out), file.path(DIR, paste0("modelos_", esc, ".csv")))
    write_csv(bind_rows(dia), file.path(DIR, paste0("pesos_", esc, ".csv")))
    write_csv(bind_rows(bal), file.path(DIR, paste0("balance_", esc, ".csv")))
  }
  if ("combine" %in% args) {                       # every scenario must exist: no partial combination
    for (pre in c("modelos", "pesos")) {
      arch <- file.path(DIR, paste0(pre, "_", names(E), ".csv"))
      if (!all(file.exists(arch))) stop("missing scenario files: ", paste(basename(arch[!file.exists(arch)]), collapse = ", "))
      write_csv(bind_rows(lapply(arch, read_csv, show_col_types = FALSE)), file.path(DIR, paste0(pre, "_todos.csv")))
    }
  }
}
