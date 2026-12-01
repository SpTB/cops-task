function tests = testCoPsJointBlocksx
% Hardware-free regression tests for the rewSwitches joint-block variant.
tests = functiontests(localfunctions);
end


function setup(testCase)
testCase.TestData.originalRng = rng;
rng(314159, 'twister');
end


function teardown(testCase)
rng(testCase.TestData.originalRng);
end


function testDefaultsSelectDiscreteQuadrantsAndContinuousRange(testCase)
evalc('ex = setDefaultsCoPs(struct());');
verifyEqual(testCase, ex.exp.CoPs.rew.gauss_center_mode, 'discrete');
verifyEqual(testCase, ex.exp.CoPs.rew.gauss_center_continuous_range, [6 9]);

ex = localMinimalExperiment();
ex.exp.CoPs.rew = rmfield(ex.exp.CoPs.rew, ...
    {'gauss_center_mode', 'gauss_center_continuous_range'});
ex.exp.CoPs.ctl.numBlocks = 100;
ex.exp.CoPs.ctl.rewPeakDistFromPrev = 0;
ex = prepareCoPsJointBlocksx(ex);
expectedCenters = [0.25 0.25; 0.75 0.25; 0.25 0.75; 0.75 0.75];
indices = ex.exp.CoPs.ctl.jointBlockCenterIndices;

verifyEqual(testCase, ex.exp.CoPs.rew.gauss_center_mode, 'discrete');
verifyEqual(testCase, ex.exp.CoPs.rew.gauss_center_continuous_range, [6 9]);
verifyFalse(testCase, ex.exp.CoPs.rew.gauss_center_free);
verifyEqual(testCase, unique(indices), 1:4);
verifyTrue(testCase, all(diff(indices) ~= 0));
verifyEqual(testCase, ex.exp.CoPs.ctl.jointBlockCenters, expectedCenters(indices, :));
verifyEqual(testCase, ex.exp.CoPs.rew.gauss_center_idx, indices(1));
verifyEqual(testCase, ex.exp.CoPs.rew.gauss_center_coords, expectedCenters(indices(1), :));
end


function testDiscreteCentersStayStableAndChangeAtBlockBoundaries(testCase)
ex = localMinimalExperiment();
ex.exp.CoPs.rew.gauss_center_mode = 'discrete';
ex.exp.CoPs.ctl.numBlocks = 20;
ex = prepareCoPsJointBlocksx(ex);
ctl = ex.exp.CoPs.ctl;
blockInfo = getCoPsTrialBlockInfox(ex);
[~, geometry] = drawRewPeak(0, ex);
degreesPerNorm = localDegreesPerNorm(ex);
switchDistanceDeg = sqrt(sum(diff(ctl.jointBlockCenters, 1, 1).^2, 2)) * degreesPerNorm;
verifyGreaterThanOrEqual(testCase, switchDistanceDeg, ctl.rewPeakDistFromPrev);

staleReward = ex.exp.CoPs.rew;
staleReward.gauss_center_idx = 1;
staleReward.gauss_center_coords = [0.5 0.5];
staleReward.gauss_center_free = true;
for mainTrial = 1:ex.exp.nreps
    ex.j = blockInfo.mainIdx(mainTrial);
    [rew, blockIdx, withinBlock] = applyCoPsJointBlockx(ex, staleReward, blockInfo);
    expectedBlock = find(mainTrial <= ctl.jointBlockEndMainTrials, 1);
    verifyEqual(testCase, blockIdx, expectedBlock);
    verifyEqual(testCase, withinBlock, mainTrial - ctl.jointBlockStartMainTrials(expectedBlock) + 1);
    verifyFalse(testCase, rew.gauss_center_free);
    verifyEqual(testCase, rew.gauss_center_idx, ctl.jointBlockCenterIndices(expectedBlock));
    [resolvedReward, center] = selectGaussRewardCenterCoPsx(rew, geometry.gauss_dim, 0, geometry.ppd);
    verifyEqual(testCase, center, ctl.jointBlockCenters(expectedBlock, :));
    verifyEqual(testCase, resolvedReward.gauss_center_idx, ctl.jointBlockCenterIndices(expectedBlock));
