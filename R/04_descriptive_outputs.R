# Descriptive and balance outputs of the main analysis, for the manuscript and the supplement.
# Reads Data/analisis_final.rds and re-estimates the propensity score of the main analysis (same formula as scenario
# "final" of R/02_models.R) in each period.
#   outputs/tables/descriptiva.csv        one row per variable and category, by period: uninsured, SIS, uninsured weighted,
#                                         standardized difference before and after weighting (denominator: affiliates)
#   outputs/tables/balance_resumen.csv    balance, weights, effective sample size and common support, by period
#   outputs/tables/faltantes.csv          outcomes that cannot be computed in the analytic sample
#   outputs/tables/gasto_distribucion.csv percentiles of spending by group (pooled period)
#   outputs/figures/love_plot.{pdf,png,tiff}      largest standardized difference by covariate, four periods
#   outputs/figures/soporte_comun.{pdf,png,tiff}  propensity score distribution by group, unweighted and weighted
# Usage: Rscript R/04_descriptive_outputs.R (needs outputs/tables/flujograma_conteos.csv from R/03_flow_diagram.R)
suppressPackageStartupMessages({library(cobalt); library(ggplot2)})
source("R/02_models.R", encoding = "UTF-8")
dir.create("outputs/tables", showWarnings = FALSE, recursive = TRUE); dir.create("outputs/figures", showWarnings = FALSE, recursive = TRUE)

# ---- etiquetas en ingles ----------------------------------------------------------------------------------
u <- enc2utf8
NIV <- list(
  sex = c("hombre" = "Male", "mujer" = "Female"),
  educ = c("sin nivel" = "No schooling", "educación inicial" = "Preschool", "primaria incompleta" = "Incomplete primary",
           "primaria completa" = "Complete primary", "secundaria incompleta" = "Incomplete secondary",
           "secundaria completa" = "Complete secondary", "sup. no univ. incompleta" = "Incomplete non-university higher",
           "sup. no univ. completa" = "Complete non-university higher", "sup. univ. incompleta" = "Incomplete university",
           "sup. univ. completa" = "Complete university", "post-grado universitario" = "Postgraduate"),
  etnia = c("Castellano" = "Spanish", "Quechua/Aymara" = "Quechua or Aymara", "Otro origen nativo" = "Other indigenous language",
            "Extranjero" = "Foreign language", "No escucha o no habla, o lengua de señas" = "Sign language or no spoken language"),
  ocup = c("Ocupado" = "Employed", "Desocupado" = "Unemployed", "No PEA" = "Not in the labor force"),
  marital = c("soltero (a)" = "Single", "conviviente" = "Cohabiting", "casado (a)" = "Married", "separado (a)" = "Separated",
              "divorciado (a)" = "Divorced", "viudo (a)" = "Widowed"),
  comorb = c("0" = "No", "1" = "Yes"),
  rique = c("pobre extremo" = "Extremely poor", "pobre no extremo" = "Poor, not extremely", "no pobre" = "Not poor"),
  area = c("Urbano" = "Urban", "Rural" = "Rural"),
  estrato = c("1" = "Northern coast", "2" = "Central coast", "3" = "Southern coast", "4" = "Northern highlands",
              "5" = "Central highlands", "6" = "Southern highlands", "7" = "Rainforest", "8" = "Metropolitan Lima"),
  n_miembros_c = c("1" = "1", "2" = "2", "3" = "3", "4" = "4", "5" = "5", "6" = "6", "7" = "7", "8 o más" = "8 or more"),
  n_men5 = c("0" = "0", "1" = "1", "2 o más" = "2 or more"),
  n_5a13 = c("0" = "0", "1" = "1", "2" = "2", "3 o más" = "3 or more"),
  pared = c("Ladrillo, cemento o sillar" = "Brick, cement block or stone", "Adobe o tapia" = "Adobe or rammed earth",
            "Madera" = "Wood", "Otro material" = "Other material"),
  piso = c("Acabado u otro" = "Finished floor or other", "Cemento" = "Cement", "Madera" = "Wood", "Tierra" = "Earth"),
  agua = c("Red pública en la vivienda" = "Public network inside the dwelling",
           "Red pública fuera o pilón" = "Public network outside the dwelling or standpipe", "Otra fuente" = "Other source"),
  desague = c("Red pública" = "Public sewer", "Pozo o letrina" = "Septic tank, pit or latrine", "Sin servicio u otro" = "None or other"),
  electricidad = c("No" = "No", "Sí" = "Yes"),
  hacinamiento = c("No" = "No", "Sí" = "Yes"),
  cuest = c("Completo" = "Full questionnaire", "Reducido, montos agregados" = "Reduced questionnaire, aggregate amounts",
            "Reducido, 16 ítems" = "Reduced questionnaire, itemized amounts"),
  region = c("AMAZONAS" = "Amazonas", "ANCASH" = "Áncash", "APURIMAC" = "Apurímac", "AREQUIPA" = "Arequipa", "AYACUCHO" = "Ayacucho",
             "CAJAMARCA" = "Cajamarca", "CALLAO" = "Callao", "CUSCO" = "Cusco", "HUANCAVELICA" = "Huancavelica", "HUANUCO" = "Huánuco",
             "ICA" = "Ica", "JUNIN" = "Junín", "LA LIBERTAD" = "La Libertad", "LAMBAYEQUE" = "Lambayeque", "LIMA" = "Lima",
             "LORETO" = "Loreto", "MADRE DE DIOS" = "Madre de Dios", "MOQUEGUA" = "Moquegua", "PASCO" = "Pasco", "PIURA" = "Piura",
             "PUNO" = "Puno", "SAN MARTIN" = "San Martín", "TACNA" = "Tacna", "TUMBES" = "Tumbes", "UCAYALI" = "Ucayali"))
