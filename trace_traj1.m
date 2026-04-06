function [Trace_x, Trace_y, sIdx, onset_idx, react_time] = trace_traj1(csv_path)
% =========================================================================
% trace_traj1.m
% Reads an HMAN joystick CSV file and extracts per-trial trajectories.
%
% Column E: 1 = preparation phase, 0 = perturbation onset (time zero)
%
% OUTPUT:
%   Trace_x    — cell {nTrials x 1} of X position vectors
%   Trace_y    — cell {nTrials x 1} of Y position vectors
%   sIdx       — trial start sample indices (ev=1)
%   onset_idx  — true perturbation onset indices (ev=0, the 1->0 transition)
%   react_time — reaction time per trial in seconds (onset - start)
%                mirrors supervisor's TrajectoryDetail.react_time_ave
% =========================================================================

if ~isfile(csv_path)
    error('trace_traj1: CSV file not found:\n  %s', csv_path);
end

T  = readtable(csv_path, 'ReadVariableNames', false);
x  = T{:, 2};
y  = T{:, 3};
ev = T{:, 5};

% Find start (1) and onset (0) markers
sIdx_all = find(ev == 1);
eIdx_all = find(ev == 0);

nTrial  = numel(sIdx_all);
Trace_x = cell(nTrial, 1);
Trace_y = cell(nTrial, 1);
onset_idx_all = nan(nTrial, 1);

for i = 1:nTrial
    s    = sIdx_all(i);
    ePos = find(eIdx_all > s, 1, 'first');

    if isempty(ePos)
        continue;
    end

    e              = eIdx_all(ePos);
    Trace_x{i}     = x(s:e);
    Trace_y{i}     = y(s:e);
    onset_idx_all(i) = e;   % true onset = 1->0 transition
end

% Remove incomplete trials
valid      = ~cellfun(@isempty, Trace_x);
Trace_x    = Trace_x(valid);
Trace_y    = Trace_y(valid);
sIdx       = sIdx_all(valid);
onset_idx  = onset_idx_all(valid);

% Reaction time = time from trial start to perturbation onset (seconds)
% Matches supervisor's react_time_ave from CutTrajectory
react_time = (onset_idx - sIdx) / 20;   % fs_traj = 100 Hz

fprintf('  trace_traj1: %d / %d trials extracted\n', sum(valid), nTrial);
fprintf('  Mean reaction time: %.3f s\n', mean(react_time, 'omitnan'));

% Plot first 3 trajectories
figure('Name', 'Hand Trajectories', 'Color', 'w');
hold on; grid on;
title('Hand Trajectory (first 3 trials)');
xlabel('X Position'); ylabel('Y Position');
colors = lines(3);
for i = 1:min(3, numel(Trace_x))
    plot(Trace_x{i}, Trace_y{i}, 'Color', colors(i,:), ...
        'DisplayName', sprintf('Trial %d', i));
end
legend('show'); hold off;

end