end
end


function testImpossibleDiscreteSwitchDistanceRejected(testCase)
ex = localMinimalExperiment();
ex.exp.CoPs.rew.gauss_center_mode = 'discrete';
ex.exp.CoPs.ctl.numBlocks = 2;
ex.exp.CoPs.ctl.rewPeakDistFromPrev = 100;
verifyError(testCase, @() prepareCoPsJointBlocksx(ex), ...
    'prepareCoPsJointBlocksx:NoFeasibleCenter');
end


function testContinuousDefaultRangeOverridesLegacyRadius(testCase)
ex = localMinimalExperiment();
ex.exp.CoPs.rew = rmfield(ex.exp.CoPs.rew, 'gauss_center_continuous_range');
ex.exp.CoPs.ctr.max_peak_dist_deg = 0;
ex.exp.CoPs.ctl.numBlocks = 20;
ex = prepareCoPsJointBlocksx(ex);
verifyEqual(testCase, ex.exp.CoPs.rew.gauss_center_continuous_range, [6 9]);
centers = ex.exp.CoPs.ctl.jointBlockCenters;
eccentricityDeg = sqrt(sum((centers - [0.5 0.5]).^2, 2)) * localDegreesPerNorm(ex);
verifyGreaterThanOrEqual(testCase, eccentricityDeg, 6 - 1e-10);
verifyLessThanOrEqual(testCase, eccentricityDeg, 9 + 1e-10);
end


function testManualModeRejectedBeforePlanningAndApplication(testCase)
ex = localMinimalExperiment();
ex.exp.CoPs.rew.gauss_center_mode = 'manual';
verifyError(testCase, @() prepareCoPsJointBlocksx(ex), ...
    'resolveCoPsGaussCenterOptionsx:DisabledManualMode');

ex = prepareCoPsJointBlocksx(localMinimalExperiment());
ex.j = 1;
rew = ex.exp.CoPs.rew;
rew.gauss_center_mode = 'manual';
verifyError(testCase, @() applyCoPsJointBlockx(ex, rew), ...
    'resolveCoPsGaussCenterOptionsx:DisabledManualMode');
end


function testFixedBlocksDefineMainLength(testCase)
ex = localMinimalExperiment();
ex.exp.CoPs.ctl.numBlocks = 4;
ex.exp.CoPs.ctl.blockMeanTrials = 7;
ex.exp.CoPs.ctl.blockTransRange = 0;
ex = prepareCoPsJointBlocksx(ex);

verifyEqual(testCase, ex.exp.nreps, 28);
verifyEqual(testCase, ex.exp.CoPs.ctl.jointBlockLengths, [7 7 7 7]);
verifyEqual(testCase, ex.exp.CoPs.ctl.jointBlockStartMainTrials, [1 8 15 22]);
verifyEqual(testCase, ex.exp.CoPs.ctl.jointBlockEndMainTrials, [7 14 21 28]);
verifyTrue(testCase, ex.exp.CoPs.rew.gauss_center_free);
verifyTrue(testCase, all(isnan(ex.exp.CoPs.ctl.jointBlockCenterIndices)));
verifyEqual(testCase, ex.exp.CoPs.rew.gauss_center_coords, ...
    ex.exp.CoPs.ctl.jointBlockCenters(1, :));
end


function testJitteredBlocksStayWithinIntegerRange(testCase)
ex = localMinimalExperiment();
ex.exp.CoPs.ctl.numBlocks = 40;
ex.exp.CoPs.ctl.blockMeanTrials = 30;
ex.exp.CoPs.ctl.blockTransRange = 6;
ex = prepareCoPsJointBlocksx(ex);
ctl = ex.exp.CoPs.ctl;

