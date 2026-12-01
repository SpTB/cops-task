function tests = testCoPsPayoutx
tests=functiontests(localfunctions);
end

function testTaskMoneySettingsRoundTripAndBothDefaultsUseFixedMode(testCase)
evalc('ex=setDefaultsCoPs(struct());');
verifyEqual(testCase,ex.exp.CoPs.pay,resolveCoPsPayx(ex.exp.CoPs.pay));
verifyEqual(testCase,ex.exp.CoPs.pay.mode,'fixed');
fallback=resolveCoPsPayx();
verifyEqual(testCase,fallback.mode,'fixed');
verifyFalse(testCase,isfield(ex.exp.CoPs,'ins'));
end

function testMinimumMidpointMaximumAndCap(testCase)
for transform={'linear','logit'}
    pay=resolveCoPsPayx(struct('transform',transform{1}));
    for pair=[0 0;2 0;3 0;14 12.5;25 25;40 25]'
        p=calculateCoPsPayoutx(trialsWithPoints(repmat(pair(1),1,180)),pay);
        verifyEqual(testCase,p.bonusDollars,pair(2));
    end
end
end

function testPracticeAndExplicitlyUnpaidTrialsAreExcluded(testCase)
t=trialsWithPoints([200 200 14 14 100]);
t(1).isInstructionTutorial=true;
t(2).isInstructionTutorial=true;
t(5).pointsCountTowardTotal=false;
p=calculateCoPsPayoutx(t,resolveCoPsPayx());
verifyEqual(testCase,p.trialMask,[false false true true false]);
verifyEqual(testCase,[p.totalPoints p.nTrials p.averagePointsPerTrial p.bonusDollars],[28 2 14 12.5]);
verifyEqual(testCase,p.maxBonusDollars,25);
verifyEqual(testCase,p.equivalentHours,2/180);
end

function testZeroPointTrialsCountAndFractionalEvidenceDoesNot(testCase)
t=trialsWithPoints([0 20]);
t(1).pointsEarned=100.9; t(2).pointsEarned=200.9;
p=calculateCoPsPayoutx(t,resolveCoPsPayx());
verifyEqual(testCase,[p.totalPoints p.nTrials p.averagePointsPerTrial p.bonusDollars],[20 2 10 7.95]);
end

function testEmptyAndPracticeOnlyRunsEarnZero(testCase)
for mode={'fixed','per_hour'}
    pay=resolveCoPsPayx(struct('mode',mode{1}));
    p=calculateCoPsPayoutx(struct([]),pay);
    verifyEqual(testCase,[p.nTrials p.totalPoints p.bonusDollars],[0 0 0]);
    verifyEqual(testCase,p.equivalentHours,0);
    if strcmp(mode{1},'fixed')
        verifyEqual(testCase,p.maxBonusDollars,25);
        cap=getCoPsBonusCapx(0,pay);
        verifyEqual(testCase,cap.maxBonusDollars,25);
    else
        verifyEqual(testCase,p.maxBonusDollars,0);
    end
    t=trialsWithPoints(100); t.isInstructionTutorial=true;
    p=calculateCoPsPayoutx(t,pay);
    verifyEqual(testCase,[p.nTrials p.totalPoints p.bonusDollars],[0 0 0]);
end
end

function testBothCurvesAreMonotoneBoundedAndReachCapOnlyAtThreshold(testCase)
for transform={'linear','logit'}
    pay=resolveCoPsPayx(struct('transform',transform{1}));
    averages=0:0.5:30; bonuses=zeros(size(averages));
    for k=1:numel(averages)
        t=trialsWithPoints(repmat([floor(averages(k)) ceil(averages(k))],1,90));
        p=calculateCoPsPayoutx(t,pay);
        bonuses(k)=p.bonusDollars;
    end
    verifyGreaterThanOrEqual(testCase,diff(bonuses),zeros(1,numel(bonuses)-1));
    verifyEqual(testCase,bonuses(averages<=3),zeros(1,nnz(averages<=3)));
    verifyEqual(testCase,bonuses(averages>=25),25*ones(1,nnz(averages>=25)));
    verifyLessThan(testCase,bonuses(averages<25),25);
end
end

