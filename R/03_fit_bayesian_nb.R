args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 5) {
  stop(
    paste(
      "Usage: Rscript R/03_fit_bayesian_nb.R <model_panel.csv> <adjacency.mtx>",
      "<segment_ids.csv> <model_key> <output_dir>"
    ),
    call. = FALSE
  )
}

source(file.path("R", "common.R"))
required_packages(c("Matrix", "brms", "cmdstanr"))
inputs <- load_analysis_inputs(args[[1]], args[[2]], args[[3]])
model_key <- args[[4]]
output_dir <- args[[5]]
dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)

data <- inputs$panel
required_covariates <- c(
  "length", "aadt", "access_control", "trk_pct", "railroad_crossing",
  "total_paved_width", "avg_d", "bike_lane_share"
)
missing <- setdiff(required_covariates, names(data))
if (length(missing) > 0) {
  stop("Model panel is missing covariates: ", paste(missing, collapse = ", "), call. = FALSE)
}
if (any(data$length <= 0 | data$aadt <= 0, na.rm = TRUE)) {
  stop("length and aadt must be positive before log transformation", call. = FALSE)
}
if (anyNA(data[c("CRASHCOUNT", required_covariates)])) {
  stop("Model inputs contain missing values; resolve them explicitly upstream", call. = FALSE)
}

data$year_index <- as.integer(data$year - min(data$year))
data$access_control <- factor(data$access_control)
data$segid <- factor(as.character(data$segid), levels = inputs$labels)
W <- as.matrix(inputs$W)
dimnames(W) <- list(inputs$labels, inputs$labels)

fixed_effects <- paste(
  "log(length) + log(aadt) + access_control + trk_pct + railroad_crossing +",
  "total_paved_width + avg_d + bike_lane_share"
)
formulas <- list(
  nb_linear = stats::as.formula(paste("CRASHCOUNT ~", fixed_effects, "+ year_index")),
  nb_car = stats::as.formula(
    paste("CRASHCOUNT ~", fixed_effects, "+ year_index + car(W, gr = segid, type = 'bym2')")
  ),
  nb_car_ar1 = stats::as.formula(
    paste(
      "CRASHCOUNT ~", fixed_effects,
      "+ car(W, gr = segid, type = 'bym2') + ar(p = 1, time = year, gr = segid, cov = TRUE)"
    )
  )
)
if (!model_key %in% names(formulas)) {
  stop("model_key must be one of: ", paste(names(formulas), collapse = ", "), call. = FALSE)
}
if (grepl("car", model_key, fixed = TRUE) && any(Matrix::rowSums(inputs$W) == 0)) {
  stop(
    "CAR candidates require an adjacency graph without islands. Review geometry and model ",
    "isolated segments explicitly instead of silently altering the graph.",
    call. = FALSE
  )
}

priors <- c(
  brms::prior(normal(0, 1), class = "b"),
  brms::prior(student_t(3, 0, 2.5), class = "Intercept"),
  brms::prior(exponential(1), class = "shape")
)
if (grepl("car", model_key, fixed = TRUE)) {
  priors <- c(
    priors,
    brms::prior(exponential(1), class = "sdcar"),
    brms::prior(beta(1, 1), class = "rhocar")
  )
}
if (grepl("ar1", model_key, fixed = TRUE)) {
  priors <- c(
    priors,
    brms::prior(normal(0, 0.5), class = "ar"),
    brms::prior(student_t(3, 0, 2.5), class = "sderr")
  )
}

family_spec <- brms::negbinomial(link = "log")
if (identical(Sys.getenv("TRUCK_CRASH_STANCODE_ONLY"), "1")) {
  code <- brms::make_stancode(
    formula = formulas[[model_key]],
    data = data,
    data2 = list(W = W),
    family = family_spec,
    prior = priors
  )
  writeLines(code, file.path(output_dir, paste0(model_key, "_generated.stan")))
  quit(save = "no", status = 0)
}

detected_cores <- parallel::detectCores()
core_count <- if (is.na(detected_cores)) 1L else min(4L, detected_cores)
fit <- brms::brm(
  formula = formulas[[model_key]],
  data = data,
  data2 = list(W = W),
  family = family_spec,
  prior = priors,
  backend = "cmdstanr",
  seed = 528,
  chains = 4,
  cores = core_count,
  iter = 2000,
  warmup = 1000,
  control = list(adapt_delta = 0.95, max_treedepth = 12),
  save_pars = brms::save_pars(all = TRUE),
  file = file.path(output_dir, model_key),
  file_refit = "on_change"
)

capture.output(summary(fit), file = file.path(output_dir, paste0(model_key, "_summary.txt")))
fit <- brms::add_criterion(fit, c("loo", "waic"))
saveRDS(fit, file.path(output_dir, paste0(model_key, "_with_criteria.rds")))