verifySize(testCase, ctl.jointBlockLengths, [1 40]);
verifyGreaterThanOrEqual(testCase, ctl.jointBlockLengths, 24);
verifyLessThanOrEqual(testCase, ctl.jointBlockLengths, 36);
verifyEqual(testCase, mod(ctl.jointBlockLengths, 1), zeros(1, 40));
verifyGreaterThan(testCase, numel(unique(ctl.jointBlockLengths)), 1);
verifyEqual(testCase, ctl.jointBlockStartMainTrials(1), 1);
verifyEqual(testCase, ctl.jointBlockStartMainTrials(2:end), ...
    ctl.jointBlockEndMainTrials(1:end-1) + 1);
verifyEqual(testCase, ctl.jointBlockEndMainTrials - ...
    ctl.jointBlockStartMainTrials + 1, ctl.jointBlockLengths);
verifyEqual(testCase, ex.exp.nreps, sum(ctl.jointBlockLengths));
end


function testRewardCentersRespectEccentricityAndSwitchDistance(testCase)
ex = localMinimalExperiment();
ex.exp.CoPs.ctl.numBlocks = 20;
ex.exp.CoPs.rew.gauss_center_continuous_range = [2 8];
ex.exp.CoPs.ctr.min_peak_dist_deg = 0;
ex.exp.CoPs.ctr.max_peak_dist_deg = 0; % new reward range overrides legacy ctr limits
ex.exp.CoPs.ctl.rewPeakDistFromPrev = 5;
ex = prepareCoPsJointBlocksx(ex);
centers = ex.exp.CoPs.ctl.jointBlockCenters;
degreesPerNorm = localDegreesPerNorm(ex);
eccentricityDeg = sqrt(sum((centers - [0.5 0.5]).^2, 2)) * degreesPerNorm;
switchDistanceDeg = sqrt(sum(diff(centers, 1, 1).^2, 2)) * degreesPerNorm;

verifySize(testCase, centers, [20 2]);
verifyTrue(testCase, all(isfinite(centers(:))));
verifyGreaterThanOrEqual(testCase, centers, 0);
verifyLessThanOrEqual(testCase, centers, 1);
verifyGreaterThanOrEqual(testCase, eccentricityDeg, 2 - 1e-10);
verifyLessThanOrEqual(testCase, eccentricityDeg, 8 + 1e-10);
verifyGreaterThanOrEqual(testCase, switchDistanceDeg, 5 - 1e-10);
end


function testPreparationReproducibleFromRandomSeed(testCase)
ex = localMinimalExperiment();
ex.exp.CoPs.ctl.blockTransRange = 2;
rng(712, 'twister');
first = prepareCoPsJointBlocksx(ex);
rng(712, 'twister');
second = prepareCoPsJointBlocksx(ex);
verifyEqual(testCase, first, second);
end


function testDisabledAndMissingVariantAreNoOps(testCase)
ex = localMinimalExperiment();
ex.exp.CoPs.ctl.jointBlocks = false;
ex = rmfield(ex, 'setup');
verifyEqual(testCase, prepareCoPsJointBlocksx(ex), ex);

ex.exp.CoPs.ctl = rmfield(ex.exp.CoPs.ctl, 'jointBlocks');
verifyEqual(testCase, prepareCoPsJointBlocksx(ex), ex);
verifyEqual(testCase, prepareCoPsJointBlocksx(struct()), struct());
end


function testInvalidBlockSettingsRejected(testCase)
ex = localMinimalExperiment();
badSettings = { ...
    'numBlocks', 0, 'prepareCoPsJointBlocksx:BadPositiveInteger'; ...
    'numBlocks', 1.5, 'prepareCoPsJointBlocksx:BadPositiveInteger'; ...
    'blockMeanTrials', 0, 'prepareCoPsJointBlocksx:BadPositiveInteger'; ...
    'blockTransRange', -1, 'prepareCoPsJointBlocksx:BadNonnegativeInteger'; ...
    'blockTransRange', 0.5, 'prepareCoPsJointBlocksx:BadNonnegativeInteger'; ...
    'rewPeakDistFromPrev', -1, 'prepareCoPsJointBlocksx:BadNonnegativeScalar'; ...
    'numBlocks', NaN, 'prepareCoPsJointBlocksx:BadSetting'; ...
    'blockMeanTrials', [2 3], 'prepareCoPsJointBlocksx:BadSetting'};
