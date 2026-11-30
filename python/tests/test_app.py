"""Exercise the real headless window, bundled textures, loop, and session writer."""

import csv
import json
import sys

import pytest

from cops_mouse import app


@pytest.fixture(autouse=True)
def dummy_display_and_immediate_readiness(monkeypatch):
    monkeypatch.setenv("SDL_VIDEODRIVER", "dummy")
    monkeypatch.setenv("SDL_AUDIODRIVER", "dummy")
    monkeypatch.setenv("PYGAME_HIDE_SUPPORT_PROMPT", "1")

    # Keep real message rendering and task clocks; skip readiness/cue dwell time.
    # No task-loop timing, acquisition, scoring, composition or storage is mocked.
    monkeypatch.setattr(app.MouseApp, "wait", lambda self, seconds: self.poll())


def arguments(tmp_path, *, trials=2, duration=0.25):
    return [
        "--headless", "--mute", "--skip-instructions", "--subject", "runtime_test",
        "--window", "400", "400", "--trials", str(trials),
        "--duration", str(duration), "--peak", "0.5", "0.5", "--output", str(tmp_path),
    ]


def records(tmp_path):
    paths = list(tmp_path.rglob("session.json"))
    assert len(paths) == 1
    path = paths[0].parent
    session = json.loads(paths[0].read_text(encoding="utf-8"))
    trials = [json.loads(file.read_text(encoding="utf-8"))
              for file in sorted(path.glob("trial_*.json"))]
    events = [json.loads(line) for line in (path / "events.jsonl").read_text(encoding="utf-8").splitlines()]
    samples_path = path / "samples.csv"
    if samples_path.exists():
        with samples_path.open(newline="", encoding="utf-8") as stream:
            samples = list(csv.DictReader(stream))
    else:
        samples = []
    return session, trials, events, samples


def assert_window_closed():
    pygame = sys.modules.get("pygame")
    assert pygame is not None
    assert not pygame.display.get_init()
    assert not pygame.font.get_init()


def test_two_completed_trials_have_consistent_saved_totals(tmp_path, capsys):
    assert app.main(arguments(tmp_path)) == 0
    session, trials, events, samples = records(tmp_path)
    assert session["status"] == "complete"
    assert session["completed_trials"] == 2
    assert session["points"] == sum(trial["points"] for trial in trials)
    assert session["metadata"]["input_source"] == "simulated"
    assert session["metadata"]["config"]["threshold"] == 300
    assert session["metadata"]["resolved_settings"]["reward"]["threshold"] == 300
    assert len(trials) == 2
    assert all(trial["status"] == "complete" for trial in trials)
    assert all(trial["total_evidence"] > 0 for trial in trials)
    assert all(trial["metadata"]["config"]["threshold"] == 300 for trial in trials)
    assert len([event for event in events if event["kind"] == "trial_started"]) == 2
    assert len([event for event in events if event["kind"] == "stimulus_started"]) == 2
    assert events[-1]["kind"] == "session_ended"
    assert events[-1]["status"] == "complete"
    for number, trial in enumerate(trials, 1):
        trial_samples = [sample for sample in samples if int(sample["trial"]) == number]
        assert len(trial_samples) == trial["sample_count"]
        times = [float(sample["time_s"]) for sample in trial_samples]
        assert len(times) >= 3
        assert times == sorted(times)
        assert times[-1] == pytest.approx(0.25)
        assert int(trial_samples[-1]["points"]) == trial["points"]
    assert '"status": "complete"' in capsys.readouterr().out
    assert_window_closed()


def test_active_trial_abort_preserves_completed_and_partial_records(tmp_path, monkeypatch):
    original_poll = app.MouseApp.poll

    def quit_during_second_trial(self):
        if self.completed_trials == 1 and self.active_summary is not None:
            if self.active_summary["sample_count"] > 2:
                raise app.ParticipantQuit()
        return original_poll(self)

    monkeypatch.setattr(app.MouseApp, "poll", quit_during_second_trial)
    assert app.main(arguments(tmp_path)) == 0
    session, trials, events, samples = records(tmp_path)
    assert session["status"] == "aborted"
    assert session["completed_trials"] == 1
    assert session["points"] == trials[0]["points"]
    assert session["partial_trial_points"] == trials[1]["points"]
    assert [trial["status"] for trial in trials] == ["complete", "aborted"]
    partial = [sample for sample in samples if sample["trial"] == "2"]
    assert len(partial) == trials[1]["sample_count"] >= 3
    assert 0 < trials[1]["duration_s"] < 0.25
    assert trials[1]["total_evidence"] > 0
    assert int(partial[-1]["points"]) == trials[1]["points"]
    assert events[-1]["status"] == "aborted"
    assert_window_closed()