function testSigmoidHasTheRequestedSShape(testCase)
pay=resolveCoPsPayx(struct('transform','logit'));
low=calculateCoPsPayoutx(trialsWithPoints(repmat([8 9],1,90)),pay);
high=calculateCoPsPayoutx(trialsWithPoints(repmat([19 20],1,90)),pay);
verifyEqual(testCase,low.bonusDollars,1.75);
verifyEqual(testCase,high.bonusDollars,23.24);
verifyEqual(testCase,low.bonusDollarsUnrounded+high.bonusDollarsUnrounded,25,'AbsTol',1e-12);
end

function testNearMaximumCannotRoundUpToMaximumCash(testCase)
t=trialsWithPoints([24 25*ones(1,99)]); % average 24.99
for slope=[1e-12 10 1e6]
    pay=resolveCoPsPayx(struct('transform','logit','logitSlope',slope));
    p=calculateCoPsPayoutx(t,pay);
    verifyTrue(testCase,isfinite(p.bonusDollars));
    verifyLessThan(testCase,p.bonusDollars,p.maxBonusDollars);
end
end

function testCustomMoneySettingsAndValidation(testCase)
pay=resolveCoPsPayx(struct('minPointsPerTrial',2,'maxPointsPerTrial',10,'max_bonus_dollar',12.5));
p=calculateCoPsPayoutx(trialsWithPoints(repmat(6,1,180)),pay);
verifyEqual(testCase,p.bonusDollars,6.25);
verifyError(testCase,@() resolveCoPsPayx(struct('minPointsPerTrial',5,'maxPointsPerTrial',5)), ...
    'resolveCoPsPayx:InvalidThresholds');
verifyError(testCase,@() resolveCoPsPayx(struct('max_bonus_dollar',1.001)), ...
    'resolveCoPsPayx:InvalidCurrencyPrecision');
verifyError(testCase,@() resolveCoPsPayx(struct('trials_per_hour',0)), ...
    'MATLAB:expectedPositive');
verifyError(testCase,@() resolveCoPsPayx(struct('trials_per_hour',1.5)), ...
    'MATLAB:expectedInteger');
verifyError(testCase,@() getCoPsEarnedPointsx(struct('pointsEarned',10)), ...
    'getCoPsEarnedPointsx:MissingRewardEvents');
end

function testPerHourSessionLengthScalesBothCurves(testCase)
for transform={'linear','logit'}
    pay=resolveCoPsPayx(struct('transform',transform{1},'mode','per_hour'));
    for n=[1 90 180 360]
        maximum=calculateCoPsPayoutx(trialsWithPoints(repmat(25,1,n)),pay);
        midpoint=calculateCoPsPayoutx(trialsWithPoints(repmat(14,1,n)),pay);
        verifyEqual(testCase,maximum.maxBonusDollarsUnrounded,25*n/180,'AbsTol',1e-12);
        verifyEqual(testCase,maximum.bonusDollars,floor(2500*n/180)/100);
        verifyEqual(testCase,midpoint.bonusDollars,floor(1250*n/180)/100);
        verifyEqual(testCase,midpoint.bonusFraction,0.5,'AbsTol',1e-12);
    end
end
end

function testFixedCapDoesNotDependOnSessionLengthForEitherCurve(testCase)
for transform={'linear','logit'}
    pay=resolveCoPsPayx(struct('transform',transform{1},'mode','fixed'));
    for n=[1 90 180 360]
        maximum=calculateCoPsPayoutx(trialsWithPoints(repmat(25,1,n)),pay);
        midpoint=calculateCoPsPayoutx(trialsWithPoints(repmat(14,1,n)),pay);
        verifyEqual(testCase,maximum.maxBonusDollarsUnrounded,25);
        verifyEqual(testCase,maximum.maxBonusDollars,25);
        verifyEqual(testCase,maximum.bonusDollars,25);
        verifyEqual(testCase,midpoint.maxBonusDollars,25);
        verifyEqual(testCase,midpoint.bonusDollars,12.5);
        verifyEqual(testCase,midpoint.bonusFraction,0.5,'AbsTol',1e-12);
        verifyEqual(testCase,maximum.equivalentHours,n/180);
        verifyEqual(testCase,midpoint.equivalentHours,n/180);
    end
end
end

