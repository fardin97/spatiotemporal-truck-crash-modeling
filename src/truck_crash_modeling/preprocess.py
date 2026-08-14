"""Build a documented segment-year modeling panel from annual PennDOT-style extracts."""

from __future__ import annotations

import json
import re
from collections.abc import Iterable
from pathlib import Path
from typing import Any

import pandas as pd

CRASH_REQUIRED = {"CRN", "CRASH_YEAR", "HEAVY_TRUCK_COUNT", "INTERSECT_TYPE"}
ROADWAY_REQUIRED = {"CRN", "ROUTE", "SEGMENT"}
PANEL_REQUIRED = {"segid", "year"}
YEAR_PATTERN = re.compile(r"(?:19|20)\d{2}")


def _require_columns(frame: pd.DataFrame, required: set[str], label: str) -> None:
    missing = sorted(required.difference(frame.columns))
    if missing:
        raise ValueError(f"{label} is missing required columns: {', '.join(missing)}")


def _digits(value: object, width: int, label: str) -> str:
    if pd.isna(value):
        raise ValueError(f"{label} contains a missing value")
    text = str(value).strip()
    if re.fullmatch(r"\d+\.0+", text):
        text = text.split(".", maxsplit=1)[0]
    if not text.isdigit():
        raise ValueError(f"{label} must contain digits only; received {value!r}")
    if len(text) > width:
        raise ValueError(f"{label} value {value!r} exceeds {width} digits")
    return text.zfill(width)


def normalize_segment_id(value: object) -> str:
    """Return the PennDOT county-route-segment key as a zero-padded 10-digit string."""

    return _digits(value, width=10, label="segid")


def construct_segment_id(
    frame: pd.DataFrame,
    *,
    county_column: str,
    route_column: str = "ROUTE",
    segment_column: str = "SEGMENT",
) -> pd.Series:
    """Construct stable ``CCRRRRSSSS`` identifiers without losing leading zeroes."""

    for column in (county_column, route_column, segment_column):
        if column not in frame.columns:
            raise ValueError(f"roadway data is missing required column: {column}")
    county = frame[county_column].map(lambda value: _digits(value, 2, county_column))
    route = frame[route_column].map(lambda value: _digits(value, 4, route_column))
    segment = frame[segment_column].map(lambda value: _digits(value, 4, segment_column))
    return county + route + segment


def _year_from_path(path: Path) -> int:
    matches = YEAR_PATTERN.findall(path.stem)
    # findall on this non-capturing expression returns complete matches
    if len(matches) != 1:
        raise ValueError(f"expected exactly one four-digit year in filename: {path.name}")
    return int(matches[0])


def _read_annual_files(paths: Iterable[Path], *, label: str) -> pd.DataFrame:
    frames: list[pd.DataFrame] = []
    for path in sorted(Path(item) for item in paths):
        year = _year_from_path(path)
        frame = pd.read_csv(path, low_memory=False)
        frame["_source_year"] = year
        frame["_source_file"] = path.name
        frames.append(frame)
    if not frames:
        raise ValueError(f"no {label} files were supplied")
    return pd.concat(frames, ignore_index=True, sort=False)


def _coerce_crn(series: pd.Series) -> pd.Series:
    values = series.astype("string").str.strip().str.replace(r"\.0+$", "", regex=True)
    if values.isna().any() or (values == "").any():
        raise ValueError("CRN contains missing or empty values")
    return values


