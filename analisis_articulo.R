# From the project root: Rscript --vanilla analisis_articulo.R
# The CSV is the only input. No fitted object is shared between folds.
library(ranger)
library(ggplot2)
out <- "resultados_articulo"
dir.create(out, showWarnings = FALSE)
save_csv <- function(x, name) write.csv(x, file.path(out, name), row.names = FALSE,
                                         fileEncoding = "UTF-8")
input <- "WPP2024_Demographic_Indicators_Medium_csv.gz"
fields <- c("LocID", "Location", "ParentID", "ISO3_code", "Time", "Variant",
            "TPopulation1July", "MedianAgePop", "TFR", "LE65", "CDR", "CNMR",
            "CBR", "NRR", "LEx", "IMR", "MAC")
dat <- readr::read_csv(input, col_select = tidyselect::all_of(fields),
                       show_col_types = FALSE)
stopifnot(nrow(readr::problems(dat)) == 0)
dat <- as.data.frame(dat)
dat <- subset(dat, Time >= 1950 & Time <= 2100)
stopifnot(!anyDuplicated(dat[c("LocID", "Time")]), all(dat$Variant == "Medium"))
geo <- dat[!duplicated(dat$LocID), c("LocID", "Location", "ParentID")]
countries <- subset(dat, !is.na(ISO3_code))
region_id <- geo$ParentID[match(countries$ParentID, geo$LocID)]
region_id[countries$ParentID == 918] <- 905L
countries$Region <- factor(geo$Location[match(region_id, geo$LocID)])
stopifnot(!anyNA(countries$Region), nlevels(countries$Region) == 6)
base23 <- subset(countries, Time == 2023)
eligible <- subset(base23, TPopulation1July >= 100)
d <- subset(countries, Time <= 2023 & LocID %in% eligible$LocID)
d <- d[order(d$LocID, d$Time), ]
variables <- c("MedianAgePop", "Region", "Time", "TFR", "LE65", "CDR", "CNMR",
               "CBR", "NRR", "LEx", "IMR", "MAC")
stopifnot(all(complete.cases(d[variables])), all(table(d$LocID) == 74))

# Balance the number of held-out locations within each region. Countries
# in small regions can share a fold; no location can span two folds.
set.seed(2026)
units <- unique(d[c("LocID", "ISO3_code", "Region")])
units$fold <- 0L
for (reg in levels(units$Region)) {
  ix <- which(units$Region == reg)
  units$fold[ix] <- sample(rep(sample.int(5), length.out = length(ix)))
}
d$fold <- units$fold[match(d$LocID, units$LocID)]
save_csv(units, "grupos_validacion.csv")
targets <- c("TFR", "LE65", "CDR")
context <- c("MedianAgePop", "Region", "Time")
# A conservative predictor list omits all fertility measures for TFR and
# all mortality/longevity measures for either mortality target.
other_domain <- list(TFR = c("LE65", "CDR", "LEx", "IMR"),
                     LE65 = c("TFR", "CBR", "MAC"),
                     CDR = c("TFR", "CBR", "MAC"))
models <- c("SplineAge", "SplineRegion", "ForestAge", "ForestContext",
            "ForestCross", "ForestBroad")
