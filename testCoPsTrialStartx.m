function tests = testCoPsTrialStartx
% Run the real trial loop with a simulated clock, display and eye tracker.
tests = functiontests(localfunctions);
end

function setupOnce(testCase)
folder=tempname; mkdir(folder);
testCase.TestData.folder=folder;
testCase.TestData.originalPath=path;
repo=fileparts(mfilename('fullpath'));
addpath(repo,fullfile(repo,'CoPs_eyelink'));
writeMock(folder,'getComputerName',[
    "function name=getComputerName"
    "name='cops-trial-start-test';"
    "end"]);
writeMock(folder,'GetSecs',[
    "function t=GetSecs"
    "global COPS_TRIAL_START_TEST"
    "COPS_TRIAL_START_TEST.now=COPS_TRIAL_START_TEST.now+COPS_TRIAL_START_TEST.clockStep;"
    "assert(COPS_TRIAL_START_TEST.now<80,'TrialStartTest:Timeout','Trial did not progress.');"
    "t=COPS_TRIAL_START_TEST.now;"
    "end"]);
writeMock(folder,'Priority',[
    "function previous=Priority(level)"
    "global COPS_TRIAL_START_TEST"
    "previous=COPS_TRIAL_START_TEST.priority;"
    "COPS_TRIAL_START_TEST.priority=level;"
    "COPS_TRIAL_START_TEST.priorityCalls(end+1)=level;"
    "COPS_TRIAL_START_TEST.priorityTextureCounts(end+1)=COPS_TRIAL_START_TEST.textures;"
    "end"]);
writeMock(folder,'Screen',[
    "function varargout=Screen(command,varargin)"
    "global COPS_TRIAL_START_TEST"
    "switch lower(command)"
    "case 'rect', varargout={[0 0 1920 1080]};"
    "case 'maketexture'"
    "    assert(COPS_TRIAL_START_TEST.textures<COPS_TRIAL_START_TEST.failTextureAt,'TrialStartTest:TextureFailure','Injected texture failure');"
    "    COPS_TRIAL_START_TEST.textures=COPS_TRIAL_START_TEST.textures+1;"
    "    varargout={COPS_TRIAL_START_TEST.textures};"
    "case 'close'"
    "    COPS_TRIAL_START_TEST.closed=[COPS_TRIAL_START_TEST.closed varargin{1}]; varargout={};"
    "case 'preloadtextures', varargout={true,true};"
    "case 'flip'"
    "    assert(~COPS_TRIAL_START_TEST.failFlip,'TrialStartTest:FlipFailure','Injected flip failure');"
    "    COPS_TRIAL_START_TEST.flipPriorities(end+1)=COPS_TRIAL_START_TEST.priority;"
    "    t=GetSecs;"
    "    if COPS_TRIAL_START_TEST.scheduledFlips"
    "        when=0; if numel(varargin)>1, when=varargin{2}; end"
    "        t=ceil((max(t,when)+1e-10)/COPS_TRIAL_START_TEST.ifi)*COPS_TRIAL_START_TEST.ifi;"
    "        COPS_TRIAL_START_TEST.now=t;"
    "    end"
    "    varargout={t,t,t,0};"
    "case 'getflipinterval', varargout={1/60};"
    "case 'textsize', varargout={24};"
    "case 'drawdots'"
    "    xy=varargin{2}; colors=varargin{4};"
    "    assert((size(xy,1)==2 || numel(xy)==2) && (isscalar(colors) || numel(colors)==3 || numel(colors)==4 || size(colors,2)==size(xy,2)), ..."
    "        'TrialStartTest:DotColors','Dot colors must match the number of positions.');"
    "    assert(all(isfinite(xy(:))),'TrialStartTest:MissingDots','Missing gaze must not be drawn.');"
    "    COPS_TRIAL_START_TEST.dots{end+1}=varargin; varargout={};"
    "case 'fillrect'"
    "    COPS_TRIAL_START_TEST.fills{end+1}=varargin; varargout={};"
    "    COPS_TRIAL_START_TEST.now=COPS_TRIAL_START_TEST.now+COPS_TRIAL_START_TEST.drawCost;"
    "otherwise, varargout=cell(1,nargout);"
    "end"
    "end"]);
writeMock(folder,'KbName',[
    "function key=KbName(name)"
    "if strcmp(name,'UnifyKeyNames'), key=[]; return; end"
    "names={'F1','F2','F3','F4','F6','F7','F8','F9','space','q'};"
    "key=find(strcmp(name,names),1);"
    "end"]);
writeMock(folder,'KbCheck',[
    "function [down,t,keys]=KbCheck(varargin)"
    "global COPS_TRIAL_START_TEST"
    "COPS_TRIAL_START_TEST.now=COPS_TRIAL_START_TEST.now+COPS_TRIAL_START_TEST.keyboardCost;"
    "t=COPS_TRIAL_START_TEST.now; keys=false(1,256);"
    "COPS_TRIAL_START_TEST.keyboardPolls=COPS_TRIAL_START_TEST.keyboardPolls+1;"
    "keys(4)=t>=COPS_TRIAL_START_TEST.abortAt;"
    "keys(5)=t>=COPS_TRIAL_START_TEST.calibrateAt && t<COPS_TRIAL_START_TEST.calibrateUntil;"
    "keys(9)=COPS_TRIAL_START_TEST.spaceHeld; down=any(keys);"
    "end"]);
