# Builds the person-level analysis file from the public ENAHO microdata (INEI), 2007-2022.
#
# Input:  the INEI Stata zip files in <ENAHO_RAW>/<year>/<code>-ModuloXX.zip, modules 01 (dwelling), 02 (household
#         members), 03 (education), 04 (health), 05 (employment) and 34 (sumaria); config/conversion_factors_int2025.csv.
#         ENAHO_RAW defaults to Data/raw/enaho.
# Output: Data/analisis_final.rds (one row per person record) and outputs/analysis_file_diagnostics.txt.
#
# Record universe: persons in modules 02, 03, 04 and 05, joined by the person keys (year, month, cluster, dwelling,
# household, ubigeo, domain, stratum, person code); household variables from the sumaria are added by the household keys.
# Definitions:
#   sis          "Tiene SIS" = affiliated with SIS (p4195) and no other insurance (p4191-p4194, p4196-p4198);
#                "No tiene seguro" = no insurance (p4199 up to 2011; every p4191-p4198 answered "no" from 2012).
#   gbs          annual individual out-of-pocket health spending (module 04, items p41601-p41616): four-week items x 12,
#                three-month items x 4, twelve-month items x 1 (INEI convention). For the reduced telephone
#                questionnaire of 2020 the three aggregate amounts (p416h01, p416h06, p416h13) are annualized the same way.
#                Amounts in international dollars at 2025 prices (CPI deflation and private-consumption PPP, World Bank).
#   gbs_fam      sum of gbs over the members of the household.
#   gcs          catastrophic spending: gbs_fam >= 40% of non-food monetary household spending (gashog1d minus monetary
#                food spending: gru11hd + gru14hd + sg23 + sg25 + g05hd + g05hd1-g05hd6); non-positive denominator -> NA.
#   sdg10/sdg25  SDG indicator 3.8.2: gbs_fam >= 10% / 25% of total household spending (gashog2d).
#   empleo       INEI labor force indicator ocu500; estrato (area) urban = strata 1-5 of the sumaria.
#   etnicidad    mother tongue (p300a), with the Amazonian languages coded from 2020 grouped as "Otro origen nativo".
#   conglome6    six-digit cluster code (INEI routine), which links clusters across years.
suppressPackageStartupMessages({library(dplyr); library(haven); library(janitor)})
t0 <- Sys.time()
raiz <- Sys.getenv("ENAHO_RAW", "Data/raw/enaho"); stopifnot(dir.exists(raiz))
anios <- 2007:2022
salida <- "Data/analisis_final.rds"
dir.create("Data", showWarnings = FALSE); dir.create("outputs", showWarnings = FALSE)
sink_f <- file("outputs/analysis_file_diagnostics.txt", open = "wt", encoding = "UTF-8")
dg <- function(...) { cat(..., "\n"); cat(..., "\n", file = sink_f) }

K_hog <- c("a_no", "mes", "conglome", "vivienda", "hogar", "ubigeo", "dominio", "estrato")   # household keys
K_per <- c(K_hog, "codperso")                                                                # person keys
k5 <- c("a_no", "conglome", "vivienda", "hogar", "codperso"); k4 <- k5[1:4]                    # keys without month or geography
it <- sprintf("p416%02d", 1:16)

