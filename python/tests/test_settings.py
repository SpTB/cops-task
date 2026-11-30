"""Editable defaults, partial settings overrides, and useful typo diagnostics."""

import pytest

from cops_mouse import settings


def override_file(tmp_path, contents):
    path = tmp_path / "custom.toml"
    path.write_text(contents, encoding="utf-8")
    return path


def test_defaults_include_refractory_and_load_into_independent_records():
    first = settings.load_settings()
    assert first["reward"]["refractory_s"] == .25
    assert first["task"]["duration_s"] == 18
    assert first["reward"]["peak"] == []
    first["display"]["window"][0] = 321
    first["reward"]["threshold"] = 9
    second = settings.load_settings()
    assert second["display"]["window"] == [1100, 850]
    assert second["reward"]["threshold"] == 300


def test_partial_file_overrides_only_supplied_settings_and_preserves_paths(tmp_path):
    path = override_file(tmp_path, '''
[reward]
threshold = 450
peak = [0.2, 1]
[session]
output = "../custom-output"
''')
    resolved = settings.load_settings(path)
    assert resolved["reward"]["threshold"] == 450
    assert resolved["reward"]["refractory_s"] == .25
    assert resolved["reward"]["peak"] == [.2, 1]
    assert resolved["session"]["output"] == "../custom-output"
    assert resolved["task"] == settings.load_settings()["task"]


@pytest.mark.parametrize("contents, message", [
    ("[rewrad]\nthreshold=2", "Unknown settings section.*rewrad"),
    ("[reward]\nrefractroy_s=1", "Unknown setting.*reward.refractroy_s"),
    ("reward=7", "section reward.*must be a table"),
    ("[task]\ntrials=true", "task.trials must be an integer"),
    ("[task]\ntrials=2.5", "task.trials must be an integer"),
    ("[task]\nduration_s=false", "task.duration_s must be a finite number"),
    ("[audio]\nenabled=1", "audio.enabled must be a boolean"),
    ("[reward]\nthreshold=nan", "reward.threshold must be a finite number"),
    ("[reward]\nthreshold=inf", "reward.threshold must be a finite number"),
    ("[reward]\nthreshold=" + "9" * 400, "reward.threshold must be a finite number"),
    ("[reward]\npeak=[0.2, inf]", r"reward.peak\[1\] must be a finite number"),
    ("[reward]\npeak=[true, 1]", r"reward.peak\[0\] must be a finite number"),
    ("[display]\nwindow=[1100, 850.0]", r"display.window\[1\] must be an integer"),
    ("[display]\nwindow='1100,850'", "display.window must be a list"),
    ("[session]\noutput=3", "session.output must be a string"),
    ("[reward\nthreshold=2", "Invalid TOML settings file"),
])
def test_invalid_overrides_fail_with_setting_name(tmp_path, contents, message):
    with pytest.raises(ValueError, match=message):
        settings.load_settings(override_file(tmp_path, contents))


def test_missing_override_file_is_not_silently_ignored(tmp_path):
    with pytest.raises(FileNotFoundError):
        settings.load_settings(tmp_path / "missing.toml")


def test_default_file_is_reread_and_validated(tmp_path, monkeypatch):
    default_path = tmp_path / "defaults.toml"
    contents = settings.DEFAULT_SETTINGS_PATH.read_text(encoding="utf-8")
    default_path.write_text(contents.replace("threshold = 300.0", "threshold = 175.0"), encoding="utf-8")
    monkeypatch.setattr(settings, "DEFAULT_SETTINGS_PATH", default_path)
    assert settings.load_settings()["reward"]["threshold"] == 175
    default_path.write_text(contents.replace("threshold = 300.0", "threshold = true"), encoding="utf-8")
    with pytest.raises(ValueError, match="reward.threshold must be a finite number"):
        settings.load_settings()
