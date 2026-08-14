# Publication quality report

Date: 2026-08-14

## Scope

This candidate release was rebuilt from a read-only copy of the original analysis directory.
The release contains source code, documentation, synthetic fixtures, and one
brms-generated Stan provenance snapshot. Raw or derived Pennsylvania records, shapefiles, ZIP
archives, HTML notebook output, RDS model objects, dense adjacency files, and other large
artifacts are excluded.

## Key remediation

- Replaced workstation-specific paths and `setwd()` calls with CLI arguments and project-relative
  paths.
- Removed notebook outputs, stored warnings/errors, checkpoints, and platform-only display code.
- Replaced random post-2017 AADT perturbation with a fail-closed rule: exposure is never
  synthesized by preprocessing.
- Replaced dense adjacency CSV output with a labeled sparse Matrix Market representation.
- Added fixed-width segment identifiers, annual-file validation, duplicate-link handling,
  ambiguous-link auditing, balanced-panel checks, and synthetic unit tests.
- Reframed the Bayesian spatial term with brms' explicit CAR interface and set `cov = TRUE` for
  the non-Gaussian AR(1) structure.
- Preserved the generated-by-brms attribution on `models/model_9.stan`.
- Withheld empirical performance claims that could not be independently reproduced from
  redistributable, provenance-complete inputs.

## Verification record

Validation used Python 3.12.13 and R 4.5.3 on Windows in task-specific environments.

| Check | Result |
|---|---|
| Ruff | Passed with no findings using `ruff check --no-cache .` |
| Python tests | 6 passed, including full GIS adjacency coverage |
| Synthetic preprocessing CLI | Passed; audit separates ambiguous and unmatched events and records `aadt_imputation: none` |
| Synthetic PySAL adjacency CLI | Passed; binary, symmetric, no self-loops, no islands |
| R syntax | All six `.R` files parsed successfully |
| Spatial diagnostics | Moran, temporal ACF, ST-ACF table, and ST-ACF plot generated from synthetic data |
| STARMA | AR(1) diagnostic model executed on the synthetic panel |
| brms specifications | `nb_linear`, `nb_car`, and `nb_car_ar1` each generated Stan code successfully |
| Stan syntax | CmdStan 2.35.0 `stanc` accepted the three generated candidates and preserved `model_9.stan` |
| Notebook | Valid nbformat 4 JSON; all cells have null execution counts and no stored output |
| Metadata | `pyproject.toml`, fixture CSVs, and `CITATION.cff` parsed successfully |
| Links | All internal Markdown targets resolved; eight distinct external URLs returned HTTP 200 |
| Release scan | 34 files, 66,547 bytes total, 8,575-byte largest file; no raw/model/cache artifacts |
| Safety scan | No credential patterns, private workstation paths, or AI/platform residue found |

Validated R package versions were Matrix 1.7.4, ggplot2 4.0.3, spdep 1.4.2, starma 1.3,
brms 2.23.0, cmdstanr 0.9.0, loo 2.10.1, and posterior 1.7.0.

## Known limitations

- The full Pennsylvania workflow was not executed because the input data and fitted models are
  intentionally absent.
- The Bayesian candidates were translated to valid Stan but were not sampled; convergence,
  posterior predictive adequacy, and comparative performance remain empirical checks.
- `R/04_compare_bayesian_models.R` parsed successfully but was not executed because no fitted
  model objects are distributed.
- No project-wide license is included because rights for all recovered materials are not clear.
- Exact data vintages and provider terms remain the responsibility of the person reacquiring the
  source data.
- Geometric contiguity must be checked against the intended concept of road-network adjacency.
