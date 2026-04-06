function [DATA, REST, t_axis] = Epoch4(EEG, onset_idx, labels, cfg)
% =========================================================================
% Epoch.m — Step 4: Epoch EEG into per-direction arrays
%
% Mirrors supervisor's epoch_dir() approach:
%   DATA.D1 ... DATA.D8 — epochs for each movement direction
%   REST.D1 ... REST.D8 — rest epochs (baseline) for each direction
%
% INPUT:
%   EEG        — ICA-cleaned EEGLAB struct
%   onset_idx  — vector (nTrials x 1) of TRUE onset sample indices
%                in trajectory samples (the ev=0 transitions from trace_traj1)
%   labels     — vector (nTrials x 1) of direction labels (1-8)
%   cfg        — configure struct
%
% OUTPUT:
%   DATA   — struct with fields D1...D8
%            each field: [nTrials x nChannels x nTimepoints]
%   REST   — struct with fields D1...D8 (pre-onset baseline epochs)
%   t_axis — time vector in seconds centred on onset
% =========================================================================

fs_eeg  = cfg.fs_eeg;
fs_traj = cfg.fs_traj;

% Convert epoch window to samples
pre_samples  = round(abs(cfg.epoch_tmin) * fs_eeg);
post_samples = round(cfg.epoch_tmax     * fs_eeg);
epoch_len    = pre_samples + post_samples;

% Rest window (1s before onset)
rest_samples = round(1.0 * fs_eeg);

% Time axis in seconds
t_axis = linspace(cfg.epoch_tmin, cfg.epoch_tmax, epoch_len);

nTrials = numel(onset_idx);
nCh     = size(EEG.data, 1);

% Pre-allocate raw epoch storage
all_epochs = zeros(nTrials, nCh, epoch_len);
all_rest   = zeros(nTrials, nCh, rest_samples);
valid      = false(nTrials, 1);

% =========================================================================
% EXTRACT EPOCHS
% =========================================================================
for i = 1:nTrials

    % Convert onset to EEG sample
    if isfield(cfg, 'onset_source') && strcmpi(cfg.onset_source, 'eeg')
        eeg_onset_smp = round(onset_idx(i));

    elseif isfield(cfg, 'onset_source') && strcmpi(cfg.onset_source, 'traj_eeg')
        % onset_idx already provided directly in EEG sample units
        eeg_onset_smp = round(onset_idx(i));

    else
        % legacy assumption: onset_idx is in trajectory samples from run start
        onset_time_s  = (onset_idx(i) - 1) / fs_traj;
        eeg_onset_smp = round(onset_time_s * fs_eeg);
    end

    % Movement epoch window
    start_idx = eeg_onset_smp - pre_samples;
    end_idx   = eeg_onset_smp + post_samples - 1;

    % Rest window (immediately before onset)
    rest_start = eeg_onset_smp - rest_samples;
    rest_end   = eeg_onset_smp - 1;

    % Skip if out of bounds
    if start_idx < 1 || end_idx > size(EEG.data, 2) || rest_start < 1
        fprintf('  [Epoch] Trial %d skipped — window out of bounds.\n', i);
        continue;
    end

    all_epochs(i, :, :) = EEG.data(:, start_idx:end_idx);
    all_rest(i, :, :)   = EEG.data(:, rest_start:rest_end);
    valid(i)            = true;

end

fprintf('  [Epoch] Extracted %d / %d valid epochs.\n', sum(valid), nTrials);

% =========================================================================
% BASELINE CORRECTION
% =========================================================================
bl_start = find(t_axis >= cfg.baseline_tmin, 1, 'first');
bl_end   = find(t_axis <= cfg.baseline_tmax, 1, 'last');

for i = find(valid)'
    for ch = 1:nCh
        bl_mean = mean(all_epochs(i, ch, bl_start:bl_end), 3);
        all_epochs(i, ch, :) = all_epochs(i, ch, :) - bl_mean;
    end
end

fprintf('  [Epoch] Baseline correction applied (%.1f to %.1f s).\n', ...
    cfg.baseline_tmin, cfg.baseline_tmax);

% =========================================================================
% SEPARATE INTO DIRECTIONS — mirrors supervisor's epoch_dir()
% DATA.D1 ... DATA.D8  movement epochs per direction
% REST.D1 ... REST.D8  rest epochs per direction
% =========================================================================
direction_names = {'D1','D2','D3','D4','D5','D6','D7','D8'};

for d = 1:8
    dir_mask = valid & (labels == d);
    DATA.(direction_names{d}) = all_epochs(dir_mask, :, :);
    REST.(direction_names{d}) = all_rest(dir_mask, :, :);
    fprintf('  Direction %d: %d trials\n', d, sum(dir_mask));
end

% =========================================================================
% QUICK DIAGNOSTIC PLOT — Cz average across all valid trials
% =========================================================================
cz_idx = find(strcmpi({EEG.chanlocs.labels}, 'Cz'), 1);
if ~isempty(cz_idx)
    all_valid_epochs = all_epochs(valid, :, :);
    figure('Name', 'Epoch QC — Average ERP at Cz', 'Color', 'w');
    plot(t_axis, squeeze(mean(all_valid_epochs(:, cz_idx, :), 1)), ...
        'b', 'LineWidth', 2);
    xline(0, 'k--', 'Label', 'Onset');
    xlabel('Time (s)'); ylabel('Amplitude (\muV)');
    title('Trial-Averaged ERP — Cz (all directions)');
    grid on;
end

fprintf('  [Epoch] Complete. Epoch size: %d ch x %d timepoints per trial.\n', ...
    nCh, epoch_len);
end