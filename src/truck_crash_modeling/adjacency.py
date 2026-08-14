"""Create sparse, labeled contiguity matrices from segment geometries."""

from __future__ import annotations

import json
from pathlib import Path

import geopandas as gpd
import numpy as np
import pandas as pd
from libpysal.weights import Queen, Rook
from scipy import io, sparse

from .preprocess import normalize_segment_id


def build_contiguity(
    roads_path: Path,
    *,
    id_column: str = "segid",
    method: str = "queen",
) -> tuple[sparse.csr_matrix, list[str], dict[str, object]]:
    """Build a symmetric binary adjacency matrix in a deterministic segment order."""

    roads = gpd.read_file(roads_path)
    if id_column not in roads.columns:
        raise ValueError(f"geometry file is missing identifier column: {id_column}")
    if roads.crs is None:
        raise ValueError(
            "geometry file has no CRS; assign its source CRS before building adjacency"
        )
    if roads.geometry.isna().any() or roads.geometry.is_empty.any():
        raise ValueError("geometry file contains missing or empty geometries")

    roads = roads[[id_column, "geometry"]].copy()
    roads[id_column] = roads[id_column].map(normalize_segment_id)
    roads = roads.dissolve(by=id_column, as_index=False).sort_values(id_column, kind="stable")
    roads = roads.set_index(id_column, drop=True)
    if roads.index.duplicated().any():
        raise ValueError("segment identifiers remain duplicated after dissolving geometries")

    constructors = {"queen": Queen, "rook": Rook}
    if method not in constructors:
        raise ValueError(f"method must be one of: {', '.join(sorted(constructors))}")
    weights = constructors[method].from_dataframe(roads, use_index=True, silence_warnings=True)
    labels = [str(value) for value in weights.id_order]

    matrix = weights.sparse.astype(np.int8).tocsr()
    matrix.setdiag(0)
    matrix.eliminate_zeros()
    matrix = matrix.maximum(matrix.transpose()).tocsr()

    degrees = np.asarray(matrix.sum(axis=1)).ravel()
    metadata: dict[str, object] = {
        "method": method,
        "segment_count": int(matrix.shape[0]),
        "undirected_edge_count": int(matrix.nnz // 2),
        "island_count": int(np.count_nonzero(degrees == 0)),
        "crs": str(roads.crs),
        "binary": True,
        "symmetric": bool((matrix != matrix.transpose()).nnz == 0),
        "self_loops": False,
    }
    return matrix, labels, metadata


def export_contiguity(
    matrix: sparse.csr_matrix,
    labels: list[str],
    metadata: dict[str, object],
    output_dir: Path,
) -> None:
    """Export Matrix Market, label, and metadata files without a dense intermediate."""

    output_dir = Path(output_dir)
    output_dir.mkdir(parents=True, exist_ok=True)
    io.mmwrite(output_dir / "adjacency.mtx", matrix)
    pd.DataFrame({"segid": labels}).to_csv(output_dir / "segment_ids.csv", index=False)
    (output_dir / "adjacency_metadata.json").write_text(
        json.dumps(metadata, indent=2, sort_keys=True) + "\n", encoding="utf-8"
    )
