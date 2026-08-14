required_packages <- function(packages) {
  missing <- packages[!vapply(packages, requireNamespace, logical(1), quietly = TRUE)]
  if (length(missing) > 0) {
    stop(
      "Missing R packages: ", paste(missing, collapse = ", "),
      ". Install the versions documented in R/packages.R.",
      call. = FALSE
    )
  }
}

to_dgc_matrix <- function(x) {
  x <- methods::as(x, "generalMatrix")
  x <- methods::as(x, "CsparseMatrix")
  methods::as(x, "dMatrix")
}

normalize_segment_id <- function(x) {
  text <- trimws(as.character(x))
  text <- sub("\\.0+$", "", text)
  if (any(is.na(text) | !grepl("^[0-9]+$", text) | nchar(text) > 10)) {
    stop("segid values must be one to ten digits", call. = FALSE)
  }
  sprintf("%010.0f", as.numeric(text))
}

load_analysis_inputs <- function(panel_path, matrix_path, labels_path) {
  required_packages(c("Matrix"))

  panel <- read.csv(panel_path, stringsAsFactors = FALSE, check.names = FALSE)
  required_columns <- c("segid", "year", "CRASHCOUNT")
  missing <- setdiff(required_columns, names(panel))
  if (length(missing) > 0) {
    stop("Model panel is missing: ", paste(missing, collapse = ", "), call. = FALSE)
  }
  panel$segid <- normalize_segment_id(panel$segid)
  panel$year <- as.integer(panel$year)
  panel$CRASHCOUNT <- as.integer(panel$CRASHCOUNT)
  if (any(panel$CRASHCOUNT < 0L, na.rm = TRUE)) {
    stop("CRASHCOUNT must be a non-negative integer", call. = FALSE)
  }
  if (anyDuplicated(panel[c("segid", "year")])) {
    stop("Model panel contains duplicate segment-years", call. = FALSE)
  }

  labels <- read.csv(labels_path, stringsAsFactors = FALSE)$segid
  labels <- normalize_segment_id(labels)
  W <- Matrix::readMM(matrix_path)
  W <- to_dgc_matrix(W)
  if (nrow(W) != ncol(W) || nrow(W) != length(labels)) {
    stop("Adjacency dimensions do not match segment_ids.csv", call. = FALSE)
  }
  diag(W) <- 0
  W[W != 0] <- 1
  W <- to_dgc_matrix((W + Matrix::t(W)) > 0)
  diag(W) <- 0

  retained <- labels %in% panel$segid
  W <- W[retained, retained, drop = FALSE]
  labels <- labels[retained]
  panel <- panel[panel$segid %in% labels, , drop = FALSE]
  panel <- panel[order(panel$segid, panel$year), , drop = FALSE]

  years <- sort(unique(panel$year))
  expected_rows <- length(labels) * length(years)
  if (nrow(panel) != expected_rows) {
    stop(
      "The analysis requires a balanced segment-year panel. Missing rows must be resolved ",
      "from source data, not imputed inside the model script.",
      call. = FALSE
    )
  }
  expected_grid <- expand.grid(segid = labels, year = years, stringsAsFactors = FALSE)
  observed_keys <- paste(panel$segid, panel$year, sep = "::")
  expected_keys <- paste(expected_grid$segid, expected_grid$year, sep = "::")
  if (!setequal(observed_keys, expected_keys)) {
    stop("The model panel does not cover every retained segment-year", call. = FALSE)
  }

  dimnames(W) <- list(labels, labels)
  panel$segid <- factor(panel$segid, levels = labels)
  list(panel = panel, W = W, labels = labels, years = years)
}

row_standardize <- function(W) {
  sums <- Matrix::rowSums(W)
  inverse <- ifelse(sums > 0, 1 / sums, 0)
  Matrix::Diagonal(x = inverse) %*% W
}

exact_spatial_lags <- function(W, max_order) {
  binary <- to_dgc_matrix(W > 0)
  n <- nrow(binary)
  result <- list(Matrix::Diagonal(n))
  seen <- Matrix::Diagonal(n)
  frontier <- binary
  if (max_order == 0) {
    return(result)
  }
  for (order in seq_len(max_order)) {
    exact <- to_dgc_matrix((frontier > 0) & !(seen > 0))
    diag(exact) <- 0
    result[[order + 1]] <- row_standardize(exact)
    seen <- to_dgc_matrix((seen + exact) > 0)
    frontier <- frontier %*% binary
  }
  result
}

panel_to_matrix <- function(panel, labels, years, value = "CRASHCOUNT") {
  matrix_out <- matrix(
    NA_real_, nrow = length(years), ncol = length(labels),
    dimnames = list(as.character(years), labels)
  )
  for (year in years) {
    rows <- panel[panel$year == year, , drop = FALSE]
    rows <- rows[match(labels, as.character(rows$segid)), , drop = FALSE]
    matrix_out[as.character(year), ] <- as.numeric(rows[[value]])
  }
  if (anyNA(matrix_out)) {
    stop("Unable to construct a complete time-by-segment matrix", call. = FALSE)
  }
  matrix_out
}
