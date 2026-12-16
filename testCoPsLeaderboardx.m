function tests = testCoPsLeaderboardx
tests = functiontests(localfunctions);
end

function testExportKeepsOnlyScoresAndDeduplicatesParticipants(testCase)
folder = string(tempname);
mkdir(folder);
cleanup = onCleanup(@() rmdir(folder,'s')); %#ok<NASGU>
files = fullfile(folder,["first.mat"; "repeat.mat"; "second.mat"]);
ex.finish = 5;
ex.setup = struct();
ex.Trials = repmat(struct('trialScored',true,'trialCompleted',true, ...
    'times',struct('reward',[])),1,5);
ex.Header.subjectID = 'P001';
ex.Trials(2).times.reward = 1:4;
ex.Trials(3).pointsCountTowardTotal = false;
ex.Trials(3).times.reward = 1:100;
ex.Trials(4).times.reward = 1:3;
save(files(1),'ex');
ex.Header.subjectID = 'p001';
ex.Trials(2).times.reward = 1:100;
save(files(2),'ex');
ex.Header.subjectID = 'P002';
ex.Trials(2).times.reward = 1:2;
ex.Trials(4).trialCompleted = false;
save(files(3),'ex');
csv = fullfile(folder,'cohort-v1.csv');
exportCoPsLeaderboardx(files,csv);
reference = loadCoPsLeaderboardx(csv);
verifyEqual(testCase,reference.referenceName,'cohort-v1.csv');
verifyEqual(testCase,reference.scores.Properties.VariableNames,{'trialCount','pointsPerTrial'});
verifyEqual(testCase,reference.scores{:,:},[1 0; 1 0; 2 1; 2 2; 3 2/3; 3 7/3; 4 7/4], ...
    'AbsTol',1e-12);
end
