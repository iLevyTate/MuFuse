"""The frozen engine's entry point (015 decision 31): the same CLI as `mufuse`, so the app runs
`mufuse-engine.exe serve` and a person can run any other command from the install folder."""

from mufuse.cli import app

if __name__ == "__main__":
    app()
