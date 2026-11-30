# CoPs mouse task in Python

This is the first runnable Python port of the human CoPs task. It uses the
mouse to track either of two moving texture patches and saves points, cursor
samples, stimulus trajectories and timing diagnostics. The task runs without
MATLAB, Psychtoolbox, an eye tracker or rig hardware.

The explicit implementation plan and follow-up milestones are in
[python_port_plan.md](../docs/python_port_plan.md).

## Install and run

From the repository root in PowerShell, using Python 3.11 or newer:

```powershell
python -m venv .venv-python
.\.venv-python\Scripts\python.exe -m pip install -e "./python[test]"
.\.venv-python\Scripts\python.exe -m cops_mouse --subject P001
```

The environment is already prepared on this checkout. The last command starts
a windowed preview: three 18-second trials, two targets, dynamic background,
30 target steps per second, visible mouse cursor and reward beeps.

On macOS/Linux, substitute `.venv-python/bin/python` for the Windows executable.
You can also run `python python/run_task.py` with the dependencies installed.

Follow either target with the cursor; no mouse button is required. SPACE
advances instructions, starts the next trial, and leaves feedback screens.
Escape, F4 or closing the window saves the partial session and exits. Points
from an unfinished trial remain in its record and are excluded from completed
session points. Moving outside the field or losing window/mouse focus earns
no evidence. Trial time continues while focus is lost.

## Settings

[cops_mouse/defaults.toml](cops_mouse/defaults.toml) is the Python equivalent of
`setDefaultsCoPs.m`. It holds the default task, timing, geometry, motion, reward,
stimulus, display, audio and session parameters. Edit this commented file to
change the usual setup; the next launch reads it again.

For example, the reward section includes:

```toml
[reward]
threshold = 300.0
reference_hz = 240.0
refractory_s = 0.25
sigma_deg = 3.5
peak_multiplier = 2.25
```

The reference rate sets the evidence units; it does not request a 240 Hz mouse
or display update rate. In the timing section, `max_credit_interval_s = 0.0`
means elapsed intervals are uncapped. Set a positive value only when an explicit
maximum credit interval is wanted; any capped time is recorded.

You can keep a separate settings file containing only the values you want to
change, then select it with `--settings`. Values are resolved in this order:
bundled defaults, custom settings, explicitly supplied command-line options.
Unknown section/key names and invalid values are rejected before the task runs.

```powershell
.\.venv-python\Scripts\python.exe -m cops_mouse --settings my_settings.toml --subject P001
.\.venv-python\Scripts\python.exe -m cops_mouse --reward-threshold 200 --reward-refractory 0.5
```

Relative paths in the bundled defaults are resolved from the repository root.
Paths written in a custom settings file are relative to that file; paths passed
on the command line are relative to the current working directory. Session
metadata save the resolved settings and source-file paths.

## Useful commands

```powershell
# Easier, single-target preview with a gray background
.\.venv-python\Scripts\python.exe -m cops_mouse --targets 1 --background gray --duration 8

# Use an existing generated bank (the session parent containing image folders)
.\.venv-python\Scripts\python.exe -m cops_mouse --stimulus-dir stimuli/my_session --trials 10

# Fullscreen with physical display geometry; the 26-degree field must fit
.\.venv-python\Scripts\python.exe -m cops_mouse --fullscreen --calibrated --monitor-width-cm 54 --viewing-distance-cm 55

# Automatic diagnostic session; these data are explicitly labeled simulated
.\.venv-python\Scripts\python.exe -m cops_mouse --headless --trials 2 --duration 1 --mute

# Tests, including real bundled-bank loading and interrupted sessions
.\.venv-python\Scripts\python.exe -m pytest python/tests -q
```

Other options include `--seed`, `--visibility`, `--background static`, `--mute`,
`--window 960 720`, `--output`, `--noise-level`, `--coherence`,
`--peak X Y` (hidden peak as field fractions), `--reward-reference-hz`, and
`--screenshot path.png`.
Run `--help` for the full list. A stored `mixXX` bank must exist for the chosen
coherence; missing banks cause a clear error rather than substitute textures.

The default stimulus directory is the repository's bundled
`test_data/test_stim`. The task also accepts one image directory. Texture data
are conventional MAT files read by SciPy; v7.3/HDF5 banks are not yet supported.
Full and scrambled sequences cycle when a trial needs more frames than stored.
Each trial selects an image and a shared 0/90/180/270-degree texture rotation
using a recorded random seed. Condition balancing is not implemented yet.

## Data

By default, files go to `data/python/<subject>/<UTC timestamp>_<unique id>/`,
which is ignored by Git. Every run has a new directory. Saved JSON records
state whether the session/trial is `running`, `complete`, `aborted`, or `error`.

| File | Contents |
| --- | --- |
| `session.json` | Resolved settings and source paths, software versions, code revision/dirty state, input source and completed-trial totals |
| `trial_001.json` | Trial seed, texture paths/rotation, reward peak, points, evidence and timing summary |
| `trial_001_trajectory.csv` | Planned target positions for every step; zero-based step and target indices |
| `samples.csv` | Observed cursor position, focus, displayed step, elapsed/credited interval, update weight, weighted reward evidence and points |
| `events.jsonl` | Preparation, stimulus start, presented frames, rewards and trial/session endings |

