from __future__ import annotations

import unittest
from pathlib import Path

import pandas as pd

from truck_crash_modeling.preprocess import (
    assemble_model_panel,
    construct_segment_id,
    normalize_segment_id,
)

FIXTURES = Path(__file__).parent / "fixtures"


class SegmentIdentifierTests(unittest.TestCase):
    def test_normalizes_numeric_identifier_without_losing_county_zero(self) -> None:
        self.assertEqual(normalize_segment_id(100490010), "0100490010")

    def test_constructs_fixed_width_identifier(self) -> None:
        frame = pd.DataFrame({"county": [1], "ROUTE": [49], "SEGMENT": [10]})
        actual = construct_segment_id(frame, county_column="county")
        self.assertEqual(actual.iloc[0], "0100490010")


class PanelAssemblyTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.panel, cls.report = assemble_model_panel(
            crash_paths=[FIXTURES / "CRASH_2020.csv", FIXTURES / "CRASH_2021.csv"],
            roadway_paths=[FIXTURES / "ROADWAY_2020.csv", FIXTURES / "ROADWAY_2021.csv"],
            segment_panel_path=FIXTURES / "segment_panel.csv",
            midblock_only=True,
        )

    def test_counts_only_linked_midblock_heavy_truck_events(self) -> None:
        counts = self.panel.set_index(["segid", "year"])["CRASHCOUNT"]
        self.assertEqual(counts.loc[("0100490010", 2020)], 1)
        self.assertEqual(counts.loc[("0100490010", 2021)], 1)
        self.assertEqual(counts.loc[("0201000020", 2021)], 1)
        self.assertEqual(int(counts.sum()), 3)

    def test_reports_ambiguous_and_unlinked_events(self) -> None:
        self.assertEqual(self.report["ambiguous_crash_events"], 1)
        self.assertEqual(self.report["unmatched_crash_events"], 1)
        self.assertEqual(self.report["excluded_link_failures_total"], 2)
        self.assertEqual(self.report["aadt_imputation"], "none")

    def test_preserves_observed_panel_exposure(self) -> None:
        aadt = self.panel.set_index(["segid", "year"])["aadt"]
        self.assertEqual(aadt.loc[("0100490010", 2020)], 5000)
        self.assertEqual(aadt.loc[("0100490010", 2021)], 5100)


if __name__ == "__main__":
    unittest.main()