writeMock(folder,'GetMouse',[
    "function varargout=GetMouse(varargin)"
    "global COPS_TRIAL_START_TEST"
    "if nargout==4 && COPS_TRIAL_START_TEST.focusProbeAllowed"
    " COPS_TRIAL_START_TEST.focusQueries=COPS_TRIAL_START_TEST.focusQueries+1;"
    " varargout={960,540,[],COPS_TRIAL_START_TEST.focused}; return"
    "end"
    "assert(COPS_TRIAL_START_TEST.adcAllowed,'TrialStartTest:Mouse','Eye/no-input trial must not read mouse gaze.');"
    "varargout={960,540,[],true};"
    "end"]);
writeMock(folder,'resetAdcBuffer',[
    "function resetAdcBuffer(ex)"
    "global COPS_TRIAL_START_TEST"
    "assert(COPS_TRIAL_START_TEST.adcAllowed,'Unexpected ADC access');"
    "COPS_TRIAL_START_TEST.adcStart=COPS_TRIAL_START_TEST.now;"
    "COPS_TRIAL_START_TEST.adcRate=ex.setup.adc.Rate; COPS_TRIAL_START_TEST.adcRead=0;"
    "end"]);
writeMock(folder,'Datapixx',[
    "function varargout=Datapixx(command,varargin)"
    "global COPS_TRIAL_START_TEST"
    "assert(COPS_TRIAL_START_TEST.adcAllowed,'Unexpected ADC access');"
    "switch command"
    "case 'RegWrRd', varargout={};"
    "case 'GetTime', varargout={COPS_TRIAL_START_TEST.now+4900};"
    "otherwise, error('TrialStartTest:Datapixx','Unexpected command');"
    "end"
    "end"]);
writeMock(folder,'readCoPsAnalogx',[
    "function a=readCoPsAnalogx(a)"
    "global COPS_TRIAL_START_TEST"
    "s=COPS_TRIAL_START_TEST; n=1+floor((s.now-s.adcStart)*s.adcRate);"
    "count=n-s.adcRead; idx=a.n+(1:count);"
    "a.t(idx)=s.adcStart+(s.adcRead:n-1)/s.adcRate+4900; a.v(:,idx)=zeros(1,count);"
    "a.n=a.n+count; COPS_TRIAL_START_TEST.adcRead=n;"
    "end"]);
writeMock(folder,'checkEyex',[
    "function [pass,trEye,pos]=checkEyex(trEye,varargin)"
    "a=struct('v',trEye.v,'t',trEye.t,'n',trEye.n); a=readCoPsAnalogx(a);"
    "trEye.v=a.v; trEye.t=a.t; trEye.n=a.n; pass=false; pos=[NaN NaN];"
    "end"]);
writeMock(folder,'WaitSecs',[
    "function WaitSecs(command,when)"
    "global COPS_TRIAL_START_TEST"
    "assert(strcmp(command,'UntilTime'));"
    "COPS_TRIAL_START_TEST.waitUntil=when;"
    "COPS_TRIAL_START_TEST.now=max(COPS_TRIAL_START_TEST.now,when);"
    "end"]);
writeMock(folder,'showCoPsTrialFeedbackx',[
    "function ex=showCoPsTrialFeedbackx(ex,varargin)"
    "global COPS_TRIAL_START_TEST"
    "COPS_TRIAL_START_TEST.feedbackPriority=COPS_TRIAL_START_TEST.priority;"
    "COPS_TRIAL_START_TEST.feedbackCalls=COPS_TRIAL_START_TEST.feedbackCalls+1;"
    "% The trial has finished; pause-screen keyboard handling is tested separately."
    "end"]);
writeMock(folder,'Eyelink',[
    "function varargout=Eyelink(command,varargin)"
    "global COPS_TRIAL_START_TEST"
    "switch lower(command)"
    "case 'trackertime', varargout={COPS_TRIAL_START_TEST.now};"
    "case 'getnextdatatype'"
    "    assert(~COPS_TRIAL_START_TEST.failQueueReset,'TrialStartTest:QueueFailure','Injected pretrial queue failure');"
    "    varargout={0};"
    "case 'getqueueddata'"
    "    s=zeros(31,1); s(1)=1000*COPS_TRIAL_START_TEST.now; s(2)=200;"
    "    s([15 17 13 14 16 12])=COPS_TRIAL_START_TEST.gaze;"
    "    varargout={s,[],true};"
    "otherwise, error('TrialStartTest:Tracker','Unexpected tracker call');"
    "end"
    "end"]);
addpath(folder,'-begin');
clear Priority readCoPsKeyboardx GetSecs Screen KbCheck KbName GetMouse Eyelink showCoPsTrialFeedbackx Datapixx WaitSecs resetAdcBuffer readCoPsAnalogx checkEyex getComputerName
end

function teardownOnce(testCase)
path(testCase.TestData.originalPath);
clear Priority readCoPsKeyboardx GetSecs Screen KbCheck KbName GetMouse Eyelink showCoPsTrialFeedbackx Datapixx WaitSecs resetAdcBuffer readCoPsAnalogx checkEyex getComputerName
folder=testCase.TestData.folder;
assert(strcmp(fileparts(folder),fileparts(tempname)));
rmdir(folder,'s');
clear global COPS_TRIAL_START_TEST
end

