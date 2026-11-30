# Mouse-only Python port

Branch: `python`, based on `human` at `190f771`.

## Objective

Provide a runnable desktop CoPs task implemented entirely in Python, using the
mouse as the only tracking input. Preserve the core target motion, texture
composition, hidden reward landscape, threshold crossings, and trial records.
Keep the existing MATLAB implementation available as the behavioral reference.

## Execution plan

1. **Isolate the work.** Create `python`; leave existing presentation edits alone.
2. **Port the task model.** Add validated settings, seeded target random walks,
   normalized coordinates, a hidden Gaussian peak, closeness and reward evidence.
   Keep the model independent of the window system so calculations can be tested.
3. **Port stimulus loading and composition.** Read the bundled/current MAT texture
   banks with SciPy, implement Gaussian masks, local target mean matching,
   static/dynamic/gray backgrounds and composite statistics normalization in NumPy.
   No MATLAB process, EyeLink, DataPixx, or Psychtoolbox is required at runtime.
4. **Build the participant app.** Use pygame-ce for one window, mouse sampling,
   instructions, SPACE to start, target cues, reward sound, trial feedback,
   safe early exit, and a session summary. Default to a short three-trial preview.
5. **Record reproducible sessions.** Save resolved settings and software versions,
   seeds, target trajectories, texture selection, mouse samples, reward events,
   presentation times, and trial/session completion status as JSON and CSV.
6. **Verify and document.** Test meaningful motion/scoring/composition invariants,
   exercise the real bundled bank, run automated headless session checks and a
   desktop render check, and document installation, launch commands and limits.

## First-version scope and deliberate differences

- Retain the 18 s / 30 Hz, two-target, 26 degree field, 2 degree target radius,
  3.5 degree reward sigma and 2.25 peak multiplier. Use a threshold of 300,
  matching the updated human task under 240 Hz elapsed-time weighting.
- A preview window scales the nominal field to fit; it is not a calibrated
  physical angular display. Add a fullscreen geometry mode for calibrated sizing.
- Integrate reward evidence by elapsed time at a configurable reference rate,
  defaulting to 240 Hz to preserve the approximate evidence scale measured in
  example monkey recordings. Apply the same rule on the active MATLAB branches.
  Time weighting removes the direct dependence of evidence rate on scoring-loop
  frequency. Scores still require validation before comparing participants.
- Credit uncapped elapsed intervals by default. Require previous and current
  active/valid samples, giving the first sample after GO or reentry zero weight.
  Credit rendering and flip time against the old target until the new frame is
  presented. A positive optional interval cap is explicit and recorded.
- Preserve strict threshold crossing and discard the overshoot after an event.
  Apply a configurable 0.25-second refractory gate while continuing to accumulate
  evidence, independently of hardware rewards and sound.
- Centralize parameters in `python/cops_mouse/defaults.toml`, with optional
  partial `--settings` overrides and explicit command-line options taking
  precedence. Save the resolved settings and their sources in session metadata.
- Use one fixed hidden peak per session initially; optional explicit coordinates
  make debugging possible. Full randomized block schedules remain follow-up work.
- Omit eye tracking/calibration, rig I/O, photodiode synchronization, dual
  keyboards, experimenter overlay, movie export, payout, and extended training.
- Reuse stored texture frames; porting the original offline texture synthesis
  algorithm and validating numerical parity are follow-up work. The Python task
  itself runs without MATLAB and can read the bundled bank immediately.
- Software presentation timestamps are diagnostics, not verified VBL/onset times.

## Acceptance checks

- A fresh Python environment can install declared dependencies and launch the app.
- Existing bundled textures load without changing their stored arrays.
- Target paths are bounded and repeatable for a seed; invalid input earns nothing.
- Reward behavior and texture composition agree with independently specified
  equations, including overlapping masks and threshold boundaries.
- Completed and aborted sessions retain readable, internally consistent output.
- A headless automated run reaches the same states and writer used by mouse runs.