NIV <- lapply(NIV, function(x) setNames(u(unname(x)), u(names(x))))
# variable, etiqueta, tipo (cont, cat, bin: se muestra solo la categoria indicada), si entra al puntaje, bloque de la tabla
VARS <- tibble::tribble(
  ~v, ~etiqueta, ~tipo, ~mostrar, ~en_ps, ~bloque,
  "edad", "Age, years", "cont", NA, TRUE, "persona",
  "sex", "Female", "bin", "Female", TRUE, "persona",
  "marital", "Marital status", "cat", NA, TRUE, "persona",
  "educ", "Highest educational level", "cat", NA, TRUE, "persona",
  "etnia", "Mother tongue", "cat", NA, TRUE, "persona",
  "ocup", "Employment status", "cat", NA, TRUE, "persona",
  "comorb", "Chronic disease", "bin", "Yes", TRUE, "persona",
  "wealth", "Annual household income, Int$", "cont", NA, TRUE, "hogar",
  "rique", "Poverty status", "cat", NA, FALSE, "hogar",
  "n_miembros_c", "Household members", "cat", NA, TRUE, "hogar",
  "n_men5", "Household members younger than 5 years", "cat", NA, TRUE, "hogar",
  "n_5a13", "Household members aged 5-13 years", "cat", NA, TRUE, "hogar",
  "pared", "Main material of the walls", "cat", NA, TRUE, "vivienda",
  "piso", "Main material of the floor", "cat", NA, TRUE, "vivienda",
  "agua", "Water supply", "cat", NA, TRUE, "vivienda",
  "desague", "Sanitation", "cat", NA, TRUE, "vivienda",
  "electricidad", "Electricity", "bin", "Yes", TRUE, "vivienda",
  "hacinamiento", "Overcrowding", "bin", "Yes", TRUE, "vivienda",
  "area", "Rural area", "bin", "Rural", TRUE, "lugar",
  "estrato", "Geographic domain", "cat", NA, TRUE, "lugar",
  "region", "Department", "cat", NA, TRUE, "lugar",
  "year", "Survey year", "cat", NA, TRUE, "encuesta",
  "cuest", "Questionnaire", "cat", NA, TRUE, "encuesta",
  "gbs", "Individual out-of-pocket spending, Int$ per year", "cont", NA, FALSE, "desenlace",
  "gbs_pos", "Any individual out-of-pocket spending", "bin", "Yes", FALSE, "desenlace",
  "gbs_4s", "Individual spending on items with four-week recall, Int$ per year", "cont", NA, FALSE, "desenlace",
  "gbs_fam", "Household out-of-pocket spending, Int$ per year", "cont", NA, FALSE, "desenlace",
  "gcs", "Catastrophic spending (40% of non-food spending)", "bin", "Yes", FALSE, "desenlace",
  "sdg10", "Household spending above 10% of total spending", "bin", "Yes", FALSE, "desenlace",
  "sdg25", "Household spending above 25% of total spending", "bin", "Yes", FALSE, "desenlace")

