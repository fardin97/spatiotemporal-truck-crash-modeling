# Generated Stan snapshot

`model_9.stan` preserves the recovered source text (with normalized line endings), including its
`generated with brms 2.22.0` attribution. It records an earlier negative-binomial model with a
known group-level covariance and a latent AR component. It is provenance evidence, not the
canonical hand-maintained model in this release.

Use `R/03_fit_bayesian_nb.R` for the current model specification. That script expresses the
spatial structure directly with brms' CAR term, uses `cov = TRUE` for the non-Gaussian AR(1)
structure, and generates fresh Stan code from the input schema. Generated code can vary with the
installed brms and Stan versions, so record those versions with every fitted artifact.
