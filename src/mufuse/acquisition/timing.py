"""Turn jittery arrival-time stamps into a smooth, strictly increasing sample clock.

BrainFlow stamps Athena samples with host arrival time: samples from one BLE packet share a
timestamp and packets jitter by tens of ms (measured: ~24% duplicate EEG timestamps, max jitter
~79 ms). Dropping duplicates loses real data; using them raw breaks spectral analysis. Instead
each sample advances by the nominal period, nudged a little toward the host time so the clock
cannot drift. A jump larger than `gap_s` is treated as a real data gap and re-anchored, never
smoothed over (constitution IV).

Limitation: without device-side counters a long BLE stall followed by a burst of delayed
samples looks like a gap; the error then decays within about 1/alpha samples.
"""

from __future__ import annotations

import math

import numpy as np

from mufuse.acquisition.types import FloatArray, SampleClock

TIMING_VERSION = "2"  # honour gaps between arrivals even after a burst of duplicate stamps
GAP_S = 0.25
# Both sample clocks (Retimer here, device_clock in datasets/ravi.py) are built from the times at
# which packets reached the computer, so they are host clocks, whatever drove the sampling.
RETIMED_UNIX = SampleClock(source="host", epoch="unix", retimed=True, gap_threshold_s=GAP_S)


def after_gap(previous: float, arrival: float, gap_s: float = GAP_S) -> float:
    """Anchor to the host clock, keeping the gap visible even if a burst ran ahead of it."""
    if arrival - previous > gap_s:
        return arrival
    # Quality checks split on a step strictly greater than gap_s. Leave room for rounding
    # both here when adding the limit and there when subtracting the previous timestamp.
    return math.nextafter(previous + gap_s, math.inf, steps=2)


class Retimer:
    def __init__(self, sampling_rate: float, *, alpha: float = 0.01, gap_s: float = GAP_S) -> None:
        self._period = 1.0 / sampling_rate
        self._alpha = alpha
        self._gap_s = gap_s
        self._last: float | None = None
        self._latest_host: float | None = None

    def retime(self, host_ts: FloatArray) -> FloatArray:
        out = np.empty(host_ts.shape, dtype=np.float64)
        t, latest_host = self._last, self._latest_host
        for i, host in enumerate(host_ts.tolist()):
            if t is None or latest_host is None:
                t = host
            elif host - latest_host > self._gap_s:
                t = after_gap(t, host, self._gap_s)
            elif host - (t + self._period) > self._gap_s:
                # Several short delays can add up even if no one arrival crosses the limit.
                t = host
            else:
                expected = t + self._period
                nudged = expected + self._alpha * (host - expected)
                t = max(nudged, t + 0.5 * self._period)
            out[i] = t
            # An older packet must not turn the next on-time arrival into a pause.
            latest_host = host if latest_host is None else max(latest_host, host)
        self._last, self._latest_host = t, latest_host
        return out