# ---- muestra analitica (la misma del escenario final) ------------------------------------------------------
datos <- preparar(BF) |> filter(crit_elig == 1, crit_nomiss == 1) |> drop_na(all_of(PRINC)) |> as.data.frame()
flu <- read.csv("outputs/tables/flujograma_conteos.csv")
stopifnot(nrow(datos) == flu$n_final[flu$periodo == "2007-2022"])
datos$year <- as.character(datos$year)
for (v in names(NIV)) {                         # categorias en ingles y en orden
  x <- u(as.character(datos[[v]])); stopifnot(all(is.na(x) | x %in% names(NIV[[v]])))
  datos[[paste0(v, "_en")]] <- factor(unname(NIV[[v]][x]), levels = unname(NIV[[v]]))
}
for (y in c("gbs_pos", "gcs", "sdg10", "sdg25")) datos[[paste0(y, "_en")]] <- factor(ifelse(datos[[y]] == 1, "Yes", "No"), c("No", "Yes"))
datos$year_en <- factor(datos$year)

wm <- function(x, w) sum(x * w) / sum(w)
wsd <- function(x, w) sqrt(sum(w * (x - wm(x, w))^2) / sum(w))
wq <- function(x, w, p) as.numeric(Hmisc::wtd.quantile(x, weights = w, probs = p, normwt = TRUE))
describir <- function(d, wps, per) {
  tr <- d$seguro_tto == "Solo Seguro SIS"; sw <- d$wgn_fin; aw <- sw * wps
  una <- function(x, tipo) {                    # x numerico (continuo o indicador 0/1)
    ok <- !is.na(x); a <- tr & ok; b <- !tr & ok
    m1 <- wm(x[a], sw[a]); m0 <- wm(x[b], sw[b]); m0w <- wm(x[b], aw[b])
    s1 <- wsd(x[a], sw[a]); den <- if (tipo == "cont") s1 else sqrt(m1 * (1 - m1))
    q <- if (tipo == "cont") c(wq(x[b], sw[b], c(.25, .5, .75)), wq(x[a], sw[a], c(.25, .5, .75)), wq(x[b], aw[b], c(.25, .5, .75))) else rep(NA_real_, 9)
    data.frame(n_ninguno = if (tipo == "cont") sum(b) else sum(x[b]), n_sis = if (tipo == "cont") sum(a) else sum(x[a]),
               est_ninguno = m0, sd_ninguno = wsd(x[b], sw[b]), est_sis = m1, sd_sis = s1, est_ninguno_pond = m0w, sd_ninguno_pond = wsd(x[b], aw[b]),
               q25_ninguno = q[1], q50_ninguno = q[2], q75_ninguno = q[3], q25_sis = q[4], q50_sis = q[5], q75_sis = q[6],
               q25_ninguno_pond = q[7], q50_ninguno_pond = q[8], q75_ninguno_pond = q[9],
               smd_cruda = (m1 - m0) / den, smd_pond = (m1 - m0w) / den, n_faltante = sum(!ok))
  }
  out <- list()
  for (i in seq_len(nrow(VARS))) {
    v <- VARS$v[i]; tipo <- VARS$tipo[i]
    if (tipo == "cont") out[[length(out) + 1]] <- cbind(VARS[i, ], nivel = NA_character_, una(d[[v]], "cont"))
    else {
      x <- droplevels(d[[paste0(v, "_en")]]); if (nlevels(x) < 2 && v == "cuest") next
      for (l in (if (tipo == "bin") VARS$mostrar[i] else levels(x)))
        out[[length(out) + 1]] <- cbind(VARS[i, ], nivel = l, una(as.numeric(x == l), "cat"))
    }
  }
  cbind(periodo = per, do.call(rbind, out))
}

