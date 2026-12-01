function tests = testCoPsInstructionsx
tests = functiontests(localfunctions);
end

function setupOnce(testCase)
folder = tempname; mkdir(folder);
testCase.TestData.folder = folder;
testCase.TestData.originalPath = path;
writeMock(folder,'Screen',[
    "function varargout = Screen(command,varargin)"
    "global COPS_INSTRUCTIONS_TEST"
    "s = COPS_INSTRUCTIONS_TEST;"
    "s.calls{end+1} = [{command} varargin];"
    "switch lower(command)"
    "case 'textsize'"
    "    varargout = {s.size}; if numel(varargin)>1, s.size = varargin{2}; end"
    "case 'textstyle'"
    "    varargout = {s.style}; if numel(varargin)>1, s.style = varargin{2}; end"
    "case 'fillrect', s.draws = {};"
    "case 'rect', varargout = {[0 0 960 540]};"
    "case 'drawtexture', s.draws = {};"
    "case 'screens', varargout = {s.screens};"
    "case 'preference', varargout = {0};"
    "case 'openwindow'"
    "    if s.popupFailure, error('InstructionsTest:Popup','Simulated unavailable display.'); end"
    "    varargout = {88};"
    "case 'framerect'"
    "case 'close', s.closedAt(end+1) = s.polls;"
    "case 'flip'"
    "    s.flips{end+1} = s.draws; varargout = {100+numel(s.flips)};"
    "otherwise, error('InstructionsTest:Screen','Unexpected Screen command.');"
    "end"
    "COPS_INSTRUCTIONS_TEST = s;"
    "end"]);
writeMock(folder,'DrawFormattedText',[
    "function [nx,ny,bounds] = DrawFormattedText(window,message,x,y,color,wrap,varargin)"
    "global COPS_INSTRUCTIONS_TEST"
    "s = COPS_INSTRUCTIONS_TEST;"
    "if ischar(y), y=100; end"
    "if isempty(wrap), wrap = 10000; end"
    "lines = regexp(message,'\n','split'); n = 0; width = 0;"
    "for k=1:numel(lines), n=n+max(1,ceil(numel(lines{k})/wrap)); width=max(width,min(wrap,numel(lines{k}))*s.size*0.5); end"
    "nx=0; ny=y+n*s.size*1.25; bounds=[0 y width ny];"
    "s.draws{end+1} = struct('text',message,'style',s.style,'size',s.size,'bounds',bounds);"
    "COPS_INSTRUCTIONS_TEST = s;"
    "end"]);
writeMock(folder,'readCoPsKeyboardx',[
    "function [keys,space,timestamp,question] = readCoPsKeyboardx(setup)"
    "global COPS_INSTRUCTIONS_TEST"
    "COPS_INSTRUCTIONS_TEST.polls = COPS_INSTRUCTIONS_TEST.polls+1;"
    "i=COPS_INSTRUCTIONS_TEST.polls; assert(i<=numel(COPS_INSTRUCTIONS_TEST.spaces),'Key sequence exhausted.');"
    "keys=false(1,256); keys(4)=ismember(i,COPS_INSTRUCTIONS_TEST.quitAt);"
    "keys(6)=ismember(i,COPS_INSTRUCTIONS_TEST.calibrationAt);"
    "space=COPS_INSTRUCTIONS_TEST.spaces(i);"
    "timestamp=200+i/100; question=ismember(i,COPS_INSTRUCTIONS_TEST.questionAt);"
    "end"]);
writeMock(folder,'KbName',["function key=KbName(name)";"if strcmp(name,'F4'), key=4; elseif strcmp(name,'F6'), key=6; else, key=[]; end";"end"]);
writeMock(folder,'kPsychGUIWindow',["function flag=kPsychGUIWindow";"flag=32;";"end"]);
writeMock(folder,'IsWin',["function value=IsWin";"global COPS_INSTRUCTIONS_TEST";"value=COPS_INSTRUCTIONS_TEST.isWindows;";"end"]);
writeMock(folder,'WaitSecs',["function WaitSecs(varargin)";"end"]);
writeMock(folder,'refreshCoPsPreviewWindowx',[
    "function changed=refreshCoPsPreviewWindowx(setup)"
    "global COPS_INSTRUCTIONS_TEST"
    "COPS_INSTRUCTIONS_TEST.refreshes=COPS_INSTRUCTIONS_TEST.refreshes+1;"
    "changed=ismember(COPS_INSTRUCTIONS_TEST.refreshes,COPS_INSTRUCTIONS_TEST.resizeAt);"
    "end"]);
writeMock(folder,'GetMouse',[
    "function [x,y,b,focus]=GetMouse(varargin)"
    "global COPS_INSTRUCTIONS_TEST"
    "s=COPS_INSTRUCTIONS_TEST;"
    "x=s.mouseXY(1); y=s.mouseXY(2); b=ismember(s.polls,s.mouseDownAt); focus=s.focus;"
    "end"]);
writeMock(folder,'GetSecs',["function t=GetSecs";"global COPS_INSTRUCTIONS_TEST";"t=200+COPS_INSTRUCTIONS_TEST.polls/100;";"end"]);
writeMock(folder,'msgbox',[
    "function handle=msgbox(message,varargin)"
    "global COPS_INSTRUCTIONS_TEST"
    "COPS_INSTRUCTIONS_TEST.popups{end+1}=message; handle=[];"
    "end"]);
for name = {'runEx','runTrialTaskCoPsx','runCoPsInstructionPracticex', ...
        'initDisplayx','getDefaultSettingsx','Datapixx','Eyelink', ...
        'initCoPsKeyboardsx','inputdlg','resolveCoPsStimulusDirs'}
    writeMock(folder,name{1},[
        "function varargout=" + name{1} + "(varargin)"
        "error('InstructionsTest:ForbiddenCall','Instruction preview must not initialize hardware, trials, or stimuli.');"
        "end"]);
end
addpath(fileparts(mfilename('fullpath')),'-begin'); addpath(folder,'-begin');
end

function teardownOnce(testCase)
path(testCase.TestData.originalPath);
clear Screen DrawFormattedText readCoPsKeyboardx KbName WaitSecs refreshCoPsPreviewWindowx GetMouse GetSecs msgbox notifyCoPsQuestionx kPsychGUIWindow IsWin
clear runEx runTrialTaskCoPsx runCoPsInstructionPracticex initDisplayx getDefaultSettingsx Datapixx Eyelink initCoPsKeyboardsx inputdlg resolveCoPsStimulusDirs
folder=testCase.TestData.folder;
assert(strcmp(fileparts(folder),fileparts(tempname)));
rmdir(folder,'s');
clear global COPS_INSTRUCTIONS_TEST
end

function setup(~)
resetMock();
end

