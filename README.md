# DataQuest 2026 · The Orphans

Thomas Aguilar, Santiago Gómez estudian qué información se pierde cuando se resume el envejecimiento de una población mediante su edad mediana.

## Lectura

| Archivo | Contenido |
| --- | --- |
| [Artículo en PDF](output/pdf/DataQuest2026.pdf) | Manuscrito en inglés. Compara fecundidad, longevidad a los 65 años y mortalidad en países con edades medianas similares. |
| [Cuaderno de depuración](DataQuest2026_The_Orphans.html) | Auditoría del archivo, regiones, trayectorias, mapas y tablas. |
| [Cuaderno de tesis](DataQuest2026_Tesis_P1-P8.html) | Preguntas P1–P6 y P8, con comparaciones históricas y de escenarios. El borrador de los autores excluye expresamente P7. |
| [Métricas del artículo](resultados_articulo/metricas.csv) | RMSE, MAE y R² agrupados a partir de predicciones para países excluidos del ajuste. |
| [Predicciones individuales](resultados_articulo/predicciones_fuera_de_muestra.csv.gz) | Una fila por país, año y desenlace, con el grupo de evaluación, valor WPP y predicción de cada modelo. |

## Tres resultados para explicar el proyecto

* **Una comparación concreta.** En 2023, Colombia tenía una edad mediana de 31,61 años y Emiratos Árabes Unidos de 31,23. Sin embargo, las tasas brutas de mortalidad eran 5,40 y 0,93 muertes por mil habitantes. Entre los demás países de al menos diez millones de habitantes, Emiratos era el más cercano a Colombia por edad mediana. En la muestra completa, el artículo también compara a cada país con su vecino más próximo.
* **Una comprobación del dato.** En Ucrania en 1989 hubo un residuo de 4.862 personas entre el cambio poblacional publicado y la suma de cambio natural y migración neta. El cambio poblacional publicado sí coincide con la variación entre las poblaciones del 1 de enero de 1989 y del 1 de enero de 1990. El cuaderno conserva ambos resultados y permite inspeccionar las filas con discrepancias.
* **Una proyección que depende del escenario.** Para cada país se tomó la diferencia entre la mayor y la menor edad mediana de las variantes baja, media y alta de fecundidad. La mediana de esas diferencias fue 5,43 años en 2050 y 16,20 en 2100. Las probabilidades de cobertura del 80 % y 95 % que analiza el cuaderno se refieren a intervalos publicados por la ONU para indicadores específicos.

## Reproducir

Desde la carpeta que contiene este archivo, con R, Pandoc y una distribución LaTeX que incluya `pdflatex`, ejecutar:

```sh
Rscript --vanilla reproducir.R
```

El comando instala los paquetes de R que falten en la biblioteca personal, ejecuta ambos cuadernos en orden, ajusta los modelos y compila el PDF. Se necesita conexión para instalar dependencias nuevas. Los cuadernos usan la base comprimida y el extracto de variantes incluidos en el proyecto. Para regenerar solo los resultados numéricos del artículo, ejecutar `Rscript --vanilla analisis_articulo.R`; para volver a componer el PDF con esos resultados, `Rscript --vanilla reproducir.R pdf`.

El código fuente del manuscrito está en [main.tex](main.tex). Las asignaciones de países a grupos, los intervalos, las comparaciones entre vecinos y la sesión de R se guardan en `resultados_articulo/`. Las tablas y figuras de cada cuaderno se crean en sus respectivas carpetas al ejecutarlos.

## Datos y decisiones de alcance

La fuente principal es la edición 2024 de *World Population Prospects*. El archivo local `WPP2024_Demographic_Indicators_Medium_csv.gz` tiene SHA-256 `286ac36bb1415e2e1ade03acfef0a29f0e4c087e2f78e38c48f50c5df89082bc`. [Portal de Naciones Unidas](https://population.un.org/wpp/) · [Metodología de la edición](https://population.un.org/wpp/assets/Files/WPP2024_Methodology-Report_Final.pdf).

Las comparaciones de escenarios emplean un extracto de 3.318 filas del archivo oficial de otras variantes en `insumos_tesis/variantes_2050_2100.csv`. [El extractor](insumos_tesis/extraer_variantes.py) incluye la URL de origen, la huella del archivo completo y las reglas de selección. Su ejecución es opcional y requiere Python 3.11 o posterior.

El panel histórico va de 1950 a 2023. El archivo también contiene proyecciones anuales hasta 2100 y un stock de enero de 2101. El artículo compara las 200 ubicaciones con al menos 100.000 habitantes a julio de 2023, con igual peso por país-año. Las cifras mundiales proceden del agregado oficial. La evaluación por países mide la capacidad de estimar indicadores contemporáneos en países excluidos del ajuste. Los resultados futuros de los cuadernos están condicionados a las hipótesis del escenario elegido.
