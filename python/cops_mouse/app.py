"""Single-window mouse runtime. Software timing is logged, not VBL certified."""

from __future__ import annotations

import argparse
from copy import deepcopy
import importlib.metadata
import json
import math
import os
from pathlib import Path
import platform
import subprocess
import sys
import time
import tomllib

import numpy as np

from . import __version__
from .model import TaskConfig, RewardAccumulator, generate_trajectory, sample_peak, sample_reward
from .storage import SessionWriter
from .stimuli import TextureBank, StimulusComposer, discover_banks
from .settings import DEFAULT_SETTINGS_PATH, load_settings

REPO_ROOT = Path(__file__).resolve().parents[2]


class ParticipantQuit(Exception):
    """An ordinary Escape/F4/window-close request."""


ARGUMENT_SETTINGS = {
    "subject": ("session", "subject"), "trials": ("task", "trials"),
    "duration": ("task", "duration_s"), "seed": ("task", "seed"),
    "targets": ("task", "targets"), "step_hz": ("timing", "step_hz"),
    "display_hz": ("timing", "display_hz"), "visibility": ("stimulus", "visibility"),
    "background": ("stimulus", "background"), "noise_level": ("stimulus", "noise_level"),
    "coherence": ("stimulus", "coherence"), "stimulus_dir": ("stimulus", "directory"),
    "output": ("session", "output"), "window": ("display", "window"),
    "fullscreen": ("display", "fullscreen"), "calibrated": ("display", "calibrated"),
    "monitor_width_cm": ("display", "monitor_width_cm"),
    "viewing_distance_cm": ("display", "viewing_distance_cm"), "peak": ("reward", "peak"),
    "skip_instructions": ("session", "skip_instructions"), "headless": ("session", "headless"),
    "autoplay": ("session", "autoplay"), "screenshot": ("session", "screenshot"),
    "reward_threshold": ("reward", "threshold"),
    "reward_reference_hz": ("reward", "reference_hz"),
    "reward_refractory": ("reward", "refractory_s"),
}


def resolve_settings_paths(settings: dict, custom_path: Path | None) -> dict:
    """Resolve bundled paths from the repo and overridden paths from their file."""
    result = deepcopy(settings)
    overrides = {}
    if custom_path is not None:
        with custom_path.open("rb") as stream:
            overrides = tomllib.load(stream)
    for section, key in (("stimulus", "directory"), ("session", "output"), ("session", "screenshot")):
        raw = result[section][key]
        if raw:
            base = custom_path.resolve().parent if custom_path is not None and key in overrides.get(section, {}) else REPO_ROOT
            path = Path(raw).expanduser()
            result[section][key] = str((base / path).resolve())
    return result


def parser(settings: dict | None = None) -> argparse.ArgumentParser:
    if settings is None:
        settings = resolve_settings_paths(load_settings(), None)
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--settings", type=Path, help=f"Partial TOML overrides for {DEFAULT_SETTINGS_PATH.name}")
    p.add_argument("--subject")
    p.add_argument("--trials", type=int)
    p.add_argument("--duration", type=float, help="Seconds per trial")
    p.add_argument("--seed", type=int)
    p.add_argument("--targets", type=int, choices=(1, 2))
    p.add_argument("--step-hz", type=float)
    p.add_argument("--display-hz", type=int, help="Software loop rate limit")
    p.add_argument("--visibility", type=float)
    p.add_argument("--background", choices=("dynamic", "static", "gray"))
    p.add_argument("--noise-level", type=int)
    p.add_argument("--coherence", type=float)
    p.add_argument("--stimulus-dir", type=Path)
    p.add_argument("--output", type=Path)
    p.add_argument("--window", nargs=2, type=int, metavar=("WIDTH", "HEIGHT"))
    p.add_argument("--fullscreen", action=argparse.BooleanOptionalAction)
    p.add_argument("--calibrated", action=argparse.BooleanOptionalAction, help="Require fullscreen and physical field sizing")
    p.add_argument("--monitor-width-cm", type=float)
    p.add_argument("--viewing-distance-cm", type=float)
    p.add_argument("--peak", nargs=2, type=float, metavar=("X", "Y"), help="Hidden peak as field fractions 0..1")
    p.add_argument("--reward-threshold", type=float)
    p.add_argument("--reward-reference-hz", type=float, help="Evidence units per second at rate=1")
    p.add_argument("--reward-refractory", type=float, help="Minimum seconds between rewards; zero disables")
    p.add_argument("--mute", action=argparse.BooleanOptionalAction)
    p.add_argument("--skip-instructions", action=argparse.BooleanOptionalAction)
    p.add_argument("--headless", action=argparse.BooleanOptionalAction, help="Dummy display with simulated tracking for diagnostics")
    p.add_argument("--autoplay", action=argparse.BooleanOptionalAction, help="Simulated tracking and automatic screen advance")
    p.add_argument("--screenshot", type=Path, help="Save the first active task frame as a PNG")
    defaults = {name: deepcopy(settings[section][key]) for name, (section, key) in ARGUMENT_SETTINGS.items()}
    for name in ("stimulus_dir", "output", "screenshot"):
        defaults[name] = Path(defaults[name]) if defaults[name] else None
    defaults["peak"] = defaults["peak"] or None
    defaults["mute"] = not settings["audio"]["enabled"]
    p.set_defaults(**defaults)
    return p