# ---- read selected columns of one .dta inside an INEI zip --------------------------------------------------------------
# zip::unzip is used because utils::unzip fails on file names with accents in some zip files.
leer <- function(anio, modulo, patron, vars) {
  zipf <- list.files(file.path(raiz, anio), pattern = paste0("-Modulo", modulo, "[.]zip$"), full.names = TRUE)
  if (length(zipf) != 1) stop("expected one zip of module ", modulo, " in ", file.path(raiz, anio))
  lst <- zip::zip_list(zipf)$filename
  obj <- lst[grepl(patron, basename(lst), ignore.case = TRUE, useBytes = TRUE)]
  if (length(obj) != 1) stop("expected one .dta matching ", patron, " in ", zipf)
  tmp <- tempfile("enaho_"); dir.create(tmp); on.exit(unlink(tmp, recursive = TRUE))
  zip::unzip(zipf, files = obj, exdir = tmp, junkpaths = TRUE)
  f <- list.files(tmp, full.names = TRUE)
  nm <- names(read_dta(f, n_max = 0)); cn <- make_clean_names(nm); cn[cn == "ano"] <- "a_no"
  usar <- cn %in% vars
  d <- zap_formats(read_dta(f, col_select = all_of(nm[usar]))); names(d) <- cn[usar]
  for (v in intersect(c("a_no", "mes", "conglome", "vivienda", "hogar", "ubigeo", "codperso"), names(d))) d[[v]] <- as.character(zap_labels(d[[v]]))
  for (v in setdiff(names(d), c("a_no", "mes", "conglome", "vivienda", "hogar", "ubigeo", "codperso")))
    d[[v]] <- if (is.numeric(d[[v]])) as.numeric(zap_labels(d[[v]])) else as.character(zap_labels(d[[v]]))
  d
}
na0 <- function(x) ifelse(is.na(x), 0, x)
es1 <- function(x) !is.na(x) & x == 1
recod <- function(x, etiquetas) etiquetas[match(x, seq_along(etiquetas))]
et_educ <- c("sin nivel", "educación inicial", "primaria incompleta", "primaria completa", "secundaria incompleta",
             "secundaria completa", "sup. no univ. incompleta", "sup. no univ. completa", "sup. univ. incompleta",
             "sup. univ. completa", "post-grado universitario")
et_civil <- c("conviviente", "casado (a)", "viudo (a)", "divorciado (a)", "separado (a)", "soltero (a)")

