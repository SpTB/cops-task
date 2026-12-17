function ex = showCoPsTrialFeedbackx(ex, backgroundColor)
% Show a scheduled trial pause or the final participant acknowledgement.
if isCoPsMovieRecordingx(ex), return; end
ctl = ex.exp.CoPs.ctl;
rew = ex.exp.CoPs.rew;
isPractice = isPracticeLocal(ex.Trials(ex.j));
isTraining = isfield(ex.Trials,'isInstructionTraining') && ...
    isequal(ex.Trials(ex.j).isInstructionTraining,true);
repeatsRemaining = 0;
if isPractice && isfield(ex.setup,'practiceRepeatsRemaining')
    repeatsRemaining = ex.setup.practiceRepeatsRemaining;
end
allowRepeat = isPractice && ~isTraining && ex.j >= 2 && repeatsRemaining > 0;
ex.Trials(ex.j).practiceRepeatRequested = false;
isFinalTrial = ex.j == ex.finish && ~isPractice;
pausesEnabled = ~isfield(ctl, 'advance_trial_with_space') || ctl.advance_trial_with_space;
pauseScheduled = ~isFinalTrial && (isPractice || (pausesEnabled && ...
    ex.exp.CoPs.pauseSchedule.afterTrial(ex.j)));
ex.Trials(ex.j).pointsFeedbackOn = NaN;
ex.Trials(ex.j).pointsFeedbackOff = NaN;
ex.Trials(ex.j).trialAdvanceWaitOn = NaN;
ex.Trials(ex.j).trialAdvanceWaitOff = NaN;
ex.Trials(ex.j).betweenTrialPauseScheduled = pauseScheduled;
ex.Trials(ex.j).betweenTrialBackgroundGray = backgroundColor;
ex.Trials(ex.j).endScreenOn = NaN;
ex.Trials(ex.j).endScreenOff = NaN;
ex.Trials(ex.j).endScreenAcknowledged = false;
if ex.quit ~= 0 || (~pauseScheduled && ~isFinalTrial)
    return
end
if isFinalTrial
    ex.Payout = calculateCoPsPayoutx(ex.Trials(1:ex.j),ex.exp.CoPs.pay);
    ex = showCoPsOutrox(ex,backgroundColor,false,ex.j);
    return
end

showPoints = isPractice || (rew.points_feedback_on && ex.Trials(ex.j).trialScored);
textSize = double(rew.points_feedback_text_size);
if ~isscalar(textSize) || ~isfinite(textSize) || textSize <= 0
    textSize = 48;
end
textSize = round(textSize);
decimals = double(rew.points_feedback_decimals);
if ~isscalar(decimals) || ~isfinite(decimals) || decimals < 0
    decimals = 1;
end
decimals = min(6, round(decimals));
numberFormat = ['%.' num2str(decimals) 'f'];
if showPoints
    % Only accepted threshold crossings earn displayed points. Fractional
    % evidence resets each trial and must not add up to an unearned point.
    [totalPoints,earnedPoints,countsForSession] = getCoPsEarnedPointsx(ex.Trials(1:ex.j));
    trialPoints = earnedPoints(end);
end
if isPractice
    feedbackText = sprintf(['Practice trial: ' numberFormat ' points\n\n' ...
        'Practice points do not count toward your winnings.\n\nPress SPACE to continue'],trialPoints);
    if isTraining
        train = struct();
        if isfield(ex.exp.CoPs,'train'), train = ex.exp.CoPs.train; end
        train = resolveCoPsTrainx(train);
        feedbackText = sprintf(['Training trial %d of %d: ' numberFormat ' points\n\n' ...
            'Training points do not count toward your winnings.\n\nPress SPACE to continue'], ...
            ex.Trials(ex.j).instructionTrainingNumber,train.nreps,trialPoints);
    end
    if allowRepeat
        feedbackText = sprintf('%s\nor\nPress ENTER for more practice (%d remaining).', ...
            feedbackText,repeatsRemaining);
    end
