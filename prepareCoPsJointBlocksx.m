function ex = prepareCoPsJointBlocksx(ex)
% Prepare random lengths and reward centers for the joint-block CoPs task.
% This must run after display geometry has been initialized.

if ~isfield(ex, 'exp') || ~isfield(ex.exp, 'CoPs') || ...
        ~isfield(ex.exp.CoPs, 'ctl')
    return
end

ctl = ex.exp.CoPs.ctl;
if ~localLogicalScalar(ctl, 'jointBlocks', false)
    return
end
ex.exp.CoPs.graph = resolveCoPsStimulusFieldx(ex.exp.CoPs.graph, ex.setup);
[rew, discreteCenters] = resolveCoPsGaussCenterOptionsx(ex.exp.CoPs.rew);

numBlocks = localPositiveInteger(ctl, 'numBlocks');
meanTrials = localPositiveInteger(ctl, 'blockMeanTrials');
transRange = localNonnegativeInteger(ctl, 'blockTransRange');
minCenterDistanceDeg = localNonnegativeScalar(ctl, 'rewPeakDistFromPrev');
if meanTrials - transRange < 1
    error('prepareCoPsJointBlocksx:BadBlockLengthRange', ...
        'ctl.blockMeanTrials - ctl.blockTransRange must be at least 1 trial.');
end

blockLengths = randi([meanTrials - transRange, meanTrials + transRange], 1, numBlocks);
blockEnds = cumsum(blockLengths);
blockStarts = [1, blockEnds(1:end-1) + 1];

blockCenters = nan(numBlocks, 2);
blockCenterIndices = nan(1, numBlocks);
[~, drawInfo] = drawRewPeak(0, ex);
degPerNorm = (drawInfo.gauss_dim - 1) / drawInfo.ppd;
for blockIdx = 1:numBlocks
    if strcmp(rew.gauss_center_mode, 'discrete')
        eligibleIndices = 1:size(discreteCenters, 1);
        if blockIdx > 1
            distancesDeg = sqrt(sum((discreteCenters - blockCenters(blockIdx - 1, :)).^2, 2)) * degPerNorm;
            eligibleIndices = eligibleIndices(eligibleIndices ~= blockCenterIndices(blockIdx - 1) & ...
                distancesDeg' >= minCenterDistanceDeg);
        end
        found = ~isempty(eligibleIndices);
        if found
            blockCenterIndices(blockIdx) = eligibleIndices(randi(numel(eligibleIndices)));
            blockCenters(blockIdx, :) = discreteCenters(blockCenterIndices(blockIdx), :);
        end
    else
        found = false;
        distanceRange = rew.gauss_center_continuous_range;
        for attempt = 1:10000
            candidate = drawRewPeak(distanceRange(1), distanceRange(2), ex);
            if blockIdx == 1 || ...
                    norm(candidate - blockCenters(blockIdx - 1, :)) * degPerNorm >= minCenterDistanceDeg
                blockCenters(blockIdx, :) = candidate;
                found = true;
                break
            end
        end
    end
    if ~found
        error('prepareCoPsJointBlocksx:NoFeasibleCenter', ...
            ['Could not draw a reward center at least %.3g deg from the previous center. ' ...
             'Reduce ctl.rewPeakDistFromPrev or adjust the reward-center settings.'], ...
            minCenterDistanceDeg);
    end
end

ctl.jointBlockLengths = blockLengths;
ctl.jointBlockStartMainTrials = blockStarts;
ctl.jointBlockEndMainTrials = blockEnds;
ctl.jointBlockCenters = blockCenters;
ctl.jointBlockCenterIndices = blockCenterIndices;
ex.exp.CoPs.ctl = ctl;

% Joint blocks define the complete main-task length and keep one center per block.
ex.exp.nreps = sum(blockLengths);
rew.gauss_center_idx = blockCenterIndices(1);
rew.gauss_center_coords = blockCenters(1, :);
ex.exp.CoPs.rew = rew;
end


function value = localPositiveInteger(s, fieldName)
value = localNumericScalar(s, fieldName);
if value < 1 || value ~= round(value)
    error('prepareCoPsJointBlocksx:BadPositiveInteger', ...
        'ctl.%s must be a positive integer.', fieldName);
end
value = round(value);
end


function value = localNonnegativeInteger(s, fieldName)
value = localNumericScalar(s, fieldName);
if value < 0 || value ~= round(value)
    error('prepareCoPsJointBlocksx:BadNonnegativeInteger', ...
        'ctl.%s must be a nonnegative integer.', fieldName);
end
value = round(value);
end


function value = localNonnegativeScalar(s, fieldName)
value = localNumericScalar(s, fieldName);
if value < 0
    error('prepareCoPsJointBlocksx:BadNonnegativeScalar', ...
        'ctl.%s must be nonnegative.', fieldName);
end
end


function value = localNumericScalar(s, fieldName)
if ~isfield(s, fieldName) || isempty(s.(fieldName)) || ...
        ~(isnumeric(s.(fieldName)) || islogical(s.(fieldName))) || ...
        ~isscalar(s.(fieldName)) || ~isfinite(double(s.(fieldName)))
    error('prepareCoPsJointBlocksx:BadSetting', ...
        'ctl.%s must be a finite numeric scalar.', fieldName);
end
value = double(s.(fieldName));
end


function value = localLogicalScalar(s, fieldName, defaultValue)
value = defaultValue;
if ~isfield(s, fieldName) || isempty(s.(fieldName))
    return
end
candidate = s.(fieldName);
if islogical(candidate) || isnumeric(candidate)
    value = logical(candidate(1));
elseif ischar(candidate) || isstring(candidate)
    value = any(strcmpi(strtrim(char(string(candidate))), {'true', '1', 'yes', 'on'}));
end
end
