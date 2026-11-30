# PyInstaller spec for the frozen engine (015 decision 31): one folder, no Python needed.
#   uv run --python 3.13 --with pyinstaller pyinstaller packaging/mufuse-engine.spec --noconfirm
# The result is dist/mufuse-engine/mufuse-engine.exe with everything it loads beside it.
# ruff: noqa
from PyInstaller.utils.hooks import (
    collect_data_files,
    collect_dynamic_libs,
    collect_submodules,
    copy_metadata,
)

datas = (
    collect_data_files("mufuse")  # knowledge-base notes, interpreter manifests, exercise scripts
    + collect_data_files("brainflow")
    + copy_metadata("mufuse")  # importlib.metadata.version("mufuse") in recordings
    + copy_metadata("keyring")  # keyring finds its backends through entry points
)
binaries = collect_dynamic_libs("brainflow")
hiddenimports = (
    collect_submodules("mufuse")
    + collect_submodules("keyring.backends")
    + collect_submodules("bleak")
    + ["scipy.signal", "scipy.special._cdflib"]
)

a = Analysis(
    ["engine_main.py"],
    pathex=["../src"],
    binaries=binaries,
    datas=datas,
    hiddenimports=hiddenimports,
    excludes=["tkinter", "matplotlib", "IPython", "pytest"],
    noarchive=False,
)
pyz = PYZ(a.pure)
exe = EXE(
    pyz,
    a.scripts,
    [],
    exclude_binaries=True,
    name="mufuse-engine",
    console=True,  # the app starts it hidden; a person running it sees its lines
    icon=None,
)
coll = COLLECT(exe, a.binaries, a.datas, name="mufuse-engine")
