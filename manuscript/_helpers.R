# Numbers and tables of the manuscript and the supplement. No number is typed by hand: everything is read from the outputs
#   outputs/models/modelos_todos.csv, pesos_todos.csv                                        (R/02_models.R)
#   outputs/tables/descriptiva.csv, balance_resumen.csv, faltantes.csv, gasto_distribucion.csv (R/04_descriptive_outputs.R)
#   outputs/tables/flujograma_conteos.csv                                                    (R/03_flow_diagram.R)
#   outputs/tables/valores_e.csv, heterogeneidad.csv, dos_partes.csv                         (R/05_robustness.R)
suppressPackageStartupMessages({library(dplyr); library(tidyr); library(readr); library(flextable)})
RAIZ <- if (exists("RAIZ")) RAIZ else ".."      # repository root seen from manuscript/
lee <- function(...) read_csv(file.path(RAIZ, ...), show_col_types = FALSE)
mod <- lee("outputs", "models", "modelos_todos.csv"); pes <- lee("outputs", "models", "pesos_todos.csv")
des <- lee("outputs", "tables", "descriptiva.csv"); bal <- lee("outputs", "tables", "balance_resumen.csv")
falt <- lee("outputs", "tables", "faltantes.csv"); dist <- lee("outputs", "tables", "gasto_distribucion.csv")
flu <- lee("outputs", "tables", "flujograma_conteos.csv"); tot <- flu[flu$periodo == "2007-2022", ]
ve <- lee("outputs", "tables", "valores_e.csv"); het <- lee("outputs", "tables", "heterogeneidad.csv"); dp <- lee("outputs", "tables", "dos_partes.csv")
fx <- lee("config", "conversion_factors_int2025.csv")

BIN <- c("gcs", "sdg10", "sdg25", "gbs_pos")
PER <- c(conjunto = "2007-2022", p1 = "2007-2011", p2 = "2012-2019", p3 = "2020-2022", p2014_2022 = "2014-2022")
OUT <- c(gbs = "Individual out-of-pocket spending, Int$", gbs_fam = "Household out-of-pocket spending, Int$",
         gcs = "Catastrophic health spending (40% of non-food spending), %",
         sdg10 = "Household spending above 10% of total household spending, %",
         sdg25 = "Household spending above 25% of total household spending, %",
         gbs_pos = "Any individual out-of-pocket spending, %",
         gbs_4s = "Individual spending on items with four-week recall, Int$")

# ---- formato -----------------------------------------------------------------------------------------------
n0 <- function(x) formatC(round(x), format = "d", big.mark = ",")
fd <- function(x, d = 1) formatC(x, format = "f", digits = d, big.mark = ",")
f1 <- function(x) fd(x, 1); f2 <- function(x) fd(x, 2)
menos <- function(s) gsub("-", "−", sub("^-(0\\.0+)$", "\\1", s), fixed = TRUE)   # signo menos tipografico; "-0.00" se escribe "0.00"
pv <- function(p) if (p < 0.001) "p < 0.001" else paste("p =", formatC(p, format = "f", digits = 3))
ic <- function(x, d = 1, por = FALSE) menos(sprintf("%s%s (95%% CI %s%s to %s%s)", fd(x[1], d), if (por) "%" else "", fd(x[2], d), if (por) "%" else "", fd(x[3], d), if (por) "%" else ""))
ic0 <- function(x, d = 1) menos(sprintf("%s (%s to %s)", fd(x[1], d), fd(x[2], d), fd(x[3], d)))   # sin "95% CI", para tablas

# ---- efectos -----------------------------------------------------------------------------------------------
# sin / con: resultado potencial medio de los afiliados sin SIS y con SIS; dif = con - sin; rr = con / sin.
# Los desenlaces binarios salen en porcentaje y la diferencia en puntos porcentuales.
ef <- function(esc, per, out) {
  m <- mod[mod$escenario == esc & mod$periodo == per & mod$outcome == out, ]
  if (nrow(m) != 7) stop("sin estimacion: ", esc, " ", per, " ", out)
  s <- if (out %in% BIN) 100 else 1
  g <- function(med) unname(unlist(m[m$medida == med, c("estimate", "conf.low", "conf.high")]))
  dif <- g("diferencia") * s; rr <- g("razon")
  list(sin = g("po_ninguno") * s, con = g("po_sis") * s, dif = dif, red = -dif[c(1, 3, 2)], rr = rr,
       pct = 100 * (1 - rr[c(1, 3, 2)]),                                         # reduccion relativa (%) con su intervalo
       p_dif = m$p.value[m$medida == "diferencia"], p_rr = m$p.value[m$medida == "razon"],
       cr_sin = g("cruda_ninguno")[1] * s, cr_con = g("cruda_sis")[1] * s, n = m$n[1], n_sis = m$n_sis[1])
}
# dentro de un parentesis: "0.85, 95% CI 0.82 to 0.87" en lugar de "0.85 (95% CI 0.82 to 0.87)"
enp <- function(s) sub(" \\((95% CI [^)]*)\\)$", ", \\1", s)
rrt <- function(x) ic(x$rr, 2)                                                   # "0.79 (95% CI 0.77 to 0.82)"
pct0 <- function(x) sprintf("%.0f%%", x$pct[1])                                 # "21%"
pctt <- function(x) sprintf("%.0f%% (95%% CI %.0f%% to %.0f%%)", x$pct[1], x$pct[2], x$pct[3])
sig <- function(x) x$rr[2] > 1 | x$rr[3] < 1