# ---- one survey year -------------------------------------------------------------------------------------------------
un_anio <- function(anio) {
  a <- as.character(anio)
  # module 04: insurance, chronic disease, disability and out-of-pocket spending
  m <- leer(anio, "04", "-400[.]dta$", c(K_per, "p401", sprintf("p419%d", 1:9), it, "p416h01", "p416h06", "p416h13",
                                         "tipocuestionario", paste0("p401h", 1:6)))
  for (v in setdiff(c(it, "p416h01", "p416h06", "p416h13", "tipocuestionario", "p4199"), names(m))) m[[v]] <- NA_real_
  otro <- es1(m$p4191) | es1(m$p4192) | es1(m$p4193) | es1(m$p4194) | es1(m$p4196) | es1(m$p4197) | es1(m$p4198)
  sin <- if (anio <= 2011) es1(m$p4199) else
    with(m, p4191 == 2 & p4192 == 2 & p4193 == 2 & p4194 == 2 & p4195 == 2 & p4196 == 2 & p4197 == 2 & p4198 == 2) %in% TRUE
  g4s <- rowSums(sapply(it[1:5], function(v) na0(m[[v]])))
  g3m <- rowSums(sapply(it[6:12], function(v) na0(m[[v]])))
  g12 <- rowSums(sapply(it[13:15], function(v) na0(m[[v]]))) + if (anio >= 2012) na0(m$p41616) else 0
  agr <- !is.na(m$p416h01) | !is.na(m$p416h06) | !is.na(m$p416h13)          # aggregate amounts of the reduced questionnaire
  stopifnot(!any(agr & (g4s + g3m + g12) > 0))                                # never recorded together with the 16 items
  red <- es1(m$tipocuestionario)
  dv <- paste0("p401h", 1:6)
  discap <- if (all(dv %in% names(m))) {
    x <- as.integer(Reduce(`|`, lapply(dv, function(v) m[[v]] == 1)))       # any permanent limitation
    ifelse(Reduce(`&`, lapply(dv, function(v) is.na(m[[v]]))), NA_integer_, x)
  } else NA_integer_
  m04_k <- m |> transmute(across(all_of(K_per)), enf_cro = if_else(p401 == 1, "Sí", "No"), .m04 = TRUE)
  m04_p <- m |> transmute(across(all_of(k5)),
    sis = case_when(p4195 == 1 & !otro ~ "Tiene SIS", p4195 == 1 & otro ~ NA_character_, sin ~ "No tiene seguro"),
    sis_y_otro = es1(p4195) & otro,
    g_anual = 12 * (g4s + na0(p416h01)) + 4 * (g3m + na0(p416h06)) + g12 + na0(p416h13),
    g_4s = 12 * (g4s + na0(p416h01)),
    g_s12 = 12 * g4s + 4 * (g3m - na0(p41612)) + g12,
    cuest = case_when(red & agr ~ "Reducido, montos agregados",
                      red & anio == 2020 & mes %in% c("03", "04", "05", "06", "07", "08") ~ "Reducido, montos agregados",
                      red ~ "Reducido, 16 ítems", TRUE ~ "Completo"),
    discap = discap)
  stopifnot(!anyDuplicated(m04_p[, k5]))
  hog_g <- m04_p |> group_by(across(all_of(k4))) |> summarise(fam_anual = sum(g_anual), fam_s12 = sum(g_s12), .groups = "drop")
  hog_m04 <- m |> distinct(across(all_of(K_hog))) |> mutate(.hog_m04 = TRUE)    # households present in module 04

  # module 02: age, sex, marital status, population expansion factor, household composition
  p <- leer(anio, "02", "-200[.]dta$", c(K_per, "p204", "p207", "p208a", "p209", "facpob07"))
  m02_k <- p |> transmute(across(all_of(K_per)), edad = p208a, sexo = if_else(p207 == 1, "hombre", "mujer"),
                          estado_civil = recod(p209, et_civil), factor = facpob07)
  comp <- p |> filter(es1(p204)) |> group_by(across(all_of(k4))) |>
    summarise(n_men5 = sum(p208a < 5, na.rm = TRUE), n_5a13 = sum(p208a >= 5 & p208a <= 13, na.rm = TRUE), .groups = "drop")

  # module 05: employment (INEI labor force indicator)
  e5 <- leer(anio, "05", "-500[.]dta$", c(K_per, "ocu500"))
  m05_k <- e5 |> select(all_of(K_per))
  m05_p <- e5 |> transmute(across(all_of(k5)), ocu500 = as.integer(ocu500))

  # module 03: education and mother tongue
  e3 <- leer(anio, "03", "-300[.]dta$", c(K_per, "p300a", "p301a"))
  m03_k <- e3 |> transmute(across(all_of(K_per)), educacion = recod(p301a, et_educ))
  m03_p <- e3 |> transmute(across(all_of(k5)), p300a)

  # module 01: dwelling
  h <- leer(anio, "01", "-100[.]dta$", c(k4, "p102", "p103", "p110", "p111", "p111a", "p1121", "nbi2"))
  des <- if (anio <= 2011) case_when(h$p111 %in% 1:2 ~ "Red pública", h$p111 %in% 3:4 ~ "Pozo o letrina", h$p111 %in% 5:6 ~ "Sin servicio u otro")
         else case_when(h$p111a %in% 1:2 ~ "Red pública", h$p111a %in% 3:5 ~ "Pozo o letrina", h$p111a %in% 6:9 ~ "Sin servicio u otro")
  viv <- h |> transmute(across(all_of(k4)),
    pared = case_when(p102 %in% 1:2 ~ "Ladrillo, cemento o sillar", p102 %in% 3:4 ~ "Adobe o tapia", p102 == 7 ~ "Madera", p102 %in% c(5, 6, 8, 9) ~ "Otro material"),
    piso = case_when(p103 == 6 ~ "Tierra", p103 == 5 ~ "Cemento", p103 == 4 ~ "Madera", p103 %in% c(1, 2, 3, 7) ~ "Acabado u otro"),
    agua = case_when(p110 == 1 ~ "Red pública en la vivienda", p110 %in% 2:3 ~ "Red pública fuera o pilón", p110 %in% 4:8 ~ "Otra fuente"),
    desague = des, electricidad = case_when(p1121 == 1 ~ "Sí", p1121 == 0 ~ "No"),
    hacinamiento = case_when(nbi2 == 1 ~ "Sí", nbi2 == 0 ~ "No")) |>
    filter(!is.na(pared) | !is.na(agua))
  stopifnot(!anyDuplicated(viv[, k4]))

  # module 34 (sumaria): household size, income, poverty, spending and stratum
  s <- leer(anio, "34", "^sumaria-[0-9]{4}[.]dta$", c(K_hog, "mieperho", "inghog1d", "pobreza", "gashog1d", "gashog2d",
                                                      "gru11hd", "gru14hd", "sg23", "sg25", paste0("g05hd", c("", 1:6))))
  sum_k <- s |> transmute(across(all_of(K_hog)), n_miembros = mieperho, ingreso = inghog1d,
                          pobreza = case_when(pobreza == 1 ~ "pobre extremo", pobreza == 2 ~ "pobre no extremo", pobreza == 3 ~ "no pobre"))
  alim <- Reduce(`+`, lapply(c("gru11hd", "gru14hd", "sg23", "sg25", paste0("g05hd", c("", 1:6))), function(v) na0(s[[v]])))
  sum_h <- s |> transmute(across(all_of(k4)), gasto_total = gashog2d, gasto_no_alim = gashog1d - alim, estrato_num = as.integer(estrato))
  stopifnot(!anyDuplicated(sum_h[, k4]))
  rm(m, p, e5, e3, h, s); invisible(gc(verbose = FALSE))
  list(m04_k = m04_k, m02_k = m02_k, m05_k = m05_k, m03_k = m03_k, sum_k = sum_k, hog_m04 = hog_m04,
       m04_p = m04_p, m05_p = m05_p, m03_p = m03_p, hog_g = hog_g, comp = comp, viv = viv, sum_h = sum_h)
}

