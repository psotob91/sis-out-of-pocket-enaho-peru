# Participant flow diagram (Figure 1). Applies the selection of the main analysis (scenario "final" of R/02_models.R)
# in the order a reader follows:
#   1. records with design variables (cluster, geographic domain and expansion factor);
#   2. persons aged 14 years or older (the employment module applies only to them);
#   3. affiliated only with SIS or uninsured (excluded: no health module, other or unknown insurance, SIS with other insurance);
#   4. no missing values in the propensity score covariates.
# The order of the exclusions does not change the final sample; the sums are checked with stopifnot.
# Input: Data/analisis_final.rds. Output: outputs/tables/flujograma_conteos.csv, outputs/figures/flujograma.{pdf,png,svg}
# Usage: Rscript R/03_flow_diagram.R
suppressPackageStartupMessages({library(dplyr); library(tidyr); library(DiagrammeR); library(DiagrammeRsvg); library(rsvg)})

periodo <- function(y) case_when(y <= 2011 ~ "2007-2011", y <= 2019 ~ "2012-2019", TRUE ~ "2020-2022")
base_path <- "Data/analisis_final.rds"
dir.create("outputs/tables", showWarnings = FALSE, recursive = TRUE); dir.create("outputs/figures", showWarnings = FALSE, recursive = TRUE)
raw <- readRDS(base_path)
base <- tibble(year = as.integer(as.character(raw$a_no)), sin_diseno = is.na(raw$conglome) | is.na(raw$dominio) | is.na(raw$factor))
source("R/02_models.R", encoding = "UTF-8")
tidy <- preparar(base_path)
cov_na <- function(v) is.na(tidy[[v]])
d <- tibble(year = as.integer(as.character(tidy$year)), edad = tidy$edad, seguro = as.character(tidy$seguro_tto),
            sin_salud = is.na(tidy$gbs), sis_otro = tidy$sis_y_otro %in% TRUE,
            f_lengua = cov_na("etnia"), f_empleo = cov_na("ocup"), f_educ = cov_na("educ"), f_cron = cov_na("comorb"),
            f_ingreso = cov_na("wealth"), f_vivienda = Reduce(`|`, lapply(HOG, cov_na)),
            final = tidy$crit_elig == 1 & tidy$crit_nomiss == 1 & !Reduce(`|`, lapply(c("comorb", HOG), cov_na)),
            reducido = as.character(tidy$cuest) != "Completo")
stopifnot(!anyNA(d$edad[!d$sin_salud]))
d <- d |> mutate(e14 = !is.na(edad) & edad >= 14, expo = !is.na(seguro),
                 falt = f_lengua | f_empleo | f_educ | f_cron | f_ingreso | f_vivienda)
stopifnot(all(d$final == (d$e14 & d$expo & !d$falt)))            # los filtros del flujograma son los del modelo

conteos <- function(b, x) {
  tibble(
    n_total = nrow(b), ex_diseno = sum(b$sin_diseno), n_con_diseno = nrow(x),
    ex_menor14 = sum(!x$e14), n_14mas = sum(x$e14),
    ex_sin_modulo_salud = sum(x$e14 & x$sin_salud),
    ex_sis_otro = sum(x$e14 & !x$sin_salud & x$sis_otro),
    ex_otro_seguro = sum(x$e14 & !x$sin_salud & !x$sis_otro & !x$expo),
    n_elegibles = sum(x$e14 & x$expo),
    ex_faltantes = sum(x$e14 & x$expo & x$falt),
    ex_f_lengua = sum(x$e14 & x$expo & x$f_lengua), ex_f_empleo = sum(x$e14 & x$expo & x$f_empleo), ex_f_educ = sum(x$e14 & x$expo & x$f_educ),
    ex_f_cron = sum(x$e14 & x$expo & x$f_cron), ex_f_ingreso = sum(x$e14 & x$expo & x$f_ingreso), ex_f_vivienda = sum(x$e14 & x$expo & x$f_vivienda),
    n_final = sum(x$final),
    n_sis = sum(x$final & x$seguro == "Solo Seguro SIS", na.rm = TRUE), n_ninguno = sum(x$final & x$seguro == "Ningún seguro", na.rm = TRUE),
    n_final_reducido = sum(x$final & x$reducido), edad_min_final = min(x$edad[x$final]))
}
per <- c("2007-2011", "2012-2019", "2020-2022")
tab <- bind_rows(lapply(per, function(p) conteos(base[periodo(base$year) == p, ], d[periodo(d$year) == p, ])) |> setNames(per), .id = "periodo")
tab <- bind_rows(tab, conteos(base, d) |> mutate(periodo = "2007-2022"))
with(tab, stopifnot(
  n_total - ex_diseno == n_con_diseno, n_con_diseno - ex_menor14 == n_14mas,
  n_14mas - ex_sin_modulo_salud - ex_sis_otro - ex_otro_seguro == n_elegibles,
  n_elegibles - ex_faltantes == n_final, n_sis + n_ninguno == n_final))
