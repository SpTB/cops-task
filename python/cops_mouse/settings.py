"""Load the editable CoPs defaults and optional partial TOML overrides.

Only basic structure/types are checked here. Task-specific ranges are validated
by the application/model before opening a window. Paths remain unchanged strings:
the application owns their resolution against its chosen base directory.
"""

from __future__ import annotations

import math
from pathlib import Path
import tomllib


DEFAULT_SETTINGS_PATH = Path(__file__).with_name("defaults.toml")

# Types are explicit so an accidental edit of defaults.toml cannot redefine the
# schema. All actual default values live in that one human-editable TOML file.
_SCHEMA = {
    "task": {"trials": int, "duration_s": float, "targets": int, "seed": int},
    "timing": {
        "step_hz": float, "display_hz": int, "cue_s": float,
        "go_delay_s": float, "autoplay_wait_s": float, "max_credit_interval_s": float,
    },
    "geometry": {"field_deg": float, "radius_deg": float},
    "motion": {
        "step_sigma": float, "step_cap": float, "hidden_fraction": float,
        "initial_radius": float, "boundary_max_attempts": int,
    },
    "reward": {
        "threshold": float, "reference_hz": float, "refractory_s": float,
        "sigma_deg": float, "peak_multiplier": float, "max_peak_distance_deg": float,
        "closeness_radius_multiplier": float, "peak": list,
    },
    "stimulus": {
        "directory": str, "background": str, "noise_level": int,
        "coherence": float, "visibility": float, "mask_sigma_mult": float,
        "local_mean": bool, "normalize_dynamic": bool,
    },
    "display": {
        "window": list, "fullscreen": bool, "calibrated": bool,
        "monitor_width_cm": float, "viewing_distance_cm": float,
        "preview_margin_px": int,
    },
    "audio": {
        "enabled": bool, "frequency_hz": int, "tone_hz": float,
        "duration_s": float, "amplitude": int,
    },
    "session": {
        "subject": str, "output": str, "skip_instructions": bool,
        "headless": bool, "autoplay": bool, "screenshot": str,
    },
}


def _validate_scalar(value, expected_type: type, label: str) -> None:
    # bool is an int subclass, but accepting it as a trial count is a typo.
    if expected_type is float:
        try:
            valid = type(value) in (int, float) and math.isfinite(value)
        except OverflowError:
            valid = False
        expectation = "a finite number"
    else:
        valid = type(value) is expected_type
        expectation = {int: "an integer", bool: "a boolean", str: "a string"}[expected_type]
    if not valid:
        raise ValueError(f"Setting {label} must be {expectation}")


def _validate(data: dict, path: Path, *, complete: bool) -> None:
    unknown_sections = data.keys() - _SCHEMA.keys()
    if unknown_sections:
        raise ValueError(f"Unknown settings section in {path}: {sorted(unknown_sections)[0]}")
    if complete and data.keys() != _SCHEMA.keys():
        missing = sorted(_SCHEMA.keys() - data.keys())
        raise ValueError(f"Default settings file {path} is missing section: {missing[0]}")
    for section, values in data.items():
        if not isinstance(values, dict):
            raise ValueError(f"Settings section {section} in {path} must be a table")
        schema = _SCHEMA[section]
        unknown_keys = values.keys() - schema.keys()
        if unknown_keys:
            label = f"{section}.{sorted(unknown_keys)[0]}"
            raise ValueError(f"Unknown setting in {path}: {label}")
        if complete and values.keys() != schema.keys():
            missing = sorted(schema.keys() - values.keys())
            raise ValueError(f"Default settings file {path} is missing setting: {section}.{missing[0]}")
        for key, value in values.items():
            label = f"{section}.{key}"
            expected_type = schema[key]
            if expected_type is list:
                if not isinstance(value, list):
                    raise ValueError(f"Setting {label} must be a list")
                item_type = int if (section, key) == ("display", "window") else float
                for index, item in enumerate(value):
                    _validate_scalar(item, item_type, f"{label}[{index}]")
            else:
                _validate_scalar(value, expected_type, label)


def _read(path: Path, *, complete: bool) -> dict:
    try:
        with path.open("rb") as stream:
            data = tomllib.load(stream)
    except tomllib.TOMLDecodeError as error:
        raise ValueError(f"Invalid TOML settings file {path}: {error}") from error
    _validate(data, path, complete=complete)
    return data


def load_settings(path: Path | None = None) -> dict[str, dict]:
    """Return fresh validated defaults, overlaid by an optional partial file.

    The default file is reread on every call so editing it takes effect on the
    next run. An explicit file may contain only the sections/keys to override.
    Neither defaults nor override path-valued strings are resolved here.
    """
    settings = _read(DEFAULT_SETTINGS_PATH, complete=True)
    if path is not None:
        overrides = _read(Path(path).expanduser(), complete=False)
        for section, values in overrides.items():
            settings[section].update(values)
    return settings
