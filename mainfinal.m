function mainfinal()
% =========================================================================
% main.m — EEG4Prediction Pipeline for ONE subject, multiple runs
% =========================================================================
% Updated version:
%   1. Movement onset detection
%   2. Labels loading
%   3. 0.5–40 Hz filtering / preprocessing
%   4. ICA artifact removal
%   5A. Epoch processed data for prediction
%   5B. Additional MRCP filter + epoch for visualisation
%   6. Save prediction and MRCP outputs separately
%
% Current functions used:
%   configure()
%   trace_traj1()
%   clean_Data2()
%   ICA3()
%   Epoch4()
% =========================================================================

clc; close all;

% -------------------------------------------------------------------------
% EDIT HERE
% -------------------------------------------------------------------------
subject    = 'sub12';
runs_to_do = 1:6;
% -------------------------------------------------------------------------

cfg = configure();
addpath(genpath(cfg.code_dir));
addpath(genpath(cfg.eeglab_path));
[ALLEEG, EEG, CURRENTSET, ALLCOM] = eeglab('nogui');

subj_num = str2double(extractAfter(subject, 'sub'));

fprintf('=============================================\n');
fprintf('  Subject : %s\n', subject);
fprintf('  Runs    : %s\n', num2str(runs_to_do));
fprintf('=============================================\n');