def test_quit_on_final_screen_reports_completed_session(tmp_path, monkeypatch, capsys):
    original_message = app.MouseApp.message

    def quit_at_completion(self, title, lines, seconds=None):
        if title == "Session complete":
            raise app.ParticipantQuit()
        return original_message(self, title, lines, seconds)

    monkeypatch.setattr(app.MouseApp, "message", quit_at_completion)
    assert app.main(arguments(tmp_path, trials=1, duration=0.12)) == 0
    session, trials, events, _ = records(tmp_path)
    assert session["status"] == "complete"
    assert session["completed_trials"] == 1
    assert trials[0]["status"] == "complete"
    assert events[-1]["status"] == "complete"
    output = capsys.readouterr().out
    assert '"status": "complete"' in output
    assert "Session ended" not in output
    assert_window_closed()


def test_initialization_failure_saves_error_and_closes_created_window(tmp_path, monkeypatch, capsys):
    def invalid_display_geometry(*args):
        raise ValueError("test geometry failure after window creation")

    monkeypatch.setattr(app, "field_size", invalid_display_geometry)
    assert app.main(arguments(tmp_path, trials=1, duration=0.12)) == 1
    session, trials, events, samples = records(tmp_path)
    assert session["status"] == "error"
    assert "test geometry failure" in session["error"]
    assert trials == samples == []
    assert events[-1]["status"] == "error"
    assert "Task failed; collected data saved" in capsys.readouterr().err
    assert_window_closed()


def test_calibrated_mode_requires_fullscreen_before_session_creation(tmp_path):
    with pytest.raises(SystemExit) as failure:
        app.main(arguments(tmp_path, trials=1, duration=0.12) + ["--calibrated"])
    assert failure.value.code == 2
    assert not list(tmp_path.rglob("session.json"))


@pytest.mark.parametrize("channels", [1, 2])
def test_unmuted_session_uses_actual_mixer_format(tmp_path, channels):
    import numpy as np
    import pygame

    # Reproduce the mismatch: mixer.init cannot change an already open mixer.
    # Also use a different frequency to verify the cue keeps its 60 ms duration.
    pygame.mixer.quit()
    pygame.mixer.init(frequency=22050, size=-16, channels=channels, allowedchanges=0)
    try:
        sound = app.create_reward_sound(pygame)
        assert sound.get_length() == pytest.approx(.06, abs=1 / 22050)
        samples = pygame.sndarray.array(sound)
        assert samples.dtype == np.int16
        assert samples.shape == ((1323,) if channels == 1 else (1323, channels))
        assert samples.max() > 0
        if channels == 2:
            np.testing.assert_array_equal(samples[:, 0], samples[:, 1])

        args = [value for value in arguments(tmp_path, trials=1, duration=.4) if value != "--mute"]
        args += ["--reward-threshold", "10"]
        assert app.main(args) == 0
        session, trials, events, _ = records(tmp_path)
        assert session["status"] == trials[0]["status"] == "complete"
        assert trials[0]["points"] >= 1
        audio_events = [event for event in events if event["kind"] == "audio_ready"]
        assert len(audio_events) == 1
        assert audio_events[0]["mixer_format"] == [22050, -16, channels]
        assert not any(event["kind"] == "audio_unavailable" for event in events)
        assert_window_closed()
    finally:
        pygame.quit()


def test_sound_array_failure_disables_audio_without_aborting_task(tmp_path, monkeypatch, capsys):
    import pygame

    def unsupported_array(beep):
        raise ValueError("Array must be 2-dimensional for stereo mixer")

    monkeypatch.setattr(pygame.sndarray, "make_sound", unsupported_array)
    args = [value for value in arguments(tmp_path, trials=1, duration=.12) if value != "--mute"]
    assert app.main(args) == 0
    session, trials, events, _ = records(tmp_path)
    assert session["status"] == trials[0]["status"] == "complete"
    failures = [event for event in events if event["kind"] == "audio_unavailable"]
    assert len(failures) == 1
    assert "stereo mixer" in failures[0]["message"]
    assert "Reward sound disabled" in capsys.readouterr().err
    assert_window_closed()