# ---- puntaje, descriptiva y balance por periodo ------------------------------------------------------------
ess <- function(x) sum(x)^2 / sum(x^2)
des <- list(); bal <- list(); psd <- list()
for (p in names(P)) {
  d <- droplevels(datos[datos$year %in% as.character(P[[p]]), ])
  extra <- c(PRINC, if (nlevels(droplevels(d$cuest)) > 1) "cuest")
  w <- weightit(f_ps(extra), data = d, method = "glm", link = "logit", estimand = "ATT", s.weights = "wgn_fin")
  tr <- d$seguro_tto == "Solo Seguro SIS"; pw <- w$weights * d$wgn_fin
  des[[p]] <- describir(d, w$weights, p)
  bt <- bal.tab(w, stats = c("m", "ks"), s.d.denom = "treated", un = TRUE, binary = "std", continuous = "std")$Balance
  bt <- bt[bt$Type != "Distance", ]
  dd <- des[[p]]; cov <- dd[dd$en_ps, ]; pob <- dd[dd$v == "rique", ]
  bal[[p]] <- data.frame(periodo = p, n = nrow(d), n_sis = sum(tr), n_ninguno = sum(!tr),
    pct_sis_pond = 100 * sum(d$wgn_fin[tr]) / sum(d$wgn_fin), n_cov_ps = nrow(bt),
    max_smd_sin_ponderar = max(abs(bt$Diff.Un), na.rm = TRUE), max_smd_ponderado = max(abs(bt$Diff.Adj), na.rm = TRUE),
    n_vars_smd_mayor_005 = sum(abs(bt$Diff.Adj) > 0.05, na.rm = TRUE), n_vars_smd_mayor_010 = sum(abs(bt$Diff.Adj) > 0.10, na.rm = TRUE),
    ks_edad_cruda = bt["edad", "KS.Un"], ks_edad_pond = bt["edad", "KS.Adj"], ks_ingreso_cruda = bt["wealth", "KS.Un"], ks_ingreso_pond = bt["wealth", "KS.Adj"],
    max_smd_pobreza_cruda = max(abs(pob$smd_cruda)), max_smd_pobreza_pond = max(abs(pob$smd_pond)),
    ess_sis = ess(d$wgn_fin[tr]), ess_ninguno_sin_ps = ess(d$wgn_fin[!tr]), ess_ninguno = ess(pw[!tr]),
    peso_ps_media = mean(w$weights[!tr]), peso_ps_p99 = unname(quantile(w$weights[!tr], 0.99)), peso_max_control = max(w$weights[!tr]),
    ps_min_sis = min(w$ps[tr]), ps_max_sis = max(w$ps[tr]), ps_min_ninguno = min(w$ps[!tr]), ps_max_ninguno = max(w$ps[!tr]),
    pct_sis_ps_sobre_max_ninguno = 100 * mean(w$ps[tr] > max(w$ps[!tr])),
    # comprobacion: las diferencias calculadas aqui coinciden con las de cobalt
    dif_max_con_cobalt = abs(max(abs(cov$smd_pond)) - max(abs(bt$Diff.Adj), na.rm = TRUE)))
  # histograma del puntaje (anchura 0.025): proporcion dentro de cada grupo, sin ponderar (solo factor de expansion) y ponderado
  corte <- cut(w$ps, seq(0, 1, 0.025), include.lowest = TRUE, labels = FALSE)
  h <- function(peso, muestra) aggregate(pe ~ corte + grupo, data.frame(pe = peso, corte, grupo = ifelse(tr, "SIS affiliates", "Uninsured")), sum) |>
    transform(prop = ave(pe, grupo, FUN = function(z) z / sum(z)), muestra = muestra)
  psd[[p]] <- cbind(periodo = p, rbind(h(d$wgn_fin, "Survey weights only"), h(pw, "After propensity score weighting")))
  message(p, " listo: ", nrow(d), " personas; max |SMD| ", round(bal[[p]]$max_smd_ponderado, 3))
}
des <- do.call(rbind, des); bal <- do.call(rbind, bal); psd <- do.call(rbind, psd)
stopifnot(all(bal$dif_max_con_cobalt < 0.005))
write.csv(des, "outputs/tables/descriptiva.csv", row.names = FALSE, fileEncoding = "UTF-8")
write.csv(bal, "outputs/tables/balance_resumen.csv", row.names = FALSE)
write.csv(data.frame(n_analitica = nrow(datos), gcs_na = sum(is.na(datos$gcs)), sdg_na = sum(is.na(datos$sdg10)),
                     gbs_na = sum(is.na(datos$gbs)), gbs_fam_na = sum(is.na(datos$gbs_fam)),
                     n_reducido_agregado = sum(datos$cuest == "Reducido, montos agregados"), n_reducido_items = sum(datos$cuest == u("Reducido, 16 ítems")),
                     n_hogares = dplyr::n_distinct(datos$hogar_id), n_conglomerados = dplyr::n_distinct(datos$cong6),
                     n_hogares_mixtos = sum(tapply(datos$seguro_tto, datos$hogar_id, function(z) length(unique(z)) > 1)),
                     n_personas_hogares_mixtos = sum(ave(as.integer(factor(datos$seguro_tto)), datos$hogar_id, FUN = function(z) length(unique(z))) > 1)),
          "outputs/tables/faltantes.csv", row.names = FALSE)
