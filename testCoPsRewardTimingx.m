function tests = testCoPsRewardTimingx
% Hardware-free regression checks for elapsed-time evidence normalization.
tests = functiontests(localfunctions);
end

function setupOnce(testCase)
testCase.TestData.originalPath = path;
testCase.TestData.root = fileparts(mfilename('fullpath'));
addpath(testCase.TestData.root, '-begin');
eyeFolder = fullfile(testCase.TestData.root, 'CoPs_eyelink');
if isfolder(eyeFolder), addpath(eyeFolder, '-begin'); end
end

function teardownOnce(testCase)
path(testCase.TestData.originalPath);
end

function testReferenceSampleAndFasterSampleWeights(testCase)
[clock, initialWeight] = weightCoPsRewardEvidencex(struct(), 0, true, true);
verifyEqual(testCase, initialWeight, 0);
[~, weight, dt] = weightCoPsRewardEvidencex(clock, 1/240, true, true);
verifyEqual(testCase, weight, 1, 'AbsTol', 1e-12);
verifyEqual(testCase, dt, 1/240, 'AbsTol', 1e-12);
[~, weight] = weightCoPsRewardEvidencex(clock, .002, true, true);
verifyEqual(testCase, weight, .48, 'AbsTol', 1e-12);
[~, weight] = weightCoPsRewardEvidencex(clock, 1/120, true, true);
verifyEqual(testCase, weight, 2, 'AbsTol', 1e-12);
end

function testEqualDurationEvidenceAcrossRegularCadences(testCase)
rates = [60 240 500 1000];
totals = zeros(size(rates));
for k = 1:numel(rates)
    times = (0:2*rates(k)) / rates(k);
    clock = struct();
    for now = times
        [clock, weight] = weightCoPsRewardEvidencex(clock, now, true, true);
        totals(k) = totals(k) + 1.25 * weight;
    end
end
verifyEqual(testCase, totals, repmat(1.25*2*240, size(rates)), 'AbsTol', 1e-9);
end

function testIrregularIntervalsUseElapsedTimeWithoutDefaultCap(testCase)
times = [0 .002 .006 .007 .04 .2 .43 .7 1.25 2];
clock = struct();
total = 0;
for now = times
    [clock, weight] = weightCoPsRewardEvidencex(clock, now, true, true);
    total = total + weight;
end
verifyEqual(testCase, total, 480, 'AbsTol', 1e-10);
end

function testInactiveAndInvalidGapsAreNotCreditedOnReentry(testCase)
times = [0 100 100.01 102 200 200.01 201 300 300.01];
active = [false true true false true true true true true];
valid = [true true true true true true false true true];
clock = struct();
weights = zeros(size(times));
for k = 1:numel(times)
    [clock, weights(k)] = weightCoPsRewardEvidencex(clock, times(k), active(k), valid(k));
end
verifyEqual(testCase, weights, [0 0 2.4 0 0 2.4 0 0 2.4], 'AbsTol', 1e-9);
end

function testOptionalCapDiscardsExcessRatherThanCarryingIt(testCase)
clock = weightCoPsRewardEvidencex(struct(), 0, true, true, 240, .05);
[clock, weight, dt, info] = weightCoPsRewardEvidencex(clock, .2, true, true, 240, .05);
verifyEqual(testCase, weight, 12, 'AbsTol', 1e-12);
verifyEqual(testCase, dt, .05, 'AbsTol', 1e-12);
verifyEqual(testCase, info.elapsedSecs, .2, 'AbsTol', 1e-12);
verifyEqual(testCase, info.droppedSecs, .15, 'AbsTol', 1e-12);
[~, weight] = weightCoPsRewardEvidencex(clock, .21, true, true, 240, .05);
verifyEqual(testCase, weight, 2.4, 'AbsTol', 1e-12);
end

function testScalarAndIndependentTargetEvidenceShareTheWeight(testCase)
clock = weightCoPsRewardEvidencex(struct(), 0, true, true);
[~, weight] = weightCoPsRewardEvidencex(clock, .002, true, true);
raw = [.2 .8];
weighted = raw * weight;
verifyEqual(testCase, raw, [.2 .8]);
verifyEqual(testCase, weighted, [.096 .384], 'AbsTol', 1e-12);
verifyEqual(testCase, max(raw) * weight, .384, 'AbsTol', 1e-12);
end

