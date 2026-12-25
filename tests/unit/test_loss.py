from __future__ import annotations

import pytest

from mufuse.acquisition.loss import SubpacketCounter


def _lost(packages: list[int], rate: float = 256.0) -> int:
    counter = SubpacketCounter(rate)
    for package in packages:
        counter.step(package)
    return counter.lost


def _packages(subpackets: list[int], *, per_packet: int = 2, samples: int = 2) -> list[int]:
    """BrainFlow's numbers for these subpackets, counted from 0 by the headset."""
    return [
        (((n // per_packet) & 0xFFFF) << 8) | (n & 0xFF) for n in subpackets for _ in range(samples)
    ]


def test_no_loss_when_the_counter_steps_by_one() -> None:
    assert _lost([5, 6, 7, 8]) == 0
    assert _lost([]) == 0
    assert _lost([42]) == 0


def test_samples_of_one_subpacket_share_a_counter() -> None:
    assert _lost([5, 5, 6, 6, 7, 7]) == 0  # EEG: two samples per subpacket
    assert _lost([5, 5, 5, 6, 6, 6]) == 0  # motion: three


def test_counts_each_skipped_subpacket() -> None:
    assert _lost([5, 5, 7, 7]) == 1
    assert _lost([10, 14, 15, 18]) == 5


def test_the_counter_wraps_at_256() -> None:
    assert _lost([254, 255, 0, 1]) == 0
    assert _lost([254, 1]) == 2  # 255 and 0 never arrived


def test_a_step_gives_the_samples_missing_before_it() -> None:
    counter = SubpacketCounter(256.0)
    assert [counter.step(n) for n in (5, 5, 6, 6, 9, 9)] == [0, None, 0, None, 4, None]


@pytest.mark.parametrize("missing", [255, 256, 300, 511, 512, 600])
@pytest.mark.parametrize("per_packet", [1, 2, 3])
def test_the_packet_counter_shows_holes_longer_than_the_low_byte(
    missing: int, per_packet: int
) -> None:
    before = list(range(65_000 * per_packet, 65_000 * per_packet + 400))  # up to the 16-bit wrap
    after = [before[-1] + 1 + missing + i for i in range(200)]
    assert _lost(_packages(before + after, per_packet=per_packet)) == missing


def test_a_counter_that_starts_over_is_not_a_long_hole() -> None:
    counter = SubpacketCounter(256.0)
    for package in _packages(list(range(400))):
        counter.step(package)
    assert counter.step(0) == 0  # 65 000 packets on, if it were loss
    assert counter.lost < 256
