# Reproduces every result of the article, from the ENAHO zip files to the manuscript and the supplement.
# Usage (from the repository root):  Rscript run_all.R
# Only the steps whose code or inputs changed since the last run are executed (targets); a full run from scratch takes
# about 3 to 4 hours on a computer with 8 cores and 32 GB of memory.
if (!file.exists("renv.lock")) stop("run from the repository root")
if (nzchar(Sys.getenv("ENAHO_RAW"))) message("ENAHO zip files: ", Sys.getenv("ENAHO_RAW")) else message("ENAHO zip files: Data/raw/enaho")
st <- renv::status()
if (!isTRUE(st$synchronized)) stop("the project library does not match renv.lock; run renv::restore() first")
targets::tar_make()
dir.create("outputs", showWarnings = FALSE)
writeLines(c(paste("Run finished:", format(Sys.time(), "%Y-%m-%d %H:%M %Z")),
             paste("Quarto:", tryCatch(as.character(quarto::quarto_version()), error = function(e) "not found")), "",
             capture.output(sessionInfo())), "outputs/session_info.txt")
print(targets::tar_progress_summary())
source("R/check_results.R")   # compares the regenerated results with checks/published/
