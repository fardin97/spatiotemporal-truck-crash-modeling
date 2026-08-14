# Input and output schema

Column names below follow the source extracts recovered with the project. Provider schemas can
change; validate every newly acquired vintage before concatenation.

## Annual crash files: `CRASH_YYYY.csv`

Required by the clean pipeline:

| Column | Type | Meaning in this workflow |
|---|---|---|
| `CRN` | string | Crash record number; treated as an identifier, never a numeric measure |
| `CRASH_YEAR` | integer | Must match the four-digit year in the filename |
| `HEAVY_TRUCK_COUNT` | integer | Rows greater than zero are retained as heavy-truck-involved crashes |
| `INTERSECT_TYPE` | string/code | Code `0`/`00` denotes the midblock subset used by default |

The public pipeline does not need person-level or vehicle-level tables.

## Annual roadway files: `ROADWAY_YYYY.csv`

| Column | Type | Meaning in this workflow |
|---|---|---|
| `CRN` | string | Join key to the annual crash file |
| `RDWY_COUNTY` or `COUNTY` | 2-digit code | County component of the roadway segment key |
| `ROUTE` | up to 4 digits | Route component of the roadway segment key |
| `SEGMENT` | up to 4 digits | Segment component of the roadway segment key |

The stable `segid` is stored as the string `CCRRRRSSSS`. A crash-year mapping to more than one
distinct `segid` is ambiguous and is omitted with an audit count instead of being guessed.

## Segment-year panel: `segment_panel.csv`

The panel must contain one row per `segid` and `year`. Required by preprocessing: `segid`,
`year`. Required by the supplied Bayesian model specification:

`length`, `aadt`, `access_control`, `trk_pct`, `railroad_crossing`, `total_paved_width`, `avg_d`,
and `bike_lane_share`.

`length` and `aadt` must be positive because the model uses log transforms. Missing values must
be resolved through a documented upstream rule. The software does not fabricate AADT, fill
missing segment-years, or silently drop incomplete model covariates.

## Geometry

The geometry input must have a declared CRS, non-empty features, and a segment identifier column
(default `segid`). Duplicate features are dissolved by segment. Queen or rook contiguity is
exported as a symmetric binary sparse Matrix Market file with a separate ordered label file.
For line-based road networks, inspect the resulting island and edge counts: geometric
contiguity is a modeling choice and may differ from navigable network connectivity.

## Model panel output

The processed panel preserves every source covariate and adds `CRASHCOUNT`, the number of unique
eligible crash records linked to each segment-year. Segment-years with no linked event receive a
count of zero only when that segment-year already exists in the supplied panel.