for i = 1:size(badSettings, 1)
    bad = ex;
    bad.exp.CoPs.ctl.(badSettings{i, 1}) = badSettings{i, 2};
    verifyError(testCase, @() prepareCoPsJointBlocksx(bad), badSettings{i, 3});
end

bad = ex;
bad.exp.CoPs.ctl = rmfield(bad.exp.CoPs.ctl, 'numBlocks');
verifyError(testCase, @() prepareCoPsJointBlocksx(bad), ...
    'prepareCoPsJointBlocksx:BadSetting');
bad = ex;
bad.exp.CoPs.ctl.blockTransRange = bad.exp.CoPs.ctl.blockMeanTrials;
verifyError(testCase, @() prepareCoPsJointBlocksx(bad), ...
    'prepareCoPsJointBlocksx:BadBlockLengthRange');
end


function testImpossibleRewardSwitchDistanceRejected(testCase)
ex = localMinimalExperiment();
ex.exp.CoPs.ctl.numBlocks = 2;
ex.exp.CoPs.rew.gauss_center_continuous_range = [0 0];
ex.exp.CoPs.ctl.rewPeakDistFromPrev = 1;
verifyError(testCase, @() prepareCoPsJointBlocksx(ex), ...
    'prepareCoPsJointBlocksx:NoFeasibleCenter');
end


function testCentersAndBlockIndicesStayStableWithinMainBlocks(testCase)
ex = prepareCoPsJointBlocksx(localMinimalExperiment());
blockInfo = getCoPsTrialBlockInfox(ex);
ctl = ex.exp.CoPs.ctl;
expectedBlocks = repelem(1:ctl.numBlocks, ctl.jointBlockLengths);
originalReward = ex.exp.CoPs.rew;
originalReward.gauss_center_free = false;
originalReward.gauss_center_coords = [0.1 0.2];

for mainTrial = 1:ex.exp.nreps
    ex.j = blockInfo.mainIdx(mainTrial);
    [rew, blockIdx, blockTrialIdx] = applyCoPsJointBlockx(ex, originalReward);
    expectedBlock = expectedBlocks(mainTrial);
    verifyEqual(testCase, blockIdx, expectedBlock);
    verifyEqual(testCase, blockTrialIdx, ...
        mainTrial - ctl.jointBlockStartMainTrials(expectedBlock) + 1);
    verifyTrue(testCase, rew.gauss_center_free);
    verifyEqual(testCase, rew.gauss_center_coords, ...
        ctl.jointBlockCenters(expectedBlock, :));
    verifyEqual(testCase, rew.threshold, originalReward.threshold);
end
end


function testSpecialPhasesDoNotConsumeRewardBlocks(testCase)
for pursuitPriority = [true false]
    ex = localMinimalExperiment();
    ex.exp.CoPs.tut.nreps = 2;
    ex.exp.CoPs.pre.nreps = 3;
    ex.exp.CoPs.pur.nreps = 2;
    ex.exp.CoPs.pur.priority = pursuitPriority;
    ex.exp.CoPs.instrOn = true;
    ex = prepareCoPsJointBlocksx(ex);
    info = getCoPsTrialBlockInfox(ex);
    verifyEqual(testCase, getCoPsTotalRepsx(ex), ex.exp.nreps + 5);
    verifyEmpty(testCase, info.tutorialIdx);
    verifyEqual(testCase, info.mainIdx(1), 4 + 2 * double(pursuitPriority));

    for j = [info.instructionIdx info.tutorialIdx info.preIdx info.pursuitIdx]
        ex.j = j;
        [rew, idx, withinBlock] = applyCoPsJointBlockx(ex, ex.exp.CoPs.rew, info);
        verifyEqual(testCase, rew, ex.exp.CoPs.rew);
        verifyTrue(testCase, isnan(idx));
        verifyTrue(testCase, isnan(withinBlock));
    end

    ex.j = info.mainIdx(1);
    [rew, idx, withinBlock] = applyCoPsJointBlockx(ex, ex.exp.CoPs.rew, info);
    verifyEqual(testCase, idx, 1);
    verifyEqual(testCase, withinBlock, 1);
    verifyEqual(testCase, rew.gauss_center_coords, ex.exp.CoPs.ctl.jointBlockCenters(1, :));