function setup(~)
global COPS_TRIAL_START_TEST
COPS_TRIAL_START_TEST=struct('now',50,'textures',1000,'fills',{{}},'dots',{{}}, ...
    'priority',0,'priorityCalls',[],'priorityTextureCounts',[], ...
    'flipPriorities',[],'feedbackPriority',NaN,'feedbackCalls',0,'failFlip',false, ...
    'closed',[],'failTextureAt',Inf,'failQueueReset',false, ...
    'gaze',[NaN NaN NaN NaN NaN NaN],'abortAt',Inf,'calibrateAt',Inf,'calibrateUntil',Inf, ...
    'clockStep',.005,'scheduledFlips',false,'ifi',1/120,'drawCost',0,'keyboardCost',0, ...
    'adcAllowed',false,'adcStart',NaN,'adcRate',2000,'waitUntil',NaN, ...
    'keyboardPolls',0,'spaceHeld',false,'focusProbeAllowed',false,'focusQueries',0,'focused',true);
end

function testTrialPriorityStartsAfterPreparationAndRestoresBeforeFeedback(testCase)
global COPS_TRIAL_START_TEST
COPS_TRIAL_START_TEST.priority=2;
ex=fixture();ex.setup.inputMode='none';
ex=runTrial(testCase,ex,false);
verifyTrue(testCase,ex.Trials(1).trialCompleted);
verifyEqual(testCase,COPS_TRIAL_START_TEST.priorityCalls,[1 2]);
verifyEqual(testCase,COPS_TRIAL_START_TEST.priorityTextureCounts(1),COPS_TRIAL_START_TEST.textures);
verifyEqual(testCase,COPS_TRIAL_START_TEST.flipPriorities,ones(size(COPS_TRIAL_START_TEST.flipPriorities)));
verifyEqual(testCase,COPS_TRIAL_START_TEST.priority,2);
verifyEqual(testCase,COPS_TRIAL_START_TEST.feedbackPriority,2);
end

function testPriorityIsRestoredAfterDisplayError(testCase)
global COPS_TRIAL_START_TEST
COPS_TRIAL_START_TEST.priority=2;COPS_TRIAL_START_TEST.failFlip=true;
ex=fixture();ex.setup.inputMode='none';
verifyError(testCase,@() runTrial(testCase,ex,false),'TrialStartTest:FlipFailure');
verifyEqual(testCase,COPS_TRIAL_START_TEST.priorityCalls,[1 2]);
verifyEqual(testCase,COPS_TRIAL_START_TEST.priority,2);
end

function testNormalTrialReleasesAllStimulusTextures(testCase)
global COPS_TRIAL_START_TEST
ex=fixture(); ex.setup.inputMode='eyelink';
ex=runTrial(testCase,ex,true);
verifyEqual(testCase,COPS_TRIAL_START_TEST.closed,1001:COPS_TRIAL_START_TEST.textures);
verifyEqual(testCase,ex.Trials(1).eyelinkPretrialDiscarded,0);
end

function testActiveF6SkipsNativeTrialWithoutPointsOrScheduledFeedback(testCase)
global COPS_TRIAL_START_TEST
COPS_TRIAL_START_TEST.gaze=[960 540 30 960 540 30];
COPS_TRIAL_START_TEST.calibrateAt=53;
ex=calibrationSkipFixture(); ex.setup.inputMode='eyelink';
ex.totalPoints=7;
marker=ex.exp.CoPs.rew.show_gauss_center_marker_overlay;
ex=runTrial(testCase,ex,true);
trial=ex.Trials(1);
verifyTrue(testCase,isfinite(trial.times.stimOn));
verifyGreaterThan(testCase,nnz(isfinite(trial.times.reward)),0);
verifyGreaterThan(testCase,trial.rawPointsEvidence,0);
verifyTrue(testCase,trial.trialSkippedForCalibration);
verifyFalse(testCase,trial.trialCompleted);
verifyFalse(testCase,trial.trialScored);
verifyEqual(testCase,trial.pointsEarned,0);
verifyEqual(testCase,[ex.j ex.quit ex.goodtrial ex.totalPoints],[2 0 0 7]);
verifyEqual(testCase,ex.Recalibration.pending.nextTrial,2);
verifyEqual(testCase,ex.Recalibration.pending.source,'activeTrial');
verifyEqual(testCase,ex.exp.CoPs.rew.show_gauss_center_marker_overlay,marker);
verifyEqual(testCase,COPS_TRIAL_START_TEST.feedbackCalls,0);
verifyEqual(testCase,COPS_TRIAL_START_TEST.closed,1001:COPS_TRIAL_START_TEST.textures);
verifyEqual(testCase,COPS_TRIAL_START_TEST.priority,0);
verifyFalse(testCase,trial.practiceRepeatRequested);
payout=calculateCoPsPayoutx(ex.Trials,ex.exp.CoPs.pay);
verifyEqual(testCase,[payout.nTrials payout.totalPoints payout.bonusDollars],[0 0 0]);

% The checkpoint/calibration owner resumes this engine at the next trial.
% Its replacement fit must not change the fit saved with the skipped trial.
oldCalibration=trial.eyeCal;
ex.Recalibration.pending=[];
ex.eyeCal.RXGain=23;
COPS_TRIAL_START_TEST.calibrateAt=Inf;
ex=runTrial(testCase,ex,true);
verifyEqual(testCase,ex.j,3);
verifyTrue(testCase,ex.Trials(2).trialCompleted);
verifyFalse(testCase,ex.Trials(2).trialSkippedForCalibration);
verifyEqual(testCase,ex.Trials(1).eyeCal,oldCalibration);
verifyEqual(testCase,ex.Trials(2).eyeCal.RXGain,23);
verifyEqual(testCase,COPS_TRIAL_START_TEST.feedbackCalls,1);
end