function testCopyUsesConfiguredBonusAndNoBoldMarkup(testCase)
[body,prompt]=formatCoPsInstructionTextx(struct('max_bonus_dollar',25));
verifySubstring(testCase,body,'up to $25 for this session.');
verifySubstring(testCase,body,'switch between them freely');
verifySubstring(testCase,body,'earn a point and hear a beep');
verifyFalse(testCase,contains(body,'landscape'));
verifyFalse(testCase,contains(body,'**'));
verifyEqual(testCase,prompt,'Press the SPACE BAR to begin.');
body=formatCoPsInstructionTextx(struct('max_bonus_dollar',12.5));
verifySubstring(testCase,body,'up to $12.50 for this session.');
verifyError(testCase,@() formatCoPsInstructionTextx(struct('max_bonus_dollar',-1)), ...
    'MATLAB:expectedNonnegative');
end

function testDisabledInstructionsDoNotTouchDisplay(testCase)
global COPS_INSTRUCTIONS_TEST
ex=fixture(); ex.exp.CoPs.instrOn=false;
verifyEqual(testCase,showCoPsInstructionsx(ex),ex);
verifyEmpty(testCase,COPS_INSTRUCTIONS_TEST.calls);
end

function testOnlySpaceSentenceIsBoldAndStylesAreRestored(testCase)
global COPS_INSTRUCTIONS_TEST
ex=showInstructions(testCase,fixture());
draws=COPS_INSTRUCTIONS_TEST.flips{1};
verifyNumElements(testCase,draws,2);
verifyEqual(testCase,[draws{1}.style draws{2}.style],[0 1]);
verifyEqual(testCase,draws{2}.text,'Press the SPACE BAR to begin.');
verifySubstring(testCase,draws{1}.text,'up to $25 for this session.');
verifyEqual(testCase,ex.Instructions.max_bonus_dollar,25);
verifyEqual(testCase,ex.Instructions.pay_mode,'fixed');
verifyEqual(testCase,ex.Instructions.configured_max_bonus_dollar,25);
verifyEmpty(testCase,ex.Instructions.hourly_max_bonus_dollar);
verifyEqual(testCase,ex.Instructions.planned_paid_trials,3);
verifyEqual(testCase,COPS_INSTRUCTIONS_TEST.style,7);
verifyEqual(testCase,COPS_INSTRUCTIONS_TEST.size,42);
verifyTrue(testCase,ex.Instructions.acknowledged);
verifyEqual(testCase,[ex.Instructions.on ex.Instructions.off],[101 102]);
end

function testFixedWelcomeCapIgnoresTrialCountForBothVersions(testCase)
global COPS_INSTRUCTIONS_TEST
for version={'short','long'}
    for n=[0 3 90 360]
        resetMock();
        ex=fixture(); ex.exp.nreps=n;
        ex.exp.CoPs.instr.version=version{1};
        ex=showInstructions(testCase,ex);
        verifySubstring(testCase,COPS_INSTRUCTIONS_TEST.flips{1}{1}.text,'up to $25 for this session.');
        verifyEqual(testCase,ex.Instructions.max_bonus_dollar,25);
        verifyEqual(testCase,ex.Instructions.pay_mode,'fixed');
        verifyEqual(testCase,ex.Instructions.configured_max_bonus_dollar,25);
        verifyEmpty(testCase,ex.Instructions.hourly_max_bonus_dollar);
        verifyEqual(testCase,ex.Instructions.planned_paid_trials,n);
    end
end
end

function testWelcomeScalesSessionCapAndExcludesBothPracticeTrials(testCase)
global COPS_INSTRUCTIONS_TEST
for n=[0 90 180 360]
    resetMock();
    ex=fixture(); ex.exp.nreps=n; % instruction flow adds two unpaid practices
    ex.exp.CoPs.pay.mode='per_hour';
    ex=showInstructions(testCase,ex);
    verifyEqual(testCase,ex.Instructions.max_bonus_dollar,25*n/180);
    verifyEqual(testCase,ex.Instructions.pay_mode,'per_hour');
    verifyEqual(testCase,ex.Instructions.configured_max_bonus_dollar,25);
    verifyEqual(testCase,ex.Instructions.hourly_max_bonus_dollar,25);
    verifyEqual(testCase,ex.Instructions.planned_paid_trials,n);
    if n==90
        verifySubstring(testCase,COPS_INSTRUCTIONS_TEST.flips{1}{1}.text,'$12.50 for this session');
    end
end
end

function testFormatterUsesExplicitSessionLength(testCase)
[body,~,cap]=formatCoPsInstructionTextx(struct('mode','per_hour'),'welcome',struct(),90);
verifySubstring(testCase,body,'up to $12.50 for this session.');
verifyEqual(testCase,cap.maxBonusDollars,12.5);
end

function testHeldSpaceAndResizeRequireFreshAcknowledgement(testCase)
global COPS_INSTRUCTIONS_TEST
COPS_INSTRUCTIONS_TEST.spaces=[true true false true false];
COPS_INSTRUCTIONS_TEST.resizeAt=2;
ex=showInstructions(testCase,fixture());
verifyTrue(testCase,ex.Instructions.acknowledged);
verifyEqual(testCase,COPS_INSTRUCTIONS_TEST.polls,5);
verifyEqual(testCase,numel(COPS_INSTRUCTIONS_TEST.flips),3);
end

function testOperatorCanAbortInstructions(testCase)
global COPS_INSTRUCTIONS_TEST
COPS_INSTRUCTIONS_TEST.spaces=[false false];
COPS_INSTRUCTIONS_TEST.quitAt=2;
ex=showInstructions(testCase,fixture());
verifyEqual(testCase,ex.quit,4);
verifyFalse(testCase,ex.Instructions.acknowledged);
verifyEqual(testCase,COPS_INSTRUCTIONS_TEST.style,7);
end

function testAllInstructionPagesAcceptSharedSpaceWithoutFocus(testCase)
global COPS_INSTRUCTIONS_TEST
for stage = {'welcome','dynamic','ready'}
    resetMock();
    COPS_INSTRUCTIONS_TEST.focus = false;
    ex = fixture();
    ex.setup.guiWindow = true;
    ex = showInstructions(testCase, ex, stage{1});
    verifyTrue(testCase, ex.Instructions.pages(end).acknowledged);
    verifyEqual(testCase, COPS_INSTRUCTIONS_TEST.polls, 3);
end
end