L <- list()
for (a in anios) { cat(a, ""); L[[as.character(a)]] <- un_anio(a) }; cat("\n")
ap <- function(n) bind_rows(lapply(L, `[[`, n))
B <- setNames(lapply(names(L[[1]]), ap), names(L[[1]])); rm(L); invisible(gc(verbose = FALSE))

# Dwelling walls and floor are recorded only for the main household (11); secondary households of the same dwelling take
# the value of their dwelling.
vd <- B$viv |> filter(!is.na(pared)) |> group_by(a_no, conglome, vivienda) |> summarise(pared_v = first(pared), piso_v = first(piso), .groups = "drop")
n_sec <- sum(is.na(B$viv$pared))
B$viv <- B$viv |> left_join(vd, by = c("a_no", "conglome", "vivienda")) |>
  mutate(pared = coalesce(pared, pared_v), piso = coalesce(piso, piso_v)) |> select(-pared_v, -piso_v)

# ---- record universe and joins ----------------------------------------------------------------------------------------
d <- B$m04_k |>
  full_join(B$m02_k, by = K_per) |> full_join(B$m05_k, by = K_per) |> full_join(B$m03_k, by = K_per) |>
  left_join(B$sum_k, by = K_hog, relationship = "many-to-one") |>
  left_join(B$hog_m04, by = K_hog, relationship = "many-to-one")
n0 <- nrow(d)
d <- d |>
  left_join(B$m04_p, by = k5, relationship = "many-to-one") |> left_join(B$m05_p, by = k5, relationship = "many-to-one") |>
  left_join(B$m03_p, by = k5, relationship = "many-to-one") |> left_join(B$hog_g, by = k4, relationship = "many-to-one") |>
  left_join(B$comp, by = k4, relationship = "many-to-one") |> left_join(B$viv, by = k4, relationship = "many-to-one") |>
  left_join(B$sum_h, by = k4, relationship = "many-to-one")
stopifnot(nrow(d) == n0)
rm(B); invisible(gc(verbose = FALSE))

# Some 2007 persons appear twice because month or ubigeo differ between modules; only the record that comes from
# module 04 carries insurance and spending.
con <- d$.m04 %in% TRUE
dg("Person records:", nrow(d), "; records without module 04:", sum(!con), "; of them with a module 04 match by person:", sum(!con & !is.na(d$sis)))
d$sis[!con] <- NA_character_; d$sis_y_otro[!con] <- FALSE
for (v in c("g_anual", "g_4s", "g_s12")) d[[v]][!con] <- NA_real_
hog_con <- d$.hog_m04 %in% TRUE                                    # household spending only if the household is in module 04
d$fam_anual[!hog_con] <- NA_real_; d$fam_s12[!hog_con] <- NA_real_