pred <- list()
for (target in targets) {
  message("Estimating ", target)
  matrix_pred <- matrix(NA_real_, nrow(d), length(models), dimnames = list(NULL, models))
  sets <- list(ForestAge = "MedianAgePop", ForestContext = context,
               ForestCross = c(context, "CNMR", other_domain[[target]]),
               ForestBroad = setdiff(variables, target))
  for (k in 1:5) {
    train <- d[d$fold != k, ]
    test <- d[d$fold == k, ]
    stopifnot(!any(train$LocID %in% test$LocID))
    # Explicit training-derived knots, carried over by predict.lm.
    for (name in models[1:2]) {
      terms <- "splines::ns(MedianAgePop, df = 4)"
      if (name == "SplineRegion") terms <- c(terms, "Region")
      fit <- lm(reformulate(terms, response = target), train)
      matrix_pred[d$fold == k, name] <- predict(fit, test)
    }
    for (name in names(sets)) {
      x <- sets[[name]]
      fit <- ranger(dependent.variable.name = target, data = train[c(target, x)],
                    num.trees = 250, mtry = length(x), min.node.size = 30,
                    num.threads = 2, seed = 2026 + k)
      matrix_pred[d$fold == k, name] <- predict(fit, test[x], num.threads = 2)$predictions
    }
  }
  stopifnot(all(is.finite(matrix_pred)))
  pred[[target]] <- data.frame(d[c("LocID", "ISO3_code", "Time", "fold")],
                               target, observed = d[[target]], matrix_pred)
}
oof <- do.call(rbind, pred)
write.csv(oof, gzfile(file.path(out, "predicciones_fuera_de_muestra.csv.gz")),
          row.names = FALSE)
scores <- do.call(rbind, lapply(targets, function(t) {
  p <- pred[[t]]
  do.call(rbind, lapply(models, function(m) {
    errors <- p[[m]] - p$observed
    data.frame(target = t, model = m, RMSE = sqrt(mean(errors^2)),
               MAE = mean(abs(errors)), R2 = 1 - sum(errors^2)/sum((p$observed - mean(p$observed))^2))
  }))
}))
save_csv(scores, "metricas.csv")

# Conditional paired bootstrap: resample entire held-out country histories
# together, holding fitted predictions fixed. All histories have 74 rows.
set.seed(2601)
gain <- function(a, b) 100 * (1 - sqrt(mean(b) / mean(a)))
intervals <- do.call(rbind, lapply(targets, function(t) {
  p <- pred[[t]]
  a <- tapply((p$ForestContext - p$observed)^2, p$LocID, mean)
  b <- tapply((p$ForestCross - p$observed)^2, p$LocID, mean)
  reps <- replicate(1000, {i <- sample.int(length(a), replace = TRUE); gain(a[i], b[i])})
  data.frame(target = t, reduction_pct = gain(a, b),
             lo = unname(quantile(reps, .025)), hi = unname(quantile(reps, .975)))
}))
save_csv(intervals, "intervalos_por_pais.csv")
colombia <- subset(base23, ISO3_code == "COL")
pool <- subset(base23, TPopulation1July >= 10000 & ISO3_code != "COL")
pair <- rbind(colombia, pool[which.min(abs(pool$MedianAgePop - colombia$MedianAgePop)), ])
save_csv(pair[c("Location", "MedianAgePop", targets, "TPopulation1July")], "comparacion_2023.csv")
# For each location, compare its closest age neighbour. Break ties by LocID.
e <- eligible[order(eligible$LocID), ]
age_gap <- abs(outer(e$MedianAgePop, e$MedianAgePop, "-"))
diag(age_gap) <- Inf
neighbour <- apply(age_gap, 1, which.min)
gaps <- data.frame(ISO3_code = e$ISO3_code, nearest = e$ISO3_code[neighbour],
                   abs(e[c("MedianAgePop", targets)] - e[neighbour, c("MedianAgePop", targets)]))
save_csv(gaps, "vecinos_2023.csv")
matched <- vapply(gaps[c("MedianAgePop", targets)], median, numeric(1))
plot23 <- ggplot(e, aes(MedianAgePop, CDR)) +
  geom_point(shape = 21, fill = "#A7C8C6", colour = "#426D71", size = 1.9, stroke = .3) +
  geom_point(data = pair, shape = 21, fill = "#D16F38", size = 3) +
  geom_text(data = pair, aes(label = ISO3_code), hjust = -.55, size = 3.2, fontface = "bold") +
  labs(x = "Median age (years)", y = "Deaths per 1,000 population") +
  theme_minimal(base_size = 10) +
  theme(panel.grid.minor = element_blank(), axis.title = element_text(colour = "#163E49"))