def test_custom_settings_cli_precedence_paths_and_reward_spacing(tmp_path):
    custom = tmp_path / "settings" / "custom.toml"
    custom.parent.mkdir()
    custom.write_text('''
[task]
trials = 1
duration_s = 0.2
targets = 1
[timing]
cue_s = 0.0
go_delay_s = 0.0
[geometry]
field_deg = 20.0
radius_deg = 1.5
[motion]
step_sigma = 0.0
initial_radius = 0.25
[reward]
threshold = 10.0
reference_hz = 90.0
refractory_s = 0.4
peak = [0.5, 0.5]
[stimulus]
background = "gray"
visibility = 0.75
mask_sigma_mult = 1.5
local_mean = false
normalize_dynamic = false
[display]
window = [400, 400]
preview_margin_px = 40
[audio]
enabled = false
[session]
subject = "custom"
output = "runs"
headless = true
skip_instructions = true
''', encoding="utf-8")
    assert app.main(["--settings", str(custom), "--duration", ".7",
                     "--reward-threshold", "1", "--reward-refractory", ".15"]) == 0
    session, trials, events, samples = records(custom.parent / "runs")
    assert session["status"] == trials[0]["status"] == "complete"
    metadata = session["metadata"]
    assert metadata["settings_source"] == str(app.DEFAULT_SETTINGS_PATH)
    assert metadata["settings_overrides_source"] == str(custom.resolve())
    settings = metadata["resolved_settings"]
    assert settings["task"]["duration_s"] == .7
    assert settings["task"]["targets"] == 1
    assert settings["reward"]["threshold"] == 1
    assert settings["reward"]["refractory_s"] == .15
    assert settings["reward"]["reference_hz"] == 90
    assert settings["session"]["output"] == str((custom.parent / "runs").resolve())
    assert settings["stimulus"]["directory"] == str(app.REPO_ROOT / "test_data" / "test_stim")
    assert metadata["config"]["field_deg"] == 20
    assert metadata["config"]["step_sigma"] == 0
    assert metadata["config"]["initial_radius"] == .25
    assert metadata["config"]["reward_reference_hz"] == 90
    times = [event["time_s"] for event in events if event["kind"] == "reward"]
    assert len(times) >= 3
    assert all(after - before > .15 for before, after in zip(times, times[1:]))
    # Threshold can be exceeded during the refractory without another reward.
    assert any(float(sample["evidence"]) > 1 and float(sample["refractory_remaining_s"]) > 0
               for sample in samples)
    assert_window_closed()


@pytest.mark.parametrize("contents", [
    "[reward]\nrefractory_s = -0.1\n",
    "[geometry]\nfield_deg = 180.0\n",
    "[display]\nwindow = [400]\n",
    "[reward]\npeak = [0.2]\n",
    '[stimulus]\ndirectory = ""\n',
])
def test_invalid_settings_rejected_before_session_creation(tmp_path, contents):
    custom = tmp_path / "invalid.toml"
    custom.write_text(contents, encoding="utf-8")
    with pytest.raises(SystemExit) as failure:
        app.main(["--settings", str(custom), "--headless", "--mute", "--output", str(tmp_path)])
    assert failure.value.code == 2
    assert not list(tmp_path.rglob("session.json"))


def test_tilde_settings_path_is_expanded_before_loading_and_recording(tmp_path, monkeypatch):
    custom = tmp_path / "custom.toml"
    custom.write_text('[session]\nsubject = "expanded"\n', encoding="utf-8")
    original_expanduser = app.Path.expanduser

    def expand_custom(path):
        if str(path).replace("\\", "/") == "~/custom.toml":
            return custom
        return original_expanduser(path)

    monkeypatch.setattr(app.Path, "expanduser", expand_custom)
    assert app.main(arguments(tmp_path, trials=1, duration=.12) + ["--settings", "~/custom.toml"]) == 0
    session, _, _, _ = records(tmp_path)
    assert session["metadata"]["settings_overrides_source"] == str(custom.resolve())


@pytest.mark.parametrize("cap", [0.0, .001])
def test_runtime_weights_elapsed_time_and_records_optional_cap(tmp_path, cap):
    custom = tmp_path / "weights.toml"
    custom.write_text(f'''[reward]
peak_multiplier = 1.0
threshold = 100000.0
[timing]
max_credit_interval_s = {cap}
''', encoding="utf-8")
    assert app.main(arguments(tmp_path, trials=1, duration=.25) + ["--settings", str(custom)]) == 0
    session, trials, _, samples = records(tmp_path)
    trial = trials[0]
    assert session["metadata"]["config"]["reward_reference_hz"] == 240
    intervals = [float(row["credited_interval_s"]) for row in samples]
    weights = [float(row["reward_update_weight"]) for row in samples]
    evidence = [float(row["weighted_reward_evidence"]) for row in samples]
    assert all(weight == pytest.approx(dt * 240) for weight, dt in zip(weights, intervals))
    assert sum(evidence) == pytest.approx(trial["total_evidence"])
    assert trial["total_evidence"] == pytest.approx(sum(intervals) * 240)
    assert sum(intervals) + trial["uncredited_stall_s"] + trial["uncredited_invalid_s"] == pytest.approx(.25)
    assert float(samples[0]["reward_update_weight"]) == 0
    if cap == 0:
        assert trial["uncredited_stall_s"] == 0
        assert trial["total_evidence"] > 59
        assert max(weights) > 1
    else:
        assert max(intervals) <= cap
        assert trial["uncredited_stall_s"] > .05
    assert_window_closed()
