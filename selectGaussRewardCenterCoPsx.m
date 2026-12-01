function [rew, selected_center_norm, center_px] = selectGaussRewardCenterCoPsx(rew, gauss_dim, max_peak_dist_norm, ppd)
% Resolve a stable session/block center and its reward-matrix pixel position.
% max_peak_dist_norm is retained for callers using the legacy signature;
% discrete centers and the continuous degree range determine the new bounds.
% ppd (pixels/degree) is required for a nonzero continuous range.

[rew, positions] = resolveCoPsGaussCenterOptionsx(rew);
if strcmp(rew.gauss_center_mode, 'discrete')
    % Planned block coordinates take precedence over an earlier block index.
    idx = [];
    if hasCenterCoordsLocal(rew)
        idx = find(all(abs(positions - double(rew.gauss_center_coords(:)')) < 1e-12, 2), 1);
    end
    if isempty(idx) && isfield(rew, 'gauss_center_idx')
        candidate = rew.gauss_center_idx;
        if isnumeric(candidate) && isscalar(candidate) && isfinite(candidate) && ...
                candidate == round(candidate) && candidate >= 1 && candidate <= 4
            idx = double(candidate);
        end
    end
    if isempty(idx)
        idx = randi(4);
    end
    rew.gauss_center_idx = idx;
    selected_center_norm = positions(idx, :);
else
    bounds = rew.gauss_center_continuous_range;
    if bounds(2) == 0
        selected_center_norm = [0.5 0.5];
    else
        if nargin < 4 || ~isnumeric(ppd) || ~isreal(ppd) || ...
                ~isscalar(ppd) || ~isfinite(ppd) || ppd <= 0
            error('selectGaussRewardCenterCoPsx:MissingPpd', ...
                'Pass pixels per degree as the fourth input for continuous reward centers.');
        end
        valid = false;
        if hasCenterCoordsLocal(rew)
            coords = double(rew.gauss_center_coords(:)');
            distanceDeg = norm(coords - [0.5 0.5]) * (gauss_dim - 1) / ppd;
            valid = all(coords >= 0 & coords <= 1) && ...
                distanceDeg >= bounds(1) - 1e-12 && distanceDeg <= bounds(2) + 1e-12;
        end
        if valid
            selected_center_norm = coords;
        else
            selected_center_norm = drawRewPeak(bounds(1), bounds(2), gauss_dim, ppd);
        end
    end
    rew.gauss_center_idx = [];
end
rew.gauss_center_coords = selected_center_norm;
center_px = round(selected_center_norm .* (gauss_dim - 1)) + 1;
center_px = max(1, min(gauss_dim, center_px));
end


function tf = hasCenterCoordsLocal(rew)
tf = isfield(rew, 'gauss_center_coords') && isnumeric(rew.gauss_center_coords) && ...
    isreal(rew.gauss_center_coords) && numel(rew.gauss_center_coords) == 2 && ...
    all(isfinite(rew.gauss_center_coords(:)));
end