function testActiveF6SkipsFinalAnalogTrialBeforeCalibration(testCase)
global COPS_TRIAL_START_TEST
COPS_TRIAL_START_TEST.adcAllowed=true;
COPS_TRIAL_START_TEST.calibrateAt=53;
ex=calibrationSkipFixture(); ex.setup.inputMode='eye';
ex.setup.dependencies.adcOn=true; ex.setup.adc.Channels=0;
ex.j=2;
ex=runTrial(testCase,ex,true);
verifyTrue(testCase,isfinite(ex.Trials(2).times.stimOn));
verifyTrue(testCase,ex.Trials(2).trialSkippedForCalibration);
verifyFalse(testCase,ex.Trials(2).trialCompleted);
verifyFalse(testCase,ex.Trials(2).trialScored);
verifyEqual(testCase,[ex.j ex.quit ex.goodtrial ex.totalPoints],[3 0 0 0]);
verifyEqual(testCase,ex.Recalibration.pending.nextTrial,3);
verifyEqual(testCase,COPS_TRIAL_START_TEST.feedbackCalls,0);
verifyFalse(testCase,isfield(ex,'Outro'));
verifyGreaterThan(testCase,ex.Trials(2).Eye.n,0);
verifyEqual(testCase,COPS_TRIAL_START_TEST.closed,1001:COPS_TRIAL_START_TEST.textures);
end

function testActiveF4TakesPriorityOverSimultaneousF6(testCase)
global COPS_TRIAL_START_TEST
COPS_TRIAL_START_TEST.abortAt=0;
COPS_TRIAL_START_TEST.calibrateAt=0;
ex=fixture(); ex.setup.inputMode='eyelink';
ex=runTrial(testCase,ex,true);
verifyEqual(testCase,ex.quit,4);
verifyFalse(testCase,ex.Trials(1).trialSkippedForCalibration);
verifyFalse(testCase,isfield(ex,'Recalibration') && ...
    isfield(ex.Recalibration,'pending') && ~isempty(ex.Recalibration.pending));
end

function testF6WithoutEyeInputDoesNotToggleRewardMarkerOrSkipTrial(testCase)
global COPS_TRIAL_START_TEST
COPS_TRIAL_START_TEST.calibrateAt=0;
COPS_TRIAL_START_TEST.calibrateUntil=50.3;
ex=fixture(); ex.setup.inputMode='none';
marker=ex.exp.CoPs.rew.show_gauss_center_marker_overlay;
ex=runTrial(testCase,ex,false);
verifyEqual(testCase,ex.quit,0);
verifyTrue(testCase,ex.Trials(1).trialCompleted);
verifyFalse(testCase,ex.Trials(1).trialSkippedForCalibration);
verifyEqual(testCase,ex.exp.CoPs.rew.show_gauss_center_marker_overlay,marker);
verifyFalse(testCase,isfield(ex,'Recalibration') && ...
    isfield(ex.Recalibration,'pending') && ~isempty(ex.Recalibration.pending));
end

function testQueueResetErrorReleasesCurrentTrialTextures(testCase)
global COPS_TRIAL_START_TEST
COPS_TRIAL_START_TEST.failQueueReset=true;
ex=fixture(); ex.setup.inputMode='eyelink';
verifyError(testCase,@() runTrial(testCase,ex,true),'TrialStartTest:QueueFailure');
verifyGreaterThan(testCase,COPS_TRIAL_START_TEST.textures,1000);
verifyEqual(testCase,COPS_TRIAL_START_TEST.closed,1001:COPS_TRIAL_START_TEST.textures);
end

function testPartialStimulusGenerationReleasesTextures(testCase)
global COPS_TRIAL_START_TEST
COPS_TRIAL_START_TEST.failTextureAt=1002;
ex=fixture(); ex.setup.inputMode='none';
try
    runTrial(testCase,ex,false);
    verifyFail(testCase,'Expected injected texture failure.');
catch err
    verifySubstring(testCase,err.message,'Injected texture failure');
end
verifyEqual(testCase,COPS_TRIAL_START_TEST.closed,[1001 1002]);
end

function testFreeViewingStartsAndCompletesWithoutAnyInput(testCase)
ex=fixture();
deps=resolveCoPsRunDependenciesx('t',false,true,false);
ex.setup.dependencies=deps; ex.setup.inputMode=deps.inputMode;
ex=runTrial(testCase,ex,deps.eyeOn);
verifyStartedWithoutPoints(testCase,ex);
verifyEqual(testCase,ex.Trials(1).inputSource,'none');
verifyEmpty(testCase,ex.Trials(1).mousePositions);
verifyEmpty(testCase,ex.Trials(1).Eye.v);
verifyEmpty(testCase,ex.Trials(1).Eye.t);
verifyEqual(testCase,ex.Trials(1).Eye.n,0);
end

