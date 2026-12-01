function ex = completeCoPsPauseActionsx(ex,checkpointFile)
% Checkpoint before hardware setup, then save the result before another trial.
if ex.quit ~= 0 || ~isfield(ex,'Recalibration') || ...
        ~isfield(ex.Recalibration,'pending') || isempty(ex.Recalibration.pending)
    return
end
saveCheckpointLocal(checkpointFile,ex);
request = ex.Recalibration.pending;
if isfield(request,'waitForF6Release') && request.waitForF6Release
    % Active-trial F6 interrupts immediately; pauses already wait for release.
    % Do not carry the initiating key into tracker setup or the next trial.
    calibrationKey = KbName('F6');
    quitKey = KbName('F4');
    while true
        [keys,~] = readCoPsKeyboardx(ex.setup);
        if any(keys(quitKey))
            ex.quit = 4;
            saveCheckpointLocal(checkpointFile,ex);
            return
        end
        if ~any(keys(calibrationKey)), break; end
        WaitSecs('YieldSecs',0.01);
    end
end
ex = recalibrateCoPsx(ex);
saveCheckpointLocal(checkpointFile,ex);
end

function saveCheckpointLocal(file,ex)
info = whos('ex');
if info.bytes < 1e9
    save(file,'ex');
else
    save(file,'ex','-v7.3');
end
end
