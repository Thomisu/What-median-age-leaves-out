# Desde la carpeta del proyecto: Rscript --vanilla reproducir.R
# Para repetir solo la compilación del artículo: Rscript --vanilla reproducir.R pdf
args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) == 0L || identical(args, "pdf"))
if (.Platform$OS.type == "windows") {
  pandoc_usuario <- file.path(Sys.getenv("LOCALAPPDATA"), "Pandoc")
  if (!nzchar(Sys.which("pandoc")) && file.exists(file.path(pandoc_usuario, "pandoc.exe")))
    Sys.setenv(RSTUDIO_PANDOC = pandoc_usuario)
}
if (!length(args)) {
  source("instalar_paquetes.R", encoding = "UTF-8", local = TRUE)
  stopifnot(rmarkdown::pandoc_available())
  for (archivo in c("DataQuest2026_The_Orphans.Rmd", "DataQuest2026_Tesis_P1-P8.Rmd"))
    rmarkdown::render(archivo, encoding = "UTF-8", envir = new.env(parent = globalenv()))
  estado <- system2(file.path(R.home("bin"), "Rscript"), c("--vanilla", "analisis_articulo.R"))
  if (estado != 0L) stop("Falló el cálculo de resultados del artículo.")
}
tex <- Sys.which("pdflatex")
if (!nzchar(tex)) stop("Se necesita pdflatex (MiKTeX o TeX Live) para compilar main.tex.")
destino <- file.path("output", "pdf")
dir.create(destino, recursive = TRUE, showWarnings = FALSE)
temporal <- tempfile("dataquest-tex-")
dir.create(temporal)
for (pasada in 1:2) {
  estado <- system2(tex, c("-interaction=nonstopmode", "-halt-on-error", "-jobname=DataQuest2026",
                           shQuote(paste0("-output-directory=", temporal)), "main.tex"))
  if (estado != 0L) stop("Falló la compilación del PDF. Registro en ", temporal)
}
stopifnot(file.copy(file.path(temporal, "DataQuest2026.pdf"), destino, overwrite = TRUE))
message(normalizePath(file.path(destino, "DataQuest2026.pdf")))
