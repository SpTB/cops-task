# Presentation movies with recEx

```matlab
ex = recEx();
ex.MovieFiles{1}              % absolute path to the first MP4
```

By default this previews and exports **one ten-second trial**, with two targets,
visibility 1, a solid gray background (180, with `background=-1`), a top-left reward peak,
and a visible mouse. It uses
the hardware-free, windowed `mouse_mini` task. No instruction/practice trials,
between-trial screens, final outro, experimenter overlay, or photodiode patch
are shown. Reward beeps and a green reward outline are enabled by default and
can be disabled independently.

```matlab
ex = recEx("Tracking demo", length=5); % demo/movies/Tracking demo.mp4
ex = recEx(length=5, targetNum=2, visibility=1, background=-1, mouseVisible=true);
ex = recEx("", length=8, background=1, visibility=0.5, mouseVisible=false);
ex = recEx(nTrials=3, length=4, fps=60, outputDir="presentation_movies");
ex = recEx(displayReward=true, rewardMarker=true);
ex = recEx(rewardLandscape=1); % Gaussian peak in the top-left quadrant
ex = recEx(targetNum=2, rewardLandscape=1, targetDrift=1); % opposite motion attractors
ex = recEx(targetRadius=1.5, background=-1, backgroundColor=[40 60 80]);
ex = recEx(targetNum=2, independentAccumulation=true, rewardThreshold=275);
ex = recEx(movieSizePx=[1080 1080]); % 1080x1080 task-square movie
ex = recEx(cropToTask=false); % include the full scene and surrounding background
```

The optional first argument is a movie title string. Omit it or pass `""`,
`''`, or `[]` to name the movie from its actual trial parameters. Supply duration
with `length=...`; a numeric first argument is no longer a length shortcut.
All remaining arguments use name-value syntax. Options:

| Argument | Default | Meaning |
| --- | --- | --- |
| `title` (first positional argument) | `""` | Movie filename without its extension; empty selects an automatic parameter-based title |
| `length` | `10` | Stimulus/movie length in seconds, rounded to a movie frame |
| `targetNum` | `2` | One or two targets |
| `targetRadius` | `[]` | Positive target radius in degrees of visual angle; empty keeps the task's configured radius (currently 2 degrees) |
| `visibility` | `1` | Target visibility from 0 to 1, including null/fixed backgrounds |
| `background` | `-1` | `-1`: static gray/null; `0`: fixed texture; positive integers: dynamic noise levels from the configured stimulus set |
| `backgroundColor` | `180` | Solid grayscale scalar or `[R G B]`, each 0-255; overrides the background for `background=-1` or `0`; empty keeps the usual background |
| `rewardLandscape` | `1` | `0`: flat; `1`: top-left; `2`: top-right; `3`: bottom-left; `4`: bottom-right |
| `targetDrift` | `1` | Nonnegative attraction rate in 1/second; with `rewardLandscape>0`, pulls target 1 toward the peak and target 2 toward its mirror across the field center |
| `independentAccumulation` | `false` | Accumulate reward separately for each target when there are two targets |
| `rewardThreshold` | `325` | Accumulated reward required to trigger an earned-point event, for every background condition |
| `mouseVisible` | `true` | Show the mouse in the preview and include its recorded path as an arrow in the movie |
| `displayReward` | `true` | Embed a beep at each earned-point crossing in the MP4's audio track |
| `rewardMarker` | `true` | Flash a green outline around the stimulus square at each earned-point crossing, in the preview and MP4 |
| `rewardMarkerDuration` | `0.2` | Green-outline duration in seconds; nearby crossings extend the flash |
| `nTrials` | `1` | One separate movie per trial |
| `fps` | `30` | Movie frame rate (positive integer, up to 240) |
| `movieSizePx` | `[1280 720]` | Maximum output `[width height]` when cropped; exact output size for the full scene; both even |
| `cropToTask` | `true` | Export only the task square, removing the surrounding black background |
| `windowSizePx` | `[960 540]` | Requested preview window size |
| `outputDir` | `""` | Movie folder; empty uses `<repo>/demo/movies`; no session subfolders are added |
| `stimulusDir` | `""` | Generated bank/session directory; empty uses the bundled test bank |
| `filePrefix` | `"demo"` | Prefix for the accompanying session data |