pr <- c(.5, .75, .9, .95, .99)
dist <- do.call(rbind, lapply(c("gbs", "gbs_fam"), function(y) do.call(rbind, lapply(c("Ningún seguro", "Solo Seguro SIS"), function(g) {
  s <- datos$seguro_tto == u(g); data.frame(desenlace = y, grupo = g, pct_cero = 100 * wm(datos[[y]][s] == 0, datos$wgn_fin[s]),
                                           t(setNames(wq(datos[[y]][s], datos$wgn_fin[s], pr), paste0("p", 100 * pr))))
}))))
write.csv(dist, "outputs/tables/gasto_distribucion.csv", row.names = FALSE, fileEncoding = "UTF-8")
print(bal); message("tablas listas")

# ---- figuras (SSM - Population Health / Elsevier): Arial, texto >= 7 pt, negro, sin color, vector + TIFF ------
FUENTE <- "Arial"; TAM <- 7
tema_fig <- theme_classic(base_family = FUENTE, base_size = TAM) +
  theme(text = element_text(colour = "black"), axis.text = element_text(colour = "black", size = TAM),
        axis.line = element_line(linewidth = 0.25), axis.ticks = element_line(linewidth = 0.25),
        legend.position = "top", legend.title = element_blank(), legend.text = element_text(size = TAM),
        strip.background = element_blank(), strip.text = element_text(size = TAM, face = "bold", colour = "black"))