def assemble_model_panel(
    *,
    crash_paths: Iterable[Path],
    roadway_paths: Iterable[Path],
    segment_panel_path: Path,
    midblock_only: bool = True,
) -> tuple[pd.DataFrame, dict[str, Any]]:
    """Link heavy-truck crashes to road segments and aggregate counts by segment-year.

    The supplied segment panel is authoritative for exposure and roadway covariates. This
    function never extrapolates AADT or fabricates missing segment-years. Ambiguous crash-to-
    segment links are omitted and counted in the returned audit report.
    """

    crash_paths = [Path(path) for path in crash_paths]
    roadway_paths = [Path(path) for path in roadway_paths]
    crashes = _read_annual_files(crash_paths, label="crash")
    roadways = _read_annual_files(roadway_paths, label="roadway")
    panel = pd.read_csv(segment_panel_path, low_memory=False)

    _require_columns(crashes, CRASH_REQUIRED, "crash data")
    _require_columns(roadways, ROADWAY_REQUIRED, "roadway data")
    _require_columns(panel, PANEL_REQUIRED, "segment panel")

    crashes["CRN"] = _coerce_crn(crashes["CRN"])
    roadways["CRN"] = _coerce_crn(roadways["CRN"])

    crash_year = pd.to_numeric(crashes["CRASH_YEAR"], errors="raise").astype(int)
    mismatched_years = crash_year.ne(crashes["_source_year"])
    if mismatched_years.any():
        examples = crashes.loc[mismatched_years, ["_source_file", "CRASH_YEAR"]].head(5)
        raise ValueError(
            "crash year does not match source filename:\n" + examples.to_string(index=False)
        )
    crashes["year"] = crash_year

    heavy_mask = pd.to_numeric(crashes["HEAVY_TRUCK_COUNT"], errors="coerce").fillna(0).gt(0)
    heavy = crashes.loc[heavy_mask].copy()
    heavy_before_midblock = len(heavy)
    if midblock_only:
        intersect_type = (
            heavy["INTERSECT_TYPE"].astype("string").str.strip().str.replace(r"^0+", "", regex=True)
        )
        heavy = heavy.loc[intersect_type.isin(["", "0"])].copy()

    county_column = "RDWY_COUNTY" if "RDWY_COUNTY" in roadways.columns else "COUNTY"
    roadways["segid"] = construct_segment_id(roadways, county_column=county_column)
    roadways["year"] = roadways["_source_year"].astype(int)

    # A crash may have duplicate roadway rows for the same segment. Those are safe to collapse.
    links = roadways[["CRN", "year", "segid"]].drop_duplicates()
    distinct_links = links.groupby(["CRN", "year"], observed=True)["segid"].nunique()
    ambiguous_keys = distinct_links[distinct_links.gt(1)].index
    events = heavy[["CRN", "year"]].drop_duplicates()
    event_index = events.set_index(["CRN", "year"]).index
    ambiguous_event_count = int(event_index.isin(ambiguous_keys).sum())
    ambiguous = links.set_index(["CRN", "year"]).index.isin(ambiguous_keys)
    links = links.loc[~ambiguous].copy()

    linked = events.merge(links, on=["CRN", "year"], how="left", validate="one_to_one")
    excluded_link_failures = int(linked["segid"].isna().sum())
    unmatched_events = excluded_link_failures - ambiguous_event_count
    linked = linked.dropna(subset=["segid"])
    counts = (
        linked.groupby(["segid", "year"], as_index=False, observed=True)
        .size()
        .rename(columns={"size": "CRASHCOUNT"})
    )

    panel["segid"] = panel["segid"].map(normalize_segment_id)
    panel["year"] = pd.to_numeric(panel["year"], errors="raise").astype(int)
    duplicates = panel.duplicated(["segid", "year"], keep=False)
    if duplicates.any():
        sample = panel.loc[duplicates, ["segid", "year"]].head(5)
        raise ValueError(
            "segment panel has duplicate segment-years:\n" + sample.to_string(index=False)
        )

    result = panel.merge(counts, on=["segid", "year"], how="left", validate="one_to_one")
    result["CRASHCOUNT"] = result["CRASHCOUNT"].fillna(0).astype(int)
    result = result.sort_values(["segid", "year"], kind="stable").reset_index(drop=True)

    linked_keys = set(zip(result["segid"], result["year"], strict=False))
    counts_outside_panel = int(
        sum(
            (segid, year) not in linked_keys
            for segid, year in counts[["segid", "year"]].itertuples(index=False)
        )
    )

    report: dict[str, Any] = {
        "crash_files": [path.name for path in sorted(crash_paths)],
        "roadway_files": [path.name for path in sorted(roadway_paths)],
        "segment_panel_file": Path(segment_panel_path).name,
        "raw_crash_rows": int(len(crashes)),
        "heavy_truck_crash_rows": int(heavy_before_midblock),
        "eligible_crash_rows": int(len(heavy)),
        "eligible_crash_events": int(len(events)),
        "midblock_only": midblock_only,
        "ambiguous_crash_events": ambiguous_event_count,
        "unmatched_crash_events": unmatched_events,
        "excluded_link_failures_total": excluded_link_failures,
        "linked_crash_events": int(len(linked)),
        "segment_year_rows": int(len(result)),
        "crash_count_cells_outside_panel": counts_outside_panel,
        "aadt_imputation": "none",
    }
    return result, report


def write_audit_report(report: dict[str, Any], path: Path) -> None:
    """Write a stable, human-readable JSON audit report."""

    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(report, indent=2, sort_keys=True) + "\n", encoding="utf-8")
