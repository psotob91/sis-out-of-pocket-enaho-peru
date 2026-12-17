# Pipeline of the analysis (targets). Run with  Rscript run_all.R  (or targets::tar_make()).
# Each step runs its script in a fresh R process and declares its input and output files, so targets re-runs a step only
# when its script, one of its inputs or one of its outputs changed, and never reuses an outdated result.
library(targets)
library(tarchetypes)

tar_option_set(
  controller = crew::crew_controller_local(workers = 2, seconds_idle = 30),   # at most two model scenarios at a time
  error = "stop"
)

raiz_enaho <- function() Sys.getenv("ENAHO_RAW", "Data/raw/enaho")

# The ENAHO zip files that the analysis reads (6 modules x 16 years).
enaho_zips <- function() {
  m <- expand.grid(modulo = c("01", "02", "03", "04", "05", "34"), anio = 2007:2022, stringsAsFactors = FALSE)
  f <- mapply(function(a, mo) list.files(file.path(raiz_enaho(), a), pattern = paste0("-Modulo", mo, "[.]zip$"), full.names = TRUE),
              m$anio, m$modulo, SIMPLIFY = FALSE)
  if (any(lengths(f) != 1)) stop("ENAHO zip files missing or duplicated under ", raiz_enaho(), "; see README")
  unlist(f)
}

# Checks the sha256 of every zip file against config/enaho_inputs_sha256.csv (the files used for the published results).
verificar_enaho <- function(zips, manifiesto) {
  m <- read.csv(manifiesto, colClasses = "character")
  rel <- paste(basename(dirname(zips)), basename(zips), sep = "/")
  h <- vapply(zips, function(z) digest::digest(file = z, algo = "sha256"), character(1))
  esperado <- m$sha256[match(rel, m$archivo)]
  malos <- rel[is.na(esperado) | esperado != h]
  if (length(malos)) stop("sha256 differs from config/enaho_inputs_sha256.csv for: ", paste(malos, collapse = ", "),
                          ". INEI may have replaced these files; results may then differ from the published ones.")
  TRUE
}

# Runs one script with Rscript; `...` only declares upstream targets (so targets knows the dependency): pass `args`
# (possibly character()) before them.
correr <- function(script, outputs, args = character(), ...) {
  dir.create("outputs/logs", showWarnings = FALSE, recursive = TRUE)
  log <- file.path("outputs/logs", paste0(paste(c(tools::file_path_sans_ext(basename(script)), args), collapse = "_"), ".log"))
  st <- system2(file.path(R.home("bin"), "Rscript"), c(script, args), stdout = log, stderr = log)
  if (st != 0) stop(script, " failed; see ", log)
  falta <- outputs[!file.exists(outputs)]
  if (length(falta)) stop(script, " did not write: ", paste(falta, collapse = ", "))
  outputs
}

renderizar <- function(qmd, salida, ...) {
  quarto::quarto_render(qmd, quiet = TRUE)
  if (!file.exists(salida)) stop("quarto did not write ", salida)
  salida
}

ESC <- c("final", "sens_ps_sin_hogar", "sens_sin_comorb", "sens_sin_mujer_14_49", "sens_sin_reducido", "sens_sin_item12",
         "sens_hogar_homogeneo", "sens_trunc99", "sens_winsor99", "sens_cluster_anio", "final_2014_2022", "sens_discap_2014_2022")
M <- "outputs/models"; TB <- "outputs/tables"; FG <- "outputs/figures"
fig <- function(n, ext = c("pdf", "png", "tiff")) file.path(FG, paste0(n, ".", ext))

modelos <- tar_map(
  values = list(esc = ESC), names = esc,
  tar_target(modelo, correr(s_models, file.path(M, paste0(c("modelos_", "pesos_", "balance_"), esc, ".csv")), args = esc, base),
             format = "file")
)

list(
  # ---- inputs ---------------------------------------------------------------------------------------------------
  tar_target(zips, enaho_zips(), format = "file"),
  tar_target(manifiesto_enaho, "config/enaho_inputs_sha256.csv", format = "file"),
  tar_target(enaho_ok, verificar_enaho(zips, manifiesto_enaho)),
  tar_target(factores, "config/conversion_factors_int2025.csv", format = "file"),
  tar_target(s_build, "R/01_build_analysis_file.R", format = "file"),
  tar_target(s_models, "R/02_models.R", format = "file"),
  tar_target(s_flow, "R/03_flow_diagram.R", format = "file"),
  tar_target(s_desc, "R/04_descriptive_outputs.R", format = "file"),
  tar_target(s_rob, "R/05_robustness.R", format = "file"),
  tar_target(s_forest, "R/06_forest_plot.R", format = "file"),

  # ---- analysis file --------------------------------------------------------------------------------------------
  tar_target(base, correr(s_build, c("Data/analisis_final.rds", "outputs/analysis_file_diagnostics.txt"), enaho_ok, zips, factores),
             format = "file"),

  # ---- effects: one target per scenario, then the combined files -------------------------------------------------
  modelos,
  tar_combine(modelos_esc, modelos[["modelo"]], command = c(!!!.x), format = "file"),
  tar_target(modelos_todos, correr(s_models, file.path(M, c("modelos_todos.csv", "pesos_todos.csv")), args = "combine", modelos_esc),
             format = "file"),

  # ---- tables and figures ---------------------------------------------------------------------------------------
  tar_target(flujo, correr(s_flow, c(file.path(TB, "flujograma_conteos.csv"), fig("flujograma", c("pdf", "png", "svg"))), character(), base, s_models),
             format = "file"),
  tar_target(descriptivas, correr(s_desc, c(file.path(TB, c("descriptiva.csv", "balance_resumen.csv", "faltantes.csv", "gasto_distribucion.csv")),
                                            fig("love_plot"), fig("soporte_comun")), character(), base, flujo, s_models),
             format = "file"),
  tar_target(robustez, correr(s_rob, file.path(TB, c("valores_e.csv", "heterogeneidad.csv", "dos_partes.csv")), character(), modelos_todos),
             format = "file"),
  tar_target(forest, correr(s_forest, fig("forest_efectos"), character(), modelos_todos), format = "file"),

  # ---- manuscript and supplement: re-rendered when their source or any number they read changes --------------------
  tar_target(helpers, "manuscript/_helpers.R", format = "file"),
  tar_target(plantilla, "manuscript/template.docx", format = "file"),
  tar_target(qmd_ms, "manuscript/manuscript.qmd", format = "file"),
  tar_target(qmd_sup, "manuscript/supplement.qmd", format = "file"),
  tar_target(manuscrito, renderizar(qmd_ms, "manuscript/manuscript.docx", helpers, plantilla, modelos_todos, descriptivas, flujo,
                                    robustez, factores), format = "file"),
  tar_target(suplemento, renderizar(qmd_sup, "manuscript/supplement.docx", helpers, plantilla, modelos_todos, descriptivas, flujo,
                                    robustez, factores), format = "file")
)
