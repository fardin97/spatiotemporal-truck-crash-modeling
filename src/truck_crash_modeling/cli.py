"""Command-line entry points for data preparation and adjacency construction."""

from __future__ import annotations

import argparse
import glob
from pathlib import Path

from .preprocess import assemble_model_panel, write_audit_report


def _paths(pattern: str) -> list[Path]:
    return [Path(path) for path in sorted(glob.glob(pattern))]


def _build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(prog="truck-crash")
    subparsers = parser.add_subparsers(dest="command", required=True)

    prep = subparsers.add_parser("preprocess", help="build the segment-year modeling panel")
    prep.add_argument("--crash-glob", required=True)
    prep.add_argument("--roadway-glob", required=True)
    prep.add_argument("--segment-panel", type=Path, required=True)
    prep.add_argument("--output", type=Path, required=True)
    prep.add_argument("--audit-report", type=Path, required=True)
    prep.add_argument(
        "--include-intersections",
        action="store_true",
        help="include intersection crashes; the default retains midblock crashes only",
    )

    adjacency = subparsers.add_parser("adjacency", help="build sparse segment contiguity")
    adjacency.add_argument("--roads", type=Path, required=True)
    adjacency.add_argument("--id-column", default="segid")
    adjacency.add_argument("--method", choices=["queen", "rook"], default="queen")
    adjacency.add_argument("--output-dir", type=Path, required=True)
    return parser


def main(argv: list[str] | None = None) -> int:
    args = _build_parser().parse_args(argv)
    if args.command == "preprocess":
        panel, report = assemble_model_panel(
            crash_paths=_paths(args.crash_glob),
            roadway_paths=_paths(args.roadway_glob),
            segment_panel_path=args.segment_panel,
            midblock_only=not args.include_intersections,
        )
        args.output.parent.mkdir(parents=True, exist_ok=True)
        panel.to_csv(args.output, index=False)
        write_audit_report(report, args.audit_report)
        return 0

    from .adjacency import build_contiguity, export_contiguity

    matrix, labels, metadata = build_contiguity(
        args.roads, id_column=args.id_column, method=args.method
    )
    export_contiguity(matrix, labels, metadata, args.output_dir)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

