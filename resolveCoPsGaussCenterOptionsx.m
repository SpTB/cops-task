function [rew, positions] = resolveCoPsGaussCenterOptionsx(rew)
% Resolve public reward-center modes; indices 1:4 are TL, TR, BL, BR.
positions = [0.25 0.25; 0.75 0.25; 0.25 0.75; 0.75 0.75];
if ~isfield(rew, 'gauss_center_mode') || isempty(rew.gauss_center_mode)
    rew.gauss_center_mode = 'discrete';
end
mode = rew.gauss_center_mode;
if ~(ischar(mode) && isrow(mode)) && ~(isstring(mode) && isscalar(mode))
    error('resolveCoPsGaussCenterOptionsx:BadMode', ...
        'rew.gauss_center_mode must be ''discrete'' or ''continuous''.');
end
mode = lower(strtrim(char(mode)));
if strcmp(mode, 'manual')
    error('resolveCoPsGaussCenterOptionsx:DisabledManualMode', ...
        'rew.gauss_center_mode=''manual'' is disabled; use ''discrete'' or ''continuous''.');
end
if ~any(strcmp(mode, {'discrete', 'continuous'}))
    error('resolveCoPsGaussCenterOptionsx:BadMode', ...
        'rew.gauss_center_mode must be ''discrete'' or ''continuous''.');
end
rew.gauss_center_mode = mode;
rew.gauss_center_free = strcmp(mode, 'continuous');
if ~isfield(rew, 'gauss_center_idx'), rew.gauss_center_idx = []; end
if ~isfield(rew, 'gauss_center_coords'), rew.gauss_center_coords = []; end
if ~isfield(rew, 'gauss_center_continuous_range') || isempty(rew.gauss_center_continuous_range)
    rew.gauss_center_continuous_range = [6 9];
end
if rew.gauss_center_free
    bounds = rew.gauss_center_continuous_range;
    if ~isnumeric(bounds) || ~isreal(bounds) || numel(bounds) ~= 2 || ...
            any(~isfinite(bounds(:))) || any(bounds(:) < 0) || bounds(1) > bounds(2)
        error('resolveCoPsGaussCenterOptionsx:BadContinuousRange', ...
            'rew.gauss_center_continuous_range must be [min max] finite nonnegative degrees, with min <= max.');
    end
    rew.gauss_center_continuous_range = double(bounds(:)');
end
end
