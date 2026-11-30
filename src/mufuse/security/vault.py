"""Seal and open values with AES-256-GCM (015 decisions 3-4).

A sealed value is `MF1` + a 12-byte random nonce + ciphertext and tag. Associated data binds a
value to where it belongs (a recording chunk to its session, stream and index), so it cannot be
moved. `fingerprint` is a keyed hash for the few places that must find equal values.
"""

from __future__ import annotations

import hashlib
import hmac
import os
import struct

from cryptography.exceptions import InvalidTag
from cryptography.hazmat.primitives.ciphers.aead import AESGCM

from mufuse.security.keystore import load_or_create_key

MAGIC = b"MF1"
_NONCE = 12
_TAG = 16


class SealError(ValueError):
    """A sealed value that cannot be opened: wrong key, changed bytes, or not sealed at all."""


class Vault:
    def __init__(self, key: bytes) -> None:
        if len(key) != 32:
            raise ValueError(f"a key is 32 bytes, not {len(key)}")
        self._aead = AESGCM(key)
        self._fp_key = hmac.new(key, b"mufuse fingerprint 1", hashlib.sha256).digest()

    def seal(self, data: bytes, aad: bytes = b"") -> bytes:
        nonce = os.urandom(_NONCE)
        return MAGIC + nonce + self._aead.encrypt(nonce, data, aad)

    def open(self, sealed: bytes, aad: bytes = b"") -> bytes:
        if not sealed.startswith(MAGIC) or len(sealed) < len(MAGIC) + _NONCE + _TAG:
            raise SealError("not a sealed value")
        nonce = sealed[len(MAGIC) : len(MAGIC) + _NONCE]
        try:
            return self._aead.decrypt(nonce, sealed[len(MAGIC) + _NONCE :], aad)
        except InvalidTag as exc:
            raise SealError("cannot open: the key is wrong or the data was changed") from exc

    def seal_text(self, text: str | None) -> bytes | None:
        return None if text is None else self.seal(text.encode("utf-8"))

    def open_text(self, value: object) -> str | None:
        """Opens a sealed value; None and plain text (written before sealing) pass through."""
        if value is None or isinstance(value, str):
            return value
        if not isinstance(value, bytes):
            raise SealError(f"not a sealed value: {type(value).__name__}")
        return self.open(value).decode("utf-8")

    def seal_float(self, x: float | None) -> bytes | None:
        return None if x is None else self.seal(struct.pack("<d", x))

    def open_float(self, value: object) -> float | None:
        """Opens a sealed number; None and plain numbers (written before sealing) pass through."""
        if value is None:
            return None
        if isinstance(value, int | float):
            return float(value)
        if not isinstance(value, bytes):
            raise SealError(f"not a sealed value: {type(value).__name__}")
        (x,) = struct.unpack("<d", self.open(value))
        return float(x)

    def fingerprint(self, *parts: str) -> str:
        joined = "\x1f".join(parts).encode("utf-8")
        return hmac.new(self._fp_key, joined, hashlib.sha256).hexdigest()


_default: Vault | None = None


def default_vault() -> Vault:
    """The vault for this computer's key, made on first use."""
    global _default
    if _default is None:
        _default = Vault(load_or_create_key())
    return _default


def reset_default() -> None:
    global _default
    _default = None
