args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 2) {
  stop(
    "Usage: Rscript R/04_compare_bayesian_models.R <output_dir> <model_1.rds> [model_2.rds ...]",
    call. = FALSE
  )
}

required <- c("brms", "loo", "posterior")
missing <- required[!vapply(required, requireNamespace, logical(1), quietly = TRUE)]
if (length(missing) > 0) {
  stop("Missing R packages: ", paste(missing, collapse = ", "), call. = FALSE)
}

output_dir <- args[[1]]
model_paths <- args[-1]
dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
models <- lapply(model_paths, readRDS)
names(models) <- tools::file_path_sans_ext(basename(model_paths))

loo_objects <- lapply(models, function(model) {
  if ("loo" %in% names(model$criteria)) model$criteria$loo else brms::loo(model)
})
comparison <- as.data.frame(do.call(loo::loo_compare, loo_objects))
comparison$model <- rownames(comparison)
rownames(comparison) <- NULL
write.csv(comparison, file.path(output_dir, "loo_comparison.csv"), row.names = FALSE)

r2_rows <- lapply(names(models), function(name) {
  draws <- as.numeric(brms::bayes_R2(models[[name]], summary = FALSE))
  data.frame(
    model = name,
    estimate = mean(draws),
    q05 = stats::quantile(draws, 0.05),
    q95 = stats::quantile(draws, 0.95)
  )
})
write.csv(do.call(rbind, r2_rows), file.path(output_dir, "bayes_r2.csv"), row.names = FALSE)

