function cfg = configure()
% =========================================================================
% configure.m — Central configuration for EEG4Prediction Pipeline
% =========================================================================
% HOW TO USE:
%   Edit ONLY the two lines marked "EDIT HERE" below.
%   Everything else is auto-built from those two paths.
%
%   Mac example:
%     '/Users/yourname/Library/CloudStorage/OneDrive-ImperialCollegeLondon/group_project/EEG4Prediction/rawdata'
%
%   Windows example:
%     'C:\Users\YourName\OneDrive - Imperial College London\group_project\EEG4Prediction\rawdata'
% =========================================================================

% -------------------------------------------------------------------------
% [1] EDIT HERE — Full path to the raw data folder (contains sub1...sub30)
% -------------------------------------------------------------------------
cfg.raw_root = 'D:\group30';

% -------------------------------------------------------------------------
% [2] EDIT HERE — Full path to the processed output folder
% -------------------------------------------------------------------------
cfg.out_dir = 'D:\group30\outputs';

% =========================================================================
% EEGLAB PATH
% Steps up two levels from rawdata -> EEG4Prediction -> group_project
% then finds eeglab folder sitting alongside EEG4Prediction
% =========================================================================
cfg.eeglab_path = 'D:\group30\eeglab2026.0.0';
% =========================================================================
% AUTO-BUILT PATHS — Do not edit below this line
% =========================================================================

% Code folder — your local MATLAB code directory
cfg.code_dir = 'C:\Users\songw\MATLAB\Projects\group.2\projectroot';
% Subject list: sub1, sub2 ... sub30
cfg.subjects = arrayfun(@(n) sprintf('sub%d', n), 1:30, 'UniformOutput', false);

% Number of runs per subject
cfg.n_runs = 6;

% -------------------------------------------------------------------------
% EEG filename builder
% Files are named: sub_11_run1.vhdr (underscore between sub and number)
% Usage: cfg.eeg_filename('sub11', 1) -> 'sub_11_run1.vhdr'
% -------------------------------------------------------------------------
cfg.eeg_filename = @(subj, run) sprintf('sub_%d_run%d.vhdr', ...
    str2double(extractAfter(subj, 'sub')), run);

% -------------------------------------------------------------------------
% HMAN filename finder
% HMAN files use timestamps (e.g. EEGHmanactive_0205_112617.csv) not run
% numbers, so we scan the folder and sort by name (= chronological order)
% then match run index to position in the sorted list.
% -------------------------------------------------------------------------
cfg.get_traj_path  = @(subj, run, c) get_hman_file(subj, run, c, false);
cfg.get_label_path = @(subj, run, c) get_hman_file(subj, run, c, true);

% =========================================================================
% SIGNAL PROCESSING PARAMETERS
% =========================================================================

% Sampling rates
cfg.fs_eeg  = 1000;   % Hz — EEG hardware sampling rate
cfg.fs_traj = 20;    % Hz — HMAN joystick trajectory sampling rate

% Filter cutoffs (Hz)
cfg.hp_cutoff = 0.5;   % High-pass: removes slow drifts
cfg.lp_cutoff = 40;    % Low-pass:  removes EMG / high-frequency noise

% -------------------------------------------------------------------------
% Epoch window relative to perturbation onset (seconds)
% Supervisor confirmed: -1 to +1s window
% -------------------------------------------------------------------------
cfg.epoch_tmin = -3.0;   % 1s before onset
cfg.epoch_tmax =  1.0;   % 1s after onset

% -------------------------------------------------------------------------
% Baseline correction window (seconds)
% Supervisor confirmed: -3 to -1s (the rest period before preparation)
% NOTE: This requires epoch_tmin to reach back to at least -3s
%       The baseline window is applied from the EEG data before the epoch
% -------------------------------------------------------------------------
cfg.baseline_tmin = -1.0;
cfg.baseline_tmax = -0.1;

% =========================================================================
% ICA PARAMETERS
% =========================================================================
cfg.ica_var_threshold      = 12.5;    % % variance — lower = more aggressive
cfg.ica_eog_corr_threshold = 0.75;  % EOG correlation threshold (0-1)
cfg.eog_channels           = {'Fp1', 'Fp2'};

% =========================================================================
% OUTPUT FORMAT
% =========================================================================
cfg.target_label = 5;   % direction to plot/inspect (1-8)

end

% =========================================================================
% HELPER — finds the nth HMAN CSV file for a subject by scanning the folder
% =========================================================================
function fpath = get_hman_file(subj, run, cfg, is_label)

hman_dir = fullfile(cfg.raw_root, subj, 'Hman');

if ~isfolder(hman_dir)
    error('Hman folder not found for %s:\n  %s', subj, hman_dir);
end

all_files  = dir(fullfile(hman_dir, '*.csv'));
all_names  = {all_files.name};

label_mask  = contains(all_names, '_label');
label_files = sort(all_names(label_mask));
traj_files  = sort(all_names(~label_mask));

if is_label
    file_list = label_files;
    type_str  = 'label';
else
    file_list = traj_files;
    type_str  = 'trajectory';
end

if run > numel(file_list)
    error('Run %d requested but only %d %s files found in:\n  %s', ...
        run, numel(file_list), type_str, hman_dir);
end
fpath = fullfile(hman_dir, file_list{run});
end