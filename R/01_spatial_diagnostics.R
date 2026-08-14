args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 4) {
  stop(
    paste(
      "Usage: Rscript R/01_spatial_diagnostics.R",
      "<model_panel.csv> <adjacency.mtx> <segment_ids.csv> <output_dir>"
    ),
    call. = FALSE
  )
}

source(file.path("R", "common.R"))
required_packages(c("Matrix", "ggplot2", "spdep"))

inputs <- load_analysis_inputs(args[[1]], args[[2]], args[[3]])
panel <- inputs$panel
W <- inputs$W
labels <- inputs$labels
years <- inputs$years
output_dir <- args[[4]]
dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)

listw <- spdep::mat2listw(as.matrix(W), style = "W", zero.policy = TRUE)
set.seed(528L)
moran_rows <- lapply(years, function(year) {
  rows <- panel[panel$year == year, , drop = FALSE]
  rows <- rows[match(labels, as.character(rows$segid)), , drop = FALSE]
  counts <- rows$CRASHCOUNT
  if (stats::sd(counts) == 0) {
    return(data.frame(year = year, moran_i = NA_real_, permutation_p = NA_real_))
  }
  nsim <- if (length(counts) < 8L) {
    min(999L, as.integer(factorial(length(counts)) - 1L))
  } else {
    999L
  }
  test <- spdep::moran.mc(counts, listw, nsim = nsim, zero.policy = TRUE)
  data.frame(
    year = year,
    moran_i = unname(test$statistic),
    permutation_p = test$p.value
  )
})
moran_by_year <- do.call(rbind, moran_rows)
write.csv(moran_by_year, file.path(output_dir, "moran_by_year.csv"), row.names = FALSE)

annual_counts <- aggregate(CRASHCOUNT ~ year, data = panel, FUN = sum)
max_temporal_lag <- min(5L, nrow(annual_counts) - 1L)
temporal_acf <- stats::acf(
  annual_counts$CRASHCOUNT,
  lag.max = max_temporal_lag,
  plot = FALSE,
  na.action = na.pass
)
temporal_table <- data.frame(
  temporal_lag = as.integer(round(as.vector(temporal_acf$lag))),
  acf = as.vector(temporal_acf$acf)
)
write.csv(temporal_table, file.path(output_dir, "annual_temporal_acf.csv"), row.names = FALSE)

counts <- panel_to_matrix(panel, labels, years)
centered <- scale(counts, center = TRUE, scale = FALSE)
spatial_lags <- exact_spatial_lags(W, max_order = 4L)

stacf_0k <- function(values, spatial_weights, max_lag) {
  rows <- list()
  index <- 1L
  for (time_lag in 0:max_lag) {
    time_pairs <- seq_len(nrow(values) - time_lag)
    for (spatial_order in seq_along(spatial_weights)) {
      weight <- spatial_weights[[spatial_order]]
      numerator <- 0
      left_norm <- 0
      right_norm <- 0
      for (time_index in time_pairs) {
        left <- values[time_index, ]
        right <- as.numeric(weight %*% values[time_index + time_lag, ])
        numerator <- numerator + sum(left * right)
        left_norm <- left_norm + sum(left ^ 2)
        right_norm <- right_norm + sum(right ^ 2)
      }
      denominator <- sqrt(left_norm * right_norm)
      rows[[index]] <- data.frame(
        temporal_lag = time_lag,
        spatial_order = spatial_order - 1L,
        stacf = if (denominator > 0) numerator / denominator else NA_real_
      )
      index <- index + 1L
    }
  }
  do.call(rbind, rows)
}

stacf <- stacf_0k(centered, spatial_lags, max_lag = max_temporal_lag)
write.csv(stacf, file.path(output_dir, "stacf_0k.csv"), row.names = FALSE)

plot <- ggplot2::ggplot(
  stacf,
  ggplot2::aes(x = temporal_lag, y = stacf, color = factor(spatial_order))
) +
  ggplot2::geom_hline(yintercept = 0, linewidth = 0.3, color = "grey60") +
  ggplot2::geom_line(linewidth = 0.8, na.rm = TRUE) +
  ggplot2::geom_point(size = 1.6, na.rm = TRUE) +
  ggplot2::scale_x_continuous(breaks = 0:max_temporal_lag) +
  ggplot2::labs(
    title = "Spatiotemporal autocorrelation of segment crash counts",
    x = "Temporal lag (years)", y = "ST-ACF", color = "Spatial order"
  ) +
  ggplot2::theme_minimal(base_size = 11)
ggplot2::ggsave(file.path(output_dir, "stacf_0k.png"), plot, width = 7, height = 4.5, dpi = 180)
