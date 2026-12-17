# Downloads the 96 ENAHO zip files used by the analysis from the INEI portal and checks their sha256.
#
# The list of files, their download URL and their sha256 is config/enaho_inputs_sha256.csv. Files are saved as
# <folder>/<year>/<code>-ModuloXX.zip, the layout the pipeline expects. <folder> is the environment variable ENAHO_RAW
# if it is set, otherwise Data/raw/enaho.
#
# A file that is already there with the right sha256 is not downloaded again. A downloaded file whose sha256 differs
# from the list is kept with the suffix .mismatch and reported: INEI may have replaced it, and the results could then
# differ from the published ones. The script ends with an error if any file is missing or differs.
#
# Usage, from the repository root:
#   Rscript R/download_enaho.R            # all files
#   Rscript R/download_enaho.R 2007 2008  # only some years
# Waits 5 seconds after each download. Uses only base R and the digest package (in renv.lock).

man <- read.csv("config/enaho_inputs_sha256.csv", stringsAsFactors = FALSE)
anios <- commandArgs(trailingOnly = TRUE)
if (length(anios)) man <- man[dirname(man$archivo) %in% anios, ]
if (!nrow(man)) stop("No files for the years given")
raiz <- Sys.getenv("ENAHO_RAW", "Data/raw/enaho")
options(timeout = max(600, getOption("timeout")))
sha <- function(f) digest::digest(file = f, algo = "sha256")

estado <- character(nrow(man))
for (i in seq_len(nrow(man))) {
  destino <- file.path(raiz, man$archivo[i])
  if (file.exists(destino) && sha(destino) == man$sha256[i]) { estado[i] <- "already there"; next }
  dir.create(dirname(destino), recursive = TRUE, showWarnings = FALSE)
  tmp <- paste0(destino, ".part")
  ok <- tryCatch({ utils::download.file(man$url[i], tmp, mode = "wb", quiet = TRUE); TRUE },
                 error = function(e) FALSE, warning = function(w) FALSE)
  if (!ok || !file.exists(tmp)) { unlink(tmp); estado[i] <- "DOWNLOAD FAILED" }
  else if (sha(tmp) == man$sha256[i]) { file.rename(tmp, destino); estado[i] <- "downloaded" }
  else { file.rename(tmp, paste0(destino, ".mismatch")); estado[i] <- "SHA256 DIFFERS" }
  cat(sprintf("%-24s %s\n", man$archivo[i], estado[i]))
  Sys.sleep(5)   # pause between downloads, so as not to overload the INEI server
}
cat("\n"); print(table(estado))
malos <- man$archivo[!estado %in% c("already there", "downloaded")]
if (length(malos)) stop(length(malos), " file(s) missing or different: ", paste(malos, collapse = ", "))
cat("All", nrow(man), "files are in", raiz, "with the expected sha256.\n")