# ---- descriptiva -------------------------------------------------------------------------------------------
dd <- function(v, nivel = NA, col = "est_sis", per = "conjunto") {
  x <- des[des$periodo == per & des$v == v & (if (all(is.na(nivel))) TRUE else des$nivel %in% nivel), ]
  stopifnot(nrow(x) >= 1); k <- if (x$tipo[1] == "cont") 1 else 100
  sum(x[[col]]) * k
}
dn <- function(g = c("sis", "ninguno"), per = "conjunto") bal[[paste0("n_", match.arg(g))]][bal$periodo == per]
bb <- function(col, per = "conjunto") bal[[col]][bal$periodo == per]

tabla_desc <- function(per = "conjunto", bloques = NULL, vars = NULL, tam = 8) {
  d <- des[des$periodo == per & (if (!is.null(vars)) des$v %in% vars else des$bloque %in% bloques), ]
  dec <- function(v) if (v %in% c("wealth")) 0 else 1
  fila <- function(x, lab, sang) {
    if (x$tipo == "cont") { k <- dec(x$v); a <- sprintf("%s (%s)", fd(x$est_ninguno, k), fd(x$sd_ninguno, k)); b <- sprintf("%s (%s)", fd(x$est_sis, k), fd(x$sd_sis, k))
      w <- sprintf("%s (%s)", fd(x$est_ninguno_pond, k), fd(x$sd_ninguno_pond, k))
    } else { a <- sprintf("%s (%s)", n0(x$n_ninguno), fd(100 * x$est_ninguno)); b <- sprintf("%s (%s)", n0(x$n_sis), fd(100 * x$est_sis)); w <- fd(100 * x$est_ninguno_pond) }
    data.frame(car = lab, a = a, b = b, w = w, s0 = menos(fd(x$smd_cruda, 2)), s1 = menos(fd(x$smd_pond, 2)), sang = sang, cab = FALSE)
  }
  out <- list()
  for (vv in unique(d$v)) {
    x <- d[d$v == vv, ]
    if (x$tipo[1] == "cont") out[[length(out) + 1]] <- fila(x, paste0(x$etiqueta, ", mean (SD)"), FALSE)
    else if (x$tipo[1] == "bin") out[[length(out) + 1]] <- fila(x, x$etiqueta, FALSE)
    else {
      out[[length(out) + 1]] <- data.frame(car = x$etiqueta[1], a = "", b = "", w = "", s0 = "", s1 = "", sang = FALSE, cab = TRUE)
      for (i in seq_len(nrow(x))) out[[length(out) + 1]] <- fila(x[i, ], x$nivel[i], TRUE)
    }
  }
  o <- do.call(rbind, out)
  flextable(o[, 1:6]) |>
    set_header_labels(car = "Characteristic", a = sprintf("Uninsured\n(n = %s)", n0(dn("ninguno", per))), b = sprintf("SIS only\n(n = %s)", n0(dn("sis", per))),
                      w = "Uninsured,\nweighted", s0 = "SMD\nbefore", s1 = "SMD\nafter") |>
    padding(i = which(o$sang), j = 1, padding.left = 14) |> bold(part = "header") |>
    align(j = 2:6, align = "center", part = "all") |> font(fontname = "Times New Roman", part = "all") |>
    fontsize(size = tam, part = "all") |> padding(padding.top = 1, padding.bottom = 1, part = "body") |> set_table_properties(layout = "autofit", width = 1)
}

# ---- tablas de efectos ---------------------------------------------------------------------------------------
ft <- function(d, tam = 8) flextable(d) |> bold(part = "header") |> font(fontname = "Times New Roman", part = "all") |>
  fontsize(size = tam, part = "all") |> padding(padding.top = 1, padding.bottom = 1, part = "body") |> set_table_properties(layout = "autofit", width = 1)

tabla_efectos <- function(esc = "final", outs = names(OUT), pers = c("conjunto", "p1", "p2", "p3")) {
  r <- list()
  for (o in outs) for (p in pers) {
    x <- ef(esc, p, o); d <- if (o %in% BIN) 2 else 1
    r[[length(r) + 1]] <- data.frame(Outcome = OUT[[o]], Period = PER[[p]], `With SIS` = ic0(x$con, d), `Without SIS (estimated)` = ic0(x$sin, d),
                                     `Difference (95% CI)` = ic0(x$dif, d), `Ratio (95% CI)` = ic0(x$rr, 2), `P value` = sub("p [=] |p ", "", pv(x$p_rr)), check.names = FALSE)
  }
  ft(do.call(rbind, r)) |> merge_v(j = "Outcome") |> valign(j = "Outcome", valign = "top") |> hline(i = seq(length(pers), length(r), length(pers)))
}

# razones por escenario (filas) y desenlace (columnas); esc: vector con nombre = etiqueta; outs: lista por escenario o vector comun
tabla_sens <- function(esc, pers = c("conjunto", "p1", "p2", "p3"), outs = c(gbs = "Individual spending", gbs_fam = "Household spending", gcs = "Catastrophic spending"), alias = NULL) {
  r <- list()
  for (e in names(esc)) for (p in pers) {
    fila <- data.frame(Analysis = esc[[e]], Period = PER[[p]], check.names = FALSE); hay <- FALSE
    for (o in names(outs)) {
      oo <- if (!is.null(alias[[e]]) && o %in% names(alias[[e]])) alias[[e]][[o]] else o
      m <- mod[mod$escenario == e & mod$periodo == p & mod$outcome == oo & mod$medida == "razon", ]
      fila[[outs[[o]]]] <- if (nrow(m) == 1) { hay <- TRUE; ic0(unlist(m[, c("estimate", "conf.low", "conf.high")]), 2) } else "–"
    }
    if (hay) { fila$n <- n0(max(mod$n[mod$escenario == e & mod$periodo == p])); r[[length(r) + 1]] <- fila }
  }
  o <- do.call(rbind, r)
  ft(o) |> merge_v(j = "Analysis") |> valign(j = "Analysis", valign = "top")
}
