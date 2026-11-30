import base64

import pytest

from mufuse.security import keystore
from mufuse.security.keystore import MemoryBackend, NoKeyStoreError


def test_a_key_is_made_once_and_then_read_back() -> None:
    keystore.use_backend(MemoryBackend())
    first = keystore.load_or_create_key()
    assert len(first) == 32
    assert keystore.load_or_create_key() == first


def test_a_damaged_key_is_refused() -> None:
    backend = MemoryBackend()
    backend.set(base64.b64encode(b"short").decode())
    keystore.use_backend(backend)
    with pytest.raises(ValueError, match="32 bytes"):
        keystore.load_or_create_key()


def test_delete_says_whether_there_was_a_key() -> None:
    keystore.use_backend(MemoryBackend())
    keystore.load_or_create_key()
    assert keystore.delete_key() is True
    assert keystore.delete_key() is False


def test_no_credential_store_is_said_plainly(monkeypatch: pytest.MonkeyPatch) -> None:
    import keyring
    from keyring.backends import fail

    monkeypatch.setattr(keyring, "get_keyring", lambda: fail.Keyring())
    with pytest.raises(NoKeyStoreError, match="credential store"):
        keystore.KeyringBackend().get()


class _FakeKeyring:
    """Stands in for the keyring module so the real backend's calls are exercised."""

    def __init__(self) -> None:
        self.saved: dict[tuple[str, str], str] = {}

    def get_keyring(self) -> object:
        return object()

    def get_password(self, service: str, name: str) -> str | None:
        return self.saved.get((service, name))

    def set_password(self, service: str, name: str, value: str) -> None:
        self.saved[(service, name)] = value

    def delete_password(self, service: str, name: str) -> None:
        from keyring.errors import PasswordDeleteError

        if (service, name) not in self.saved:
            raise PasswordDeleteError("none")
        del self.saved[(service, name)]


def test_the_keyring_backend_stores_under_the_mufuse_name(monkeypatch: pytest.MonkeyPatch) -> None:
    fake = _FakeKeyring()
    backend = keystore.KeyringBackend()
    monkeypatch.setattr(backend, "_keyring", lambda: fake)
    backend.set("abc")
    assert fake.saved == {("mufuse", "data-key-1"): "abc"}
    assert backend.get() == "abc"
    assert backend.delete() is True
    assert backend.delete() is False
