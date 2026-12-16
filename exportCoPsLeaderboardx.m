function scores = exportCoPsLeaderboardx(sessionFiles,outputFile)
% Build a score-only CSV for one task condition from approved historical sessions.
% If a participant has multiple qualifying sessions, use the first in sessionFiles.
arguments
    sessionFiles (:,1) string
    outputFile (1,1) string
end
if isfile(outputFile)
    error('CoPs:LeaderboardExport','Choose a new filename for this reference version.');
end
scores = table('Size',[0 2],'VariableTypes',{'double','double'}, ...
    'VariableNames',{'trialCount','pointsPerTrial'});
includedSubjects = strings(0,1);
for file = sessionFiles.'
    data = load(file,'ex');
    if ~isfield(data,'ex') || ~isfield(data.ex,'Trials') || ~isfield(data.ex,'finish') || ...
            ~isfield(data.ex,'setup') || ...
            ~isfield(data.ex,'Header') || ~isfield(data.ex.Header,'subjectID')
        error('CoPs:LeaderboardExport','Session lacks the recorded ID, trials, or setup: %s',file);
    end
    ex = data.ex;
    subject = lower(strtrim(string(ex.Header.subjectID)));
    if ismissing(subject) || strlength(subject) == 0
        error('CoPs:LeaderboardExport','Session has an empty participant ID: %s',file);
    end
    if ismember(subject,includedSubjects) || numel(ex.Trials) ~= ex.finish || ...
            (isfield(ex.setup,'testMode') && ex.setup.testMode) || ...
            (isfield(ex,'SessionEnd') && ex.SessionEnd.endedEarly) || ...
            (isfield(ex,'lastError') && ~isempty(ex.lastError)) || isCoPsMovieRecordingx(ex)
        continue
    end
    [~,points,eligible] = getCoPsEarnedPointsx(ex.Trials);
    trialCount = (1:nnz(eligible)).';
    if ~isempty(trialCount)
        averages = cumsum(points(eligible).') ./ trialCount;
        scores = [scores; table(trialCount,averages, ...
            'VariableNames',scores.Properties.VariableNames)]; %#ok<AGROW>
        includedSubjects(end+1,1) = subject; %#ok<AGROW>
    end
end
if isempty(scores)
    error('CoPs:LeaderboardExport','No qualifying historical scores were found.');
end
% Sort each trial count independently to remove the session-file order.
scores = sortrows(scores,{'trialCount','pointsPerTrial'});
writetable(scores,outputFile,'FileType','text','Delimiter',',');
end
