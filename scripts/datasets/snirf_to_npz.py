"""Turn SNIRF files into plain .npz files that MuFuse reads (016 decision 4).

SNIRF is HDF5, and h5py has no wheel for the Python MuFuse runs on, so this one step runs under
Python 3.13 with its own two packages, outside the project:

    uv run --no-project --python 3.13 --with h5py --with numpy python -I \
        scripts/datasets/snirf_to_npz.py <folder>

Every `*.snirf` under the folder gets a `.npz` beside it with: `t` (s), `intensity` (samples,
channels), per channel `source`, `detector` and `wavelength` (nm), the probe's `source_pos` and
`detector_pos` (3D) and `length_unit`. Only numbers are written; nothing is read back as code.
"""

from __future__ import annotations

import sys
from pathlib import Path

import h5py  # type: ignore[import-not-found]
import numpy as np


def text(value: object) -> str:
    return value.decode() if isinstance(value, bytes) else str(value)


def convert(path: Path) -> Path:
    with h5py.File(path, "r") as f:
        nirs = f["nirs"]
        data = nirs["data1"]
        wavelengths = np.asarray(nirs["probe/wavelengths"][()], dtype=np.float64)
        lists = sorted(
            (k for k in data if k.startswith("measurementList")),
            key=lambda k: int(k.removeprefix("measurementList")),
        )
        source = np.array([int(data[k]["sourceIndex"][()]) for k in lists])
        detector = np.array([int(data[k]["detectorIndex"][()]) for k in lists])
        wavelength = np.array([wavelengths[int(data[k]["wavelengthIndex"][()]) - 1] for k in lists])
        unit = (
            text(nirs["metaDataTags/LengthUnit"][()]) if "metaDataTags/LengthUnit" in nirs else ""
        )
        out = path.with_suffix(".npz")
        np.savez(
            out,
            t=np.asarray(data["time"][()], dtype=np.float64),
            intensity=np.asarray(data["dataTimeSeries"][()], dtype=np.float64),
            source=source,
            detector=detector,
            wavelength=wavelength,
            source_pos=np.asarray(nirs["probe/sourcePos3D"][()], dtype=np.float64),
            detector_pos=np.asarray(nirs["probe/detectorPos3D"][()], dtype=np.float64),
            length_unit=np.array(unit),
        )
    return out


def main() -> None:
    folder = Path(sys.argv[1])
    files = sorted(folder.rglob("*.snirf"))
    for i, path in enumerate(files, 1):
        if not path.with_suffix(".npz").exists():
            convert(path)
        if i % 50 == 0 or i == len(files):
            print(f"{i} of {len(files)} converted")


if __name__ == "__main__":
    main()