write.csv(tab, "outputs/tables/flujograma_conteos.csv", row.names = FALSE)

# ---- figura (Figura 1 del artículo): Arial, negro, una línea de desglose por periodo
f <- function(x) formatC(x, format = "d", big.mark = ",")
lin <- function(var) paste(sprintf("%s: %s", per, f(tab[[var]][1:3])), collapse = "; ")
caja <- function(titulo, var) sprintf("<<b>%s</b><br/>n = %s<br/><font point-size='7'>%s</font>>", titulo, f(tab[[var]][4]), lin(var))
excl <- function(items) {
  filas <- vapply(items, function(it) sprintf("%s: n = %s<br align='left'/><font point-size='7'>%s</font>", it[1], f(tab[[it[2]]][4]), lin(it[2])), "")
  paste0("<<b>Excluded</b><br align='left'/>", paste(filas, collapse = "<br align='left'/>"), "<br align='left'/>>")
}
g <- sprintf('digraph flujo {
  graph [rankdir = TB, nodesep = 0.25, ranksep = 0.22, fontname = "Arial"]
  node [shape = box, fontname = "Arial", fontsize = 8, fontcolor = "black", color = "black", penwidth = 0.6, margin = "0.10,0.05"]
  edge [color = "black", penwidth = 0.6, arrowsize = 0.5]
  a [label = %s]
  b [label = %s]
  b2 [label = %s]
  c [label = %s]
  d [label = %s]
  e1 [label = %s]
  e1b [label = %s]
  e2 [label = %s]
  e3 [label = %s]
  s [label = %s]
  n [label = %s]
  p1 [shape = point, width = 0.01]; p1b [shape = point, width = 0.01]; p2 [shape = point, width = 0.01]; p3 [shape = point, width = 0.01]
  a -> p1 [arrowhead = none]; p1 -> b; p1 -> e1
  b -> p1b [arrowhead = none]; p1b -> b2; p1b -> e1b
  b2 -> p2 [arrowhead = none]; p2 -> c; p2 -> e2
  c -> p3 [arrowhead = none]; p3 -> d; p3 -> e3
  d -> s; d -> n
  {rank = same; p1; e1} {rank = same; p1b; e1b} {rank = same; p2; e2} {rank = same; p3; e3} {rank = same; s; n}
}',
  caja("Person records in ENAHO, 2007-2022", "n_total"),
  caja("With survey design variables", "n_con_diseno"),
  caja("Aged 14 years or older", "n_14mas"),
  caja("Affiliated only with SIS or uninsured", "n_elegibles"),
  caja("Analytic sample", "n_final"),
  excl(list(c("Missing sampling cluster, geographic domain or weight", "ex_diseno"))),
  excl(list(c("Younger than 14 years", "ex_menor14"))),
  excl(list(c("No health module record", "ex_sin_modulo_salud"),
            c("Other or unknown insurance (EsSalud, armed forces or police, private)", "ex_otro_seguro"),
            c("SIS together with another insurance", "ex_sis_otro"))),
  excl(list(c("Missing data on at least one covariate", "ex_faltantes"))),
  caja("Affiliated only with SIS", "n_sis"),
  caja("Uninsured", "n_ninguno"))
svg <- export_svg(grViz(g))
base <- "outputs/figures/flujograma"
writeLines(svg, paste0(base, ".svg"))
rsvg_pdf(charToRaw(svg), paste0(base, ".pdf"))
ancho_pt <- as.numeric(sub("pt", "", regmatches(svg, regexpr('width="[0-9.]+pt', svg)) |> sub(pattern = 'width="', replacement = "")))
cat("ancho natural:", round(ancho_pt / 72 * 25.4), "mm\n")
rsvg_png(charToRaw(svg), paste0(base, ".png"), width = round(ancho_pt / 72 * 1000))   # 1000 dpi
print(as.data.frame(tab), width = 200)
