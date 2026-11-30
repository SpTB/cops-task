"""Window-independent motion and reward model for the mouse-only CoPs task.

Positions are fractions of the square stimulus field (x right, y down).  Motion
follows ``sim_targ_pos.m``/``pix_norm.m``; rewards follow ``calc_closeness.m``
and the multiplicative path in ``runTrialTaskCoPsx.m``.  Evidence is explicitly
time-weighted at a reference sample rate instead of counting display frames.
"""

from __future__ import annotations

from dataclasses import dataclass
import math
from numbers import Integral, Real

import numpy as np

from .settings import load_settings


_DEFAULTS = load_settings()


def _finite_number(name: str, value: Real, *, minimum: float, strict: bool = False) -> None:
    if isinstance(value, (bool, np.bool_)) or not isinstance(value, Real):
        raise ValueError(f"{name} must be a finite number")
    if not math.isfinite(value) or (value <= minimum if strict else value < minimum):
        relation = "greater than" if strict else "at least"
        raise ValueError(f"{name} must be finite and {relation} {minimum}")


def _integer(name: str, value: int, minimum: int) -> None:
    if isinstance(value, (bool, np.bool_)) or not isinstance(value, Integral) or value < minimum:
        raise ValueError(f"{name} must be an integer at least {minimum}")


@dataclass(frozen=True)
class TaskConfig:
    """Resolved nominal task settings, independent of actual display geometry."""

    trials: int = _DEFAULTS["task"]["trials"]
    duration_s: float = _DEFAULTS["task"]["duration_s"]
    step_hz: float = _DEFAULTS["timing"]["step_hz"]
    display_hz: int = _DEFAULTS["timing"]["display_hz"]
    targets: int = _DEFAULTS["task"]["targets"]
    field_deg: float = _DEFAULTS["geometry"]["field_deg"]
    radius_deg: float = _DEFAULTS["geometry"]["radius_deg"]
    reward_sigma_deg: float = _DEFAULTS["reward"]["sigma_deg"]
    peak_multiplier: float = _DEFAULTS["reward"]["peak_multiplier"]
    threshold: float = _DEFAULTS["reward"]["threshold"]
    reward_reference_hz: float = _DEFAULTS["reward"]["reference_hz"]
    reward_refractory_s: float = _DEFAULTS["reward"]["refractory_s"]
    max_peak_distance_deg: float = _DEFAULTS["reward"]["max_peak_distance_deg"]
    closeness_radius_multiplier: float = _DEFAULTS["reward"]["closeness_radius_multiplier"]
    step_sigma: float = _DEFAULTS["motion"]["step_sigma"]
    step_cap: float = _DEFAULTS["motion"]["step_cap"]
    hidden_fraction: float = _DEFAULTS["motion"]["hidden_fraction"]
    initial_radius: float = _DEFAULTS["motion"]["initial_radius"]
    boundary_max_attempts: int = _DEFAULTS["motion"]["boundary_max_attempts"]
    visibility: float = _DEFAULTS["stimulus"]["visibility"]
    seed: int = _DEFAULTS["task"]["seed"]

    def __post_init__(self) -> None:
        _integer("trials", self.trials, 1)
        _integer("display_hz", self.display_hz, 1)
        _integer("targets", self.targets, 1)
        _integer("seed", self.seed, 0)
        _integer("boundary_max_attempts", self.boundary_max_attempts, 1)
        if self.targets not in (1, 2):
            raise ValueError("targets must be 1 or 2")
        for name in (
            "duration_s", "step_hz", "field_deg", "radius_deg", "reward_sigma_deg",
            "threshold", "reward_reference_hz", "step_cap", "closeness_radius_multiplier",
        ):
            _finite_number(name, getattr(self, name), minimum=0.0, strict=True)
        _finite_number("peak_multiplier", self.peak_multiplier, minimum=1.0)
        _finite_number("step_sigma", self.step_sigma, minimum=0.0)
        _finite_number("hidden_fraction", self.hidden_fraction, minimum=0.0)
        _finite_number("visibility", self.visibility, minimum=0.0)
        _finite_number("reward_refractory_s", self.reward_refractory_s, minimum=0.0)
        _finite_number("max_peak_distance_deg", self.max_peak_distance_deg, minimum=0.0)
        _finite_number("initial_radius", self.initial_radius, minimum=0.0)
        if self.radius_deg >= self.field_deg / 2:
            raise ValueError("radius_deg must be smaller than half field_deg")
        if self.hidden_fraction > 0.5:
            raise ValueError("hidden_fraction must be between 0 and 0.5")
        if self.visibility > 1:
            raise ValueError("visibility must be between 0 and 1")
        if self.initial_radius > 1:
            raise ValueError("initial_radius must be between 0 and 1")
        if not math.isfinite(self.duration_s * self.step_hz):
            raise ValueError("duration_s * step_hz must be finite")

    @property
    def nsteps(self) -> int:
        return math.ceil(self.duration_s * self.step_hz)

    @property
    def radius_fraction(self) -> float:
        return self.radius_deg / self.field_deg


