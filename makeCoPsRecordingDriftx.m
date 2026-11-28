function [paths,info] = makeCoPsRecordingDriftx(recording,graph,ctl,initialXY,stepRanges,peakNorm,waitSecs,stepNoiseSigma,boundaryMode,maxAttempts,positionBound)
% Optional recording-only random walks attracted to the peak and its mirror.
% peakNorm and info.centersNorm use image coordinates [0,1]; the simulated
% walks use the radius-adjusted coordinates consumed by pix_norm.
paths = struct();
info = struct('rate',0,'centersNorm',zeros(0,2),'centersWalk',zeros(0,2));
if ~isstruct(recording) || ~isfield(recording,'enabled') || ~recording.enabled || ...
        ~isfield(recording,'rewardLandscape') || recording.rewardLandscape <= 0 || ...
        ~isfield(recording,'targetDrift') || recording.targetDrift == 0
    return;
end
validateattributes(recording.targetDrift,{'numeric'},{'scalar','real','finite','positive'});
validateattributes(waitSecs,{'numeric'},{'scalar','real','finite','positive'});
validateattributes(peakNorm,{'numeric'},{'size',[1 2],'real','finite','>=',0,'<=',1});

halfSize = double(reshape(graph.texture_dims([2 1]),1,2)) / 2;
centerRange = halfSize - double(graph.radius);
if any(centerRange <= 0)
    error('recEx:TargetRadius','The target radius must be smaller than half the task field to use targetDrift.');
end
% Invert pix_norm so the attractor coincides with the actual reward peak,
% rather than shifting it toward the middle when the target has a radius.
peakWalk = (double(peakNorm).* (2*halfSize)-halfSize)./centerRange;
centers = [peakWalk;-peakWalk];
centers = max(-positionBound,min(positionBound,centers(1:ctl.target_num,:)));
rate = double(recording.targetDrift);
attractionPerStep = -expm1(-rate*waitSecs);
for target = 1:ctl.target_num
    [x,y] = sim_targ_pos_biased_corner(ctl.nsteps,initialXY(target,:), ...
        stepRanges(target,1:2),stepRanges(target,3:4),centers(target,:), ...
        attractionPerStep,0,ctl.stepNoiseType,stepNoiseSigma,ctl.stepNoiseCapSigma, ...
        boundaryMode,maxAttempts,positionBound);
    paths.(sprintf('x%d',target)) = x;
    paths.(sprintf('y%d',target)) = y;
end
info.rate = rate;
info.centersWalk = centers;
info.centersNorm = (halfSize+centers.*centerRange)./(2*halfSize);
end