The stimulus updates at the existing configured rate (normally 30 Hz). A 60 fps
movie repeats each stimulus step twice; it does not introduce extra motion.
By default the movie crops to the task square, including its reward outline and
the cursor while it is inside the square. The square is scaled to fit within
`movieSizePx`, so the default `[1280 720]` produces a **720x720** MP4 without black
margins. Use `[1080 1080]` for a 1080x1080 export. Dimensions are rounded to even
pixels for MP4 encoding. The preview retains its normal window layout.

With `cropToTask=false`, the full logical scene is fitted into the exact
`movieSizePx`, adding black borders if the aspect ratios differ. Visibility and
target count apply to null, fixed, and dynamic backgrounds.

`targetRadius` uses the task's existing visual-angle conversion, so it changes
the target masks, tracking/reward radius, and the recorded movie together.
`backgroundColor` colors the stimulus field in both the live preview and MP4;
for `background=0` it replaces the static texture with a solid color. Values are
rounded to 8-bit channels, including black (`0`) and white (`255`). Dynamic
backgrounds (`background>0`) retain their source textures. Omit `targetRadius`,
or pass `[]`, to keep the task's configured radius. Pass
`backgroundColor=[]` to use the task's usual background rather than a solid
color override.

Use `recEx(stimulusDir=bank)` to record a bank produced by `genDailyStimCorey`.
See [stimulus generation](stimulus_generation.md) for the complete workflow.

Move the mouse during the preview if you want to demonstrate tracking. The
mouse starts centered in the preview. The movie renders a software arrow using
the recorded mouse path, because GPU frame export does not include the desktop
cursor. No arrow is drawn while the recorded mouse is outside the exported area.

## Reward landscape

`rewardLandscape=0` sets the spatial multiplier to 1 everywhere. Points still
require accurate tracking. Options 1-4 select the task's configured corner
presets and retain the Gaussian strength (`ctl.gauss_scalar`) and width
(`rew.gauss_sigma`) from `setDefaultsCoPs`. The default peak coordinates in
normalized stimulus-square units are:

| Value | Peak position | `[x y]` |
| --- | --- | --- |
| `1` | Top-left quadrant | `[0.25 0.25]` |
| `2` | Top-right quadrant | `[0.75 0.25]` |
| `3` | Bottom-left quadrant | `[0.25 0.75]` |
| `4` | Bottom-right quadrant | `[0.75 0.75]` |

These are the existing quadrant centers, inset from the square's edges.
The selected peak stays fixed across the recorded trials, independently of
free/random center settings or the daily center cache. The requested option
is saved in `ex.setup.recording.rewardLandscape`; trial data retain the resolved
`gauss_scalar` and `gaussRewardCenterNorm`. Visual `background` is independent
of the reward landscape.

The default `targetDrift=1` makes the first target favor the reward peak and the second
favor the point opposite it across the center of the square. Both targets retain
their configured random steps and boundary handling, so they move around their
attractors. A single target is attracted to the peak. Higher values produce
stronger attraction; `0` disables it, and flat landscapes (`rewardLandscape=0`)
always use the usual unbiased motion.

The drift rate uses seconds, independently of the stimulus update rate. With
noise removed, a rate of 1 closes about 63% of the distance to the attractor in
one second. The attractor coordinates account for the target radius, so the
first target converges to the actual peak rather than a point nearer the field
center. Unreachable attractors are constrained to the allowed motion bounds.
This option affects recording trials in both the preview and MP4. Trial metadata
store the effective `targetDrift`, `targetDriftCentersNorm` (image coordinates in
`[0,1]`), and `targetDriftCentersWalk` (the radius-adjusted motion coordinates).

## Reward cues

`rewardThreshold` defaults to 325 for null, fixed, and dynamic backgrounds.
With `independentAccumulation=true` and two targets, each target has a separate
accumulator checked against this threshold. With one target, or when the option
is false, the task uses its shared accumulator. Reward events trigger when an
accumulator exceeds the threshold, using the task's existing reward logic.

Choose either cue or both:

```matlab
ex = recEx(displayReward=true, rewardMarker=false); % recorded beeps only
ex = recEx(rewardMarker=true, displayReward=false); % green outline only
ex = recEx(displayReward=true, rewardMarker=true); % both
```

Both use the actual reward-crossing timestamps saved in `Trials(i).times.reward`.
Fractional points do not create cues. The outline surrounds the stimulus square,
rather than the entire preview window, and lasts 0.2 seconds by default.

