# Source and acquisition manifest

The original analysis used 2013–2023 Pennsylvania crash extracts, associated annual roadway
tables, an RMS-derived segment panel, and a 2023 state-road geometry snapshot. Those files are
intentionally absent here. Obtain fresh or archived copies from the provider, retain their
metadata, and review the provider's current use and redistribution terms before analysis.

| Input | Analysis role | Original vintage | Official starting point | Included? |
|---|---|---:|---|---:|
| PennDOT crash incident details | Crash identifiers, year, heavy-truck involvement, intersection type | 2013–2023 | [PA Open Data: Crash Incident Details CY 1997–Current](https://data.pa.gov/Public-Safety/Crash-Incident-Details-CY-1997-Current-Annual-Coun/dc5b-gebx) | No |
| PennDOT crash roadway table | Connects each crash record number (`CRN`) to county, route, and segment fields | 2013–2023 | [Pennsylvania Crash Information Tool](https://crashinfo.penndot.pa.gov/) | No |
| PennDOT RMS state-road geometry | Segment geometry and topology for spatial weights | 2023 snapshot | [PASDA: Pennsylvania state roads](https://www.pasda.psu.edu/uci/DataSummary.aspx?dataset=54) and its historic-data archive | No |
| Segment-year covariate panel | Exposure and road-design variables used by the count models | 2013–2023 | Project-derived input; no redistributable source package was established | No |
| Census tract boundaries | Optional cartographic or tract-level sensitivity analysis; not required by the cleaned segment pipeline | 2020 | [U.S. Census Bureau TIGER/Line](https://www.census.gov/geographies/mapping-files/2020/geo/tiger-line-file.html) | No |

## Expected local layout

```text
data/
  raw/
    CRASH_2013.csv ... CRASH_2023.csv
    ROADWAY_2013.csv ... ROADWAY_2023.csv
    segment_panel.csv
    state_road_segments.gpkg
  processed/
    model_panel.csv
    preprocessing_audit.json
    adjacency.mtx
    segment_ids.csv
    adjacency_metadata.json
```

## Provenance checklist

For each acquisition, record the download URL, access date, provider version or snapshot date,
original filename, SHA-256 digest, and any provider terms. Never silently replace a historic
vintage with a current service response. PCIT and other live services can change, and PennDOT
notes that map-based crash locations are approximate; do not treat them as survey-grade points.

This project does not use OpenStreetMap. If an OSM layer is added later, display the required
OpenStreetMap contributor attribution and document the Open Database License obligations.

