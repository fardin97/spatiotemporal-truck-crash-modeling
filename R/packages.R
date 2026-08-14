# Install once in a project-specific R library. Pin the resulting versions with renv::snapshot().
cran_packages <- c(
  "brms",
  "ggplot2",
  "loo",
  "Matrix",
  "posterior",
  "spdep",
  "starma"
)

missing <- cran_packages[!vapply(cran_packages, requireNamespace, logical(1), quietly = TRUE)]
if (length(missing) > 0) {
  install.packages(missing, repos = "https://cloud.r-project.org")
}

# cmdstanr is on the Stan R package repository if it is not available from CRAN.
if (!requireNamespace("cmdstanr", quietly = TRUE)) {
  install.packages(
    "cmdstanr",
    repos = c("https://stan-dev.r-universe.dev", getOption("repos"))
  )
}

# CmdStan itself is a separate toolchain installation.
# cmdstanr::install_cmdstan()
