"""The public datasets 016 uses, each with its licence and the checksum its host publishes."""

from __future__ import annotations

from dataclasses import dataclass


@dataclass(frozen=True)
class Dataset:
    name: str
    title: str
    url: str
    file: str  # what is downloaded
    checksum: str  # "md5:<hex>" (Zenodo publishes md5) or "sha256:<hex>"
    licence: str
    mb: int


DATASETS = {
    d.name: d
    for d in (
        Dataset(
            "ravi-athena",
            "Muse S Athena EEG, PPG and webcam recordings with ECG reference (Ravi, v2.1)",
            "https://zenodo.org/records/23744414/files/failure-recordings-v2.1.zip?download=1",
            "failure-recordings-v2.1.zip",
            "md5:32b8a034e29d6370e7deb3530b6c1558",
            "CC BY 4.0",
            38,
        ),
        Dataset(
            "heroic",
            "HEROIC: remote collection of EEG with consumer-grade wearables (Muse 2 data only)",
            "https://zenodo.org/records/11493897/files/public_software_paper_data.zip?download=1",
            "public_software_paper_data.zip",
            "md5:5335b561341914b03762594756967d2d",
            "CC BY 4.0 (data; its software is GPL and is not used)",
            86,
        ),
    )
}