## Later milestones

Validate actual mouse/display timing on the intended machine; add original
instruction/training and reward-peak block schedules; port texture synthesis;
compare frame and reward fixtures with MATLAB; assess an experimental display
backend if research timing requirements exceed the initial pygame runtime.

## First implementation status

Steps 1–6 are implemented. See `python/README.md` for installation, commands,
output schema and behavioral differences. The package installs successfully in
the local `.venv-python` environment. The test suite exercises the real bundled
bank, model equations and runtime completion/abort/error paths. A native desktop autoplay preview and
a full 18-second headless trial both completed with readable session output.
The latter also verified stored-frame cycling and generated a reward sound with
the SDL dummy audio driver. These are software checks; actual mouse-device and
physical display timing remain unvalidated.

Audio regression checks cover existing mono/stereo mixers, the negotiated
sample rate, and nonfatal sound-array errors. An unmuted native Windows autoplay
session also completed using the actual 44.1 kHz, signed 16-bit stereo mixer.

## Reward timing and settings follow-up

The first Python implementation had no refractory period and weighted evidence
at 500 Hz; a provisional 60 Hz reference followed. Both are superseded by the
user-agreed elapsed-time policy on the active `main`, `human` and `python`
acquisition branches:

`weighted evidence = raw contribution * elapsed seconds * 240`

The two checked monkey sessions averaged about 237 Hz (Lychee, 29 July 2026) and
242 Hz (Kaki, 29 May 2026) between trials, making 240 Hz an appropriate common
reference scale. The saved hardware eye stream was 500 Hz, but the historical
task scored one position per loop visit rather than every buffered sample.
Exact per-update scoring timestamps were absent in those recordings. These
measurements establish an average scale, not exact point-count parity.

Python exposes `reward.reference_hz = 240.0`; MATLAB exposes
`rew.evidenceReferenceHz = 240`. An interval of 1/240 second has weight 1, 2 ms
has weight 0.48, and 1/120 second has weight 2. The first active/valid update
anchors the clock with zero weight, as does reentry after invalid/inactive input.
There is no default cap (`timing.max_credit_interval_s = 0.0` in Python,
`rew.evidenceMaxIntervalSecs = Inf` in MATLAB). Optional caps remain explicit.
Rendering and flip intervals are included, preserving elapsed-time credit.

MATLAB keeps raw `scaledReward` values for existing analysis and accumulates
the separate `weightedRewardEvidence` stream, including per-target evidence.
Its new records save aligned scoring timestamps, intervals and weights, so
future timing audits need not infer update rate from counts alone. The Python
sample log likewise saves elapsed intervals, update weights and weighted evidence.
See `docs/reward_timing.md` for the MATLAB timing contract.

Refractory behavior and the monkey branch's threshold are retained. The human
main-task threshold was increased from 150 to 300, and Python now uses 300 too
so that the human-task implementations have consistent defaults. That increase
compensates for the human session's approximately 120 Hz prior scoring under the
new 240 Hz reference. Payout limits and tutorial/pursuit thresholds are unchanged.
The common weighting scale alone does not make Python, human and monkey point totals equal:
their task settings and tracking behavior still differ, and threshold overshoot
is discarded after each accepted reward.

The 0.25-second Python refractory gate follows MATLAB's hardware-reward timing:
evidence continues accumulating while rewards are blocked, a valid sample can
release pending evidence only after the interval has elapsed, and acceptance
consumes all pending evidence. The original MATLAB gate is inactive when
`rewOn=false`, including its current mouse mode. The Python gate is deliberately
independent of that hardware flag and can be disabled with `refractory_s=0.0`.

`defaults.toml` provides the editable settings entry point analogous to
`setDefaultsCoPs.m`. Custom TOML files can override a subset of keys; explicit
CLI arguments override both sources. Relative custom paths are resolved from
the custom file, and the saved session records the final resolved settings.