def generate_trajectory(config: TaskConfig, rng: np.random.Generator) -> np.ndarray:
    """Generate bounded independent Gaussian walks as (step, target, x/y).

    Like MATLAB, rejection is performed independently per axis, with a maximum
    of ``boundary_max_attempts`` followed by a newly drawn, clamped step. The first
    target starts at a random angle and ``initial_radius``; the second is opposite.
    """
    radius = config.radius_fraction
    extent = 0.5 - radius
    bound = 1.0 + 2.0 * radius * config.hidden_fraction / extent
    theta = rng.uniform(0.0, 2.0 * math.pi)
    start = config.initial_radius * np.array([math.cos(theta), math.sin(theta)])
    walks = np.empty((config.nsteps, config.targets, 2), dtype=np.float64)
    walks[0, 0] = start
    if config.targets == 2:
        walks[0, 1] = -start

    cap = config.step_cap * config.step_sigma

    def draw_step() -> float:
        return float(np.clip(rng.normal(0.0, config.step_sigma), -cap, cap))

    for step in range(1, config.nsteps):
        for target in range(config.targets):
            for axis in range(2):
                old = walks[step - 1, target, axis]
                for _ in range(config.boundary_max_attempts):
                    candidate = old + draw_step()
                    if -bound <= candidate <= bound:
                        break
                else:
                    candidate = float(np.clip(old + draw_step(), -bound, bound))
                walks[step, target, axis] = candidate

    low = radius * (1.0 - 2.0 * config.hidden_fraction)
    return np.clip(0.5 + walks * extent, low, 1.0 - low)


def sample_peak(config: TaskConfig, rng: np.random.Generator) -> np.ndarray:
    """Draw a peak uniformly in the configured disk, capped to the square field."""
    max_radius = min(config.max_peak_distance_deg / config.field_deg, 0.5)
    radius = max_radius * math.sqrt(rng.random())
    theta = rng.uniform(0.0, 2.0 * math.pi)
    return 0.5 + radius * np.array([math.cos(theta), math.sin(theta)])


def sample_reward(
    cursor: np.ndarray,
    targets: np.ndarray,
    config: TaskConfig,
    peak: np.ndarray,
) -> tuple[float, float, float]:
    """Return nearest-target closeness, landscape multiplier, and evidence rate.

    The returned rate is dimensionless.  ``RewardAccumulator`` multiplies it by
    elapsed seconds and the declared reference sample rate.  Invalid samples
    and cursor positions outside the square field return zero throughout.
    """
    cursor = np.asarray(cursor, dtype=np.float64)
    targets = np.asarray(targets, dtype=np.float64)
    peak = np.asarray(peak, dtype=np.float64)
    if cursor.shape != (2,) or peak.shape != (2,):
        raise ValueError("cursor and peak must each have shape (2,)")
    if targets.ndim != 2 or targets.shape[1] != 2 or targets.shape[0] == 0:
        raise ValueError("targets must have shape (N, 2), with at least one target")
    if any(not np.all(np.isfinite(value)) for value in (cursor, targets, peak)):
        return 0.0, 0.0, 0.0
    if any(np.any((value < 0.0) | (value > 1.0)) for value in (cursor, targets, peak)):
        return 0.0, 0.0, 0.0

    distance = float(np.min(np.linalg.norm(targets - cursor, axis=1)))
    closeness = max(0.0, 1.0 - distance / (config.closeness_radius_multiplier * config.radius_fraction))
    sigma = config.reward_sigma_deg / config.field_deg
    peak_distance_squared = float(np.dot(cursor - peak, cursor - peak))
    gaussian = math.exp(-peak_distance_squared / (2.0 * sigma * sigma))
    multiplier = 1.0 + (config.peak_multiplier - 1.0) * gaussian
    return closeness, multiplier, closeness * multiplier


class RewardAccumulator:
    """Accumulate time-weighted evidence and count accepted threshold crossings.

    Crossings are strict (``pending > threshold``), yield at most one event per
    update, and consume all pending evidence including the overshoot. Evidence
    continues accumulating during the refractory period, like the MATLAB
    hardware-reward path. ``dt`` controls credited evidence; optional ``now_s``
    provides actual elapsed trial time for the gate, independently of capped
    or excluded credit intervals. Invalid samples advance time without evidence
    or reward delivery.
    """

    def __init__(self, threshold: float, reference_hz: float,
                 refractory_s: float = _DEFAULTS["reward"]["refractory_s"]) -> None:
        _finite_number("threshold", threshold, minimum=0.0, strict=True)
        _finite_number("reference_hz", reference_hz, minimum=0.0, strict=True)
        _finite_number("refractory_s", refractory_s, minimum=0.0)
        self.threshold = float(threshold)
        self.reference_hz = float(reference_hz)
        self.refractory_s = float(refractory_s)
        self.points = 0
        self.pending = 0.0
        self.total_evidence = 0.0
        self.elapsed_s = 0.0
        self.last_reward_s: float | None = None

    @property
    def refractory_remaining_s(self) -> float:
        if self.last_reward_s is None:
            return 0.0
        return max(0.0, self.last_reward_s + self.refractory_s - self.elapsed_s)

    def update(self, rate: float, dt: float, *, now_s: float | None = None,
               valid: bool = True) -> bool:
        _finite_number("dt", dt, minimum=0.0)
        next_time = self.elapsed_s + dt if now_s is None else now_s
        _finite_number("now_s", next_time, minimum=0.0)
        if next_time < self.elapsed_s:
            raise ValueError("now_s must not move backwards")
        self.elapsed_s = float(next_time)
        if (not valid or isinstance(rate, (bool, np.bool_)) or not isinstance(rate, Real)
                or not math.isfinite(rate) or rate < 0):
            return False
        evidence = float(rate) * float(dt) * self.reference_hz
        if not math.isfinite(evidence):
            raise ValueError("rate * dt * reference_hz must be finite")
        self.pending += evidence
        self.total_evidence += evidence
        gate_open = (self.last_reward_s is None or self.refractory_s == 0
                     or self.elapsed_s > self.last_reward_s + self.refractory_s)
        if self.pending > self.threshold and gate_open:
            self.points += 1
            self.pending = 0.0
            self.last_reward_s = self.elapsed_s
            return True
        return False
