args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 4 || length(args) > 5) {
  stop(
    paste(
      "Usage: Rscript R/02_fit_starma.R <model_panel.csv> <adjacency.mtx>",
      "<segment_ids.csv> <output_dir> [raw|log1p]"
    ),
    call. = FALSE
  )
}

source(file.path("R", "common.R"))
required_packages(c("Matrix", "starma"))
inputs <- load_analysis_inputs(args[[1]], args[[2]], args[[3]])
output_dir <- args[[4]]
transform <- if (length(args) == 5) args[[5]] else "log1p"
if (!transform %in% c("raw", "log1p")) {
  stop("transform must be 'raw' or 'log1p'", call. = FALSE)
}
dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)

crash_matrix <- panel_to_matrix(inputs$panel, inputs$labels, inputs$years)
if (transform == "log1p") {
  crash_matrix <- log1p(crash_matrix)
}
wlist <- list(
  as.matrix(Matrix::Diagonal(nrow(inputs$W))),
  as.matrix(row_standardize(inputs$W))
)

# The STARMA model is a diagnostic comparator, not a substitute for the count likelihood below.
fit <- starma::starma(data = crash_matrix, wlist = wlist, ar = 1, ma = 0)
saveRDS(fit, file.path(output_dir, paste0("starma_ar1_", transform, ".rds")))
capture.output(
  summary(fit),
  file = file.path(output_dir, paste0("starma_ar1_", transform, "_summary.txt"))
)

