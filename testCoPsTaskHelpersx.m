function tests = testCoPsTaskHelpersx
% Verify live diagnostics use only the task's retained local dependencies.
tests = functiontests(localfunctions);
end

function setupOnce(testCase)
testCase.TestData.originalPath = path;
testCase.TestData.root = fileparts(mfilename('fullpath'));
restoredefaultpath;
addpath(testCase.TestData.root, fullfile(testCase.TestData.root, 'helpers'), '-begin');
clearTaskHelpers;
end

function teardownOnce(testCase)
path(testCase.TestData.originalPath);
clearTaskHelpers;
end

function testHelpersResolveInsideTask(testCase)
names = {'gazeHeat','getGaussianCenterPx','mapTargetsByStep','px2deg', ...
    'reconstructEyePx','computeStepIndices','getfieldOrNaN','inferFs','safeDeltaField','clip'};
for index = 1:numel(names)
    expected = fullfile(testCase.TestData.root, 'helpers', [names{index} '.m']);
    verifyEqual(testCase, lower(which(names{index})), lower(expected));
end
end

function testRewardCenterFallbackUsesAllFourDiscreteQuadrants(testCase)
ex.setup.screenRect = [0 0 201 101];
ex.exp.CoPs.graph = struct('texture_dims', [101 101], 'size_mult', 1);
ex.exp.CoPs.rew = struct('gauss_center_mode', 'discrete', ...
    'gauss_center_positions_norm', [0.5 0.5; 0.25 0.25; 0.75 0.25; 0.25 0.75; 0.75 0.75]);
expected = [76 26; 126 26; 76 76; 126 76];
for quadrant = 1:4
    ex.exp.CoPs.rew.gauss_center_idx = quadrant;
    verifyEqual(testCase, getGaussianCenterPx(ex), expected(quadrant, :));
    verifyEqual(testCase, getGaussianCenterPx(ex, struct()), expected(quadrant, :));
end
end

function testRewardCenterFallbackPrefersResolvedContinuousCoordinates(testCase)
ex.setup.screenRect = [0 0 201 101];
ex.exp.CoPs.graph = struct('texture_dims', [101 101], 'size_mult', 1);
ex.exp.CoPs.rew = struct('gauss_center_mode', 'continuous', ...
    'gauss_center_coords', [0.6; 0.8], 'gauss_center_idx', 1, ...
    'gauss_center_positions_norm', [0.5 0.5; 0.25 0.25]);
verifyEqual(testCase, getGaussianCenterPx(ex), [111 81]);
trial.gaussRewardCenterNorm = [0.25 0.25];
verifyEqual(testCase, getGaussianCenterPx(ex, trial), [76 26]);
ex.exp.CoPs.rew.gauss_center_mode = 'discrete';
verifyEqual(testCase, getGaussianCenterPx(ex), [111 81]);
end

function testLegacyRewardCenterFallbackKeepsFivePositionIndices(testCase)
ex.setup.screenRect = [0 0 201 101];
ex.exp.CoPs.graph = struct('texture_dims', [101 101], 'size_mult', 1);
ex.exp.CoPs.rew = struct('gauss_center_idx', 4, ...
    'gauss_center_positions_norm', [0.5 0.5; 0.25 0.25; 0.75 0.25; 0.25 0.75; 0.75 0.75]);
verifyEqual(testCase, getGaussianCenterPx(ex), [76 76]);
end

function testRealGazeHeatRunsWithoutAnalysisTreeOrHardware(testCase)
ex.setup = struct('screenRect', [0 0 800 600], 'monitorWidth', 40, ...
    'viewingDistance', 60, 'horEyeSign', 1, 'adc', struct('Rate', 1000));
ex.fix.PCtr = [400 300];
ex.eyeCal = struct('RX0', 0, 'RY0', 0, 'RXGain', 1, 'RYGain', 1);
ex.exp.CoPs.graph = struct('texture_dims', [600 600], 'size_mult', 1);
ex.exp.CoPs.rew = struct('gauss_center_positions_norm', [.5 .5], ...
    'gauss_sigma', 30);
