"""Durable records for completed, interrupted and failed mouse sessions."""

import csv
import json

import numpy as np
import pytest

from cops_mouse.storage import SessionWriter


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8"))


def test_completed_session_records_samples_events_and_trajectory(tmp_path):
    writer = SessionWriter(tmp_path, "P001", {"seed": 7})
    trajectory = np.array([[[0.2, 0.3], [0.8, 0.7]], [[0.25, 0.35], [0.75, 0.65]]])
    writer.start_trial(1, {"background": "dynamic"}, trajectory)
    writer.sample({"trial": 1, "time_s": 0.1, "x_fraction": 0.21})
    writer.event("reward", trial=1, time_s=0.1)
    # An event flushes preceding samples even while acquisition remains open.
    with (writer.path / "samples.csv").open(newline="", encoding="utf-8") as stream:
        assert list(csv.DictReader(stream))[0]["x_fraction"] == "0.21"
    writer.end_trial("complete", points=1)
    writer.close("complete", total_points=1)

    session = read_json(writer.path / "session.json")
    assert session["status"] == "complete"
    assert session["metadata"] == {"seed": 7}
    assert session["total_points"] == 1
    trial = read_json(writer.path / "trial_001.json")
    assert trial["status"] == "complete"
    assert trial["points"] == 1
    with (writer.path / trial["trajectory_file"]).open(newline="", encoding="utf-8") as stream:
        rows = list(csv.DictReader(stream))
    assert len(rows) == 4
    assert rows[3] == {"step": "1", "target": "1", "x_fraction": "0.75", "y_fraction": "0.65"}
    events = [json.loads(line) for line in (writer.path / "events.jsonl").read_text().splitlines()]
    assert [event["kind"] for event in events] == [
        "session_started", "trial_started", "reward", "trial_ended", "session_ended"
    ]
    assert sorted(event["session_time_s"] for event in events) == [
        event["session_time_s"] for event in events
    ]


@pytest.mark.parametrize("status", ["aborted", "error"])
def test_interruption_finalizes_open_trial_and_flushes_samples(tmp_path, status):
    writer = SessionWriter(tmp_path, "P002", {})
    writer.start_trial(1, {}, np.array([[[0.5, 0.5]]]))
    writer.sample({"trial": 1, "time_s": 0.02})
    writer.close(status, reason="test interruption")
    assert read_json(writer.path / "session.json")["status"] == status
    assert read_json(writer.path / "trial_001.json")["status"] == status
    assert "0.02" in (writer.path / "samples.csv").read_text()
    writer.close(status)  # Safe for finally blocks after explicit cleanup.
    with pytest.raises(RuntimeError, match="closed"):
        writer.event("late")


def test_subject_cannot_escape_root_and_repeated_sessions_are_unique(tmp_path):
    first = SessionWriter(tmp_path, "../../CON/<unsafe>", {})
    second = SessionWriter(tmp_path, "../../CON/<unsafe>", {})
    assert first.path != second.path
    assert first.path.resolve().is_relative_to(tmp_path.resolve())
    assert first.path.parent.name == "CON_unsafe"
    first.close("aborted")
    second.close("aborted")
    reserved = SessionWriter(tmp_path, "CON", {})
    assert reserved.path.parent.name == "participant_CON"
    reserved.close("aborted")


def test_schema_errors_do_not_overwrite_valid_records(tmp_path):
    writer = SessionWriter(tmp_path, "P003", {})
    positions = np.array([[[0.5, 0.5]]])
    writer.start_trial(1, {}, positions)
    writer.sample({"trial": 1, "time_s": 0.0})
    with pytest.raises(ValueError, match="same CSV fields"):
        writer.sample({"trial": 1, "other": 0.1})
    with pytest.raises(ValueError):
        writer.end_trial("complete", invalid=float("nan"))
    assert read_json(writer.path / "trial_001.json")["status"] == "running"
    writer.end_trial("complete")
    with pytest.raises(ValueError, match="already exists"):
        writer.start_trial(1, {}, positions)
    writer.close("complete")


def test_context_manager_retains_error_status(tmp_path):
    with pytest.raises(RuntimeError, match="simulated crash"):
        with SessionWriter(tmp_path, "P004", {}) as writer:
            writer.start_trial(1, {}, np.array([[[0.5, 0.5]]]))
            raise RuntimeError("simulated crash")
    assert read_json(writer.path / "trial_001.json")["status"] == "error"
    assert read_json(writer.path / "session.json")["status"] == "error"