ggsave(file.path(out, "mortalidad_2023.pdf"), plot23, width = 6.2, height = 2.55)
world <- subset(dat, LocID == 900 & Time %in% c(1950, 2023, 2050, 2100))
save_csv(world[c("Time", "MedianAgePop", "TPopulation1July")], "mundo.csv")
capture.output(sessionInfo(), file = file.path(out, "sesion_R.txt"))

# Each cell shows the concentration of held-out predictions. Identical axes
# within targets preserve comparability, including extreme mortality years.
pdf(file.path(out, "validacion.pdf"), width = 7.1, height = 4.45, useDingbats = FALSE)
par(mfrow = c(2, 3), mar = c(3.1, 3.5, 1.8, .6), mgp = c(1.85, .55, 0),
    tcl = -.22, family = "sans", cex.axis = .76, cex.lab = .84)
labels <- c(TFR = "Fertility (births/woman)", LE65 = "Remaining life at 65 (years)",
            CDR = "Crude deaths (per 1,000)")
for (m in c("SplineAge", "ForestCross")) for (t in targets) {
  p <- pred[[t]]
  lim <- range(p$observed, p$SplineAge, p$ForestCross)
  smoothScatter(p$observed, p[[m]], xlim = lim, ylim = lim, nrpoints = 60, pch = 20,
                cex = .4, col = "#4B6276", colramp = colorRampPalette(c("white", "#80C2C6", "#05485E")),
                main = if (m == "SplineAge") labels[[t]] else "",
                xlab = if (m == "ForestCross") "Observed" else "",
                ylab = if (t != "TFR") "" else if (m == "SplineAge") "Age spline: predicted" else "Cross-domain: predicted",
                cex.main = .83)
  abline(0, 1, col = "#A24E27", lty = 2)
}
dev.off()

# TeX fragments use the same numeric outputs as the CSVs.
fmt <- function(x, digits = 2) formatC(x, format = "f", digits = digits)
tab <- c("Age spline", "Age spline + region", "Forest: age", "Forest: context",
         "Forest: cross-domain", "Forest: broad")
rows <- vapply(seq_along(models), function(i) {
  z <- scores[scores$model == models[i], ]
  vals <- as.vector(rbind(fmt(z$RMSE), fmt(z$R2, 3)))
  paste0(paste(c(tab[i], vals), collapse = " & "), " \\\\")
}, character(1))
writeLines(rows, file.path(out, "modelos.tex"))
rows <- apply(pair, 1, function(x) paste0(paste(c(x[["Location"]],
  fmt(as.numeric(x[c("MedianAgePop", targets)]))), collapse = " & "), " \\\\"))
writeLines(rows, file.path(out, "ejemplo.tex"))
cmd <- function(name, val) paste0("\\newcommand{\\", name, "}{", val, "}")
macro <- c(cmd("nCountries", nrow(units)), cmd("nRows", format(nrow(d), big.mark = ",")),
           cmd("nSmall", nrow(base23) - nrow(units)),
           cmd("popShare", fmt(100 * sum(eligible$TPopulation1July)/sum(base23$TPopulation1July), 3)))
macro <- c(macro, cmd("gapAge", fmt(matched["MedianAgePop"])),
           cmd("gapDeaths", fmt(matched["CDR"])), cmd("gapFert", fmt(matched["TFR"])),
           cmd("gapLife", fmt(matched["LE65"])))
for (i in seq_along(targets)) {
  t <- targets[i]
  z <- scores[scores$target == t & scores$model == "SplineAge", ]
  macro <- c(macro, cmd(paste0("age", t), fmt(z$R2, 3)),
             cmd(paste0("gain", t), fmt(intervals$reduction_pct[i], 1)),
             cmd(paste0("ci", t), paste(fmt(intervals$lo[i], 1), fmt(intervals$hi[i], 1), sep = " to ")))
}
macro <- gsub("LE65", "Older", macro, fixed = TRUE)
writeLines(macro, file.path(out, "cifras.tex"))
