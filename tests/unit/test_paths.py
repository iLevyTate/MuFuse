from mufuse import paths


def test_recordings_and_models_live_in_the_data_home() -> None:
    assert paths.recordings_home().parent == paths.data_home()
    assert paths.models_home().parent == paths.data_home()


def test_every_folder_is_named_for_mufuse_and_listed_once() -> None:
    homes = paths.all_homes()
    assert len(homes) == len(set(homes))
    for folder in homes:
        assert "mufuse" in str(folder).lower()