function testUnfocusedInstructionsAcceptQuestionThenSpace(testCase)
global COPS_INSTRUCTIONS_TEST
COPS_INSTRUCTIONS_TEST.focus = false;
COPS_INSTRUCTIONS_TEST.questionAt = [2 3]; % held Q produces one request
COPS_INSTRUCTIONS_TEST.spaces = [false false false false true false];
ex = fixture();
ex.setup.guiWindow = true;
ex = showInstructions(testCase, ex);
verifyTrue(testCase, ex.Instructions.acknowledged);
verifyNumElements(testCase, ex.Instructions.pages.questionRequests, 1);
verifyEqual(testCase, COPS_INSTRUCTIONS_TEST.polls, 6);
end

function testLayoutFitsCommonLogicalCanvasSizes(testCase)
global COPS_INSTRUCTIONS_TEST
for dims=[1920 1080;1280 720;1080 1080]'
    resetMock(); ex=fixture(); ex.setup.screenRect=[0 0 dims'];
    showInstructions(testCase,ex);
    draws=COPS_INSTRUCTIONS_TEST.flips{1};
    verifyGreaterThanOrEqual(testCase,draws{1}.bounds(2),0);
    verifyLessThanOrEqual(testCase,draws{2}.bounds(4),dims(2));
end
end

function testLegacyTutorialCountDoesNotChangeTaskOrInstructionPractice(testCase)
ex=planningFixture();
ex.exp.CoPs.tut.nreps=120;
ex.exp.CoPs.pre.nreps=2;
ex.exp.CoPs.pur.nreps=1;
ex.exp.CoPs.pur.priority=true;
info=getCoPsTrialBlockInfox(ex);
verifyEqual(testCase,info.tutN,0);
verifyEmpty(testCase,info.tutorialIdx);
verifyEqual(testCase,info.pursuitIdx,1);
verifyEqual(testCase,info.preIdx,2:3);
verifyEqual(testCase,info.mainIdx,4:6);
verifyEqual(testCase,getCoPsTotalRepsx(ex),6);

ex.setup.instructionPractice=true;
info=getCoPsTrialBlockInfox(ex);
verifyEqual(testCase,info.instructionIdx,1:2);
verifyEqual(testCase,getCoPsTotalRepsx(ex),2);
ex.exp.CoPs.instr.version='long';
ex.exp.CoPs.train.nreps=2;
ex.setup.instructionPracticeCount=5;
info=getCoPsTrialBlockInfox(ex);
verifyEqual(testCase,info.instructionIdx,1:5);
verifyEqual(testCase,getCoPsTotalRepsx(ex),5);
verifyEmpty(testCase,info.tutorialIdx);
end

function testInstructionPracticeUsesSeparatePlan(testCase)
ex=planningFixture();
info=getCoPsTrialBlockInfox(ex);
verifyEmpty(testCase,info.instructionIdx);
verifyEqual(testCase,info.mainIdx,1:3);
verifyEqual(testCase,getCoPsTotalRepsx(ex),3);
ex.setup.instructionPractice=true;
info=getCoPsTrialBlockInfox(ex);
verifyEqual(testCase,info.instructionIdx,[1 2]);
verifyEmpty(testCase,info.mainIdx);
verifyEqual(testCase,getCoPsTotalRepsx(ex),2);
ex=prepareCoPsTrialParamSchedules(ex);
s=ex.exp.CoPs.trialParamSchedules;
verifyEqual(testCase,[s.background_noise_lvl(1) s.target_num(1) s.target_visibility(1) s.coherence(1)],[-1 2 1 1]);
verifyEqual(testCase,[s.background_noise_lvl(2) s.target_num(2) s.target_visibility(2) s.coherence(2)],[1 2 1 1]);
ex.setup.instructionPractice=false;
verifyEqual(testCase,getCoPsTotalRepsx(ex),3);
end

function testPracticeOverridesAreLocalAndFlat(testCase)
ex=planningFixture();
ctl=ex.exp.CoPs.ctl; graph=ex.exp.CoPs.graph; rew=ex.exp.CoPs.rew;
[a,b,c]=configureCoPsPracticeTrialx(ctl,graph,rew,128);
verifyEqual(testCase,[a.target_num a.gauss_scalar a.coherence],[2 1 1]);
verifyEqual(testCase,a.reward_type,'mult');
verifyFalse(testCase,a.independent_accumulation);
verifyEqual(testCase,[b.background_noise_lvl b.nullBackgroundGray b.target_visibility],[-1 128 1]);
verifyFalse(testCase,c.show_gauss_center_marker);
verifyFalse(testCase,c.show_gauss_center_marker_overlay);
verifyEqual(testCase,ex.exp.CoPs.ctl,ctl);
verifyEqual(testCase,ex.exp.CoPs.graph,graph);
verifyEqual(testCase,ex.exp.CoPs.rew,rew);
end

function testPracticePointsNeverEnterSavedSessionTotal(testCase)
ex=struct('j',1,'totalPoints',0,'Trials',struct('isInstructionTutorial',true));
ex=finalizeCoPsPointsx(ex,[2 3],2,true,true);
verifyEqual(testCase,ex.Trials(1).pointsEarned,2.5);
verifyEqual(testCase,ex.totalPoints,0);
verifyFalse(testCase,ex.Trials(1).pointsCountTowardTotal);
ex.j=2; ex.Trials(2).isInstructionTutorial=true;
ex=finalizeCoPsPointsx(ex,[3 4],2,true,true);
verifyEqual(testCase,ex.totalPoints,0);
verifyFalse(testCase,ex.Trials(2).pointsCountTowardTotal);
ex.j=3; ex.Trials(3).isInstructionTutorial=false;
ex=finalizeCoPsPointsx(ex,[3 4],2,true,true);
verifyEqual(testCase,ex.totalPoints,3.5);
verifyTrue(testCase,ex.Trials(3).pointsCountTowardTotal);
end

function testPracticeDoesNotShiftRegularPauseCadence(testCase)
ex=planningFixture(); ex.exp.nreps=11; ex.finish=13;
ex.exp.CoPs.ctl.between_trial_pause_mean=5;
ex.exp.CoPs.ctl.between_trial_pause_range=0;
ex=prepareCoPsPauseSchedulex(ex);
verifyEqual(testCase,find(ex.exp.CoPs.pauseSchedule.afterTrial),[5 10]);
end

function testSecondPracticeUsesConfiguredVisibilityAndDynamicNoise(testCase)
ex=planningFixture();
ex.setup.instructionPractice=true;
ex.exp.CoPs.graph.background_noise_lvl=[-1 0 5 1];
ex.exp.CoPs.instr.targetVisibility=0.35;
ex=prepareCoPsTrialParamSchedules(ex);
s=ex.exp.CoPs.trialParamSchedules;
verifyEqual(testCase,s.background_noise_lvl(1:2),[-1 5]);
verifyEqual(testCase,s.target_visibility(1:2),[1 0.35]);
[ctl,graph,rew]=configureCoPsPracticeTrialx(ex.exp.CoPs.ctl, ...
    ex.exp.CoPs.graph,ex.exp.CoPs.rew,128,2,ex.exp.CoPs.instr);
verifyEqual(testCase,[graph.background_noise_lvl graph.target_visibility ctl.target_num ctl.gauss_scalar],[5 0.35 2 1]);
verifyFalse(testCase,isfield(graph,'nullBackgroundGray'));
verifyFalse(testCase,rew.show_gauss_center_marker);
end

function testDynamicPracticeFallsBackWhenMainHasOnlyNullBackground(testCase)
ex=planningFixture();
ex.setup.instructionPractice=true;
ex.exp.CoPs.graph.background_noise_lvl=-1;
ex.exp.CoPs.graph.nullBackgroundGray=128;
ex=prepareCoPsTrialParamSchedules(ex);
verifyEqual(testCase,ex.exp.CoPs.trialParamSchedules.background_noise_lvl(2),1);
[~,graph]=configureCoPsPracticeTrialx(ex.exp.CoPs.ctl,ex.exp.CoPs.graph,ex.exp.CoPs.rew,128,2,ex.exp.CoPs.instr);
verifyEqual(testCase,graph.background_noise_lvl,1);
verifyFalse(testCase,isfield(graph,'nullBackgroundGray'));
end

function testReadyCopyUsesPauseSettingsAndHeadStillReminder(testCase)
ctl=struct('between_trial_pause_mean',5,'between_trial_pause_range',1);
[body,prompt]=formatCoPsInstructionTextx(struct(),'ready',ctl);
verifySubstring(testCase,body,'average of 5 trials');
verifySubstring(testCase,body,'range from 4 to 6');
verifySubstring(testCase,body,'Breaks are self-paced');
verifyFalse(testCase,contains(lower(body),'press q'));
verifySubstring(testCase,body,'keep your head still throughout the task');
verifyEqual(testCase,prompt,'Press the SPACE BAR to start the main task.');
ctl.between_trial_pause_range=0;
body=formatCoPsInstructionTextx(struct(),'ready',ctl);
verifySubstring(testCase,body,'break every 5 trials');
verifyFalse(testCase,contains(body,'range from'));
ctl.between_trial_pause_mean=1;
body=formatCoPsInstructionTextx(struct(),'ready',ctl);
verifySubstring(testCase,body,'break after every trial');
verifyFalse(testCase,contains(body,'automatically'));
ctl.advance_trial_with_space=false;
body=formatCoPsInstructionTextx(struct(),'ready',ctl);
verifySubstring(testCase,body,'Trials will start automatically');
verifyFalse(testCase,contains(body,'self-paced'));
end

function testRepeatRequestDefersReadyPage(testCase)
ex=fixture();
ex.Instructions.Trials=repmat(struct('practiceRepeatRequested',false),1,3);
ex.Instructions.Trials(end).practiceRepeatRequested=true;
[actual,shown]=advanceInstructions(testCase,ex);
verifyFalse(testCase,shown);
verifyEqual(testCase,actual,ex);
end

function testThreePagesAppearInOrderAroundBothPracticeTrials(testCase)
global COPS_INSTRUCTIONS_TEST
COPS_INSTRUCTIONS_TEST.spaces=repmat([false true false],1,3);
ex=fixture(); ex.j=1;
ex=showInstructions(testCase,ex);
ex.Instructions.Trials=struct('instructionTrialNumber',1);
[ex,shown]=advanceInstructions(testCase,ex);
verifyTrue(testCase,shown);
verifyEqual(testCase,{ex.Instructions.pages.stage},{'welcome','dynamic'});
verifySubstring(testCase,ex.Instructions.pages(2).body,'changing, noisy background');
ex.Instructions.Trials(2).instructionTrialNumber=2;
[ex,shown]=advanceInstructions(testCase,ex);
verifyTrue(testCase,shown);
verifyEqual(testCase,{ex.Instructions.pages.stage},{'welcome','dynamic','ready'});
verifyTrue(testCase,all([ex.Instructions.pages.acknowledged]));
verifyEqual(testCase,[ex.Instructions.pages.on],[101 103 105]);
verifyEqual(testCase,[ex.Instructions.pages.off],[102 104 106]);
verifySubstring(testCase,ex.Instructions.body,'Welcome!');
for k=[1 3 5]
    draws=COPS_INSTRUCTIONS_TEST.flips{k};
    verifyEqual(testCase,[draws{1}.style draws{2}.style],[0 1]);
end
[same,shown]=advanceInstructions(testCase,ex);
verifyFalse(testCase,shown);
verifyEqual(testCase,same,ex);
ex.j=4;
[same,shown]=advanceInstructions(testCase,ex);
verifyFalse(testCase,shown);
verifyEqual(testCase,same,ex);
verifyEqual(testCase,COPS_INSTRUCTIONS_TEST.polls,9);
end

function testAbortOnSecondPagePreventsReadyPage(testCase)
global COPS_INSTRUCTIONS_TEST
COPS_INSTRUCTIONS_TEST.spaces=[false false];
COPS_INSTRUCTIONS_TEST.quitAt=2;
ex=showInstructions(testCase,fixture(),'dynamic');
verifyEqual(testCase,ex.quit,4);
verifyFalse(testCase,ex.Instructions.pages(end).acknowledged);
ex.j=3;
[same,shown]=advanceInstructions(testCase,ex);
verifyFalse(testCase,shown);
verifyEqual(testCase,same,ex);
end

function testReadyQuestionOpensSeparateExperimenterWindowOncePerPress(testCase)
global COPS_INSTRUCTIONS_TEST
COPS_INSTRUCTIONS_TEST.spaces=[false false false false true false];
COPS_INSTRUCTIONS_TEST.questionAt=[2 3];
ex=fixture();
ex.setup.overlayIsSeparate=true; ex.setup.overlayWindow=99; ex.setup.overlay=98;
ex.setup.screenNum=1; ex.setup.overlayScreen=0;
COPS_INSTRUCTIONS_TEST.screens=[0 1];
ex=showInstructions(testCase,ex,'ready');
verifyNumElements(testCase,ex.Instructions.pages.questionRequests,1);
verifyEqual(testCase,ex.Instructions.pages.questionRequests.target,'experimenterPopup');
verifyTrue(testCase,ex.Instructions.pages.acknowledged);
verifyEmpty(testCase,COPS_INSTRUCTIONS_TEST.popups);
opens=COPS_INSTRUCTIONS_TEST.calls(cellfun(@(c) strcmp(c{1},'OpenWindow'),COPS_INSTRUCTIONS_TEST.calls));
verifyNumElements(testCase,opens,1);
verifyEqual(testCase,opens{1}{2},0); % experimenter screen
verifyEqual(testCase,opens{1}{4},[130 80 830 460]); % centered GUI window
closed=cellfun(@(c) strcmp(c{1},'Close') && isequal(c{2},88),COPS_INSTRUCTIONS_TEST.calls);
verifyEqual(testCase,nnz(closed),1);
overlayDraws=cellfun(@(c) ismember(c{1},{'FillRect','DrawTexture'}) && isequal(c{2},99),COPS_INSTRUCTIONS_TEST.calls);
verifyFalse(testCase,any(overlayDraws));
end

function testQuestionUsesDesktopPopupInSharedPreviewAndDoesNotStartTask(testCase)
global COPS_INSTRUCTIONS_TEST
COPS_INSTRUCTIONS_TEST.spaces=[false true true false true false];
COPS_INSTRUCTIONS_TEST.questionAt=2;
ex=showInstructions(testCase,fixture(),'ready');
verifyEqual(testCase,COPS_INSTRUCTIONS_TEST.polls,6);
verifyNumElements(testCase,COPS_INSTRUCTIONS_TEST.popups,1);
verifySubstring(testCase,COPS_INSTRUCTIONS_TEST.popups{1},'Please come over to the participant');
verifyEqual(testCase,ex.Instructions.pages.questionRequests.target,'experimenterDesktop');
verifyTrue(testCase,ex.Instructions.pages.acknowledged);
end

function testAnotherQuestionClosesOldWindowBeforeOpeningNewOne(testCase)
global COPS_INSTRUCTIONS_TEST
COPS_INSTRUCTIONS_TEST.spaces=[false false false false false true false];
COPS_INSTRUCTIONS_TEST.questionAt=[2 4];
COPS_INSTRUCTIONS_TEST.screens=[0 1];
ex=fixture(); ex.setup.screenNum=1;
ex=showInstructions(testCase,ex,'ready');
verifyNumElements(testCase,ex.Instructions.pages.questionRequests,2);
opens=find(cellfun(@(c) strcmp(c{1},'OpenWindow'),COPS_INSTRUCTIONS_TEST.calls));
closes=find(cellfun(@(c) strcmp(c{1},'Close'),COPS_INSTRUCTIONS_TEST.calls));
verifyNumElements(testCase,opens,2);
verifyNumElements(testCase,closes,2);
verifyLessThan(testCase,opens(1),closes(1));
verifyLessThan(testCase,closes(1),opens(2));
verifyLessThan(testCase,opens(2),closes(2));
end

function testPopupCloseButtonDismissesOnlyAlertBeforeSpace(testCase)
global COPS_INSTRUCTIONS_TEST
COPS_INSTRUCTIONS_TEST.screens=[0 1];
COPS_INSTRUCTIONS_TEST.questionAt=2;
COPS_INSTRUCTIONS_TEST.mouseXY=[670 25]; % inside the popup's X button
COPS_INSTRUCTIONS_TEST.mouseDownAt=3;
COPS_INSTRUCTIONS_TEST.spaces=[false false false false true false];
ex=fixture(); ex.setup.screenNum=1;
ex=showInstructions(testCase,ex,'ready');
verifyEqual(testCase,COPS_INSTRUCTIONS_TEST.closedAt,3);
verifyEqual(testCase,COPS_INSTRUCTIONS_TEST.polls,6); % still waits for SPACE
verifyEqual(testCase,ex.quit,0);
verifyTrue(testCase,ex.Instructions.pages.acknowledged);
verifyNumElements(testCase,ex.Instructions.pages.questionRequests,1);
frames=COPS_INSTRUCTIONS_TEST.calls(cellfun(@(c) strcmp(c{1},'FrameRect'),COPS_INSTRUCTIONS_TEST.calls));
verifyEqual(testCase,frames{1}{4},[654 10 690 46]);
end

function testClickOutsidePopupCloseButtonDoesNotDismiss(testCase)
global COPS_INSTRUCTIONS_TEST
COPS_INSTRUCTIONS_TEST.screens=[0 1];
COPS_INSTRUCTIONS_TEST.questionAt=2;
COPS_INSTRUCTIONS_TEST.mouseXY=[350 190]; % message body, not X
COPS_INSTRUCTIONS_TEST.mouseDownAt=3;
COPS_INSTRUCTIONS_TEST.spaces=[false false false false true false];
ex=fixture(); ex.setup.screenNum=1;
ex=showInstructions(testCase,ex);
verifyEqual(testCase,COPS_INSTRUCTIONS_TEST.closedAt,6); % normal cleanup
verifyTrue(testCase,ex.Instructions.acknowledged);
end

function testMouseHeldAtPopupOpenRequiresFreshClick(testCase)
global COPS_INSTRUCTIONS_TEST
COPS_INSTRUCTIONS_TEST.screens=[0 1];
COPS_INSTRUCTIONS_TEST.questionAt=2;
COPS_INSTRUCTIONS_TEST.mouseXY=[670 25];
COPS_INSTRUCTIONS_TEST.mouseDownAt=[2 3 5];
COPS_INSTRUCTIONS_TEST.spaces=[false false false false false false true false];
ex=fixture(); ex.setup.screenNum=1;
ex=showInstructions(testCase,ex);
verifyEqual(testCase,COPS_INSTRUCTIONS_TEST.closedAt,5);
verifyEqual(testCase,COPS_INSTRUCTIONS_TEST.polls,8);
verifyTrue(testCase,ex.Instructions.acknowledged);
end

function testQuestionKeyWorksOnOtherInstructionPages(testCase)
global COPS_INSTRUCTIONS_TEST
for stage={'welcome','dynamic'}
    resetMock(); COPS_INSTRUCTIONS_TEST.questionAt=2;
    COPS_INSTRUCTIONS_TEST.spaces=[false false false true false];
    ex=showInstructions(testCase,fixture(),stage{1});
    verifyNumElements(testCase,ex.Instructions.pages.questionRequests,1);
    verifyNumElements(testCase,COPS_INSTRUCTIONS_TEST.popups,1);
end
end

function testInstructionF6QueuesCalibrationForUpcomingTrial(testCase)
global COPS_INSTRUCTIONS_TEST
COPS_INSTRUCTIONS_TEST.spaces=false(1,4);
COPS_INSTRUCTIONS_TEST.calibrationAt=[2 3];
ex=fixture(); ex.j=3; ex.setup.inputMode='eyelink';
ex=showInstructions(testCase,ex,'ready');
verifyTrue(testCase,ex.Instructions.pages.acknowledged);
verifyEqual(testCase,ex.Recalibration.pending.nextTrial,3);
verifyEqual(testCase,ex.Recalibration.pending.source,'instructions:ready');
verifyEqual(testCase,COPS_INSTRUCTIONS_TEST.polls,4); % release before tracker UI
end

function testQuestionPopupWorksWithoutOverlay(testCase)
global COPS_INSTRUCTIONS_TEST
COPS_INSTRUCTIONS_TEST.spaces=[false false false true false];
COPS_INSTRUCTIONS_TEST.questionAt=2;
COPS_INSTRUCTIONS_TEST.screens=[0 1 2];
ex=fixture(); ex.setup.screenNum=2; ex.setup.overlayScreen=1;
ex=showInstructions(testCase,ex,'dynamic');
opens=COPS_INSTRUCTIONS_TEST.calls(cellfun(@(c) strcmp(c{1},'OpenWindow'),COPS_INSTRUCTIONS_TEST.calls));
verifyNumElements(testCase,opens,1);
verifyEqual(testCase,opens{1}{2},1); % explicit experimenter screen, overlay off
verifyEqual(testCase,ex.Instructions.pages.questionRequests.target,'experimenterPopup');
end

function testWindowsVirtualDesktopIsNotMistakenForAnotherMonitor(testCase)
global COPS_INSTRUCTIONS_TEST
for screens={[0 1],[0 1 2]}
    resetMock();
    COPS_INSTRUCTIONS_TEST.isWindows=true;
    COPS_INSTRUCTIONS_TEST.spaces=[false false false true false];
    COPS_INSTRUCTIONS_TEST.questionAt=2;
    COPS_INSTRUCTIONS_TEST.screens=screens{1};
    ex=fixture(); ex.setup.screenNum=1;
    ex=showInstructions(testCase,ex,'ready');
    if numel(screens{1})==2
        verifyEqual(testCase,ex.Instructions.pages.questionRequests.target,'experimenterDesktop');
        verifyNumElements(testCase,COPS_INSTRUCTIONS_TEST.popups,1);
    else
        opens=COPS_INSTRUCTIONS_TEST.calls(cellfun(@(c) strcmp(c{1},'OpenWindow'),COPS_INSTRUCTIONS_TEST.calls));
        verifyNumElements(testCase,opens,1);
        verifyEqual(testCase,opens{1}{2},2);
    end
end
end

function testDedicatedPopupFailureRestoresPreferencesAndFallsBack(testCase)
global COPS_INSTRUCTIONS_TEST
COPS_INSTRUCTIONS_TEST.spaces=[false false false true false];
COPS_INSTRUCTIONS_TEST.questionAt=2;
COPS_INSTRUCTIONS_TEST.screens=[0 1];
COPS_INSTRUCTIONS_TEST.popupFailure=true;
ex=fixture(); ex.setup.screenNum=1;
warningState=warning('off','notifyCoPsQuestionx:Display');
cleanup=onCleanup(@() warning(warningState)); %#ok<NASGU>
ex=showInstructions(testCase,ex,'ready');
verifyTrue(testCase,ex.Instructions.pages.acknowledged);
verifyEqual(testCase,ex.Instructions.pages.questionRequests.target,'experimenterDesktop');
verifyNumElements(testCase,COPS_INSTRUCTIONS_TEST.popups,1);
for preference={'ConserveVRAM','SkipSyncTests'}
    calls=COPS_INSTRUCTIONS_TEST.calls(cellfun(@(c) ...
        strcmp(c{1},'Preference') && strcmp(c{2},preference{1}),COPS_INSTRUCTIONS_TEST.calls));
    verifyEqual(testCase,calls{end}{3},0);
end
end

function ex=showInstructions(testCase,ex,stage)
if nargin < 3, stage='welcome'; end
original=pwd; cd(testCase.TestData.folder);
cleanup=onCleanup(@() cd(original)); %#ok<NASGU>
clear Screen DrawFormattedText readCoPsKeyboardx KbName WaitSecs refreshCoPsPreviewWindowx GetMouse
ex=showCoPsInstructionsx(ex,stage);
end

function [ex,shown]=advanceInstructions(testCase,ex)
original=pwd; cd(testCase.TestData.folder);
cleanup=onCleanup(@() cd(original)); %#ok<NASGU>
clear Screen DrawFormattedText readCoPsKeyboardx KbName WaitSecs refreshCoPsPreviewWindowx GetMouse
[ex,shown]=advanceCoPsInstructionFlowx(ex);
end

function testLongCopySplitsTrackingAndSwitchingAndExplainsTraining(testCase)
[body,prompt]=formatCoPsInstructionTextx(struct('mode','per_hour'),'welcome',struct(),90,'long');
verifySubstring(testCase,body,'practice trial with one target');
verifySubstring(testCase,body,'$12.50 for this session');
verifySubstring(testCase,body,'earn a point and hear a beep');
verifyFalse(testCase,contains(body,'switch'));
verifyEqual(testCase,prompt,'Press the SPACE BAR to begin.');
body=formatCoPsInstructionTextx(struct(),'targets',struct(),90,'long');
verifySubstring(testCase,body,'In most trials, there will be two targets');
verifySubstring(testCase,body,'switch between them at any point, as often as you like');
[body,prompt]=formatCoPsInstructionTextx(struct(),'training',struct(),90,'long');
verifySubstring(testCase,body,'10 training trials with two targets and a changing background');
verifySubstring(testCase,body,'Training points do not count');
verifyEqual(testCase,prompt,'Press the SPACE BAR to begin training.');
end

function testLongFlowWaitsForAllTrainingBeforeReady(testCase)
global COPS_INSTRUCTIONS_TEST
for repeats=[0 3]
    resetMock();
    COPS_INSTRUCTIONS_TEST.spaces=repmat([false true false],1,5);
    ex=fixture(); ex.exp.CoPs.instr.version='long';
    ex=showInstructions(testCase,ex);
    for k=1:3+repeats+10
        ex.Instructions.Trials(k).practiceRepeatRequested=k>=3 && k<3+repeats;
        if k==3+repeats, ex.Instructions.trainingStartTrial=k+1; end
        [ex,shown]=advanceInstructions(testCase,ex);
        verifyEqual(testCase,shown,ismember(k,[1 2 3+repeats 13+repeats]));
    end
    verifyEqual(testCase,ex.Instructions.version,'long');
    verifyEqual(testCase,{ex.Instructions.pages.stage},{'welcome','targets','dynamic','training','ready'});
    verifyTrue(testCase,all([ex.Instructions.pages.acknowledged]));
end
end

function testLongSchedulesAndOverridesMatchAllTutorialsAndTraining(testCase)
ex=planningFixture(); ex.exp.CoPs.instr.version='long';
ex.exp.CoPs.train.nreps=10; % explicit fixture count, independent of task defaults
ex.exp.CoPs.instr.targetVisibility=0.35;
ex.exp.CoPs.graph.background_noise_lvl=[-1 0 5 1];
ex.setup.instructionPractice=true;
ex.setup.instructionPracticeCount=16;
ex=prepareCoPsTrialParamSchedules(ex);
s=ex.exp.CoPs.trialParamSchedules;
verifyEqual(testCase,getCoPsTotalRepsx(ex),16);
verifyEqual(testCase,s.background_noise_lvl,[-1 -1 repmat(5,1,14)]);
verifyEqual(testCase,s.target_num,[1 repmat(2,1,15)]);
verifyEqual(testCase,s.coherence,ones(1,16));
verifyEqual(testCase,s.target_visibility,[1 1 repmat(0.35,1,14)]);
for k=1:3
    [ctl,graph,rew]=configureCoPsPracticeTrialx(ex.exp.CoPs.ctl,ex.exp.CoPs.graph, ...
        ex.exp.CoPs.rew,128,k,ex.exp.CoPs.instr);
    verifyEqual(testCase,[ctl.target_num graph.background_noise_lvl graph.target_visibility], ...
        [s.target_num(k) s.background_noise_lvl(k) s.target_visibility(k)]);
    verifyEqual(testCase,[ctl.gauss_scalar ctl.coherence],[1 1]);
    verifyFalse(testCase,rew.show_gauss_center_marker);
end
end

function testLongPagesFitSmallCanvasAndAcceptQuestions(testCase)
global COPS_INSTRUCTIONS_TEST
for stage={'welcome','targets','dynamic','training','ready'}
    resetMock(); COPS_INSTRUCTIONS_TEST.questionAt=2;
    COPS_INSTRUCTIONS_TEST.spaces=[false false false true false];
    ex=fixture(); ex.exp.CoPs.instr.version='long';
    ex.setup.screenRect=[0 0 960 540];
    ex=showInstructions(testCase,ex,stage{1});
    draws=COPS_INSTRUCTIONS_TEST.flips{1};
    verifyGreaterThanOrEqual(testCase,draws{1}.bounds(2),0);
    verifyLessThanOrEqual(testCase,draws{2}.bounds(4),540);
    verifyTrue(testCase,ex.Instructions.pages(end).acknowledged);
    verifyNumElements(testCase,ex.Instructions.pages(end).questionRequests,1);
end
end

function testRunInstrDefaultsToAllLongTextOnLocalScreen(testCase)
global COPS_INSTRUCTIONS_TEST
COPS_INSTRUCTIONS_TEST.screens=[0 1];
COPS_INSTRUCTIONS_TEST.spaces=repmat([false true false],1,5);
before=dir(testCase.TestData.folder);
ex=previewInstructions(testCase);
verifyEqual(testCase,ex.Instructions.version,'long');
verifyEqual(testCase,{ex.Instructions.pages.stage},{'welcome','targets','dynamic','training','ready'});
verifyTrue(testCase,all([ex.Instructions.pages.acknowledged]));
verifyEqual(testCase,ex.setup.screenNum,0);
verifyEqual(testCase,ex.setup.inputMode,'none');
verifyEqual(testCase,ex.setup.eyeTracker,'none');
verifyEmpty(testCase,ex.Trials);
verifyFalse(testCase,isfield(ex.Instructions,'Trials'));
verifyFalse(testCase,isfield(ex,'eyeCal'));
verifyEqual(testCase,ex.Instructions.max_bonus_dollar,ex.exp.CoPs.pay.max_bonus_dollar);
verifyEqual(testCase,{dir(testCase.TestData.folder).name},{before.name});
opens=COPS_INSTRUCTIONS_TEST.calls(cellfun(@(c) strcmp(c{1},'OpenWindow'),COPS_INSTRUCTIONS_TEST.calls));
verifyNumElements(testCase,opens,1);
verifyEqual(testCase,opens{1}{2},0);
verifyEqual(testCase,opens{1}{4},[96 54 864 486]);
verifyEqual(testCase,opens{1}{end},32); % normal GUI window
verifyEqual(testCase,COPS_INSTRUCTIONS_TEST.closedAt,15);
verifyFalse(testCase,any(cellfun(@(c) strcmp(c{1},'CloseAll'),COPS_INSTRUCTIONS_TEST.calls)));
preferences=COPS_INSTRUCTIONS_TEST.calls(cellfun(@(c) strcmp(c{1},'Preference'),COPS_INSTRUCTIONS_TEST.calls));
verifyEqual(testCase,preferences(end-1:end),{{'Preference','SkipSyncTests',0},{'Preference','ConserveVRAM',0}});
end

function testRunInstrAcceptsBothVersionsAndUsesWindowsLocalMonitor(testCase)
global COPS_INSTRUCTIONS_TEST
for version={'short','long'}
    resetMock(); COPS_INSTRUCTIONS_TEST.screens=[0 1 2];
    COPS_INSTRUCTIONS_TEST.isWindows=true;
    COPS_INSTRUCTIONS_TEST.spaces=repmat([false true false],1,5);
    ex=previewInstructions(testCase,version{1});
    verifyEqual(testCase,ex.Instructions.version,version{1});
    verifyEqual(testCase,ex.setup.screenNum,1);
    if strcmp(version{1},'short'), count=3; else, count=5; end
    verifyNumElements(testCase,ex.Instructions.pages,count);
    if count==3
        verifyEqual(testCase,{ex.Instructions.pages.stage},{'welcome','dynamic','ready'});
    end
end
end

function testRunInstrF4StopsBeforeNextPageAndClosesPreview(testCase)
global COPS_INSTRUCTIONS_TEST
COPS_INSTRUCTIONS_TEST.screens=0;
COPS_INSTRUCTIONS_TEST.spaces=false(1,2);
COPS_INSTRUCTIONS_TEST.quitAt=2;
ex=previewInstructions(testCase);
verifyEqual(testCase,ex.quit,4);
verifyNumElements(testCase,ex.Instructions.pages,1);
verifyFalse(testCase,ex.Instructions.pages.acknowledged);
verifyEqual(testCase,COPS_INSTRUCTIONS_TEST.closedAt,2);
end

function testRunInstrIgnoresQuestionAndCalibrationShortcuts(testCase)
global COPS_INSTRUCTIONS_TEST
COPS_INSTRUCTIONS_TEST.screens=[0 1];
COPS_INSTRUCTIONS_TEST.questionAt=2;
COPS_INSTRUCTIONS_TEST.calibrationAt=3;
COPS_INSTRUCTIONS_TEST.spaces=[false false false true false repmat([false true false],1,4)];
ex=previewInstructions(testCase);
verifyTrue(testCase,all([ex.Instructions.pages.acknowledged]));
verifyEmpty(testCase,COPS_INSTRUCTIONS_TEST.popups);
verifyFalse(testCase,isfield(ex,'Recalibration'));
verifyEmpty(testCase,[ex.Instructions.pages.questionRequests]);
opens=COPS_INSTRUCTIONS_TEST.calls(cellfun(@(c) strcmp(c{1},'OpenWindow'),COPS_INSTRUCTIONS_TEST.calls));
verifyNumElements(testCase,opens,1);
end

function testRunInstrRestoresPreferencesAfterOpenFailure(testCase)
global COPS_INSTRUCTIONS_TEST
COPS_INSTRUCTIONS_TEST.screens=0;
COPS_INSTRUCTIONS_TEST.popupFailure=true;
verifyError(testCase,@() previewInstructions(testCase),'InstructionsTest:Popup');
preferences=COPS_INSTRUCTIONS_TEST.calls(cellfun(@(c) strcmp(c{1},'Preference'),COPS_INSTRUCTIONS_TEST.calls));
verifyEqual(testCase,preferences(end-1:end),{{'Preference','SkipSyncTests',0},{'Preference','ConserveVRAM',0}});
end

function testTrainDefaultsAndArraySchedulesAreIndependentOfTutorials(testCase)
ex=planningFixture();
verifyEqual(testCase,ex.exp.CoPs.train,struct('nreps',5,'visibility',1,'background_noise_lvl',1));
verifyEqual(testCase,resolveCoPsTrainx(),struct('nreps',10,'visibility',1,'background_noise_lvl',1));
ex.exp.CoPs.instr.version='long';
ex.exp.CoPs.train=struct('nreps',8,'visibility',[0.5 1 1 0.5], ...
    'background_noise_lvl',[-1 0 5 5]);
ex.setup.instructionPractice=true;
ex.setup.instructionTrainingStart=6;
ex.setup.instructionPracticeCount=13;
ex=prepareCoPsTrialParamSchedules(ex);
s=ex.exp.CoPs.trialParamSchedules;
verifyEqual(testCase,s.coherence(1:5),ones(1,5));
verifyEqual(testCase,s.background_noise_lvl(1:2),[-1 -1]);
verifyEqual(testCase,s.background_noise_lvl(3:5),ones(1,3));
verifyEqual(testCase,sort(s.coherence(6:13)),[0.5*ones(1,4) ones(1,4)]);
verifyEqual(testCase,sort(s.background_noise_lvl(6:13)),[-1 -1 0 0 5 5 5 5]);
verifyEqual(testCase,s.target_num(6:13),2*ones(1,8));
for background=[-1 0 5]
    train=struct('visibility',0.5,'background_noise_lvl',background);
    [ctl,graph]=configureCoPsPracticeTrialx(ex.exp.CoPs.ctl,ex.exp.CoPs.graph, ...
        ex.exp.CoPs.rew,128,3,ex.exp.CoPs.instr,train);
    verifyEqual(testCase,ctl.coherence,0.5);
    verifyEqual(testCase,ctl.gauss_scalar,1);
    verifyEqual(testCase,graph.background_noise_lvl,background);
    verifyEqual(testCase,isfield(graph,'nullBackgroundGray'),background==-1);
end
end

function testCustomTrainingCountAndBackgroundReachTextAndReadyPage(testCase)
global COPS_INSTRUCTIONS_TEST
COPS_INSTRUCTIONS_TEST.spaces=repmat([false true false],1,5);
ex=fixture(); ex.exp.CoPs.instr.version='long';
ex.exp.CoPs.train=struct('nreps',2,'visibility',[0.5 1],'background_noise_lvl',0);
ex=showInstructions(testCase,ex);
for k=1:5
    ex.Instructions.Trials(k).practiceRepeatRequested=false;
    if k==3, ex.Instructions.trainingStartTrial=4; end
    [ex,shown]=advanceInstructions(testCase,ex);
    verifyEqual(testCase,shown,k~=4);
end
verifyEqual(testCase,{ex.Instructions.pages.stage},{'welcome','targets','dynamic','training','ready'});
verifySubstring(testCase,ex.Instructions.pages(4).body,'2 training trials');
verifySubstring(testCase,ex.Instructions.pages(4).body,'a static background');
verifyFalse(testCase,contains(ex.Instructions.pages(4).body,'coherence'));
end

function testZeroTrainingCountSkipsToReady(testCase)
global COPS_INSTRUCTIONS_TEST
COPS_INSTRUCTIONS_TEST.spaces=repmat([false true false],1,2);
ex=fixture(); ex.exp.CoPs.instr.version='long'; ex.exp.CoPs.train.nreps=0;
ex=showInstructions(testCase,ex);
ex.Instructions.Trials=repmat(struct('practiceRepeatRequested',false),1,3);
[ex,shown]=advanceInstructions(testCase,ex);
verifyTrue(testCase,shown);
verifyEqual(testCase,ex.Instructions.pages(end).stage,'ready');
end

function ex=previewInstructions(testCase,varargin)
original=pwd; cd(testCase.TestData.folder);
cleanup=onCleanup(@() cd(original)); %#ok<NASGU>
clear Screen DrawFormattedText readCoPsKeyboardx KbName WaitSecs refreshCoPsPreviewWindowx GetMouse
ex=runInstr(varargin{:});
end

function ex=fixture()
ex=struct('quit',0);
ex.exp.CoPs.instrOn=true; ex.exp.CoPs.pay=resolveCoPsPayx();
ex.exp.nreps=3;
ex.exp.CoPs.pre.nreps=0; ex.exp.CoPs.tut.nreps=0; ex.exp.CoPs.pur.nreps=0;
ex.setup=struct('window',7,'screenRect',[0 0 1920 1080],'guiWindow',false,'keyboards',struct('separate',false));
ex.idx=struct('bg_lum',128,'white',255,'black',0);
end

function ex=planningFixture()
evalc('ex=setDefaultsCoPs(struct());');
ex.exp.CoPs.instr.version='short';
ex.exp.CoPs.instrOn=true;
ex.exp.CoPs.pre.nreps=0; ex.exp.CoPs.tut.nreps=0; ex.exp.CoPs.pur.nreps=0;
ex.exp.nreps=3; ex.finish=3;
end

function resetMock()
global COPS_INSTRUCTIONS_TEST
COPS_INSTRUCTIONS_TEST=struct('calls',{{}},'draws',{{}},'flips',{{}}, ...
    'size',42,'style',7,'polls',0,'spaces',[false true false],'quitAt',[], ...
    'refreshes',0,'resizeAt',[],'questionAt',[],'popups',{{}},'calibrationAt',[],'screens',[], ...
    'isWindows',false,'popupFailure',false,'focus',true, ...
    'mouseXY',[0 0],'mouseDownAt',[],'closedAt',[]);
end

function writeMock(folder,name,lines)
fid=fopen(fullfile(folder,[name '.m']),'w');
cleanup=onCleanup(@() fclose(fid)); %#ok<NASGU>
fprintf(fid,'%s\n',lines);
end