% =========================================================================
% LOOP — process each run
% =========================================================================
for run = runs_to_do

    fprintf('\n--- Run %d ---\n', run);

    % ---------------------------------------------------------------------
    % Build paths
    % ---------------------------------------------------------------------
    raw_eeg_dir = fullfile(cfg.raw_root, subject, 'EEG');
    raw_file    = cfg.eeg_filename(subject, run);

    traj_path   = cfg.get_traj_path(subject, run, cfg);
    label_path  = cfg.get_label_path(subject, run, cfg);

    % ---------------------------------------------------------------------
    % Build output dirs
    % ---------------------------------------------------------------------
    clean_dir      = fullfile(cfg.out_dir, subject, 'cleaned');
    ica_dir        = fullfile(cfg.out_dir, subject, 'ica');
    pred_epoch_dir = fullfile(cfg.out_dir, subject, 'epochs_prediction');
    mrcp_epoch_dir = fullfile(cfg.out_dir, subject, 'epochs_mrcp');

    for d = {clean_dir, ica_dir, pred_epoch_dir, mrcp_epoch_dir}
        if ~exist(d{1}, 'dir')
            mkdir(d{1});
        end
    end

    clean_file = sprintf('sub_%02d_run%d_cleaned.set', subj_num, run);
    ica_file   = sprintf('sub_%02d_run%d_ica.set', subj_num, run);

    pred_mat_file = sprintf('sub_%02d_run%d_prediction_epochs.mat', subj_num, run);
    mrcp_mat_file = sprintf('sub_%02d_run%d_mrcp_epochs.mat',       subj_num, run);

    % ---------------------------------------------------------------------
    % Check files exist
    % ---------------------------------------------------------------------
    if ~isfile(fullfile(raw_eeg_dir, raw_file))
        fprintf('  [SKIP] EEG not found: %s\n', raw_file);
        continue;
    end

    if ~isfile(traj_path)
        fprintf('  [SKIP] Trajectory file not found\n');
        continue;
    end

    if ~isfile(label_path)
        fprintf('  [SKIP] Label file not found\n');
        continue;
    end

    % ---------------------------------------------------------------------
    % STEP 0 — Trajectory + onset
    % ---------------------------------------------------------------------
    fprintf('[STEP 0] Trajectory + onset\n');

    [Trace_x, Trace_y, sIdx, ~, ~] = trace_traj1(traj_path);

    [far_idx_all, far_time_all, avg_onset_all, avg_onset_time] = ...
        ONSET_corner_ALL(Trace_x, Trace_y);

    fprintf('  %d trials\n', numel(far_idx_all));
    fprintf('  Mean farthest-point time: %.3f s\n', avg_onset_time);

    % Convert trajectory onset to trajectory sample index
    onset_idx = sIdx(:) + round(avg_onset_all(:) * cfg.fs_traj) - 1;

    % ---------------------------------------------------------------------
    % STEP 1 — Labels
    % ---------------------------------------------------------------------
    fprintf('[STEP 1] Labels\n');

    L      = readtable(label_path, 'ReadVariableNames', false);
    labels = table2array(L)';

    fprintf('  %d labels\n', numel(labels));

    if numel(onset_idx) ~= numel(labels)
        fprintf('  [SKIP] Mismatch: %d onset values but %d labels\n', ...
            numel(onset_idx), numel(labels));
        continue;
    end

    % ---------------------------------------------------------------------
    % STEP 2 — Preprocessing (0.5–40 Hz etc.)
    % ---------------------------------------------------------------------
    fprintf('[STEP 2] Preprocessing (0.5–40 Hz)\n');

    EEG = clean_Data2(raw_eeg_dir, raw_file, cfg);
    EEG = pop_saveset(EEG, 'filename', clean_file, 'filepath', clean_dir);

    % ---------------------------------------------------------------------
    % STEP 3 — ICA
    % ---------------------------------------------------------------------
    fprintf('[STEP 3] ICA\n');

    EEG = ICA3(EEG, cfg);
    EEG = pop_saveset(EEG, 'filename', ica_file, 'filepath', ica_dir);

    % ---------------------------------------------------------------------
    % STEP 4A — Epoch processed data for prediction
    % ---------------------------------------------------------------------
    fprintf('[STEP 4A] Epoching processed data for prediction\n');

    cfg.onset_source = 'traj';

    [DATA_pred, REST_pred, t_axis_pred] = Epoch4(EEG, onset_idx, labels, cfg);

    % ---------------------------------------------------------------------
    % STEP 4B — MRCP filter + epoch for visualisation
    % ---------------------------------------------------------------------
    fprintf('[STEP 4B] MRCP filtering + epoching for visualisation\n');

    EEG_mrcp = pop_eegfiltnew(EEG, 'locutoff', 0.05, 'hicutoff', 5);

    [DATA_mrcp, REST_mrcp, t_axis_mrcp] = Epoch4(EEG_mrcp, onset_idx, labels, cfg);

    % ---------------------------------------------------------------------
    % STEP 5 — Save prediction data
    % ---------------------------------------------------------------------
    fprintf('[STEP 5A] Saving prediction epochs\n');

    save(fullfile(pred_epoch_dir, pred_mat_file), ...
        'DATA_pred', 'REST_pred', 't_axis_pred', 'labels', '-v7.3');

    fprintf('  Saved prediction file: %s\n', pred_mat_file);
    fprintf('  Prediction trials per direction: D1=%d D2=%d D3=%d D4=%d D5=%d D6=%d D7=%d D8=%d\n', ...
        size(DATA_pred.D1,1), size(DATA_pred.D2,1), size(DATA_pred.D3,1), size(DATA_pred.D4,1), ...
        size(DATA_pred.D5,1), size(DATA_pred.D6,1), size(DATA_pred.D7,1), size(DATA_pred.D8,1));

    % ---------------------------------------------------------------------
    % STEP 6 — Save MRCP data
    % ---------------------------------------------------------------------
    fprintf('[STEP 5B] Saving MRCP epochs\n');

    save(fullfile(mrcp_epoch_dir, mrcp_mat_file), ...
        'DATA_mrcp', 'REST_mrcp', 't_axis_mrcp', 'labels', '-v7.3');

    fprintf('  Saved MRCP file: %s\n', mrcp_mat_file);
    fprintf('  MRCP trials per direction: D1=%d D2=%d D3=%d D4=%d D5=%d D6=%d D7=%d D8=%d\n', ...
        size(DATA_mrcp.D1,1), size(DATA_mrcp.D2,1), size(DATA_mrcp.D3,1), size(DATA_mrcp.D4,1), ...
        size(DATA_mrcp.D5,1), size(DATA_mrcp.D6,1), size(DATA_mrcp.D7,1), size(DATA_mrcp.D8,1));

end

fprintf('\n=============================================\n');
fprintf('  PREPROCESSING COMPLETE\n');
fprintf('=============================================\n');

end