ex.exp.CoPs.timing = struct('waitHz', 100);
ex.exp.CoPs.analysis = struct('targetStimOnMode', 'matlab', ...
    'targetStepTimingMode', 'ideal', 'firstGoStep', 1);
target = struct('targ1', struct('pos_abs', [400 300]), ...
    'targ2', struct('pos_abs', [410 300]));
trial = struct('TrialStart', 10, 'TrialEnd', 10.019, ...
    'times', struct('stimOn', 10), 'nsteps', 3, ...
    'targetPositions', repmat(target, 1, 3), ...
    'Eye', struct('v', zeros(3, 20), 'n', 20));
ex.Trials = trial;
out = gazeHeat(ex, 1, struct('plot', false, 'useEyeTime', false));
verifyNumElements(testCase, out.xDeg, 20);
verifyEqual(testCase, out.xDeg, zeros(20, 1), 'AbsTol', 1e-12);
verifyEqual(testCase, sum(out.counts(:)), 20);
verifyEqual(testCase, sum(out.targetCounts(:)), 40);
verifyEqual(testCase, out.rewardPeakDeg, [0 0], 'AbsTol', .1);
verifyTrue(testCase, all(isfinite(out.density(:))));
end

function testNativeGazeHeatUsesTrialCorrectionAndTrackerGaps(testCase)
ex.setup = struct('screenRect', [0 0 800 600], 'monitorWidth', 40, ...
    'viewingDistance', 60, 'horEyeSign', -1);
ex.fix.PCtr = [400 300];
ex.eyeCal = struct('correction', struct('enabled', false));
ex.exp.CoPs.graph = struct('texture_dims', [600 600], 'size_mult', 1);
ex.exp.CoPs.rew = struct('gauss_center_positions_norm', [.5 .5], ...
    'gauss_sigma', 30);
ex.exp.CoPs.timing = struct('waitHz', 100);
ex.exp.CoPs.analysis = struct('targetStimOnMode', 'matlab', ...
    'targetStepTimingMode', 'ideal', 'firstGoStep', 1);
target = struct('targ1', struct('pos_abs', [400 300]), ...
    'targ2', struct('pos_abs', [410 300]));
trial = struct('TrialStart', 10, 'TrialEnd', 10.019, ...
    'times', struct('stimOn', 10), 'nsteps', 3, ...
    'targetPositions', repmat(target, 1, 3));
trial.Eye = struct('source', 'eyelink', 'n', 3, ...
    'v', [1 2 3; 4 5 6; 1 1 1; 1 2 3; 4 5 6; 1 1 1], ...
    't', [100 100.001 100.004], 'trackerStart', 100, 'ptbStart', 10);
trial.eyeCal = struct('correction', struct('enabled', true, ...
    'offsetPx', zeros(2), 'gain', 2 * ones(2), 'centerPx', [400 300]));
ex.Trials = trial;
[x, y, relativeTime, absoluteTime, valid] = reconstructEyePx(ex, trial, false);
verifyEqual(testCase, x, [402; 404; 406], 'AbsTol', 1e-12);
verifyEqual(testCase, y, [308; 310; 312], 'AbsTol', 1e-12);
verifyEqual(testCase, relativeTime, [0; .001; .004], 'AbsTol', 1e-10);
verifyEqual(testCase, absoluteTime, 10 + relativeTime, 'AbsTol', 1e-10);
verifyTrue(testCase, all(valid));
out = gazeHeat(ex, 1, struct('plot', false, 'useEyeTime', false));
verifyNumElements(testCase, out.xDeg, 3);
verifyEqual(testCase, sum(out.counts(:)), 3);
verifyTrue(testCase, all(isfinite(out.density(:))));
end

function clearTaskHelpers
clear gazeHeat getGaussianCenterPx mapTargetsByStep px2deg ...
    reconstructEyePx computeStepIndices getfieldOrNaN inferFs safeDeltaField clip
end