def settings_from_args(args: argparse.Namespace, settings: dict) -> dict:
    result = deepcopy(settings)
    for name, (section, key) in ARGUMENT_SETTINGS.items():
        value = getattr(args, name)
        if isinstance(value, Path):
            value = str(value.expanduser().resolve())
        if value is None:
            value = [] if name == "peak" else ""
        result[section][key] = value
    result["audio"]["enabled"] = not args.mute
    return result


def validate_args(args: argparse.Namespace, settings: dict | None = None) -> TaskConfig:
    settings = settings_from_args(args, load_settings() if settings is None else settings)
    reward, motion, geometry = settings["reward"], settings["motion"], settings["geometry"]
    config = TaskConfig(trials=args.trials, duration_s=args.duration, seed=args.seed,
                        targets=args.targets, step_hz=args.step_hz,
                        display_hz=args.display_hz, visibility=args.visibility,
                        field_deg=geometry["field_deg"], radius_deg=geometry["radius_deg"],
                        reward_sigma_deg=reward["sigma_deg"], peak_multiplier=reward["peak_multiplier"],
                        threshold=reward["threshold"], reward_reference_hz=reward["reference_hz"],
                        reward_refractory_s=reward["refractory_s"],
                        max_peak_distance_deg=reward["max_peak_distance_deg"],
                        closeness_radius_multiplier=reward["closeness_radius_multiplier"],
                        step_sigma=motion["step_sigma"], step_cap=motion["step_cap"],
                        hidden_fraction=motion["hidden_fraction"], initial_radius=motion["initial_radius"],
                        boundary_max_attempts=motion["boundary_max_attempts"])
    if not config.field_deg < 180:
        raise ValueError("geometry.field_deg must be smaller than 180")
    if args.stimulus_dir is None or args.output is None:
        raise ValueError("stimulus.directory and session.output must not be empty")
    if len(args.window) != 2 or any(type(value) is not int or value < 320 for value in args.window):
        raise ValueError("Window width and height must each be at least 320 pixels")
    if args.calibrated and not args.fullscreen:
        raise ValueError("--calibrated requires --fullscreen")
    for name in ("monitor_width_cm", "viewing_distance_cm"):
        value = getattr(args, name)
        if not math.isfinite(value) or value <= 0:
            raise ValueError(f"{name} must be finite and positive")
    if args.noise_level < 1:
        raise ValueError("--noise-level must be a positive integer")
    if not math.isfinite(args.coherence) or not 0 < args.coherence <= 1:
        raise ValueError("--coherence must be in (0, 1]")
    if args.peak is not None and len(args.peak) != 2:
        raise ValueError("reward.peak must be empty or contain exactly two field fractions")
    if args.peak is not None and (not np.isfinite(args.peak).all() or not all(0 <= x <= 1 for x in args.peak)):
        raise ValueError("--peak coordinates must be finite field fractions in [0, 1]")
    if args.background not in ("dynamic", "static", "gray"):
        raise ValueError("stimulus.background must be dynamic, static, or gray")
    for name in ("cue_s", "go_delay_s", "autoplay_wait_s", "max_credit_interval_s"):
        value = settings["timing"][name]
        if not math.isfinite(value) or value < 0:
            raise ValueError(f"timing.{name} must be finite and nonnegative")
    if settings["display"]["preview_margin_px"] < 0 or settings["display"]["preview_margin_px"] >= min(args.window) - 1:
        raise ValueError("display.preview_margin_px must be nonnegative and smaller than the window")
    if settings["stimulus"]["mask_sigma_mult"] <= 0:
        raise ValueError("stimulus.mask_sigma_mult must be positive")
    audio = settings["audio"]
    if audio["frequency_hz"] <= 0 or audio["duration_s"] <= 0 or audio["tone_hz"] <= 0:
        raise ValueError("Audio sample rate, tone frequency and duration must be positive")
    if audio["tone_hz"] >= audio["frequency_hz"] / 2 or not 0 <= audio["amplitude"] <= 32767:
        raise ValueError("Audio tone must be below half the sample rate and amplitude in [0, 32767]")
    return config