Each recorded beep uses the live reward cue's 800 Hz, 30 ms waveform, synthesized
into a stereo 48 kHz AAC track. This does not record a microphone or desktop audio,
and does not require a sound device. The preview remains silent; the beeps are
embedded during export. No crossings produces a silent track. Overlapping beeps
are mixed; a beep at the clip's end is trimmed to preserve the requested duration.
AAC encoding can add a small amount of container padding (about 21 ms), while
the video retains the requested frame count.

Reward events and the mouse path are mapped to the generated stimulus steps, so
they follow the movie's timeline even if the live preview runs slowly. Metadata in
`Trials(i).movie` includes `rewardTimes` (seconds from movie onset),
`rewardBeepCount`, `audioSampleRate`, and `rewardMarkerFrames`.

## Files and export process

The console prints the absolute movie directory and each completed file.
Default output is:

```text
demo/movies/targets-2_bg-null_coh-1_vis-1_landscape-top-left_color-180.mp4
```

Movies are saved directly in this repository-relative folder (or directly in
an explicit `outputDir`), without per-session subfolders. The folder is independent
of the current working directory and `filePrefix`.

Automatic titles include the trial's number of targets, background (`null` for
`-1`, `fixed` for `0`, otherwise the noise level), coherence, visibility, and
reward landscape (`flat`, `top-left`, `top-right`, `bottom-left`, or `bottom-right`).
Coherence is the trial's actual `ctl.coherence`, separate from the `visibility`
option. A custom first-argument title replaces this automatic name; filename
characters such as slashes and colons are replaced with underscores.
Explicit radius and static color overrides add `_radius-1.5deg` and
`_color-40-60-80` (or a single grayscale value) to automatic filenames.
Active target drift adds `_drift-1` (or the selected rate).

For `nTrials>1`, each filename gets `_trial_001`, `_trial_002`, etc. Existing movies
with the same filename in the selected output folder are overwritten. This
applies to both custom titles and automatic parameter-based names; no version
suffix is added.
Normal session/trial MAT data are saved too. The returned `ex.MovieFiles` lists
successful exports; `ex.Trials(i).movie` records frame count, duration, size,
source step indices, and the sampled mouse path. `sizePx` is the actual encoded
size; `requestedSizePx` retains `movieSizePx`, and `sourceRect` and `cropToTask`
record the exported region.

Encoding happens **after** each live trial while its generated textures are
still available. The exporter redraws those same textures to an offscreen
canvas and encodes the requested frame sequence. This provides a clean,
fixed-duration presentation movie without readback/encoding inside the live
trial timing loop. It excludes pretrial fixation and all feedback screens.
It represents the generated sequence, rather than reproducing any display
frame drops or window resizing seen during the preview.

F4 stops the preview. If stimulus presentation had started, the reached steps
are exported as a shorter movie; exiting before stimulus onset creates no
movie. Encoder failures retain their error in the session MAT and are reported
by `recEx`. The encoder and offscreen canvas are released on errors or Ctrl+C.

MP4 export uses Psychtoolbox/GStreamer with the `x264enc` H.264 Main-profile encoder and
`mp4mux`. Both must be installed in the GStreamer runtime used by Psychtoolbox.
Enabling `displayReward` additionally requires the `avenc_aac` audio encoder.
The implementation uses the documented
[CreateMovie](https://psychtoolbox.org/docs/Screen-CreateMovie),
[AddFrameToMovie](https://psychtoolbox.org/docs/Screen-AddFrameToMovie),
[AddAudioBufferToMovie](https://psychtoolbox.org/docs/Screen-AddAudioBufferToMovie), and
[FinalizeMovie](https://psychtoolbox.org/docs/Screen-FinalizeMovie) interfaces.

`recEx` changes only the returned run's configuration. There is no need to edit
`setDefaultsCoPs.m` or restore experimental settings afterward. Ordinary
`runEx` calls retain their existing behavior.

Automated checks:

```matlab
results = runtests({'testRecEx.m','testCoPsTrialMoviex.m','testCoPsMiniStimulusBoundsx.m', ...
    'testCoPsRecordingDriftx.m', ...
    'testCoPsMovieRewardAudiox.m','testCoPsRewardSoundx.m', ...
    'testCoPsRunExOverlayx.m','testCoPsTrialFeedbackx.m','testCoPsTestProfilex.m'});
assertSuccess(results);
```

Display/encoder unit tests use mocks. Check playback on the presentation
computer after exporting a clip.
