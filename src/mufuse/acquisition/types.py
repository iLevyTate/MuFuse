"""Core acquisition value types shared by every headband source."""

from __future__ import annotations

from dataclasses import dataclass, field
from enum import StrEnum
from typing import Literal

import numpy as np
from numpy.typing import NDArray

FloatArray = NDArray[np.float64]


class StreamKind(StrEnum):
    EEG = "eeg"
    MOTION = "motion"
    OPTICS = "optics"


@dataclass(frozen=True)
class StreamSpec:
    kind: StreamKind
    channel_names: tuple[str, ...]
    sampling_rate: float
    units: tuple[str, ...]
    # One step of the device's own number, in `units`, per channel (None: no fixed scale).
    # None for the whole stream: the source does not state one.
    lsb: tuple[float | None, ...] | None = None
    arrivals: bool = False  # its chunks carry `arrivals`, and a recording keeps them

    def __post_init__(self) -> None:
        if self.sampling_rate <= 0:
            raise ValueError("sampling_rate must be positive")
        if len(self.units) != len(self.channel_names):
            raise ValueError("units must have one entry per channel")
        if self.lsb is not None and len(self.lsb) != len(self.channel_names):
            raise ValueError("lsb must have one entry per channel")


@dataclass(frozen=True)
class Chunk:
    """Samples from one stream: timestamps (n,) on the session clock and data (n, channels)."""

    kind: StreamKind
    timestamps: FloatArray
    data: FloatArray
    # (n, 2): the driver's own stamp and package number of each sample, before any retiming.
    arrivals: FloatArray | None = None

    def __post_init__(self) -> None:
        if self.arrivals is not None and self.arrivals.shape != (self.data.shape[0], 2):
            raise ValueError("arrivals must have one stamp and one package number per sample")
        if self.data.ndim != 2:
            raise ValueError("data must be 2-D (samples, channels)")
        if self.timestamps.shape[0] != self.data.shape[0]:
            raise ValueError("timestamps and data must have the same number of samples")
        if self.timestamps.size > 1 and not bool(np.all(np.diff(self.timestamps) > 0)):
            raise ValueError("timestamps must be strictly increasing")

    @property
    def n_samples(self) -> int:
        return int(self.timestamps.shape[0])


@dataclass(frozen=True)
class SampleClock:
    """What the stored sample times are, so a reader need not know the source."""

    source: Literal["host", "device"]  # whose clock they come from
    epoch: Literal["unix"] | None  # what the seconds count from; None: not stated
    retimed: bool  # evened out from arrival times, not stored as they came
    gap_threshold_s: float | None  # a longer pause between arrivals stays a gap; None: no rule


@dataclass(frozen=True)
class DeviceInfo:
    name: str
    preset: str
    driver: str
    address: str | None = None
    firmware: str | None = None
    extra: dict[str, str] = field(default_factory=dict[str, str])
    clock: SampleClock | None = None


class SourceError(RuntimeError):
    """Raised when a source cannot connect or loses the device unrecoverably."""