guardar <- function(g, base, ancho, alto) {
  ggsave(paste0(base, ".pdf"), g, width = ancho, height = alto, units = "mm", device = cairo_pdf)
  ggsave(paste0(base, ".png"), g, width = ancho, height = alto, units = "mm", dpi = 600, device = ragg::agg_png, bg = "white")
  ggsave(paste0(base, ".tiff"), g, width = ancho, height = alto, units = "mm", dpi = 1000, device = ragg::agg_tiff, bg = "white", compression = "lzw")
}
lab_p <- c(conjunto = "2007-2022 (pooled)", p1 = "2007-2011", p2 = "2012-2019", p3 = "2020-2022")

# love plot: mayor diferencia estandarizada absoluta entre las categorias de cada covariable, antes y despues de ponderar
nom <- c(edad = "Age", sex = "Sex", marital = "Marital status", educ = "Educational level", etnia = "Mother tongue", ocup = "Employment status",
         comorb = "Chronic disease", wealth = "Household income", rique = "Poverty status (not in the model)", n_miembros_c = "Household members",
         n_men5 = "Members younger than 5 years", n_5a13 = "Members aged 5-13 years", pared = "Wall material", piso = "Floor material",
         agua = "Water supply", desague = "Sanitation", electricidad = "Electricity", hacinamiento = "Overcrowding", area = "Rural area",
         estrato = "Geographic domain", region = "Department", year = "Survey year", cuest = "Questionnaire")
lp <- des[des$bloque != "desenlace", ] |>
  dplyr::group_by(periodo, v) |> dplyr::summarise(Unweighted = max(abs(smd_cruda)), Weighted = max(abs(smd_pond)), .groups = "drop") |>
  dplyr::mutate(var = nom[v], per = factor(lab_p[periodo], lab_p))
orden <- lp |> dplyr::filter(periodo == "conjunto") |> dplyr::arrange(Unweighted) |> dplyr::pull(var)
lp <- lp |> dplyr::mutate(var = factor(var, orden)) |> tidyr::pivot_longer(c(Unweighted, Weighted), names_to = "muestra", values_to = "smd")
g <- ggplot(lp, aes(x = smd, y = var, shape = muestra)) +
  geom_vline(xintercept = 0.1, linetype = "dashed", linewidth = 0.25) +
  geom_point(size = 1.3, stroke = 0.4, colour = "black") + facet_wrap(~per, nrow = 1) +
  scale_shape_manual(values = c(Unweighted = 1, Weighted = 16),
                     labels = c(Unweighted = "Survey weights only", Weighted = "Survey and propensity score weights")) +
  scale_x_continuous(breaks = seq(0, 1, 0.2), expand = expansion(mult = c(0.03, 0.08))) +
  labs(x = "Largest absolute standardized mean difference", y = NULL) + tema_fig +
  theme(panel.spacing.x = unit(4, "mm"), panel.grid.major.y = element_line(linewidth = 0.15, colour = "grey85"), axis.line.y = element_blank(), axis.ticks.y = element_blank())
guardar(g, "outputs/figures/love_plot", 190, 95)

# soporte comun: histogramas espejo del puntaje (afiliados arriba, sin seguro abajo)
psd <- psd |> dplyr::mutate(x = (corte - 0.5) * 0.025, y = ifelse(grupo == "SIS affiliates", prop, -prop), per = factor(lab_p[periodo], lab_p),
                            muestra = factor(muestra, c("Survey weights only", "After propensity score weighting")))
g <- ggplot(psd, aes(x = x, y = y, fill = grupo)) + geom_col(width = 0.025, colour = "black", linewidth = 0.1) +
  geom_hline(yintercept = 0, linewidth = 0.25) + facet_grid(per ~ muestra) +
  scale_fill_manual(values = c("SIS affiliates" = "grey70", "Uninsured" = "grey20")) +
  scale_y_continuous(labels = function(z) formatC(abs(z), format = "f", digits = 2)) +
  labs(x = "Propensity score", y = "Proportion of the group") + tema_fig
guardar(g, "outputs/figures/soporte_comun", 160, 180)
message("figuras listas")
