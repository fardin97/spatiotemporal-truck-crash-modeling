from __future__ import annotations

import tempfile
import unittest
from pathlib import Path

try:
    from truck_crash_modeling.adjacency import build_contiguity, export_contiguity
except ModuleNotFoundError:  # Allows core preprocessing tests without optional GIS wheels.
    build_contiguity = None
    export_contiguity = None

FIXTURES = Path(__file__).parent / "fixtures"


@unittest.skipIf(build_contiguity is None, "GIS dependencies are not installed")
class AdjacencyTests(unittest.TestCase):
    def test_exports_symmetric_sparse_queen_matrix(self) -> None:
        matrix, labels, metadata = build_contiguity(FIXTURES / "segments.geojson")
        self.assertEqual(matrix.shape, (4, 4))
        self.assertEqual(labels, sorted(labels))
        self.assertEqual((matrix != matrix.transpose()).nnz, 0)
        self.assertEqual(int(matrix.diagonal().sum()), 0)
        self.assertTrue(metadata["symmetric"])
        with tempfile.TemporaryDirectory() as directory:
            export_contiguity(matrix, labels, metadata, Path(directory))
            self.assertTrue((Path(directory) / "adjacency.mtx").is_file())
            self.assertTrue((Path(directory) / "segment_ids.csv").is_file())


if __name__ == "__main__":
    unittest.main()