Coordinates in trajectory/sample records are fractions of the square stimulus
field: x right, y down. Mouse pixel coordinates are relative to the window.
`trial_started` means trial preparation; `stimulus_started` begins timed
tracking. Only `frame_presented` steps were actually shown. Its timestamp is
the time the software display call returned, relative to tracking onset.

Samples are taken in the display loop, including immediately before a new
frame, and are **not** raw 500 Hz mouse-device measurements. Full samples are
flushed at least once a second and on events; JSON metadata are replaced
atomically. A forced process kill can leave `running` status and lose the last
unflushed samples. Escape/F4 and handled errors finalize the records normally.

## Behavioral correspondence and limits

The default motion and stimulus/reward equations follow `setDefaultsCoPs.m`,
`sim_targ_pos.m`, `pix_norm.m`, `makeStimulusCoPsx.m` and
`runTrialTaskCoPsx.m`: bounded Gaussian walks, partially hidden target bounds,
Gaussian masks, local target mean matching, the original two-mask overlap
equation, dynamic composite-statistics normalization, nearest-target closeness
and a hidden Gaussian reward multiplier. Exact MATLAB RNG sequences and pixel
parity have not been validated; the Python image grid is zero-based and angular
radii/sigmas use nominal field ratios.

Reward evidence is
`closeness * multiplier * elapsed_seconds * reward.reference_hz`. The default
reference is **240 Hz**, close to the measured trial-average scoring rates in
the checked Lychee and Kaki recordings (about 237 and 242 updates/second).
An elapsed interval of 1/240 second has weight 1; a 2 ms interval has weight
0.48, and an 8.33 ms interval has weight 2. The evidence rate therefore follows
elapsed tracking time instead of the number of scoring-loop visits.

The same elapsed-time rule applies to the active MATLAB acquisition branches.
Their default is `rew.evidenceReferenceHz = 240`, with an uncapped
`rew.evidenceMaxIntervalSecs = Inf`. MATLAB retains `scaledReward` as the raw
closeness/landscape result for analysis compatibility; the new
`weightedRewardEvidence` stream drives reward accumulation and fractional point
traces. Aligned update times, intervals and weights are saved separately. See
[reward timing](../docs/reward_timing.md) for the MATLAB record fields.

A strict crossing above 300 earns one point when the refractory gate is open.
The default gate requires **more than 0.25 seconds** since the previous reward;
there is no initial delay. Evidence continues accumulating during that interval,
and an accepted reward consumes the entire pending amount, including overshoot.
Invalid input cannot release a pending reward. Set `refractory_s = 0.0` to
disable the gate. MATLAB's `rew.duration` uses the same accumulation/gating
behavior when hardware rewards are enabled; its current mouse mode disables
hardware rewards and therefore does not activate that gate. The Python gate
applies independently of reward hardware and sound.

Time weighting avoids a direct dependence of evidence rate on Python's
display-loop frequency. Event counts can still vary slightly with sampling
cadence because overshoot is discarded and tracking values can change between
samples. Elapsed credit requires both the previous and current input samples to
be valid and active. The first sample after tracking starts or valid input
resumes anchors the clock and has zero weight, preventing credit for an inactive
or invalid gap. By default there is no maximum interval cap. New-frame preparation
and display-flip intervals are credited against the old target up to the new
frame's presentation. Update weights and weighted evidence are recorded in the
sample log, along with invalid/capped time and skipped-step diagnostics. The
refractory timer uses elapsed trial time, including intervals earning no evidence.

This normalization preserves the approximate evidence scale of the measured
monkey recordings, not their exact point totals. Thresholds, landscape settings,
tracking performance, refractory behavior and discarded overshoot still matter.
Python and the human branch both use 300; monkey `main` uses 250.
The human threshold was doubled from 150 to compensate for its measured
approximately 120 Hz historical scoring rate under the new 240 Hz reference.
This preserves its approximate prior reward pace rather than matching the
monkey threshold numerically. Python uses the same threshold as the human task.
The early Python 500 Hz weighting and provisional 60 Hz reference are superseded
by the common 240 Hz default.

This first version has one hidden peak per session, short instructions, a
0.20-second target cue and 0.05-second uncued preview before timed tracking. It
omits the original initial fixation/free-viewing hold, long training workflow,
reward-peak block schedules, condition balancing, payout, eye tracking,
photodiode/rig synchronization, experimenter overlay and movie recording.
Original texture synthesis is not ported yet; stored textures are reused.

The default preview scales the nominal 26-degree field to fit the window;
`--fullscreen --calibrated` sizes the full field from the supplied monitor width
and viewing distance. This assumes the primary display and correct physical
dimensions. Software pacing and timestamps have not been validated for research
acquisition or against physical stimulus onset. Validate display/mouse timing
and score comparability before collecting experimental participant data.

Implementation references: [pygame-ce display API](https://pyga.me/docs/ref/display.html),
[mouse API](https://pyga.me/docs/ref/mouse.html),
[SciPy MAT reader](https://docs.scipy.org/doc/scipy/reference/generated/scipy.io.loadmat.html).