def field_size(window: tuple[int, int], args: argparse.Namespace, config: TaskConfig) -> int:
    if args.calibrated:
        width_cm = 2 * args.viewing_distance_cm * math.tan(math.radians(config.field_deg / 2))
        side = round(width_cm / args.monitor_width_cm * window[0])
        if side > min(window) or side < 2:
            raise ValueError(f"The {config.field_deg:g} degree field needs {side}px; it does not fit {window}")
        return side
    return min(window) - args.preview_margin_px


def software_metadata() -> dict:
    versions = {"python": platform.python_version(), "cops_mouse": __version__}
    for package in ("numpy", "scipy", "pygame-ce"):
        versions[package] = importlib.metadata.version(package)
    try:
        commit = subprocess.run(["git", "rev-parse", "HEAD"], cwd=REPO_ROOT,
                                capture_output=True, text=True, timeout=3, check=True).stdout.strip()
        dirty = bool(subprocess.run(["git", "status", "--porcelain", "--untracked-files=normal"],
                                   cwd=REPO_ROOT, capture_output=True, text=True,
                                   timeout=3, check=True).stdout.strip())
    except (OSError, subprocess.SubprocessError):
        commit, dirty = None, None
    return {"versions": versions, "platform": platform.platform(), "git_commit": commit, "git_dirty": dirty}


def create_reward_sound(pygame, audio: dict | None = None):
    """Build the cue in the mixer's actual format, including existing mixers."""
    audio = load_settings()["audio"] if audio is None else audio
    pygame.mixer.init(frequency=audio["frequency_hz"], size=-16, channels=2, allowedchanges=0)
    mixer_format = pygame.mixer.get_init()
    if mixer_format is None:
        raise pygame.error("Audio mixer did not initialize")
    frequency, sample_size, channels = mixer_format
    if sample_size != -16 or frequency <= 0 or channels < 1:
        raise ValueError(f"Unsupported reward audio format: {mixer_format}")
    duration = audio["duration_s"]
    t = np.arange(round(duration * frequency)) / frequency
    beep = (audio["amplitude"] * np.sin(2 * np.pi * audio["tone_hz"] * t)
            * np.sin(np.pi * t / duration) ** 2).astype(np.int16)
    # sndarray requires (samples,) for mono and (samples, channels) otherwise.
    if channels > 1:
        beep = np.repeat(beep[:, None], channels, axis=1)
    return pygame.sndarray.make_sound(beep)


