# Elapsed-time reward evidence

Reward evidence is normalized to a configurable reference update rate:

```text
raw contribution = closeness * spatial reward multiplier
weight = eligible elapsed seconds * reference Hz
weighted evidence = raw contribution * weight
```

The default reference is **240 Hz**, matching the approximate average scoring
rate measured in example monkey recordings. An interval of 1/240 second has
weight 1; 2 ms has weight 0.48; 1/120 second has weight 2. This normalizes evidence
per unit time. It does not claim numerical equivalence to every historical
session.

On the **human branch**, the main reward-evidence thresholds
`rew.threshold`, `rew.threshold_noiseNull`, and `rew.threshold_noise0` are
**300**, doubled from 150. This compensates for normalizing a roughly 120 Hz
human scoring loop to the 240 Hz reference. It is not a literal match to the
monkey example's threshold of 250. Payout limits remain 3 and 25 points per
trial; tutorial and pursuit thresholds remain 250.

In MATLAB, configure `rew.evidenceReferenceHz` and
`rew.evidenceMaxIntervalSecs` in `setDefaultsCoPs.m`. The maximum interval is
`Inf` by default, so slower valid updates receive their full elapsed-time
weight. An explicit finite maximum discards excess stall time and is recorded
with the trial. Python exposes the corresponding reward reference in its
commented settings file.

The integration clock advances at every processed input poll, including
inactive and invalid polls. Both ends of an interval must be active and valid
to receive credit. The first valid poll after GO begins or after an invalid
interval therefore has zero weight; previous inactive/invalid time is never
credited on reentry. Software scoring timestamps are used, rather than buffered
ADC/tracker timestamps. A valid zero-closeness sample receives its elapsed-time
weight but adds zero evidence.

Existing hardware reward duration/refractory behavior is preserved. Evidence
continues accumulating while reward delivery is gated. Threshold comparisons
remain strict and accepted rewards still consume the entire pending evidence,
including overshoot. Evidence totals are time-normalized; discrete event counts
can retain small cadence differences because crossing overshoot is discarded.

## Saved MATLAB fields

- `scaledReward` remains the raw closeness/reward product, preserving analysis
  compatibility. `scaledRewardPerTarget` also remains raw when independent
  target accumulation is enabled.
- `weightedRewardEvidence` drives scalar reward accumulation and, where present,
  the fractional point trace/finalizer. `weightedRewardEvidencePerTarget` drives
  independent target accumulators.
- `rewardUpdateTimesSec` contains software scoring times in seconds relative
  to `TrialStart`; it aligns with the saved raw and weighted contribution arrays.
- `rewardUpdateIntervalsSec`, `rewardUpdateUncappedIntervalsSec`,
  `rewardUpdateWeights`, `rewardUpdateSteps`, and `rewardUpdateValid` document the
  credited interval, interval before any cap, applied weight, stimulus step and
  validity for each stored contribution.
- `rewardEvidenceReferenceHz`, `rewardEvidenceMaxIntervalSecs`, and
  `rewardEvidenceMethod` record the resolved scoring convention.

The underlying `closeness`, `reward`, raw eye data, accepted reward event times
and display flip timestamps retain their existing meanings. Historical files
without these new timing fields retain their original sample-count scoring;
do not reinterpret their raw contribution sums as elapsed-time integrals.

## Verification

`runtests('testCoPsRewardTimingx.m')` exercises regular and irregular cadences,
the 240 Hz and 500 Hz sample weights, invalid/inactive gaps, the optional interval
cap, independent-target weighting, raw-stream preservation and fractional
finalization where that branch supports it. These checks require no task
hardware. Display/input timing still needs validation on the acquisition rig.