fx <- read.csv("config/conversion_factors_int2025.csv", colClasses = c(a_no = "character"))
f <- fx$factor_int_2025[match(d$a_no, fx$a_no)]; stopifnot(!anyNA(f))

# department names: INEI table of districts inside the 2022 module 04 zip; ubigeos 160109 and 120699 are not in the table
# and take the department of their two-digit prefix (Loreto and Junin).
ubi <- leer(2022, "04", "^tabla-ubigeo-1874-distritos[.]dta$", c("ubigeo", "departamento"))
ubi$departamento <- as.character(ubi$departamento); stopifnot(!anyDuplicated(ubi$ubigeo))
dep <- ubi$departamento[match(d$ubigeo, ubi$ubigeo)]; pre <- substr(d$ubigeo, 1, 2)
stopifnot(all(tapply(dep[!is.na(dep)], pre[!is.na(dep)], function(z) length(unique(z))) == 1))
mapa <- tapply(dep[!is.na(dep)], pre[!is.na(dep)], function(z) z[1])
n_dep <- sum(is.na(dep)); dep <- ifelse(is.na(dep), unname(mapa[pre]), dep); stopifnot(!anyNA(dep))

cap <- function(x, k, lab = paste0(k, " o más")) factor(ifelse(x >= k, lab, as.character(x)), levels = c(as.character(0:(k - 1)), lab))
den <- ifelse(d$gasto_no_alim > 0, d$gasto_no_alim, NA_real_)
et <- case_when(d$p300a %in% 1:2 ~ "Quechua/Aymara", d$p300a %in% c(3, 10:15) ~ "Otro origen nativo", d$p300a == 4 ~ "Castellano",
                d$p300a %in% 5:7 ~ "Extranjero", d$p300a %in% 8:9 ~ "No escucha o no habla, o lengua de señas")
area <- case_when(d$estrato_num %in% 1:5 ~ "Urbano", d$estrato_num %in% 6:8 ~ "Rural",
                  d$estrato %in% 1:5 ~ "Urbano", d$estrato %in% 6:8 ~ "Rural")   # without sumaria stratum: stratum of the record

out <- data.frame(
  a_no = d$a_no, mes = d$mes, conglome = d$conglome, vivienda = d$vivienda, hogar = d$hogar, ubigeo = d$ubigeo,
  dominio = d$dominio, estrato = area, codperso = d$codperso,
  sis = factor(d$sis, levels = c("No tiene seguro", "Tiene SIS")), sis_y_otro = d$sis_y_otro,
  enf_cro = d$enf_cro, edad = d$edad, sexo = factor(d$sexo, levels = c("hombre", "mujer")), estado_civil = d$estado_civil,
  factor = d$factor,
  empleo = factor(case_when(d$ocu500 == 1 ~ "Ocupado", d$ocu500 %in% 2:3 ~ "Desocupado", d$ocu500 == 4 ~ "No PEA"),
                  levels = c("Ocupado", "Desocupado", "No PEA")),
  educacion = factor(d$educacion, levels = sort(et_educ, method = "radix")),
  etnicidad = factor(et, levels = c("Castellano", "Quechua/Aymara", "Otro origen nativo", "Extranjero", "No escucha o no habla, o lengua de señas")),
  n_miembros = d$n_miembros, ingreso_fam = d$ingreso * f, pobreza = d$pobreza, departamento = dep,
  discap = d$discap, mujer_14_49 = as.integer(d$sexo == "mujer" & d$edad >= 14 & d$edad <= 49),
  cuest = factor(ifelse(is.na(d$cuest), "Completo", d$cuest), levels = c("Completo", "Reducido, montos agregados", "Reducido, 16 ítems")),
  gbs = d$g_anual * f, gbs_4s = d$g_4s * f, gbs_s12 = d$g_s12 * f,
  gbs_fam = d$fam_anual * f, gbs_fam_s12 = d$fam_s12 * f,
  gasto_no_alimentos_fam = d$gasto_no_alim, gasto_total_fam = d$gasto_total,
  conglome6 = sprintf("%06d", as.integer(d$conglome)),
  n_miembros_c = droplevels(cap(pmax(d$n_miembros, 1), 8)), n_men5 = cap(d$n_men5, 2), n_5a13 = cap(d$n_5a13, 3),
  pared = factor(d$pared, levels = c("Ladrillo, cemento o sillar", "Adobe o tapia", "Madera", "Otro material")),
  piso = factor(d$piso, levels = c("Acabado u otro", "Cemento", "Madera", "Tierra")),
  agua = factor(d$agua, levels = c("Red pública en la vivienda", "Red pública fuera o pilón", "Otra fuente")),
  desague = factor(d$desague, levels = c("Red pública", "Pozo o letrina", "Sin servicio u otro")),
  electricidad = factor(d$electricidad, levels = c("Sí", "No")), hacinamiento = factor(d$hacinamiento, levels = c("No", "Sí")),
  stringsAsFactors = FALSE)