function testPaidTrialsDetermineCapIncludingZeroPointTrials(testCase)
pay=resolveCoPsPayx(struct('mode','per_hour'));
t=trialsWithPoints([200 0 25]);
t(1).isInstructionTutorial=true;
p=calculateCoPsPayoutx(t,pay);
verifyEqual(testCase,p.nTrials,2);
verifyEqual(testCase,p.maxBonusDollarsUnrounded,25*2/180,'AbsTol',1e-12);
verifyEqual(testCase,p.averagePointsPerTrial,12.5);
end

function testScaleBeforeRoundingCurrency(testCase)
pay=resolveCoPsPayx(struct('mode','per_hour'));
p=calculateCoPsPayoutx(trialsWithPoints([19 19 19]),pay);
% $25 * 3/180 * (19-3)/(25-3) = $0.30303..., floored once.
verifyEqual(testCase,p.bonusDollars,0.30);
verifyEqual(testCase,p.maxBonusDollars,0.41);
verifyEqual(testCase,p.maxBonusDollarsUnrounded,25*3/180,'AbsTol',1e-12);
p=calculateCoPsPayoutx(trialsWithPoints(repmat(25,1,120)),pay);
verifyEqual(testCase,p.bonusDollars,16.66);
verifyEqual(testCase,p.maxBonusCents,1666);
end

function testReferenceTrialCountIsConfigurable(testCase)
pay=resolveCoPsPayx(struct('max_bonus_dollar',30,'trials_per_hour',360,'mode','per_hour'));
p=calculateCoPsPayoutx(trialsWithPoints(repmat(25,1,180)),pay);
verifyEqual(testCase,p.bonusDollars,15);
verifyEqual(testCase,p.equivalentHours,0.5);
end

function testFixedReferenceTrialCountChangesOnlyInformationalHours(testCase)
pay=resolveCoPsPayx(struct('max_bonus_dollar',30,'trials_per_hour',360,'mode','fixed'));
p=calculateCoPsPayoutx(trialsWithPoints(repmat(25,1,180)),pay);
verifyEqual(testCase,p.bonusDollars,30);
verifyEqual(testCase,p.maxBonusDollars,30);
verifyEqual(testCase,p.equivalentHours,0.5);
end

function testPayoutModeValidationAndCaseNormalization(testCase)
inputs={'FiXeD','PeR_HoUr'};
expected={'fixed','per_hour'};
for k=1:numel(inputs)
    pay=resolveCoPsPayx(struct('mode',inputs{k}));
    verifyEqual(testCase,pay.mode,expected{k});
end
verifyError(testCase,@() resolveCoPsPayx(struct('mode','hourly')), ...
    'MATLAB:unrecognizedStringChoice');
end

function testInterruptedTrialDoesNotChangePayoutOrTrialCount(testCase)
t=trialsWithPoints([14 500]);
t(1).trialCompleted=true; t(2).trialCompleted=false;
p=calculateCoPsPayoutx(t,resolveCoPsPayx());
verifyEqual(testCase,p.trialMask,[true false]);
verifyEqual(testCase,p.trialPoints,[14 500]); % retain raw crossing counts for audit
verifyEqual(testCase,[p.nTrials p.totalPoints p.averagePointsPerTrial p.bonusDollars],[1 14 14 12.5]);
verifyEqual(testCase,p.maxBonusDollars,25);
completed=calculateCoPsPayoutx(t(1),resolveCoPsPayx());
verifyEqual(testCase,p.maxBonusDollars,completed.maxBonusDollars);
verifyEqual(testCase,p.bonusDollars,completed.bonusDollars);
end

function testInterruptedTrialWithoutRewardLogCanStillFinalize(testCase)
t=struct('trialCompleted',false);
p=calculateCoPsPayoutx(t,resolveCoPsPayx());
verifyEqual(testCase,[p.nTrials p.totalPoints p.bonusDollars],[0 0 0]);
verifyEqual(testCase,p.maxBonusDollars,25);
verifyFalse(testCase,p.trialMask);
end

function trials=trialsWithPoints(counts)
trials=repmat(struct('times',struct('reward',[]),'isInstructionTutorial',false, ...
    'pointsCountTowardTotal',true),1,numel(counts));
for k=1:numel(counts), trials(k).times.reward=1:counts(k); end
end
