function ex = requestCoPsRecalibrationx(ex,nextTrial,source)
% Queue work for the runner after completed or interrupted trial data are saved.
ex.Recalibration.pending = struct('requestedAt',GetSecs, ...
    'nextTrial',nextTrial,'source',source);
fprintf('F6: calibration requested before trial %d.\n',nextTrial);
end
