"""The data key, kept in the operating system's credential store (015 decision 2).

A random 256-bit key made on first use. Windows keeps it in Credential Manager; the engine is the
only reader. Tests swap in `MemoryBackend` so they never touch the real store.
"""

from __future__ import annotations

import base64
import secrets
from typing import Any, Protocol

SERVICE = "mufuse"
NAME = "data-key-1"
KEY_BYTES = 32


class NoKeyStoreError(RuntimeError):
    """This computer has no credential store to keep the key in."""


class KeyBackend(Protocol):
    def get(self) -> str | None: ...
    def set(self, value: str) -> None: ...
    def delete(self) -> bool: ...


class KeyringBackend:
    """The real one: `keyring`, which is Credential Manager on Windows."""

    def _keyring(self) -> Any:
        import keyring
        from keyring.backends import fail

        if isinstance(keyring.get_keyring(), fail.Keyring):
            raise NoKeyStoreError(
                "This computer has no credential store, so MuFuse cannot keep a key to encrypt"
                " your data."
            )
        return keyring

    def get(self) -> str | None:
        return self._keyring().get_password(SERVICE, NAME)

    def set(self, value: str) -> None:
        self._keyring().set_password(SERVICE, NAME, value)

    def delete(self) -> bool:
        from keyring.errors import PasswordDeleteError

        try:
            self._keyring().delete_password(SERVICE, NAME)
        except PasswordDeleteError:
            return False
        return True


class MemoryBackend:
    """A key held in memory, for tests."""

    def __init__(self) -> None:
        self.value: str | None = None

    def get(self) -> str | None:
        return self.value

    def set(self, value: str) -> None:
        self.value = value

    def delete(self) -> bool:
        had, self.value = self.value is not None, None
        return had


_backend: KeyBackend = KeyringBackend()


def use_backend(backend: KeyBackend) -> KeyBackend:
    """Swap the backend; returns the one it replaced."""
    global _backend
    previous, _backend = _backend, backend
    return previous


def load_or_create_key() -> bytes:
    stored = _backend.get()
    if stored is None:
        key = secrets.token_bytes(KEY_BYTES)
        _backend.set(base64.b64encode(key).decode("ascii"))
        return key
    key = base64.b64decode(stored)
    if len(key) != KEY_BYTES:
        raise ValueError(f"the stored key is {len(key)} bytes, not {KEY_BYTES} bytes")
    return key


def delete_key() -> bool:
    return _backend.delete()
