# Data boundary

No Pennsylvania crash record, roadway extract, shapefile, model fit, or other third-party data is
distributed in this repository. The workflow expects independently acquired inputs under
`data/raw/` and writes derived files under `data/processed/`; both paths are ignored by Git.

The only committed data are small, deliberately synthetic test fixtures in `tests/fixtures/`.
They were authored for software validation, contain no real people or locations, and must not be
used for empirical inference.

See [`SOURCES.md`](SOURCES.md) for the acquisition guidance,
[`source_manifest.csv`](source_manifest.csv) for the machine-readable inventory, and
[`SCHEMA.md`](SCHEMA.md) for the contract enforced by the preprocessing and model scripts.