function testZeroIntervalAndNonmonotonicClock(testCase)
clock = weightCoPsRewardEvidencex(struct(), 1, true, true);
[~, weight] = weightCoPsRewardEvidencex(clock, 1, true, true);
verifyEqual(testCase, weight, 0);
verifyError(testCase, @() weightCoPsRewardEvidencex(clock, .5, true, true), ...
    'weightCoPsRewardEvidencex:NonMonotonicTime');
end

function testInvalidSettingsAndClockInputs(testCase)
verifyError(testCase, @() weightCoPsRewardEvidencex(struct(), NaN, true, true), ...
    'weightCoPsRewardEvidencex:InvalidTime');
verifyError(testCase, @() weightCoPsRewardEvidencex(struct(), 0, true, true, 0), ...
    'weightCoPsRewardEvidencex:InvalidReferenceHz');
verifyError(testCase, @() weightCoPsRewardEvidencex(struct(), 0, true, true, 240, 0), ...
    'weightCoPsRewardEvidencex:InvalidMaximumInterval');
verifyError(testCase, @() weightCoPsRewardEvidencex(struct(), 0, true, NaN), ...
    'weightCoPsRewardEvidencex:InvalidEligibility');
end

function testPiecewiseSignalIntegralForScalarAndIndependentTargets(testCase)
rates = [60 240 500 1000];
for hz = rates
    % Signal changes exactly at .25 and .75 s; include each boundary so the
    % right-endpoint integral has no cross-boundary sampling approximation.
    times = unique([(0:hz)/hz .25 .75]);
    clock = struct();
    raw = zeros(numel(times), 2);
    weighted = zeros(size(raw));
    scalar = zeros(size(times));
    for k = 1:numel(times)
        now = times(k);
        if now <= .25
            rate = 1;
        elseif now <= .75
            rate = 2;
        else
            rate = .5;
        end
        raw(k,:) = [rate rate/2];
        [clock, weight] = weightCoPsRewardEvidencex(clock, now, true, true);
        weighted(k,:) = raw(k,:) * weight;
        scalar(k) = max(raw(k,:)) * weight;
    end
    expectedIntegral = (.25*1 + .5*2 + .25*.5) * 240;
    verifyEqual(testCase, sum(weighted, 1), [expectedIntegral expectedIntegral/2], 'AbsTol', 1e-9);
    verifyEqual(testCase, sum(scalar), expectedIntegral, 'AbsTol', 1e-9);
    verifyEqual(testCase, raw(:,2), raw(:,1)/2); % raw rates were not overwritten
end
end

function testFractionalPointFinalizerUsesWeightedEvidenceWhenAvailable(testCase)
helperPath = fullfile(testCase.TestData.root, 'CoPs_eyelink', 'finalizeCoPsPointsx.m');
if ~isfile(helperPath), return; end % main monkey branch has no fractional finalizer
clock = weightCoPsRewardEvidencex(struct(), 0, true, true);
[~, weight] = weightCoPsRewardEvidencex(clock, .002, true, true);
raw = [1 2];
weighted = raw * weight;
ex = finalizeCoPsPointsx(struct('j', 1), weighted, 2, true, true);
verifyEqual(testCase, ex.Trials(1).rawPointsEvidence, sum(weighted), 'AbsTol', 1e-12);
verifyEqual(testCase, ex.Trials(1).pointsEarned, sum(weighted)/2, 'AbsTol', 1e-12);
verifyEqual(testCase, raw, [1 2]);
end

function testHumanMainThresholdCompensationPreservesPayoutAndPractice(testCase)
originalRng = rng;
rngCleanup = onCleanup(@() rng(originalRng)); %#ok<NASGU>
evalc('ex = setDefaultsCoPs(struct());');
verifyEqual(testCase, ex.exp.CoPs.rew.threshold, 300);
verifyEqual(testCase, ex.exp.CoPs.rew.threshold_noiseNull, 300);
verifyEqual(testCase, ex.exp.CoPs.rew.threshold_noise0, 300);
verifyEqual(testCase, ex.exp.CoPs.rew.evidenceReferenceHz, 240);
verifyEqual(testCase, ex.exp.CoPs.pay.minPointsPerTrial, 3);
verifyEqual(testCase, ex.exp.CoPs.pay.maxPointsPerTrial, 25);
verifyEqual(testCase, ex.exp.CoPs.tut.threshold, 250);
verifyEqual(testCase, ex.exp.CoPs.pur.threshold, 250);
end
