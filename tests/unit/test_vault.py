import secrets

import pytest

from mufuse.security.vault import MAGIC, SealError, Vault, default_vault, reset_default


def _vault() -> Vault:
    return Vault(secrets.token_bytes(32))


def test_round_trip_and_every_seal_differs() -> None:
    v = _vault()
    a, b = v.seal(b"hello", b"ctx"), v.seal(b"hello", b"ctx")
    assert a != b
    assert a.startswith(MAGIC)
    assert v.open(a, b"ctx") == b"hello"


@pytest.mark.parametrize("change", ["aad", "byte", "key"])
def test_anything_changed_fails_loudly(change: str) -> None:
    v = _vault()
    sealed = v.seal(b"hello", b"ctx")
    opener, data, aad = {
        "aad": (v, sealed, b"other"),
        "byte": (v, sealed[:-1] + bytes([sealed[-1] ^ 1]), b"ctx"),
        "key": (_vault(), sealed, b"ctx"),
    }[change]
    with pytest.raises(SealError):
        opener.open(data, aad)


def test_text_and_numbers() -> None:
    v = _vault()
    assert v.open_text(v.seal_text("ok")) == "ok"
    assert v.seal_text(None) is None
    assert v.open_text(None) is None
    assert v.open_text("written before sealing") == "written before sealing"
    assert v.open_float(v.seal_float(1.5)) == 1.5
    assert v.seal_float(None) is None
    assert v.open_float(None) is None
    assert v.open_float(2) == 2.0


@pytest.mark.parametrize("value", [b"plain", 3.5])
def test_what_is_not_sealed_is_refused(value: object) -> None:
    with pytest.raises(SealError, match="not a sealed value"):
        _vault().open_text(value)


def test_a_number_that_is_not_sealed_is_refused() -> None:
    with pytest.raises(SealError, match="not a sealed value"):
        _vault().open_float("1.5")


def test_fingerprint_is_stable_and_keyed() -> None:
    v = _vault()
    assert v.fingerprint("a", "b") == v.fingerprint("a", "b")
    assert v.fingerprint("a", "b") != v.fingerprint("ab", "")
    assert v.fingerprint("a", "b") != _vault().fingerprint("a", "b")


def test_a_key_must_be_32_bytes() -> None:
    with pytest.raises(ValueError, match="32"):
        Vault(b"short")


def test_the_default_vault_is_made_once_from_the_stored_key() -> None:
    first = default_vault()
    assert default_vault() is first
    sealed = first.seal(b"x")
    reset_default()
    assert default_vault().open(sealed) == b"x"  # same key, new vault
