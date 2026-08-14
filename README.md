# Spatiotemporal truck-crash modeling on road networks

An end-to-end GIS and statistical-modeling workflow for asking a difficult safety question:
**how do roadway exposure, design, network context, and year-to-year dependence shape rare
heavy-truck crash counts at the road-segment level?**

The project connects annual crash and roadway records to a stable road-network key, constructs
sparse spatial weights from segment geometry, diagnoses spatial and temporal dependence, and
specifies negative-binomial Bayesian models with conditional autoregressive (CAR) and AR(1)
structure. The emphasis is not a single coefficient; it is a defensible chain from public records
and GIS topology to uncertainty-aware inference.

## What is technically distinctive

- **Auditable record linkage.** County, route, and segment codes are normalized as fixed-width
  identifiers. Duplicate roadway rows are collapsed, genuinely ambiguous links are rejected and
  counted, and every preprocessing decision is written to a JSON audit report.
- **Network-aware GIS.** PySAL derives queen or rook contiguity from road geometries. The export
  is a labeled sparse Matrix Market artifact, avoiding the quadratic storage and fragile column
  coercion of a dense adjacency CSV.
- **Spatiotemporal diagnostics.** The R workflow measures annual Moran's I with permutation
  inference, temporal ACF, and ST-ACF across temporal and exact-order spatial lags. A STARMA model
  is retained as a diagnostic comparator.
- **Rare-event count models.** brms/Stan specifications use a negative-binomial likelihood for
  overdispersed counts, roadway exposure and design covariates, a BYM2 CAR term for spatial
  dependence, and a latent AR(1) structure for within-segment temporal dependence.
- **Model criticism over score chasing.** Posterior predictive checks, PSIS-LOO comparison, and
  Bayesian R² are the intended evaluation path. Fitted RDS objects and unverified score tables are
  not source code and are deliberately kept out of Git.

## System boundary

```text
annual crash CSVs + annual roadway CSVs + segment-year covariates
                              |
                              v
               validated crash-to-segment linkage
                              |
                    balanced segment-year panel
                              |
state-road geometry --> sparse labeled adjacency
                              |
              Moran / ACF / ST-ACF / STARMA
                              |
             negative-binomial CAR / AR models
                              |
                  LOO + posterior diagnostics
```

No raw Pennsylvania records, shapefiles, model fits, or large derived files are distributed.
Only synthetic fixtures are committed. See [the source manifest](data/SOURCES.md) and
[schema contract](data/SCHEMA.md).

## Repository map

| Path | Purpose |
|---|---|
| `src/truck_crash_modeling/` | Python preprocessing, validation, linkage, and PySAL adjacency export |
| `R/01_spatial_diagnostics.R` | Moran's I, temporal ACF, and ST-ACF tables and plots |
| `R/02_fit_starma.R` | STARMA AR(1) diagnostic comparator |
| `R/03_fit_bayesian_nb.R` | Negative-binomial baseline, CAR, and CAR+AR(1) candidates |
| `R/04_compare_bayesian_models.R` | PSIS-LOO and Bayesian R² comparison |
| `analysis/` | Clean R Markdown research walkthrough |
| `notebooks/` | No-output Python walkthrough using synthetic fixtures |
| `models/model_9.stan` | Preserved brms 2.22.0 generated-code snapshot |
| `tests/fixtures/` | Small synthetic records and geometries for deterministic tests |

## Quick start

Create an isolated Python environment and run the synthetic tests:

```bash
python -m venv .venv
source .venv/bin/activate          # Windows PowerShell: .venv\Scripts\Activate.ps1
python -m pip install --upgrade pip
python -m pip install -e ".[dev]"
python -m pytest
```

Build a model panel from independently acquired inputs:

```bash
truck-crash preprocess \
  --crash-glob "data/raw/CRASH_*.csv" \
  --roadway-glob "data/raw/ROADWAY_*.csv" \
  --segment-panel data/raw/segment_panel.csv \
  --output data/processed/model_panel.csv \
  --audit-report data/processed/preprocessing_audit.json
```

Build sparse topology from a GeoPackage or other GeoPandas-readable geometry source:

```bash
truck-crash adjacency \
  --roads data/raw/state_road_segments.gpkg \
  --id-column segid \
  --method queen \
  --output-dir data/processed
```

Install the R packages, then run diagnostics and models:

```bash
Rscript R/packages.R
Rscript R/01_spatial_diagnostics.R \
  data/processed/model_panel.csv \
  data/processed/adjacency.mtx \
  data/processed/segment_ids.csv \
  artifacts/diagnostics

Rscript R/03_fit_bayesian_nb.R \
  data/processed/model_panel.csv \
  data/processed/adjacency.mtx \
  data/processed/segment_ids.csv \
  nb_car_ar1 \
  artifacts/models
```

CmdStan requires a working C++ toolchain and a one-time `cmdstanr::install_cmdstan()` setup.
Full Bayesian fits can be compute-intensive; use prior predictive checks and short development
runs before final sampling.

For a fast formula-to-Stan validation without compiling or sampling, set
`TRUCK_CRASH_STANCODE_ONLY=1` before calling `R/03_fit_bayesian_nb.R`. The script will write the
generated Stan program to the requested output directory and exit.

## Modeling choices that must remain explicit

- The default target is **midblock, heavy-truck-involved crash count per observed segment-year**.
- Zero counts are added only to segment-years present in the supplied panel. Missing exposure
  years are not manufactured.
- AADT and segment length must be positive and observed. The recovered exploratory notebook
  randomly perturbed AADT for later years; that step is intentionally removed.
- Geometric contiguity is not automatically the same as navigable network connectivity. Review
  islands and edges, and run queen/rook sensitivity checks.
- Crash maps use approximate locations and must not be interpreted as precise site surveys.
- CAR and AR effects describe residual dependence after covariate adjustment; they do not by
  themselves identify causal effects.

## Evidence status

This release validates the software architecture against synthetic data. It does **not** publish
an empirical performance claim: the original fitted RDS objects cannot be independently audited
without the non-redistributed source data and complete provenance, and one recovered input path
contained synthetic AADT updates. Reacquire authorized vintages, regenerate the panel, inspect
the audit report, and refit before reporting estimates or predictive metrics.

The preserved [`model_9.stan`](models/model_9.stan) retains its original brms-generated
attribution. It documents model provenance but is not a hand-authored replacement for the
current brms formula.

## Primary references

- [PA Open Data: Crash Incident Details CY 1997–Current](https://data.pa.gov/Public-Safety/Crash-Incident-Details-CY-1997-Current-Annual-Coun/dc5b-gebx)
- [Pennsylvania Crash Information Tool](https://crashinfo.penndot.pa.gov/)
- [PASDA: Pennsylvania state roads](https://www.pasda.psu.edu/uci/DataSummary.aspx?dataset=54)
- [brms spatial CAR terms](https://paulbuerkner.com/brms/reference/car.html)
- [brms AR terms](https://paulbuerkner.com/brms/reference/ar.html)

## Rights and reuse

No project-wide license is asserted because rights for all recovered project materials and
source-derived components have not been established. The committed synthetic fixtures were
created solely for validation. Review upstream terms and obtain permission before redistributing
provider data, derived geometries, or other recovered artifacts.