class MouseApp:
    def __init__(self, args: argparse.Namespace, config: TaskConfig, writer: SessionWriter, banks: list[Path], settings: dict):
        # Set SDL configuration before importing/initializing the display or mixer.
        if args.headless:
            os.environ["SDL_VIDEODRIVER"] = "dummy"
            os.environ["SDL_AUDIODRIVER"] = "dummy"
        os.environ.setdefault("PYGAME_HIDE_SUPPORT_PROMPT", "1")
        import pygame
        self.pg, self.args, self.config, self.writer, self.banks = pygame, args, config, writer, banks
        self.settings = settings
        self.completed_trials = 0
        self.points = 0
        self.complete = False
        self.active_summary = None
        pygame.display.init()
        pygame.font.init()
        flags = pygame.FULLSCREEN if args.fullscreen else 0
        size = (0, 0) if args.fullscreen else tuple(args.window)
        self.screen = pygame.display.set_mode(size, flags)
        pygame.display.set_caption("CoPs — Python mouse task")
        pygame.mouse.set_visible(True)
        self.clock = pygame.time.Clock()
        side = field_size(self.screen.get_size(), args, config)
        self.field = pygame.Rect(0, 0, side, side)
        self.field.center = self.screen.get_rect().center
        self.rng = np.random.default_rng(config.seed)
        self.peak = np.array(args.peak) if args.peak is not None else sample_peak(config, self.rng)
        self.sound = None
        if not args.mute:
            try:
                self.sound = create_reward_sound(pygame, settings["audio"])
                writer.event("audio_ready", mixer_format=list(pygame.mixer.get_init()))
            except (pygame.error, ValueError) as error:
                writer.event("audio_unavailable", message=str(error))
                print(f"Reward sound disabled: {error}", file=sys.stderr, flush=True)
        writer.event("display_opened", size=list(self.screen.get_size()), field_rect=list(self.field),
                     calibrated=args.calibrated, hidden_peak=self.peak.tolist(),
                     timing="perf_counter software timestamps; no verified VBL sync")
        self.screenshot_saved = False

    def poll(self) -> bool:
        """Pump every iteration, including screens and loading. Return SPACE edge."""
        start = False
        for event in self.pg.event.get():
            if event.type == self.pg.QUIT:
                raise ParticipantQuit()
            if event.type == self.pg.KEYDOWN:
                if event.key in (self.pg.K_ESCAPE, self.pg.K_F4):
                    raise ParticipantQuit()
                if event.key == self.pg.K_SPACE:
                    start = True
        return start

    def message(self, title: str, lines: list[str], seconds: float | None = None) -> None:
        self.screen.fill((25, 27, 31))
        width, height = self.screen.get_size()
        for font_size in range(30, 9, -1):
            font = self.pg.font.Font(None, font_size)
            title_font = self.pg.font.Font(None, round(font_size * 1.4))
            wrapped = []
            for line in lines:
                current = ""
                for word in line.split():
                    candidate = f"{current} {word}".strip()
                    if current and font.size(candidate)[0] > width - 60:
                        wrapped.append(current)
                        current = word
                    else:
                        current = candidate
                wrapped.append(current)
            spacing = font.get_linesize() + 8
            total_height = len(wrapped) * spacing + title_font.get_linesize() + 24
            if total_height <= height - 60 and title_font.size(title)[0] <= width - 60:
                break
        y = max(20, (height - total_height) // 2)
        rendered = title_font.render(title, True, (240, 242, 246))
        self.screen.blit(rendered, rendered.get_rect(centerx=width // 2, y=y))
        y += title_font.get_linesize() + 24
        for line in wrapped:
            rendered = font.render(line, True, (210, 216, 225))
            self.screen.blit(rendered, rendered.get_rect(centerx=width // 2, y=y))
            y += spacing
        self.pg.display.flip()
        self.wait(seconds)

    def wait(self, seconds: float | None) -> None:
        started = time.perf_counter()
        if seconds is None and self.args.autoplay:
            seconds = self.settings["timing"]["autoplay_wait_s"]
        while True:
            advance = self.poll()
            if seconds is None and advance:
                return
            if seconds is not None and time.perf_counter() - started >= seconds:
                return
            self.clock.tick(self.config.display_hz)

    def surface(self, image: np.ndarray):
        # Pygame surfarrays use x,y,channel; NumPy images use y,x.
        rgb = np.repeat(image.T[:, :, None], 3, axis=2)
        source = self.pg.surfarray.make_surface(rgb)
        return self.pg.transform.smoothscale(source, self.field.size)

    def present(self, stimulus, targets: np.ndarray, cue: bool = False) -> None:
        self.screen.fill((32, 32, 32))
        self.screen.blit(stimulus, self.field)
        if cue:
            for point in targets:
                center = self.field.topleft + point * self.field.width
                self.pg.draw.circle(self.screen, (245, 245, 245), center,
                                    round(self.config.radius_fraction * self.field.width), 2)
        self.pg.display.flip()

    def run_trial(self, number: int) -> dict:
        from dataclasses import asdict
        # Independent per-trial seeds allow exact reconstruction without RNG replay.
        trial_seed = int(self.rng.integers(0, 2**32))
        rng = np.random.default_rng(trial_seed)
        image_dir = self.banks[int(rng.integers(len(self.banks)))]
        rotation = int(rng.integers(4))
        trajectory = generate_trajectory(self.config, rng)
        bank = TextureBank(image_dir, background=self.args.background,
                           noise_level=self.args.noise_level, coherence=self.args.coherence, rotation_k=rotation)
        composer = StimulusComposer(bank.size, self.config.radius_fraction * bank.size,
                                    visibility=self.config.visibility,
                                    mask_sigma_mult=self.settings["stimulus"]["mask_sigma_mult"],
                                    local_mean=self.settings["stimulus"]["local_mean"],
                                    normalize=self.args.background == "dynamic" and self.settings["stimulus"]["normalize_dynamic"])
        self.writer.start_trial(number, {"seed": trial_seed, "config": asdict(self.config),
                                        "bank": bank.metadata, "peak": self.peak.tolist()}, trajectory)
        self.active_summary = {"points": 0, "total_evidence": 0.0, "duration_s": 0.0, "sample_count": 0}
        self.message(f"Trial {number} of {self.config.trials}",
                     ["Move the mouse to follow either target.", "Press SPACE when ready. Escape or F4 ends the session."])
        first = self.surface(composer.compose(*bank.frames(0), trajectory[0] * bank.size))
        self.present(first, trajectory[0], cue=True)
        self.wait(self.settings["timing"]["cue_s"])
        self.present(first, trajectory[0])
        if not self.screenshot_saved and self.args.screenshot:
            self.args.screenshot.parent.mkdir(parents=True, exist_ok=True)
            self.pg.image.save(self.screen, str(self.args.screenshot))
            self.screenshot_saved = True
        self.wait(self.settings["timing"]["go_delay_s"])
        self.writer.event("stimulus_started", trial=number)
        accumulator = RewardAccumulator(self.config.threshold, self.config.reward_reference_hz,
                                        self.config.reward_refractory_s)
        start = time.perf_counter()
        last_sample = start
        last_elapsed = 0.0
        displayed_step = 0
        presented_steps = {0}
        self.writer.event("frame_presented", trial=number, step=0, time_s=0.0)
        max_interval = 0.0
        dropped_evidence_s = 0.0
        uncredited_invalid_s = 0.0
        sample_count = 0
        previous_valid = False

        def credit(now: float) -> bool:
            nonlocal last_sample, last_elapsed, max_interval, dropped_evidence_s, sample_count
            nonlocal previous_valid, uncredited_invalid_s
            elapsed = min(now - start, self.config.duration_s)
            raw_dt = max(0.0, elapsed - last_elapsed)
            max_interval = max(max_interval, now - last_sample)
            targets = trajectory[displayed_step]
            pointer_px = np.array(self.pg.mouse.get_pos(), dtype=float)
            cursor = (pointer_px - self.field.topleft) / self.field.width
            valid = bool(self.pg.mouse.get_focused() and self.pg.key.get_focused())
            if self.args.autoplay:
                cursor = targets[0].copy()
                pointer_px = cursor * self.field.width + self.field.topleft
                valid = True
            close, multiplier, rate = sample_reward(cursor, targets, self.config, self.peak)
            if not valid:
                close, rate = 0.0, 0.0
            in_field = bool(np.isfinite(cursor).all() and np.all((cursor >= 0) & (cursor <= 1)))
            current_valid = valid and in_field
            # Every observation advances the clock. Do not back-credit the first
            # observation after GO, lost focus, invalid input, or field reentry.
            dt = raw_dt if previous_valid and current_valid else 0.0
            uncredited_invalid_s += raw_dt - dt
            cap = self.settings["timing"]["max_credit_interval_s"]
            if cap > 0:
                dropped_evidence_s += max(0.0, dt - cap)
                dt = min(dt, cap)
            weight = dt * self.config.reward_reference_hz
            awarded = accumulator.update(rate, dt, now_s=elapsed, valid=current_valid)
            self.writer.sample({"trial": number, "time_s": elapsed, "step": displayed_step,
                                "mouse_x_px": float(pointer_px[0]), "mouse_y_px": float(pointer_px[1]),
                                "x_fraction": float(cursor[0]), "y_fraction": float(cursor[1]),
                                "focused": valid, "in_field": in_field,
                                "interval_s": raw_dt, "credited_interval_s": dt,
                                "closeness": close, "multiplier": multiplier, "reward_rate": rate,
                                "reward_update_weight": weight,
                                "weighted_reward_evidence": rate * weight,
                                "evidence": accumulator.pending, "points": accumulator.points,
                                "refractory_remaining_s": accumulator.refractory_remaining_s})
            sample_count += 1
            if awarded:
                self.writer.event("reward", trial=number, time_s=elapsed, points=accumulator.points)
                if self.sound is not None:
                    self.sound.play()
            self.active_summary = {
                "points": accumulator.points, "total_evidence": accumulator.total_evidence,
                "duration_s": elapsed, "sample_count": sample_count,
                "max_sample_interval_s": max_interval, "uncredited_stall_s": dropped_evidence_s,
                "uncredited_invalid_s": uncredited_invalid_s,
                "presented_steps": len(presented_steps),
                "skipped_steps": self.config.nsteps - len(presented_steps),
            }
            last_sample, last_elapsed = now, elapsed
            previous_valid = current_valid
            return now - start >= self.config.duration_s

        while True:
            self.poll()
            now = time.perf_counter()
            if credit(now):
                break
            step = min(int((now - start) * self.config.step_hz), self.config.nsteps - 1)
            if step != displayed_step:
                frame = self.surface(composer.compose(*bank.frames(step), trajectory[step] * bank.size))
                # Loading/composition happens while the old target is still visible.
                # Sample that interval against the old target immediately before flip.
                self.poll()
                if credit(time.perf_counter()):
                    break
                before_flip = time.perf_counter()
                self.present(frame, trajectory[step])
                after_flip = time.perf_counter()
                # The old target was visible until this flip. Credit its elapsed
                # interval as well, rather than making evidence depend on flip cost.
                self.poll()
                finished = credit(after_flip)
                displayed_step = step
                presented_steps.add(step)
                self.writer.event("frame_presented", trial=number, step=step,
                                  time_s=after_flip - start, flip_call_s=after_flip - before_flip)
                if finished:
                    break
            self.clock.tick(self.config.display_hz)
        result = {"points": accumulator.points, "total_evidence": accumulator.total_evidence,
                  "duration_s": self.config.duration_s, "wall_duration_s": time.perf_counter() - start,
                  "sample_count": sample_count, "max_sample_interval_s": max_interval,
                  "uncredited_stall_s": dropped_evidence_s,
                  "uncredited_invalid_s": uncredited_invalid_s,
                  "presented_steps": len(presented_steps),
                  "skipped_steps": self.config.nsteps - len(presented_steps)}
        self.writer.end_trial("complete", **result)
        self.active_summary = None
        return result

    def summary(self) -> dict:
        return {"completed_trials": self.completed_trials, "points": self.points}

    def save_partial(self, status: str, **details) -> None:
        summary = self.summary()
        if self.active_summary is not None:
            summary["partial_trial_points"] = self.active_summary["points"]
            self.writer.end_trial(status, **self.active_summary)
            self.active_summary = None
        self.writer.close(status, **summary, **details)

    def run(self) -> dict:
        if not self.args.skip_instructions:
            self.message("Continuous Psychophysics", [
                "Follow either moving texture patch with the mouse cursor.",
                "You can switch between targets at any time. No clicking is needed.",
                "Accurate tracking earns points. Some locations earn points faster.",
                "Each beep marks one point. The target circles disappear when tracking begins.",
                "Press SPACE to continue. Escape or F4 ends and saves the session."])
        for number in range(1, self.config.trials + 1):
            self.poll()
            result = self.run_trial(number)
            self.points += result["points"]
            self.completed_trials += 1
            if number < self.config.trials:
                self.message("Trial complete", [f"This trial: {result['points']} points",
                                               f"Session total: {self.points} points", "Press SPACE to continue."])
        summary = self.summary()
        # Save completion before waiting at the final screen.
        self.writer.close("complete", **summary)
        self.complete = True
        self.message("Session complete", [f"You earned {self.points} points.", "Thank you. Press SPACE to close."])
        return summary


def main(argv: list[str] | None = None) -> int:
    bootstrap = argparse.ArgumentParser(add_help=False)
    bootstrap.add_argument("--settings", type=Path)
    selected, _ = bootstrap.parse_known_args(argv)
    try:
        if selected.settings is not None:
            selected.settings = selected.settings.expanduser().resolve()
        settings = resolve_settings_paths(load_settings(selected.settings), selected.settings)
    except (ValueError, OSError) as error:
        bootstrap.error(str(error))
    p = parser(settings)
    args = p.parse_args(argv)
    args.settings = selected.settings
    args.autoplay = args.autoplay or args.headless
    try:
        settings = settings_from_args(args, settings)
        args.preview_margin_px = settings["display"]["preview_margin_px"]
        config = validate_args(args, settings)
        banks = discover_banks(args.stimulus_dir.resolve())
        if not banks:
            raise ValueError(f"No texture banks found under {args.stimulus_dir}")
    except (ValueError, OSError) as error:
        p.error(str(error))
    from dataclasses import asdict
    metadata = {"config": asdict(config), "software": software_metadata(),
                "arguments": {key: str(value) if isinstance(value, Path) else value for key, value in vars(args).items()},
                "input_source": "simulated" if args.autoplay else "mouse",
                "settings_source": str(DEFAULT_SETTINGS_PATH),
                "settings_overrides_source": str(args.settings.resolve()) if args.settings else None,
                "resolved_settings": settings,
                "reward_integration": {
                    "method": "elapsed_time", "reference_hz": config.reward_reference_hz,
                    "refractory_s": config.reward_refractory_s,
                    "accumulate_during_refractory": True,
                    "max_credit_interval_s": settings["timing"]["max_credit_interval_s"],
                    "crossing": "strictly greater than threshold; discard overshoot",
                }}
    writer = SessionWriter(args.output.resolve(), args.subject, metadata)
    print(f"Session data: {writer.path}", flush=True)
    app = None
    try:
        app = MouseApp(args, config, writer, banks, settings)
        summary = app.run()
        print(json.dumps({"status": "complete", **summary}), flush=True)
        return 0
    except (ParticipantQuit, KeyboardInterrupt):
        if app is not None and app.complete:
            print(json.dumps({"status": "complete", **app.summary()}), flush=True)
        else:
            if app is not None:
                app.save_partial("aborted", reason="participant_exit")
            else:
                writer.close("aborted", reason="participant_exit")
            print("Session ended; collected data saved.", flush=True)
        return 0
    except Exception as error:
        if app is not None:
            app.save_partial("error", error=f"{type(error).__name__}: {error}")
        else:
            writer.close("error", error=f"{type(error).__name__}: {error}")
        print(f"Task failed; collected data saved: {error}", file=sys.stderr)
        return 1
    finally:
        if app is not None:
            app.pg.quit()
        else:
            # Initialization may fail after creating the SDL window.
            pygame = sys.modules.get("pygame")
            if pygame is not None:
                pygame.quit()


if __name__ == "__main__":
    raise SystemExit(main())