end
end


function testDisabledRewardApplicationPreservesConfiguredCenter(testCase)
ex = localMinimalExperiment();
ex.exp.CoPs.ctl.jointBlocks = false;
ex.j = 1;
[rew, idx, withinBlock] = applyCoPsJointBlockx(ex, ex.exp.CoPs.rew);
verifyEqual(testCase, rew, ex.exp.CoPs.rew);
verifyTrue(testCase, isnan(idx));
verifyTrue(testCase, isnan(withinBlock));
end


function testUnpreparedMainTrialRejectedButSpecialPhaseAllowed(testCase)
ex = localMinimalExperiment();
ex.j = 1;
verifyError(testCase, @() applyCoPsJointBlockx(ex, ex.exp.CoPs.rew), ...
    'applyCoPsJointBlockx:JointBlocksNotPrepared');

ex.exp.CoPs.pre.nreps = 1;
[rew, idx, withinBlock] = applyCoPsJointBlockx(ex, ex.exp.CoPs.rew);
verifyEqual(testCase, rew, ex.exp.CoPs.rew);
verifyTrue(testCase, isnan(idx));
verifyTrue(testCase, isnan(withinBlock));
end


function testUncoveredMainTrialAndInvalidCenterRejected(testCase)
ex = prepareCoPsJointBlocksx(localMinimalExperiment());
ex.j = ex.exp.nreps;
ex.exp.CoPs.ctl.jointBlockEndMainTrials(end) = ex.exp.nreps - 1;
verifyError(testCase, @() applyCoPsJointBlockx(ex, ex.exp.CoPs.rew), ...
    'applyCoPsJointBlockx:BadJointBlockPlan');

ex = prepareCoPsJointBlocksx(localMinimalExperiment());
ex.j = 1;
ex.exp.CoPs.ctl.jointBlockCenters(1, 1) = NaN;
verifyError(testCase, @() applyCoPsJointBlockx(ex, ex.exp.CoPs.rew), ...
    'applyCoPsJointBlockx:BadJointBlockPlan');
end


function testDiscretePlanRejectsMismatchedQuadrantAndRepeatedIndices(testCase)
ex = localMinimalExperiment();
ex.exp.CoPs.rew.gauss_center_mode = 'discrete';
ex = prepareCoPsJointBlocksx(ex);
ex.j = 1;
bad = ex;
bad.exp.CoPs.ctl.jointBlockCenterIndices(1) = 0;
verifyError(testCase, @() applyCoPsJointBlockx(bad, bad.exp.CoPs.rew), ...
    'applyCoPsJointBlockx:BadJointBlockPlan');
bad = ex;
bad.exp.CoPs.ctl.jointBlockCenters(1, :) = [0.5 0.5];
verifyError(testCase, @() applyCoPsJointBlockx(bad, bad.exp.CoPs.rew), ...
    'applyCoPsJointBlockx:BadJointBlockPlan');
bad = ex;
bad.exp.CoPs.ctl.jointBlockCenterIndices(2) = bad.exp.CoPs.ctl.jointBlockCenterIndices(1);
bad.exp.CoPs.ctl.jointBlockCenters(2, :) = bad.exp.CoPs.ctl.jointBlockCenters(1, :);
verifyError(testCase, @() applyCoPsJointBlockx(bad, bad.exp.CoPs.rew), ...
    'applyCoPsJointBlockx:BadJointBlockPlan');
end


