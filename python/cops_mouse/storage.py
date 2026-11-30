"""Append-only sample/event streams and atomic session/trial metadata."""

from __future__ import annotations

import csv
from datetime import datetime, timezone
import json
from pathlib import Path
import re
import time
from typing import Any
from uuid import uuid4

import numpy as np


def _utc_now() -> str:
    return datetime.now(timezone.utc).isoformat(timespec="milliseconds")


def _json_text(value: Any) -> str:
    return json.dumps(value, indent=2, allow_nan=False, ensure_ascii=False) + "\n"


def _write_json(path: Path, value: Any) -> None:
    # Serialize first: bad metadata must not replace a valid previous record.
    contents = _json_text(value)
    temporary = path.with_suffix(path.suffix + ".tmp")
    temporary.write_text(contents, encoding="utf-8")
    temporary.replace(path)


def _subject_name(subject: str) -> str:
    safe = re.sub(r"[^A-Za-z0-9_-]+", "_", str(subject)).strip("_-")
    safe = safe[:80] or "participant"
    # Windows reserves these names even with an extension.
    if re.fullmatch(r"(?i)(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])", safe):
        safe = "participant_" + safe
    return safe


class SessionWriter:
    """Write one unique session directory, preserving partial trials on exit.

    Settings live under ``metadata`` in JSON; completion fields passed to
    ``end_trial``/``close`` are top-level keys alongside ``status``. Samples
    share one CSV per session, so callers should include a trial column.
    """

    def __init__(self, output_root: Path, subject: str, metadata: dict):
        _json_text(metadata)
        safe_subject = _subject_name(subject)
        stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%S.%fZ")
        self.path = Path(output_root) / safe_subject / f"{stamp}_{uuid4().hex[:12]}"
        self.path.mkdir(parents=True, exist_ok=False)
        self._started = time.perf_counter()
        self._last_flush = self._started
        self._samples_since_flush = 0
        self._closed = False
        self._samples_file = None
        self._samples_writer = None
        self._sample_fields = None
        self._trial: dict | None = None
        self._trial_path: Path | None = None
        self._trial_numbers: set[int] = set()
        self._session = {
            "schema_version": 1,
            "subject": str(subject),
            "subject_directory": safe_subject,
            "started_at": _utc_now(),
            "status": "running",
            "metadata": metadata,
        }
        _write_json(self.path / "session.json", self._session)
        self._events_file = (self.path / "events.jsonl").open(
            "x", encoding="utf-8", newline=""
        )
        self.event("session_started")

    def _ensure_open(self) -> None:
        if self._closed:
            raise RuntimeError("SessionWriter is closed")

    def _flush(self) -> None:
        if self._samples_file is not None:
            self._samples_file.flush()
        self._events_file.flush()
        self._last_flush = time.perf_counter()
        self._samples_since_flush = 0

    def start_trial(self, number: int, metadata: dict, trajectory: np.ndarray) -> None:
        self._ensure_open()
        if self._trial is not None:
            raise RuntimeError("Finish the current trial before starting another")
        if isinstance(number, bool) or not isinstance(number, int) or number < 1:
            raise ValueError("Trial number must be a positive integer")
        if number in self._trial_numbers:
            raise ValueError(f"Trial {number} already exists")
        _json_text(metadata)
        positions = np.asarray(trajectory, dtype=float)
        if (
            positions.ndim != 3
            or positions.shape[2] != 2
            or positions.shape[0] < 1
            or positions.shape[1] < 1
            or not np.isfinite(positions).all()
        ):
            raise ValueError("Trajectory must be a finite (steps, targets, 2) array")
        prefix = f"trial_{number:03d}"
        trajectory_path = self.path / f"{prefix}_trajectory.csv"
        with trajectory_path.open("x", encoding="utf-8", newline="") as stream:
            writer = csv.writer(stream)
            writer.writerow(["step", "target", "x_fraction", "y_fraction"])
            for step, targets in enumerate(positions):
                for target, (x, y) in enumerate(targets):
                    writer.writerow([step, target, float(x), float(y)])
        trial = {
            "number": number,
            "status": "running",
            "started_at": _utc_now(),
            "metadata": metadata,
            "trajectory_file": trajectory_path.name,
            "trajectory_shape": list(positions.shape),
        }
        trial_path = self.path / f"{prefix}.json"
        _write_json(trial_path, trial)
        self._trial_numbers.add(number)
        self._trial = trial
        self._trial_path = trial_path
        self.event("trial_started", trial=number)

    def sample(self, row: dict) -> None:
        self._ensure_open()
        if self._trial is None:
            raise RuntimeError("Start a trial before writing samples")
        if not row:
            raise ValueError("A sample must contain at least one field")
        if self._samples_writer is None:
            self._sample_fields = tuple(row)
            self._samples_file = (self.path / "samples.csv").open(
                "x", encoding="utf-8", newline=""
            )
            self._samples_writer = csv.DictWriter(
                self._samples_file, fieldnames=self._sample_fields
            )
            self._samples_writer.writeheader()
        if set(row) != set(self._sample_fields):
            raise ValueError("Every sample must have the same CSV fields")
        self._samples_writer.writerow(row)
        self._samples_since_flush += 1
        if self._samples_since_flush >= 128 or time.perf_counter() - self._last_flush >= 1:
            self._flush()

    def event(self, kind: str, **details) -> None:
        self._ensure_open()
        record = {
            **details,
            "kind": kind,
            "utc_time": _utc_now(),
            "session_time_s": time.perf_counter() - self._started,
        }
        contents = json.dumps(record, allow_nan=False, ensure_ascii=False) + "\n"
        self._flush()
        self._events_file.write(contents)
        self._events_file.flush()

    def end_trial(self, status: str, **summary) -> None:
        self._ensure_open()
        if self._trial is None:
            raise RuntimeError("No trial is currently open")
        if status not in {"complete", "aborted", "error"}:
            raise ValueError("Trial status must be complete, aborted, or error")
        record = {
            **self._trial,
            **summary,
            "number": self._trial["number"],
            "status": status,
            "ended_at": _utc_now(),
        }
        _write_json(self._trial_path, record)
        self.event("trial_ended", trial=record["number"], status=status)
        self._trial = None
        self._trial_path = None

    def close(self, status: str, **summary) -> None:
        if self._closed:
            return
        if status not in {"complete", "aborted", "error"}:
            raise ValueError("Session status must be complete, aborted, or error")
        # Validate before mutating trial state or closing streams.
        _json_text(summary)
        if self._trial is not None:
            self.end_trial("aborted" if status == "complete" else status)
        self.event("session_ended", status=status)
        self._flush()
        self._events_file.close()
        if self._samples_file is not None:
            self._samples_file.close()
        self._session.update(summary)
        self._session.update(status=status, ended_at=_utc_now())
        _write_json(self.path / "session.json", self._session)
        self._closed = True

    def __enter__(self):
        return self

    def __exit__(self, exception_type, exception, traceback):
        self.close("error" if exception_type else "aborted")
        return False
