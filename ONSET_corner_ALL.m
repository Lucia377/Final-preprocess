%% ====== Find farthest point for ALL trials======
function [far_idx_all, far_time_all, avg_onset_all, avg_onset_time] = ONSET_corner_ALL(Trace_x, Trace_y, out_csv)
fs = 20;          % trajectory sampling rate (Hz)
%smoothN =5 ;      % smoothing window (points)
home_sec = 0;   % first point (0.2s? used to define "home"

nTrial2 = numel(Trace_x);%farthest index point
far_idx_all  = nan(nTrial2,1);%store nth trail farthjest index
far_time_all = nan(nTrial2,1);%store nth trail farthest time

for n = 1:nTrial2
    tx = Trace_x{n};
    ty = Trace_y{n};
    %if isempty(tx) || numel(tx) < 10
     %   continue;
    %end
    
    % smooth
    %txs = movmean(tx, smoothN);
    %tys = movmean(ty, smoothN);

    % home
    Nh = max(1, round(home_sec * fs));
    x0 = mean(tx(1:Nh));
    y0 = mean(ty(1:Nh));

    % distance to home
    r = hypot(tx - x0, ty - y0);
    % farthest
    [~, far_idx] = max(r);%not care max no itself, only want index
    far_time = (far_idx-1)/fs;%index covert to time
    far_idx_all(n)  = far_idx;
    far_time_all(n) = far_time;
end

% show results in command window
disp(table((1:nTrial2)', far_idx_all, far_time_all,...
    'VariableNames', {'trial','far_idx','far_time_s'}));
 %need to save results as file to eochin
trial = (1:nTrial2)';
onset_idx = far_idx_all;
onset_time_s = far_time_all;
onset_table = table(trial, onset_idx, onset_time_s);

avg_onset_time = mean(far_time_all, 'omitnan');
avg_onset_all = repmat(avg_onset_time, size(far_time_all));

