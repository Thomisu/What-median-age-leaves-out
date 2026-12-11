# Ejecutar con Rscript desde la carpeta del proyecto.
paquetes <- c("rmarkdown", "knitr", "readr", "ggplot2", "cluster",
              "sf", "rnaturalearthdata", "zip", "ranger")
usuario <- path.expand(strsplit(Sys.getenv("R_LIBS_USER"), .Platform$path.sep,
                                fixed = TRUE)[[1]][1])
if (nzchar(usuario)) {
  dir.create(usuario, recursive = TRUE, showWarnings = FALSE)
  .libPaths(c(usuario, .libPaths()))
}
faltan <- paquetes[!vapply(paquetes, requireNamespace, logical(1), quietly = TRUE)]
options(timeout = 600)
if (length(faltan)) install.packages(faltan, repos = "https://cloud.r-project.org")
stopifnot(all(vapply(paquetes, requireNamespace, logical(1), quietly = TRUE)))
print(vapply(paquetes, function(p) as.character(packageVersion(p)), character(1)))
