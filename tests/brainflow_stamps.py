"""What BrainFlow would hand MuFuse for a made-up stretch of the Athena's signal."""

from __future__ import annotations

from dataclasses import dataclass

import numpy as np

# Rate, samples per subpacket and how many subpackets a packet carries, on preset p1041.
EEG, MOTION, OPTICS = (256.0, 2, (1, 2, 3)), (52.0, 3, (1,)), (64.0, 1, (1, 2))
T0 = 1_766_600_000.0


@dataclass(frozen=True)
class Delivered:
    taken: np.ndarray  # when the headset took each sample
    stamps: np.ndarray  # BrainFlow's stamp
    packages: np.ndarray  # BrainFlow's package number


def sample_stamp(last: float, arrival: float, i: int, n: int, rate: float) -> float:
    """BrainFlow 5.24.0, `MuseAthena::get_sample_timestamp`."""
    if last <= 0:
        return arrival - (n - i - 1) / rate
    if arrival <= last:
        return arrival
    stamp = last + (i + 1) / rate
    return stamp if stamp <= arrival else last + (arrival - last) / n * (i + 1)


def deliver(
    stream: tuple[float, int, tuple[int, ...]],
    seconds: float,
    *,
    lost: tuple[float, float] | None = None,
    late: tuple[float, float] | None = None,
    jitter: float = 0.03,
    seed: int = 0,
) -> Delivered:
    """`lost`: from this second on, this long, no packet arrives. `late`: the packets of this
    stretch all arrive when it ends. Packets keep their order, as over Bluetooth."""
    rate, size, mix = stream
    rng = np.random.default_rng(seed)
    taken: list[float] = []
    stamps: list[float] = []
    packages: list[float] = []
    total, sub, packet = int(seconds * rate / size), 0, 65_000  # soon past the 16-bit wrap
    last, arrival = -1.0, 0.0
    while sub < total:
        count = min(int(rng.choice(mix)), total - sub)
        # Packets of the other sensors come between these and count too.
        packet += int(rng.integers(1, 3))
        first, end = sub * size / rate, ((sub + count) * size - 1) / rate
        arrives = end + float(rng.uniform(0, jitter))
        if late is not None and late[0] <= first < sum(late):
            arrives = max(arrives, sum(late))
        arrival = max(arrival + 1e-5, T0 + arrives)
        if lost is None or not lost[0] <= first < sum(lost):
            for s in range(sub, sub + count):
                for i in range(size):
                    taken.append(T0 + (s * size + i) / rate)
                    stamps.append(sample_stamp(last, arrival, i, size, rate))
                    packages.append(((packet & 0xFFFF) << 8) | (s & 0xFF))
                last = arrival
        sub += count
    return Delivered(np.array(taken), np.array(stamps), np.array(packages, dtype=np.float64))