out$gbs_pos <- as.numeric(out$gbs > 0)
out$gcs <- as.numeric(d$fam_anual / den >= 0.40)
out$sdg10 <- as.numeric(d$fam_anual / d$gasto_total >= 0.10)
out$sdg25 <- as.numeric(d$fam_anual / d$gasto_total >= 0.25)
out$crit_elig <- factor(as.integer(!is.na(out$sis) & !is.na(out$etnicidad)), levels = c(0, 1))
stopifnot(!anyNA(out$conglome6))
saveRDS(out, salida)

# ---- diagnostics ------------------------------------------------------------------------------------------------------
e14 <- !is.na(out$edad) & out$edad >= 14
x <- out[e14 & out$crit_elig == "1", ]
dg("\nRows:", nrow(out), " columns:", ncol(out))
dg("Persons aged 14+ with SIS and another insurance (not eligible):", sum(out$sis_y_otro & e14, na.rm = TRUE))
dg("Records with area taken from the stratum of the record (no sumaria stratum):", sum(is.na(d$estrato_num) & !is.na(area)))
dg("Department assigned from the ubigeo prefix:", n_dep, "records")
dg("Secondary households without walls and floor:", n_sec, "; filled with the value of their dwelling:", n_sec - sum(is.na(out$pared) & !is.na(out$agua)))
dg("\nType of questionnaire (14+, eligible) by year, 2019-2022:")
capture.output(print(table(anio = x$a_no, x$cuest)[c("2019", "2020", "2021", "2022"), ]), file = sink_f)
dg("\nCatastrophic spending and SDG 3.8.2 (14+, eligible, unweighted), % by year:")
capture.output(print(x |> group_by(anio = a_no) |> summarise(gcs = round(100 * mean(gcs, na.rm = TRUE), 2),
  sdg10 = round(100 * mean(sdg10, na.rm = TRUE), 2), sdg25 = round(100 * mean(sdg25, na.rm = TRUE), 2),
  den_no_pos = sum(!is.na(gasto_no_alimentos_fam) & gasto_no_alimentos_fam <= 0), .groups = "drop") |> as.data.frame()), file = sink_f)
dg("\nMissing values in household and dwelling covariates (14+, eligible):")
for (v in c("n_miembros_c", "n_men5", "n_5a13", "pared", "piso", "agua", "desague", "electricidad", "hacinamiento"))
  dg(sprintf("  %-14s %d (%.2f %%)", v, sum(is.na(x[[v]])), 100 * mean(is.na(x[[v]]))))
dg("\nClusters: year-cluster pairs", nrow(distinct(x, a_no, conglome)), "; distinct six-digit codes", n_distinct(x$conglome6))
close(sink_f)
cat(sprintf("Written %s: %d rows x %d columns (%.1f min)\n", salida, nrow(out), ncol(out), as.numeric(difftime(Sys.time(), t0, units = "mins"))))
