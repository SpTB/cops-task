function [clock, weight, intervalSecs, info] = weightCoPsRewardEvidencex(clock, nowSecs, active, valid, referenceHz, maxIntervalSecs)
% Convert elapsed eligible time into reward-evidence sample weights.
%
% Call once for EVERY processed input poll, including inactive/invalid polls.
% Initialize clock=struct(). The first poll, and the first poll after an
% inactive/invalid interval, have zero weight. Subsequent eligible intervals
% use weight=intervalSecs*referenceHz. No missing samples are invented.
%
% nowSecs uses one monotonic software clock throughout a trial. ADC/tracker
% timestamps are not suitable because buffered hardware samples are not the
% same as scoring updates. Defaults: referenceHz=240, maxIntervalSecs=Inf.
% A finite maximum explicitly discards excess time after a stalled loop.

if nargin < 1 || isempty(clock), clock = struct(); end
if nargin < 5 || isempty(referenceHz), referenceHz = 240; end
if nargin < 6 || isempty(maxIntervalSecs), maxIntervalSecs = Inf; end
if ~isstruct(clock) || ~isscalar(clock)
    error('weightCoPsRewardEvidencex:InvalidClock', 'clock must be a scalar struct.');
end
if ~isnumeric(nowSecs) || ~isscalar(nowSecs) || ~isreal(nowSecs) || ...
        ~isfinite(nowSecs) || nowSecs < 0
    error('weightCoPsRewardEvidencex:InvalidTime', 'nowSecs must be finite and nonnegative.');
end
if ~isnumeric(referenceHz) || ~isscalar(referenceHz) || ~isreal(referenceHz) || ...
        ~isfinite(referenceHz) || referenceHz <= 0
    error('weightCoPsRewardEvidencex:InvalidReferenceHz', 'referenceHz must be finite and positive.');
end
if ~isnumeric(maxIntervalSecs) || ~isscalar(maxIntervalSecs) || ...
        ~isreal(maxIntervalSecs) || isnan(maxIntervalSecs) || maxIntervalSecs <= 0
    error('weightCoPsRewardEvidencex:InvalidMaximumInterval', ...
        'maxIntervalSecs must be positive or Inf.');
end
if ~isscalar(active) || ~isscalar(valid) || ...
        ~ismember(active, [false true]) || ~ismember(valid, [false true])
    error('weightCoPsRewardEvidencex:InvalidEligibility', 'active and valid must be logical scalars.');
end

eligible = logical(active) && logical(valid);
elapsedSecs = 0;
if isfield(clock, 'lastTimeSecs')
    if nowSecs < clock.lastTimeSecs
        error('weightCoPsRewardEvidencex:NonMonotonicTime', ...
            'Input update times must not move backwards.');
    end
    if eligible && clock.previousEligible
        elapsedSecs = double(nowSecs) - clock.lastTimeSecs;
    end
end
clock.lastTimeSecs = double(nowSecs);
clock.previousEligible = eligible;
intervalSecs = min(elapsedSecs, double(maxIntervalSecs));
weight = intervalSecs * double(referenceHz);
info = struct('elapsedSecs', elapsedSecs, 'droppedSecs', elapsedSecs - intervalSecs);
end
