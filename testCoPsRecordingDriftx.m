function tests = testCoPsRecordingDriftx
tests = functiontests(localfunctions);
end

function setup(testCase)
testCase.TestData.rngState = rng;
end

function teardown(testCase)
rng(testCase.TestData.rngState);
end

function testDisabledAndFlatModesLeaveRandomStateUntouched(testCase)
enabled = config();
disabled = enabled; disabled.enabled = false;
flat = enabled; flat.rewardLandscape = 0;
zero = enabled; zero.targetDrift = 0;
for recording = {struct(),disabled,flat,zero}
    before = rng;
    [paths,info] = simulate(recording{1},[0.25 0.25],1/30,301,0.028,1);
    after = rng;
    verifyEmpty(testCase,fieldnames(paths));
    verifyEqual(testCase,info.rate,0);
    verifyEqual(testCase,after,before);
end
end

function testTargetsConvergeToEachPeakAndItsMirror(testCase)
for peak = [0.25 0.25;0.75 0.25;0.25 0.75;0.75 0.75]'
    [paths,info] = simulate(config(),peak',1/30,301,0,1);
    [x1,y1] = pix_norm(paths.x1(end),paths.y1(end),320,320,30);
    [x2,y2] = pix_norm(paths.x2(end),paths.y2(end),320,320,30);
    verifyEqual(testCase,[x1 y1]/320,peak','AbsTol',1e-4);
    verifyEqual(testCase,[x2 y2]/320,1-peak','AbsTol',1e-4);
    verifyEqual(testCase,info.centersNorm,[peak';1-peak'],'AbsTol',1e-12);
end
end

function testAttractionRateIsIndependentOfUpdateFrequency(testCase)
peak = [0.75 0.25];
slow = simulate(config(),peak,1/30,91,0,1);
fast = simulate(config(),peak,1/60,181,0,1);
verifyEqual(testCase,[slow.x1(end) slow.y1(end) slow.x2(end) slow.y2(end)], ...
    [fast.x1(end) fast.y1(end) fast.x2(end) fast.y2(end)],'AbsTol',1e-12);
end

function testRandomMotionRemainsNearOppositeAttractors(testCase)
rng(42);
peak = [0.25 0.25];
paths = simulate(config(),peak,1/30,1801,0.028,1);
[x1,y1] = pix_norm(paths.x1(301:end),paths.y1(301:end),320,320,30);
[x2,y2] = pix_norm(paths.x2(301:end),paths.y2(301:end),320,320,30);
first = [x1' y1']/320;
second = [x2' y2']/320;
verifyGreaterThan(testCase,std(paths.x1(301:end)),0.02);
verifyGreaterThan(testCase,std(paths.x2(301:end)),0.02);
verifyLessThan(testCase,mean(sum((first-peak).^2,2)), ...
    mean(sum((first-(1-peak)).^2,2))/10);
verifyLessThan(testCase,mean(sum((second-(1-peak)).^2,2)), ...
    mean(sum((second-peak).^2,2))/10);
end

function testStrongDriftAndNoiseRespectMotionBounds(testCase)
recording = config(); recording.targetDrift = 1e6;
paths = simulate(recording,[1 0],1/30,501,0.3,1.1);
allPositions = [paths.x1 paths.y1 paths.x2 paths.y2];
verifyTrue(testCase,all(isfinite(allPositions)));
verifyLessThanOrEqual(testCase,max(abs(allPositions)),1.1);
end

function testSingleTargetMovesTowardPeak(testCase)
[paths,info] = simulate(config(),[0.75 0.25],1/30,301,0,1,1);
verifyFalse(testCase,isfield(paths,'x2'));
verifySize(testCase,info.centersNorm,[1 2]);
[x,y] = pix_norm(paths.x1(end),paths.y1(end),320,320,30);
verifyEqual(testCase,[x y]/320,[0.75 0.25],'AbsTol',1e-4);
end

function recording = config()
recording = struct('enabled',true,'rewardLandscape',1,'targetDrift',1);
end

function [paths,info] = simulate(recording,peak,waitSecs,nsteps,sigma,bound,targetNum)
if nargin < 7, targetNum = 2; end
graph = struct('texture_dims',[320 320],'radius',30);
ctl = struct('nsteps',nsteps,'target_num',targetNum, ...
    'stepNoiseType','gaussian','stepNoiseCapSigma',3.5);
[paths,info] = makeCoPsRecordingDriftx(recording,graph,ctl,zeros(2,2),zeros(2,4), ...
    peak,waitSecs,sigma,'reject',50,bound);
end
