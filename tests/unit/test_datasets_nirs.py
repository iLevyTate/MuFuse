"""016 stage d: ds007554 fNIRS runs read from their .npz and events files."""

from __future__ import annotations

from pathlib import Path

import numpy as np
import pytest

from mufuse.datasets.openneuro_nirs import load_run, onset_of, runs


def _run(root: Path, unit_cm: float = 1.0, start: float = 0.0) -> Path:
    folder = root / "sub-003" / "ses-02" / "nirs"
    folder.mkdir(parents=True)
    t = start + np.arange(0, 215, 0.1)
    # channels: S1-D1 and S2-D1 prefrontal, S9-D3 motor; two wavelengths each
    source = np.array([1, 1, 2, 2, 9, 9])
    detector = np.array([1, 1, 1, 1, 3, 3])
    wavelength = np.array([850.0, 760.0, 850.0, 760.0, 850.0, 760.0])
    intensity = np.column_stack([np.full(t.size, 1.0 + k) for k in range(6)])
    source_pos = np.zeros((9, 3))
    source_pos[0] = [3.0, 0.0, 0.0]
    source_pos[1] = [0.0, 4.0, 0.0]
    detector_pos = np.zeros((3, 3))
    path = folder / "sub-003_ses-02_task-nback_nirs.npz"
    np.savez(
        path,
        t=t,
        intensity=intensity,
        source=source,
        detector=detector,
        wavelength=wavelength,
        source_pos=source_pos * unit_cm,
        detector_pos=detector_pos,
        length_unit=np.array("mm"),
    )
    (folder / "sub-003_ses-02_task-nback_events.tsv").write_text(
        "onset\tduration\ttrial_type\n25\t0.5\tstart\n26\t1.5\ttarget\n", encoding="utf-8"
    )
    return path


def test_a_run_has_its_prefrontal_channels_onset_and_distances(tmp_path: Path) -> None:
    path = _run(tmp_path)
    assert runs(tmp_path) == [path]
    run = load_run(path)
    assert (run.subject, run.session, run.task) == ("sub-003", "ses-02", "nback")
    assert run.onset == 25.0
    assert abs(run.rate - 10.0) < 1e-6
    assert [(c.source, c.detector) for c in run.channels] == [(1, 1), (2, 1)]
    assert [c.distance_cm for c in run.channels] == [3.0, 4.0]
    assert run.channels[0].short[0] == 2.0  # the 760 nm column
    assert run.channels[0].long[0] == 1.0


def test_distances_given_in_mm_are_read_as_cm(tmp_path: Path) -> None:
    run = load_run(_run(tmp_path, unit_cm=10.0))
    assert [c.distance_cm for c in run.channels] == [3.0, 4.0]


def test_events_without_start_use_the_first_event(tmp_path: Path) -> None:
    events = tmp_path / "e.tsv"
    events.write_text("onset\tduration\ttrial_type\n12.5\t1\ttarget\n", encoding="utf-8")
    assert onset_of(events) == 12.5
    events.write_text("onset\tduration\ttrial_type\n", encoding="utf-8")
    with pytest.raises(ValueError, match="no events"):
        onset_of(events)


def test_other_files_are_refused(tmp_path: Path) -> None:
    with pytest.raises(ValueError, match="not a ds007554"):
        load_run(tmp_path / "something.npz")


def test_a_file_whose_clock_starts_late_counts_from_its_first_sample(tmp_path: Path) -> None:
    run = load_run(_run(tmp_path, start=10263.3))
    assert run.t[0] == 0.0
    assert run.onset == 25.0
