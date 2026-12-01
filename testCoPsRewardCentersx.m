function tests = testCoPsRewardCentersx
% Hardware-free mode, geometry, and stale-coordinate regression coverage.
tests = functiontests(localfunctions);
end


function setup(testCase)
testCase.TestData.originalRng = rng;
rng(2718, 'twister');
end


function teardown(testCase)
rng(testCase.TestData.originalRng);
end


function testDefaultsChooseRandomDiscreteQuadrants(testCase)
evalc('ex = setDefaultsCoPs(struct());');
base = ex.exp.CoPs.rew;
verifyEqual(testCase, base.gauss_center_mode, 'discrete');
verifyEqual(testCase, base.gauss_center_continuous_range, [6 9]);
verifyEmpty(testCase, base.gauss_center_idx);
verifyEmpty(testCase, base.gauss_center_coords);
positions = [0.25 0.25; 0.75 0.25; 0.25 0.75; 0.75 0.75];
indices = zeros(1, 100);
for i = 1:numel(indices)
    [rew, center, px] = selectGaussRewardCenterCoPsx(base, 101, 0);
    indices(i) = rew.gauss_center_idx;
    verifyEqual(testCase, center, positions(indices(i), :));
    verifyEqual(testCase, px, round(center * 100) + 1);
    verifyFalse(testCase, rew.gauss_center_free);
    [next, nextCenter] = selectGaussRewardCenterCoPsx(rew, 101, 0);
    verifyEqual(testCase, next, rew);
    verifyEqual(testCase, nextCenter, center);
end
verifyEqual(testCase, unique(indices), 1:4);
end


function testContinuousRangeUsesDegreesAcrossGeometries(testCase)
base = struct('gauss_center_mode', 'continuous');
for geometry = [1001 501; 30 12]
    gaussDim = geometry(1);
    ppd = geometry(2);
    for i = 1:100
        [rew, center] = selectGaussRewardCenterCoPsx(base, gaussDim, 0, ppd);
        distanceDeg = norm(center - [0.5 0.5]) * (gaussDim - 1) / ppd;
        verifyGreaterThanOrEqual(testCase, distanceDeg, 6 - 1e-12);
        verifyLessThanOrEqual(testCase, distanceDeg, 9 + 1e-12);
        verifyTrue(testCase, rew.gauss_center_free);
        [~, nextCenter] = selectGaussRewardCenterCoPsx(rew, gaussDim, 0, ppd);
        verifyEqual(testCase, nextCenter, center);
    end
end
end


function testStaleContinuousCoordinatesCannotBypassRange(testCase)
base = struct('gauss_center_mode', 'continuous', ...
    'gauss_center_free', false, 'gauss_center_idx', 1, ...
    'gauss_center_continuous_range', [6 9]);
stale = [0.5 0.5; 1 1; -0.1 0.5; NaN NaN];
for i = 1:size(stale, 1)
    base.gauss_center_coords = stale(i, :);
    [rew, center] = selectGaussRewardCenterCoPsx(base, 1001, 0, 30);
    distanceDeg = norm(center - [0.5 0.5]) * 1000 / 30;
    verifyGreaterThanOrEqual(testCase, distanceDeg, 6 - 1e-12);
    verifyLessThanOrEqual(testCase, distanceDeg, 9 + 1e-12);
    verifyEmpty(testCase, rew.gauss_center_idx);
end
end


function testCustomAndZeroWidthContinuousRanges(testCase)
rew = struct('gauss_center_mode', 'continuous', 'gauss_center_continuous_range', [3 3]);
[~, center] = selectGaussRewardCenterCoPsx(rew, 1001, 0, 30);
verifyEqual(testCase, norm(center - [0.5 0.5]) * 1000 / 30, 3, 'AbsTol', 1e-12);
rew.gauss_center_continuous_range = [0 0];
[~, center] = selectGaussRewardCenterCoPsx(rew, 101, 0);
verifyEqual(testCase, center, [0.5 0.5]);
end


function testDisabledAndInvalidSettingsFailClearly(testCase)
rew = struct('gauss_center_mode', 'manual');
verifyError(testCase, @() selectGaussRewardCenterCoPsx(rew, 101), ...
    'resolveCoPsGaussCenterOptionsx:DisabledManualMode');
rew.gauss_center_mode = 'random';
verifyError(testCase, @() selectGaussRewardCenterCoPsx(rew, 101), ...
    'resolveCoPsGaussCenterOptionsx:BadMode');
rew.gauss_center_mode = 'continuous';
for range = {[9 6], [-1 9], [6 Inf], [6 NaN], [6 9 10], '69'}
    rew.gauss_center_continuous_range = range{1};
    verifyError(testCase, @() selectGaussRewardCenterCoPsx(rew, 101, 0, 30), ...
        'resolveCoPsGaussCenterOptionsx:BadContinuousRange');
end
rew.gauss_center_continuous_range = [6 9];
verifyError(testCase, @() selectGaussRewardCenterCoPsx(rew, 1001), ...
    'selectGaussRewardCenterCoPsx:MissingPpd');
verifyError(testCase, @() selectGaussRewardCenterCoPsx(rew, 101, 0, 30), ...
    'drawRewPeak:NoFeasiblePeakDistance');
end
