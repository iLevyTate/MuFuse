"""Turn BrainFlow's jittery stamps into a smooth, strictly increasing sample clock.

BrainFlow has no time from the headset. It stamps a packet when it reaches the computer
(`get_sample_timestamp` in its muse_athena.cpp, read at 5.24.0): the first subpacket of a sensor in
a packet is counted on from the previous packet's arrival at the nominal rate, and every later one
repeats the packet's own arrival. Packets jitter by tens of ms (measured: ~24% duplicate EEG
timestamps, max jitter ~79 ms). Dropping duplicates loses real data; using them raw breaks spectral
analysis. Instead each sample advances by the nominal period, nudged a little toward the host time
so the clock cannot drift.

Whether samples are missing is read from the headset's own counters (`loss.py`), not guessed from
the arrivals: the clock steps over a hole by exactly the samples that were lost, so a gap starts at
the first lost sample and its length does not depend on when the next packet came. A step larger
than `gap_s` is a gap to every reader and is never smoothed over (constitution IV). Packets that
come late with nothing missing are a delay, not a gap.

Without counters, as in the public datasets, a jump between arrivals larger than `gap_s` is the only
sign of a gap. A stall followed by a burst of delayed samples then looks like one too.
"""

from __future__ import annotations

import math

import numpy as np

from mufuse.acquisition.loss import LONGEST_LOSS_S, SubpacketCounter
from mufuse.acquisition.types import FloatArray, SampleClock

TIMING_VERSION = "3"  # step over a hole by the samples the headset's counters say were lost
ARRIVAL_TIMING_VERSION = "2"  # gaps from arrivals alone: the dataset imports, which have no counter
GAP_S = 0.25
# Both sample clocks (Retimer here, device_clock in datasets/ravi.py) are anchored to the times at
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
    """One stream of one connection. `packages` are BrainFlow's package numbers, one per sample."""

    def __init__(self, sampling_rate: float, *, alpha: float = 0.01, gap_s: float = GAP_S) -> None:
        self._period = 1.0 / sampling_rate
        self._alpha = alpha
        self._gap_s = gap_s
        self._last: float | None = None
        self._latest_host: float | None = None
        self._counter = SubpacketCounter(sampling_rate)
        self._counted = True  # the counters have not contradicted the arrivals
        self._claimed = False  # a hole was stepped over and no arrival has confirmed it yet
        self._stale = False  # this subpacket's stamps are counted on from before the hole
        self._late = 0  # samples in a row that came late with nothing missing ...
        self._late_by = 0.0  # ... and how late the first of them was

    @property
    def lost_subpackets(self) -> int:
        return self._counter.lost

    def retime(self, host_ts: FloatArray, packages: FloatArray | None = None) -> FloatArray:
        out = np.empty(host_ts.shape, dtype=np.float64)
        numbers = None if packages is None else packages.tolist()
        t, latest_host = self._last, self._latest_host
        for i, host in enumerate(host_ts.tolist()):
            missing = None if numbers is None else self._counter.step(numbers[i])
            if numbers is None or not math.isfinite(numbers[i]):
                self._counted = False
            if t is None or latest_host is None:
                t = host
            elif self._counted:
                t = self._by_counter(t, host, missing)
            elif host - latest_host > self._gap_s:
                t = after_gap(t, host, self._gap_s)
            elif host - (t + self._period) > self._gap_s:
                # Several short delays can add up even if no one arrival crosses the limit.
                t = host
            else:
                t = self._nudged(t, host)
            out[i] = t
            # An older packet must not turn the next on-time arrival into a pause.
            latest_host = host if latest_host is None else max(latest_host, host)
        self._last, self._latest_host = t, latest_host
        return out

    def _nudged(self, t: float, host: float) -> float:
        expected = t + self._period
        return max(expected + self._alpha * (host - expected), t + 0.5 * self._period)

    def _by_counter(self, t: float, host: float, missing: int | None) -> float:
        """The next sample's time when `missing` samples (None: same subpacket) came before it."""
        in_stale = self._stale and missing is None
        if self._claimed and not in_stale and t - host > self._gap_s:
            # No sample arrives before it is taken, so the last hole cannot have been that long:
            # these numbers are not the counters they should be. Go by the arrivals from here on.
            self._counted = False
            return self._nudged(t, host)
        self._stale = in_stale or bool(missing)
        if self._stale:
            self._claimed = True
            return t + (1 + (missing or 0)) * self._period
        late = host - (t + self._period)
        if late <= self._gap_s:
            self._claimed, self._late = False, 0
            return self._nudged(t, host)
        # Late with nothing missing: keep the pace, since a burst catches up as fast as it is read
        # out. If that takes too long the headset or a clock stopped without the counter showing it.
        if self._late == 0:
            self._late_by = late
        self._late += 1
        if late > LONGEST_LOSS_S or self._late * self._period > 2 * self._late_by + 1:
            self._late = 0
            return host
        return t + self._period
