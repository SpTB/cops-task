function ctr = getGaussianCenterPx(ex, T)
graph = ex.exp.CoPs.graph;
rew = ex.exp.CoPs.rew;
gaussDim = graph.texture_dims(1) * graph.size_mult;
xshift = (ex.setup.screenRect(3) - gaussDim) / 2;
yshift = (ex.setup.screenRect(4) - gaussDim) / 2;

if nargin > 1 && isfield(T, 'gaussRewardCenterNorm') && numel(T.gaussRewardCenterNorm) == 2 ...
        && all(isfinite(T.gaussRewardCenterNorm))
    ctrNorm = T.gaussRewardCenterNorm(:)';
else
    ctrNorm = [0.5, 0.5];
    if isfield(rew, 'gauss_center_coords') && isnumeric(rew.gauss_center_coords) && ...
            isreal(rew.gauss_center_coords) && numel(rew.gauss_center_coords) == 2 && ...
            all(isfinite(rew.gauss_center_coords(:))) && ...
            all(rew.gauss_center_coords(:) >= 0 & rew.gauss_center_coords(:) <= 1)
        ctrNorm = double(rew.gauss_center_coords(:)');
    elseif isfield(rew, 'gauss_center_mode') && strcmpi(rew.gauss_center_mode, 'discrete')
        positions = [0.25 0.25; 0.75 0.25; 0.25 0.75; 0.75 0.75];
        if isfield(rew, 'gauss_center_idx') && isnumeric(rew.gauss_center_idx) && ...
                isreal(rew.gauss_center_idx) && isscalar(rew.gauss_center_idx) && ...
                isfinite(rew.gauss_center_idx) && rew.gauss_center_idx == round(rew.gauss_center_idx) && ...
                rew.gauss_center_idx >= 1 && rew.gauss_center_idx <= 4
            ctrNorm = positions(rew.gauss_center_idx, :);
        end
    elseif isfield(rew, 'gauss_center_positions_norm') && ~isempty(rew.gauss_center_positions_norm)
        idx = 1;
        if isfield(rew, 'gauss_center_idx') && isfinite(rew.gauss_center_idx)
            nCenters = size(rew.gauss_center_positions_norm, 1);
            idx = max(1, min(nCenters, round(rew.gauss_center_idx)));
        end
        ctrNorm = rew.gauss_center_positions_norm(idx, :);
    end
end

centerInMapPx = round(ctrNorm .* (gaussDim - 1)) + 1;
centerInMapPx = max(1, min(gaussDim, centerInMapPx));
ctr = [xshift + centerInMapPx(1), yshift + centerInMapPx(2)];