function testBothPhotodiodeProtocolsDrawAtBottomRight(testCase)
global COPS_TRIAL_START_TEST
for mode={'goPulse','binary'}
    COPS_TRIAL_START_TEST.fills={};
    ex=fixture(); ex.setup.inputMode='none';
    ex.exp.CoPs.sync.mode=mode{1};
    ex=runTrial(testCase,ex,false);
    expected=[1860 1020 1920 1080];
    verifyEqual(testCase,ex.Trials(1).sync.patchRect,expected);
    draws=COPS_TRIAL_START_TEST.fills;
    drawn=cellfun(@(c) numel(c)>=3 && isequal(c{1},101) && ...
        isequal(c{2},ex.synch.Col) && isequal(c{3}(:)',expected),draws);
    verifyTrue(testCase,any(drawn));
    if strcmp(mode{1},'binary')
        verifyEqual(testCase,ex.Trials(1).sync.lowColor,ex.idx.black);
        verifyEqual(testCase,ex.Trials(1).sync.highColor,ex.idx.white);
        patchDraws=draws(cellfun(@(c) numel(c)>=3 && isequal(c{1},101) && ...
            isequal(c{3}(:)',expected),draws));
        verifyEqual(testCase,patchDraws{end}{2},ex.idx.black);
    end
end
end

function testBinaryPlaybackKeepsEveryRefreshDespitePollingOverhead(testCase)
global COPS_TRIAL_START_TEST
ex=fixture(); ex.setup.inputMode='none'; ex.setup.refreshRate=120;
ex.exp.CoPs.sync=prepareCoPsSyncx(struct('mode','binary'),1/120);
ex.exp.CoPs.ctl.nsteps=30;
COPS_TRIAL_START_TEST.clockStep=.00001;
COPS_TRIAL_START_TEST.scheduledFlips=true;
COPS_TRIAL_START_TEST.drawCost=.0008;
COPS_TRIAL_START_TEST.keyboardCost=.0004;
ex=runTrial(testCase,ex,false);
tr=ex.Trials(1); intervals=diff(tr.flip_info(:,1));
active=tr.frameSyncPhase(1:end-1)>0 & tr.frameSyncPhase(2:end)>0;
verifyTrue(testCase,tr.trialCompleted);
verifyGreaterThan(testCase,nnz(active),100);
verifyEqual(testCase,intervals(active),repmat(1/120,nnz(active),1),'AbsTol',1e-9);
end

function testBinaryAdcCaptureIncludesFinalPhysicalResponse(testCase)
global COPS_TRIAL_START_TEST
for mode={'mouse','eye','none'}
ex=fixture(); ex.setup.inputMode=mode{1}; ex.setup.refreshRate=120;
ex.exp.CoPs.ctl.nsteps=30;
ex.setup.dependencies.adcOn=true; ex.setup.adc.Channels=0; ex.setup.adc.Rate=2000;
ex.exp.CoPs.sync=prepareCoPsSyncx(struct('mode','binary','physicalChannel',0),1/120);
COPS_TRIAL_START_TEST.adcAllowed=true;
COPS_TRIAL_START_TEST.clockStep=.00001;
COPS_TRIAL_START_TEST.scheduledFlips=true;
COPS_TRIAL_START_TEST.drawCost=.0008;
COPS_TRIAL_START_TEST.keyboardCost=.0004;
ex=runTrial(testCase,ex,false);
tr=ex.Trials(1);
verifyTrue(testCase,tr.trialCompleted);
verifyEqual(testCase,COPS_TRIAL_START_TEST.waitUntil,tr.syncOffTime+.1,'AbsTol',1e-9);
verifyGreaterThanOrEqual(testCase,tr.syncTiming.capturedTailSecs,.1-1/2000-1e-5);
verifyTrue(testCase,tr.syncTiming.tailComplete);
verifyEqual(testCase,tr.syncTiming.missedRefreshes,0);
verifyTrue(testCase,tr.syncTiming.passed);
end
end

function testOverloadedDrawingIsStillReportedAsMissedRefreshes(testCase)
global COPS_TRIAL_START_TEST
ex=fixture(); ex.setup.inputMode='none'; ex.setup.refreshRate=120;
ex.exp.CoPs.sync=prepareCoPsSyncx(struct('mode','binary'),1/120);
COPS_TRIAL_START_TEST.clockStep=.00001;
COPS_TRIAL_START_TEST.scheduledFlips=true;
COPS_TRIAL_START_TEST.drawCost=.003;
ex=runTrial(testCase,ex,false);
verifyGreaterThan(testCase,ex.Trials(1).syncTiming.missedRefreshes,0);
verifyFalse(testCase,ex.Trials(1).syncTiming.frameTimingPassed);
end

function testFreeViewingStartsAndCompletesWithMissingNativeGaze(testCase)
ex=fixture(); ex.setup.inputMode='eyelink';
ex=runTrial(testCase,ex,true);
verifyStartedWithoutPoints(testCase,ex);
verifyEqual(testCase,ex.Trials(1).inputSource,'eyelink');
verifyEmpty(testCase,ex.Trials(1).mousePositions);
end

function testFreeViewingStartsWithEyesAwayFromTargets(testCase)
global COPS_TRIAL_START_TEST
COPS_TRIAL_START_TEST.gaze=[2500 1800 30 2500 1800 30];
ex=fixture(); ex.setup.inputMode='eyelink';
ex=runTrial(testCase,ex,true);
verifyStartedWithoutPoints(testCase,ex);
end

function testNativeGazeOverlayCompletesFirstTrial(testCase)
global COPS_TRIAL_START_TEST
for gaze={[960 540 30 NaN NaN NaN],[960 540 30 970 550 30],NaN(1,6)}
    clear drawCoPsTrialOverlayx
    COPS_TRIAL_START_TEST.now=50;
    COPS_TRIAL_START_TEST.dots={};
    COPS_TRIAL_START_TEST.gaze=gaze{1};
    ex=fixture(); ex.setup.inputMode='eyelink';
    ex.setup.showExperimenterOverlay=true;
    ex.setup.overlay=201; ex.setup.overlayIsSeparate=true;
    ex.setup.overlayWindow=202; ex.setup.overlayDisplayRateHz=30;
    ex.setup.overlayOpenedAt=50; ex.setup.overlayScale=[.5 .5];
    ex=runTrial(testCase,ex,true);
    verifyTrue(testCase,ex.Trials(1).trialCompleted);
    draws=COPS_TRIAL_START_TEST.dots;
    overlayDraws=draws(cellfun(@(c) isequal(c{1},202),draws));
    if all(isnan(gaze{1}))
        verifyEmpty(testCase,overlayDraws);
    else
        verifyNotEmpty(testCase,overlayDraws);
        expected=2+double(isfinite(gaze{1}(4)));
        verifyTrue(testCase,all(cellfun(@(c) size(c{2},2)==expected,overlayDraws)));
    end
end
end

function testMonocularOverlayKeepsEyeAndPointerColors(testCase)
global COPS_TRIAL_START_TEST
palette=[255 0 0; 0 255 0; 0 0 255; 255 255 255];
drawCoPsInputOverlayx(201,[960 540; 100 200],16,palette);
draw=COPS_TRIAL_START_TEST.dots{end};
verifyEqual(testCase,draw{2},[960 100; 540 200]);
verifyEqual(testCase,draw{4},palette([1 end],:)');
drawCoPsInputOverlayx(201,[960 540; NaN NaN],16,palette);
verifyEqual(testCase,COPS_TRIAL_START_TEST.dots{end}{4},palette(1,:)');
end

function testInstructionPracticeStartsWithoutGaze(testCase)
ex=fixture(); ex.setup.inputMode='none';
ex.setup.instructionPractice=true;
ex.exp.CoPs.instrOn=true;
ex.exp.CoPs.ctl.nsteps=4;
ex.finish=getCoPsTotalRepsx(ex);
ex.exp.total_nreps=ex.finish;
ex=prepareCoPsTrialParamSchedules(ex);
ex.stim.seq=buildCoPsStimulusSequencex(ex,false);
ex=runTrial(testCase,ex,false);
verifyStartedWithoutPoints(testCase,ex);
verifyTrue(testCase,ex.Trials(1).isInstructionTutorial);
end

function testRepeatedPracticeUsesDynamicSettingsAndSeparateOrdinal(testCase)
ex=fixture(); ex.setup.inputMode='none';
ex.setup.instructionPractice=true; ex.setup.instructionPracticeCount=3;
ex.j=3; ex.finish=3; ex.exp.total_nreps=3;
ex.exp.CoPs.ctl.nsteps=4;
ex.exp.CoPs.instr.targetVisibility=0.35;
ex=prepareCoPsTrialParamSchedules(ex);
ex.stim.seq=buildCoPsStimulusSequencex(ex,false);
ex=runTrial(testCase,ex,false);
T=ex.Trials(3);
verifyTrue(testCase,T.trialCompleted);
verifyTrue(testCase,T.isInstructionTutorial);
verifyEqual(testCase,[T.trialNumber T.instructionTrialNumber T.instructionRepeatNumber],[3 2 1]);
verifyEqual(testCase,T.target_visibility,0.35);
verifyEqual(testCase,T.background_noise_lvl,1);
verifyFalse(testCase,T.pointsCountTowardTotal);
verifyEqual(testCase,ex.totalPoints,0);
end

function testLongTutorialsAndTrainingUseRequestedStimuliAndFlatLandscape(testCase)
for number=[1 2 3 4 13]
    setup(testCase);
    ex=fixture(); ex.setup.inputMode='none';
    ex.exp.CoPs.instr.version='long';
    ex.exp.CoPs.train.nreps=10; % explicit training-count scenario, independent of task defaults
    ex.setup.instructionPractice=true;
    ex.setup.instructionPracticeCount=max(3,number);
    ex.setup.instructionTrainingStart=4;
    ex.j=number; ex.finish=max(3,number); ex.exp.total_nreps=ex.finish;
    ex.exp.CoPs.ctl.nsteps=4;
    ex=prepareCoPsTrialParamSchedules(ex);
    ex.stim.seq=buildCoPsStimulusSequencex(ex,false);
    ex=runTrial(testCase,ex,false);
    T=ex.Trials(number);
    verifyTrue(testCase,T.trialCompleted);
    verifyEqual(testCase,T.target_num,1+double(number>1));
    verifyEqual(testCase,T.coherence,1);
    verifyEqual(testCase,T.gauss_scalar,1);
    if number<3, noise=-1; else, noise=1; end
    verifyEqual(testCase,T.background_noise_lvl,noise);
    verifyFalse(testCase,T.pointsCountTowardTotal);
    verifyEqual(testCase,T.gaussCenterCacheStatus,'practice_no_landscape');
    verifyEqual(testCase,T.isInstructionTraining,number>=4);
    if number>=4
        verifyEqual(testCase,T.instructionTrainingNumber,number-3);
        verifyEqual(testCase,T.instructionRepeatNumber,0);
        verifyEqual(testCase,T.trialType,'instructionTraining');
        verifyEqual(testCase,T.runPhase,'instructionTraining');
    end
end
end

function testTrainingArraysReachRealStimulusSelection(testCase)
ex=fixture();
source=ex.stim.seq{1};
bank=fullfile(testCase.TestData.folder,'training_bank');
for name={'full','mix50','scramble'}, mkdir(fullfile(bank,'noise1',name{1})); end
targets=dir(fullfile(source,'noise1','full','full*.mat'));
backgrounds=dir(fullfile(source,'noise1','scramble','scramble*.mat'));
copyfile(fullfile(targets(1).folder,targets(1).name),fullfile(bank,'noise1','full','full_0001.mat'));
copyfile(fullfile(targets(1).folder,targets(1).name),fullfile(bank,'noise1','mix50','mix50_0001.mat'));
copyfile(fullfile(backgrounds(1).folder,backgrounds(1).name),fullfile(bank,'noise1','scramble','scramble_0001.mat'));
template=fixture(); template.setup.inputMode='none';
template.exp.CoPs.instr.version='long';
template.exp.CoPs.train=struct('nreps',3,'visibility',[0.5 1 0.5],'background_noise_lvl',[-1 0 1]);
template.setup.instructionPractice=true; template.setup.instructionPracticeCount=6;
template.setup.instructionTrainingStart=4;
template.finish=6; template.exp.total_nreps=6;
template=prepareCoPsTrialParamSchedules(template);
template.stim.seq=repmat({bank},1,6);
selectedVisibility=[]; selectedBackground=[];
for k=1:3
    setup(testCase);
    ex=template; ex.j=3+k;
    ex=runTrial(testCase,ex,false);
    T=ex.Trials(3+k);
    expectedVisibility=template.exp.CoPs.trialParamSchedules.coherence(3+k);
    expectedBackground=template.exp.CoPs.trialParamSchedules.background_noise_lvl(3+k);
    verifyTrue(testCase,T.trialCompleted);
    verifyEqual(testCase,T.coherence,expectedVisibility);
    verifyEqual(testCase,T.background_noise_lvl,expectedBackground);
    verifyEqual(testCase,T.fixed_background,double(expectedBackground==0));
    verifyEqual(testCase,T.no_background,double(expectedBackground==-1));
    if expectedVisibility==1, targetFolder='full'; else, targetFolder='mix50'; end
    verifyEqual(testCase,T.stimTiming.targetDir,fullfile(bank,'noise1',targetFolder));
    verifyEqual(testCase,T.gauss_scalar,1);
    verifyFalse(testCase,T.pointsCountTowardTotal);
    selectedVisibility(end+1)=T.coherence; %#ok<AGROW>
    selectedBackground(end+1)=T.background_noise_lvl; %#ok<AGROW>
end
verifyEqual(testCase,sort(selectedVisibility),[0.5 0.5 1]);
verifyEqual(testCase,sort(selectedBackground),[-1 0 1]);
end

function testExplicitFixationModeStillRequiresGaze(testCase)
global COPS_TRIAL_START_TEST
COPS_TRIAL_START_TEST.abortAt=53;
ex=fixture(); ex.setup.inputMode='none';
ex.exp.CoPs.freeViewing=false;
ex=runTrial(testCase,ex,false);
verifyTrue(testCase,isnan(ex.Trials(1).times.stimOn));
verifyFalse(testCase,ex.Trials(1).trialCompleted);
verifyEqual(testCase,ex.totalPoints,0);
end

function testIdleAndParticipantSpaceDoNotQueryWindowFocus(testCase)
global COPS_TRIAL_START_TEST
for separate=[false true]
    for spaceHeld=[false true]
        COPS_TRIAL_START_TEST.now=50;
        COPS_TRIAL_START_TEST.focusQueries=0;
        COPS_TRIAL_START_TEST.keyboardPolls=0;
        COPS_TRIAL_START_TEST.focusProbeAllowed=true;
        COPS_TRIAL_START_TEST.spaceHeld=spaceHeld;
        ex=fixture();ex.setup.inputMode='none';ex.setup.guiWindow=true;
        ex.setup.panelFitterOn=false;
        ex.setup.keyboards=struct('separate',separate,'participantIndex',1,'experimenterIndex',2);
        ex=runTrial(testCase,ex,false);
        verifyTrue(testCase,ex.Trials(1).trialCompleted);
        verifyEqual(testCase,COPS_TRIAL_START_TEST.focusQueries,0);
        verifyGreaterThan(testCase,COPS_TRIAL_START_TEST.keyboardPolls,1);
    end
end
end

function testSharedOperatorQuitStillChecksFocus(testCase)
global COPS_TRIAL_START_TEST
COPS_TRIAL_START_TEST.focusProbeAllowed=true;
COPS_TRIAL_START_TEST.abortAt=0;
ex=fixture();ex.setup.inputMode='none';ex.setup.guiWindow=true;ex.setup.panelFitterOn=false;
ex=runTrial(testCase,ex,false);
verifyEqual(testCase,ex.quit,4);
verifyEqual(testCase,COPS_TRIAL_START_TEST.focusQueries,1);
end

function testUnfocusedSharedOperatorKeyIsStillFiltered(testCase)
global COPS_TRIAL_START_TEST
COPS_TRIAL_START_TEST.focusProbeAllowed=true;
COPS_TRIAL_START_TEST.focused=false;
COPS_TRIAL_START_TEST.abortAt=0;
ex=fixture();ex.setup.inputMode='none';ex.setup.guiWindow=true;ex.setup.panelFitterOn=false;
ex=runTrial(testCase,ex,false);
verifyEqual(testCase,ex.quit,0);
verifyTrue(testCase,ex.Trials(1).trialCompleted);
verifyGreaterThan(testCase,COPS_TRIAL_START_TEST.focusQueries,0);
end

function testSeparateOperatorQuitDoesNotRequireWindowFocus(testCase)
global COPS_TRIAL_START_TEST
COPS_TRIAL_START_TEST.focusProbeAllowed=true;
COPS_TRIAL_START_TEST.focused=false;
COPS_TRIAL_START_TEST.abortAt=0;
ex=fixture();ex.setup.inputMode='none';ex.setup.guiWindow=true;ex.setup.panelFitterOn=false;
ex.setup.keyboards=struct('separate',true,'participantIndex',1,'experimenterIndex',2);
ex=runTrial(testCase,ex,false);
verifyEqual(testCase,ex.quit,4);
verifyEqual(testCase,COPS_TRIAL_START_TEST.focusQueries,0);
end

function ex=fixture()
evalc('ex=setDefaultsCoPs(struct());');
ex.exp.CoPs.instr.version='short';
ex.setup=struct('testMode',true,'viewingDistance',65,'monitorWidth',54);
evalc('ex=getDefaultSettingsx(ex,true,initializeAdc=false);');
ex.setup.window=101; ex.setup.screenRect=[0 0 1920 1080];
ex.setup.refreshRate=60; ex.setup.inputSampleRate=500;
ex.setup.stereo.Display=false; ex.setup.overlay=[];
ex.setup.showExperimenterOverlay=false; ex.setup.guiWindow=false;
ex.setup.keyboards=struct('separate',false);
ex.setup.dependencies=struct('adcOn',false);
ex.setup.rewardSound=struct('enabled',false);
ex.setup.el.SAMPLE_TYPE=200; ex.setup.el.MISSING_DATA=-32768;
ex.fix.PCtr=[960 540];
ex.eyeCal=makeCoPsMouseEyeCalx();
ex.j=1; ex.goodtrial=0; ex.totalPoints=0;
ex.Trials=struct([]); ex.loopcnt=zeros(1,2);
ex.exp.nreps=2; ex.finish=2;
ex.exp.total_nreps=2; ex.states.PREGO=5.95;
ex.exp.CoPs.instrOn=false; ex.exp.CoPs.freeViewing=true;
ex.exp.CoPs.pre.nreps=0; ex.exp.CoPs.tut.nreps=0; ex.exp.CoPs.pur.nreps=0;
ex.exp.CoPs.ctl.jointBlocks=false; ex.exp.CoPs.ctl.advance_trial_with_space=false;
ex.exp.CoPs.ctl.nsteps=4;
ex.exp.CoPs.graph.background_noise_lvl=1;
ex.exp.CoPs.graph.target_visibility=1;
ex.exp.CoPs.sync.mode='off';
ex=prepareCoPsPauseSchedulex(ex);
ex=prepareCoPsTrialParamSchedules(ex);
ex.stim.seq=buildCoPsStimulusSequencex(ex,false);
end

function ex=calibrationSkipFixture()
ex=fixture();
ex.exp.CoPs.ctl.nsteps=12;
ex.exp.CoPs.ctl.max_dist_mult=1e6;
ex.exp.CoPs.ctl.gauss_scalar=1;
ex.exp.CoPs.rew.threshold=0.001;
ex.exp.CoPs.timing.waitHz=2;
ex.exp.CoPs.timing.prego_delay=0;
ex.exp.CoPs.timing.go_delay=0;
ex.exp.CoPs.ctl.advance_trial_with_space=true;
ex.exp.CoPs.pauseSchedule.afterTrial(1)=true;
end

function ex=runTrial(testCase,ex,eyeOn)
original=pwd; cd(testCase.TestData.folder);
cleanup=onCleanup(@() cd(original)); %#ok<NASGU>
evalc('ex=runTrialTaskCoPsx(ex,false,eyeOn,false);');
end

function verifyStartedWithoutPoints(testCase,ex)
trial=ex.Trials(1);
verifyTrue(testCase,trial.trialCompleted);
verifyTrue(testCase,isfinite(trial.times.stimOn));
verifyGreaterThanOrEqual(testCase,trial.times.stimOn-trial.times.startTrial, ...
    max(ex.fix.duration,500/ex.setup.inputSampleRate));
verifyLessThan(testCase,trial.times.stimOn-trial.times.startTrial,3);
verifyEqual(testCase,ex.j,2);
verifyEqual(testCase,ex.totalPoints,0);
verifyEqual(testCase,trial.pointsEarned,0);
verifyEqual(testCase,trial.rawPointsEvidence,0);
end

function writeMock(folder,name,lines)
fid=fopen(fullfile(folder,[name '.m']),'w');
cleanup=onCleanup(@() fclose(fid)); %#ok<NASGU>
fprintf(fid,'%s\n',lines);
end
