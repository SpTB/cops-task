# Anonymous break rankings

Build one reference CSV per task condition using approved past sessions with the
same scoring rules. Use a historical cohort separate from
the people who will see the rankings. The live reference has no participant IDs,
so it cannot identify a returning participant's old score.

In MATLAB, from the task repository:

```matlab
% One full path to an experimental session MAT per line in this private list.
approvedSessions = readlines("/path/to/approved-session-files.txt");
approvedSessions = strip(approvedSessions);
approvedSessions(approvedSessions == "") = [];
referenceFile = "/path/to/condition-a-v2.csv";
exportCoPsLeaderboardx(approvedSessions, referenceFile);

runEx('h', leaderboardFile=referenceFile)
```

The exporter uses the first qualifying completed session per participant from
the list. It records a cumulative average of earned points for every eligible
trial count. Completed zero-point trials count, and practice, unpaid, and
incomplete trials are excluded. The CSV contains `trialCount` and
`pointsPerTrial`. Rebuild older break-number CSVs from the original session
files. Keep the private source list and reference CSV in lab storage outside
the repository.

Use the same versioned CSV across sessions in a cohort. The task loads it once
before starting and includes the score-only reference in the session data for
reproducibility. At each scheduled points-feedback pause, the leaderboard
compares participants at the same eligible trial count, regardless of when
their breaks occurred. It shows the current participant's cumulative average
and rank, up to three anonymous top scores including the current score if it
places, and the mean of the historical scores at that count. Ties use the
displayed precision. The saved trial records the comparison shown. When
there are no historical scores at that count, or when `leaderboardFile` is
omitted, the task shows the usual break feedback.
