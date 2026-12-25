"""Loss on the headset link, counted from the Athena's per-sensor subpacket counter.

BrainFlow's package number is `(packet counter << 8) | subpacket counter`. The high bytes are a
16-bit counter of BLE packets that runs without gaps across all sensors, so a hole in it is loss
in transport (radio or PC). The low byte is the per-sensor subpacket counter, numbered on the
headset side: it goes up by one per subpacket of a sensor and wraps at 256. A hole in the low byte
is a subpacket of that sensor that never arrived, whichever side lost it. The low byte alone cannot
tell a hole from one 256 subpackets longer (2 s of EEG), so the packet counter settles that.
"""

from __future__ import annotations

import math

# The supervisor replaces a connection that is silent for 3 s, so a longer hole within one is a
# counter that started over, not loss.
LONGEST_LOSS_S = 5.0
MIN_PACKETS = 64  # about half a second: enough to know how many packets carry this sensor


class SubpacketCounter:
    """Follows the package numbers of one stream on one connection."""

    def __init__(self, sampling_rate: float) -> None:
        self.lost = 0  # subpackets that never arrived
        self._longest = LONGEST_LOSS_S * sampling_rate
        self._previous: int | None = None
        self._samples = 0  # of the subpacket being read
        self._packets = self._subpackets = 0  # how far each counter has gone, for their ratio

    def step(self, package: float) -> int | None:
        """The samples missing just before this one; None: it is in the same subpacket as the
        sample before, so nothing can be missing."""
        if not math.isfinite(package):
            self._previous = None  # nothing to compare the next one with
            return 0
        number = int(package)
        previous, self._previous = self._previous, number
        if number == previous:
            self._samples += 1
            return None
        size, self._samples = self._samples, 1
        if previous is None:
            return 0
        skipped = (number - previous - 1) & 0xFF
        packets = ((number >> 8) - (previous >> 8)) & 0xFFFF
        wraps = 0
        if self._packets >= MIN_PACKETS:
            usual = packets * self._subpackets / self._packets
            wraps = max(0, round((usual - 1 - skipped) / 256))
        if (skipped + 256 * wraps) * size > self._longest:
            self.lost += skipped
            return 0
        skipped += 256 * wraps
        self._packets += packets
        self._subpackets += skipped + 1
        self.lost += skipped
        return skipped * size