function testPortableProfilePreservesRequestedTrialCount(testCase)
ex = setDefaultsCoPs(struct());
verifyTrue(testCase, ex.exp.CoPs.ctl.jointBlocks);
ex.exp.CoPs.instrOn = false; % isolate the requested main-trial count
ex.setup = localSetup();
ex.setup.stereo = struct('Display', true, 'Mode', 8, 'Multisampling', 8);
ex.setup.fullscreen = false;
ex.setup.windowSizePx = [1280 720];
[ex, config] = configureCoPsTestRunx(ex, 4);
verifyFalse(testCase, ex.exp.CoPs.ctl.jointBlocks);
ex = prepareCoPsJointBlocksx(ex);
verifyEqual(testCase, ex.exp.nreps, 4);
verifyEqual(testCase, getCoPsTotalRepsx(ex), 4);
verifyEqual(testCase, config.nTrials, 4);
end

function testHumanSchedulesStartRewardBlocksAtTaskTrialOne(testCase)
evalc('ex = setDefaultsCoPs(struct());');
ex.setup = localSetup();
ex.setup.monitorWidth = 54;
ex.setup.viewingDistance = 65;
ex.exp.CoPs.pre.nreps = 0;
ex.exp.CoPs.ctl.numBlocks = 3;
ex.exp.CoPs.ctl.blockMeanTrials = 2;
ex.exp.CoPs.ctl.blockTransRange = 0;
ex = prepareCoPsJointBlocksx(ex);
ex.finish = getCoPsTotalRepsx(ex);
ex = prepareCoPsPauseSchedulex(ex);
ex = prepareCoPsTrialParamSchedules(ex);
info = getCoPsTrialBlockInfox(ex);
verifyEqual(testCase,ex.exp.nreps,6);
verifyEqual(testCase,ex.finish,6);
verifyEmpty(testCase,info.instructionIdx);
verifyEqual(testCase,info.mainIdx,1:6);
verifyEqual(testCase,numel(ex.exp.CoPs.pauseSchedule.afterTrial),6);
verifyEqual(testCase,numel(ex.exp.CoPs.trialParamSchedules.target_visibility),6);
centers = ex.exp.CoPs.ctl.jointBlockCenters;
for j = 1:6
    ex.j = j;
    [rew,block,within] = applyCoPsJointBlockx(ex,ex.exp.CoPs.rew,info);
    expected = ceil(j/2);
    verifyEqual(testCase,block,expected);
    verifyEqual(testCase,within,mod(j-1,2)+1);
    verifyEqual(testCase,rew.gauss_center_coords,centers(expected,:));
end
end


function ex = localMinimalExperiment()
ex = struct();
ex.setup = localSetup();
ex.exp.nreps = 9;
ex.exp.CoPs.ctl = struct('jointBlocks', true, 'numBlocks', 4, ...
    'blockMeanTrials', 5, 'blockTransRange', 0, 'rewPeakDistFromPrev', 5);
ex.exp.CoPs.ctr = struct('max_peak_dist_deg', 10);
ex.exp.CoPs.rew = struct('gauss_center_free', false, ...
    'gauss_center_mode', 'continuous', 'gauss_center_continuous_range', [0 10], ...
    'gauss_center_coords', [0.5 0.5], 'threshold', 250);
ex.exp.CoPs.graph = struct('texture_dims', [320 320], 'size_mult', 3, 'imgs', []);
ex.exp.CoPs.dirs.all = fullfile(fileparts(mfilename('fullpath')), 'test_data', 'test_stim');
ex.exp.CoPs.pre.nreps = 0;
ex.exp.CoPs.tut.nreps = 0;
ex.exp.CoPs.pur = struct('nreps', 0, 'priority', true);
end


function setup = localSetup()
setup = struct('screenRect', [0 0 1920 1080], ...
    'monitorWidth', 47, 'viewingDistance', 58);
end


function degreesPerNorm = localDegreesPerNorm(ex)
setup = ex.setup;
degreesPerPixel = atan((setup.monitorWidth / 2) / setup.viewingDistance) * ...
    180 / pi / (setup.screenRect(3) / 2);
graph = ex.exp.CoPs.graph;
degreesPerNorm = (graph.texture_dims(1) * graph.size_mult - 1) * degreesPerPixel;
end
