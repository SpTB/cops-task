function leaderboard = loadCoPsLeaderboardx(file)
% Load the score-only reference once, before the task starts.
if ~isfile(file)
    error('CoPs:LeaderboardFile','Leaderboard reference does not exist: %s',file);
end
scores = readtable(file,'FileType','text','Delimiter',',');
if isequal(scores.Properties.VariableNames,{'breakNumber','pointsPerTrial'})
    error('CoPs:LeaderboardFile', ...
        'This CSV ranks by break number. Rebuild it from the session MAT files with exportCoPsLeaderboardx.');
end
if ~isequal(scores.Properties.VariableNames,{'trialCount','pointsPerTrial'}) || ...
        isempty(scores) || ~isnumeric(scores.trialCount) || ~isnumeric(scores.pointsPerTrial) || ...
        any(~isfinite(scores.trialCount) | scores.trialCount < 1 | mod(scores.trialCount,1) ~= 0) || ...
        any(~isfinite(scores.pointsPerTrial) | scores.pointsPerTrial < 0)
    error('CoPs:LeaderboardFile', ...
        'Expected a nonempty CSV of positive integer trialCount and nonnegative pointsPerTrial.');
end
[~,name,extension] = fileparts(file);
leaderboard = struct('referenceName',[char(name) char(extension)],'scores',scores);
end