elseif showPoints
    previousBreak = find(ex.exp.CoPs.pauseSchedule.afterTrial(1:ex.j-1),1,'last');
    if isempty(previousBreak), previousBreak = 0; end
    blockTrials = (previousBreak+1):ex.j;
    blockTrials = blockTrials(countsForSession(blockTrials));
    blockAverage = 0;
    if ~isempty(blockTrials), blockAverage = mean(earnedPoints(blockTrials)); end
    averageDecimals = max(2,decimals);
    averageFormat = ['%.' num2str(averageDecimals) 'f'];
    feedbackText = sprintf(['Block average: ' averageFormat ' points per trial\nTotal: ' numberFormat ...
        ' points'], blockAverage, totalPoints);
    if isfield(ex.setup,'leaderboard')
        trialCount = nnz(countsForSession);
        reference = ex.setup.leaderboard.scores;
        peerScores = reference.pointsPerTrial(reference.trialCount == trialCount);
        if ~isempty(peerScores)
            average = totalPoints / trialCount;
            rank = 1 + nnz(round(peerScores,averageDecimals) > round(average,averageDecimals));
            fieldSize = numel(peerScores) + 1;
            rankedScores = sort([peerScores; average],'descend');
            topScores = rankedScores(1:min(3,fieldSize));
            topText = strjoin(arrayfun(@(score) sprintf(averageFormat,score), ...
                topScores,'UniformOutput',false),', ');
            historicalAverage = mean(peerScores);
            feedbackText = sprintf(['%s\n\nLeaderboard through %d trials\n' ...
                'Your session average: %s points per trial\n' ...
                'Your rank: %d of %d\nTop scores: %s\n' ...
                'Participant average: %s points per trial'],feedbackText,trialCount, ...
                sprintf(averageFormat,average),rank,fieldSize,topText, ...
                sprintf(averageFormat,historicalAverage));
            ex.Trials(ex.j).leaderboard = struct('trialCount',trialCount,'rank',rank, ...
                'fieldSize',fieldSize,'pointsPerTrial',average,'topScores',topScores, ...
                'historicalAverage',historicalAverage);
            if isfield(ex.setup,'screenRect') && ~isempty(ex.setup.screenRect)
                windowSize = ex.setup.screenRect(3:4) - ex.setup.screenRect(1:2);
                textSize = max(1,floor(min([textSize windowSize(1)/32 windowSize(2)/18])));
            end
        end
    end
    feedbackText = sprintf('%s\n\nPress SPACE to continue',feedbackText);
else
    feedbackText = 'Press SPACE to start the next trial';
end

setup = ex.setup;
window = setup.window;
oldTextSize = Screen('TextSize', window);
Screen('TextSize', window, textSize);
Screen('FillRect', window, backgroundColor);
drawFeedbackTextLocal(window,feedbackText,ex.idx.white,textSize);
drawCoPsIdleSyncx(ex);
refreshCoPsPreviewWindowx(setup);
feedbackOn = Screen('Flip', window);
Screen('TextSize', window, oldTextSize);

allowCalibration = isfield(setup,'inputMode') && ismember(setup.inputMode,{'eyelink','eye'});
[quitRequested,questionRequests,recalibrate,repeatPractice] = waitCoPsSpacex(setup, ...
    @() redrawLocal(ex,backgroundColor,feedbackText,textSize,oldTextSize), ...
    @() notifyCoPsQuestionx(ex),allowCalibration,false,allowRepeat);
ex.Trials(ex.j).practiceRepeatRequested = repeatPractice;
ex.Trials(ex.j).pauseQuestionRequests = questionRequests;
ex.Trials(ex.j).pauseCalibrationRequested = recalibrate;
if recalibrate
    ex = requestCoPsRecalibrationx(ex,ex.j+1,'trialFeedback');
end

Screen('FillRect', window, backgroundColor);
drawCoPsIdleSyncx(ex);
refreshCoPsPreviewWindowx(setup);
feedbackOff = Screen('Flip', window);
ex.Trials(ex.j).trialAdvanceWaitOn = feedbackOn;
ex.Trials(ex.j).trialAdvanceWaitOff = feedbackOff;
if showPoints
    ex.Trials(ex.j).pointsFeedbackOn = feedbackOn;
    ex.Trials(ex.j).pointsFeedbackOff = feedbackOff;
end
if quitRequested
    ex.quit = 4;
end
end

function tf = isPracticeLocal(trial)
tf = isfield(trial,'isInstructionTutorial') && ~isempty(trial.isInstructionTutorial) && trial.isInstructionTutorial;
end

function redrawLocal(ex,backgroundColor,feedbackText,textSize,oldTextSize)
window = ex.setup.window;
Screen('FillRect',window,backgroundColor);
Screen('TextSize',window,textSize);
drawFeedbackTextLocal(window,feedbackText,ex.idx.white,textSize);
drawCoPsIdleSyncx(ex);
Screen('TextSize',window,oldTextSize);
Screen('Flip',window);
end

function drawFeedbackTextLocal(window,text,white,textSize)
if contains(text,'Top scores: ')
    % DrawFormattedText2 supports inline styles and restores the font state.
    % Emphasize the rank and top scores together as one centered section.
    markup = sprintf('<b><size=%d>$1<size><b>', ...
        max(1,round(textSize*1.2)));
    styledText = regexprep(text,'(Your rank: [^\n]+\nTop scores: [^\n]+)',markup);
    DrawFormattedText2(styledText,'win',window,'sx','center','sy','center', ...
        'xalign','center','yalign','center','xlayout','center', ...
        'baseColor',white,'vSpacing',1.25,'resetStyle',true);
else
    DrawFormattedText(window,text,'center','center',white,[],[],[],1.5);
end
end
