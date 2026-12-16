function ex = previewCoPsTrialFeedbackx(points, options)
% Preview the real between-trial feedback screen using sample earned points.
%   previewCoPsTrialFeedbackx
%   previewCoPsTrialFeedbackx([10 12 15])
%   previewCoPsTrialFeedbackx([10 12 15], leaderboardFile="")
% SPACE or F4 closes the preview. No trials run and no session files are saved.
arguments
    points (1,:) double {mustBeNonnegative, mustBeInteger, mustBeFinite} = [10 12 15]
    options.leaderboardFile (1,1) string = fullfile(fileparts(mfilename('fullpath')), 'leaderboard-v2.csv')
end
if isempty(points)
    error('CoPs:PreviewPoints', 'Supply at least one trial score.');
end

ex = setDefaultsCoPs(struct());
ex.j = numel(points);
% Leave an unplayed trial after the sample block so this is a pause screen,
% rather than the final payout screen.
ex.finish = ex.j + 1;
ex.quit = 0;
ex.exp.CoPs.ctl.advance_trial_with_space = true;
ex.exp.CoPs.rew.points_feedback_on = true;
ex.exp.CoPs.pauseSchedule.afterTrial = false(1, ex.finish);
ex.exp.CoPs.pauseSchedule.afterTrial(ex.j) = true;
ex.setup = struct('inputMode', 'mouse', 'guiWindow', true, ...
    'panelFitterOn', true, 'recording', false);
if strlength(options.leaderboardFile) > 0
    ex.setup.leaderboard = loadCoPsLeaderboardx(options.leaderboardFile);
end
trial = struct('trialScored', true, 'trialCompleted', true, ...
    'times', struct('reward', []));
ex.Trials = repmat(trial, 1, ex.finish);
for k = 1:ex.j
    ex.Trials(k).times.reward = 1:points(k);
end
ex.Trials(end).trialCompleted = false;
ex.idx = struct('white', 255, 'black', 0);
ex.synch.PSz = 60;

% Fit the full display canvas into a desktop window, as mouse_mini does.
% Timing checks are unnecessary for a static preview; restore the preference.
oldSync = Screen('Preference', 'SkipSyncTests', 1);
syncCleanup = onCleanup(@() Screen('Preference', 'SkipSyncTests', oldSync));
screens = Screen('Screens');
ex.setup.screenNum = max(screens);
displayRect = Screen('Rect', ex.setup.screenNum);
canvasSize = displayRect(3:4) - displayRect(1:2);
windowSize = min([1280 720], floor(canvasSize .* 0.8));
openRect = CenterRect([0 0 windowSize], displayRect);
PsychImaging('PrepareConfiguration');
PsychImaging('AddTask', 'General', 'UsePanelFitter', canvasSize, 'Aspect');
[window, ~] = PsychImaging('OpenWindow', ex.setup.screenNum, 128, openRect, ...
    [], [], [], [], [], kPsychGUIWindow);
windowCleanup = onCleanup(@() Screen('Close', window));
ex.setup.window = window;
ex.setup.screenRect = Screen('Rect', window);
fprintf('Feedback preview: sample scores only. Press SPACE or F4 to close.\n');
ex = showCoPsTrialFeedbackx(ex, 128);
end
