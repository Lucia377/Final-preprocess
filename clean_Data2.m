function EEG = clean_Data2(file_path, file_name, cfg)
% =========================================================================
% clean_Data.m  —  Step 2: Load raw .vhdr and apply signal cleaning
%
% INPUT:
%   file_path — folder containing the .vhdr / .eeg / .vmrk files
%   file_name — filename of the .vhdr (e.g. 'sub01_run1.vhdr')
%   cfg       — config struct from config.m
%
% OUTPUT:
%   EEG       — cleaned EEGLAB EEG structure (filtered + re-referenced)
%               NOT saved here — saving is handled by main.m
% =========================================================================

% --- Validate inputs ------------------------------------------------------
if ~isfolder(file_path)
    error('preprocessing: EEG folder not found:\n  %s', file_path);
end
if ~isfile(fullfile(file_path, file_name))
    error('preprocessing: .vhdr file not found:\n  %s', ...
        fullfile(file_path, file_name));
end

fprintf('  [Preprocessing] Loading: %s\n', file_name);

% =========================================================================
% STEP 1 — Import BrainVision data
% =========================================================================
% pop_loadbv automatically links the paired .eeg (data) and .vmrk (events)
EEG = pop_loadbv(file_path, file_name);
EEG.setname = [file_name ' — Raw'];
EEG = eeg_checkset(EEG);

fprintf('  Loaded: %d channels, %d samples @ %d Hz\n', ...
    EEG.nbchan, EEG.pnts, EEG.srate);

% =========================================================================
% STEP 2 — Remove non-EEG channels (e.g. EMG, EOG hardware channels)
% =========================================================================
% Only remove if they exist in this dataset — prevents errors across setups
non_eeg = {'EMG1','EMG2','EOG1','EOG2','ECG'};
existing = non_eeg(ismember(non_eeg, {EEG.chanlocs.labels}));
if ~isempty(existing)
    EEG = pop_select(EEG, 'nochannel', existing);
    fprintf('  Removed non-EEG channels: %s\n', strjoin(existing, ', '));
end

% =========================================================================
% STEP 3 — Bandpass filtering
% =========================================================================
% High-pass at 0.5Hz: removes slow DC drifts (sweat, movement artefact)

fprintf('  Applying high-pass filter: %.1f Hz\n', cfg.hp_cutoff);
EEG = pop_eegfiltnew(EEG, 'locutoff', cfg.hp_cutoff);

% Low-pass at 40 Hz: removes high-frequency EMG / electrical noise
fprintf('  Applying low-pass filter: %.1f Hz\n', cfg.lp_cutoff);
EEG = pop_eegfiltnew(EEG, 'hicutoff', cfg.lp_cutoff);

% Notch filter at 50 Hz: removes UK mains electrical interference
fprintf('  Applying notch filter: 50 Hz\n');
EEG = pop_eegfiltnew(EEG, 'locutoff', 48, 'hicutoff', 52, 'revfilt', 1);

EEG = eeg_checkset(EEG);

% =========================================================================
% STEP 4 — Re-reference to Common Average Reference (CAR)
% =========================================================================
% CAR subtracts the mean of all channels from each channel, removing
% global electrical noise that affects all sensors equally
fprintf('  Re-referencing to Common Average Reference\n');
EEG = pop_reref(EEG, []);   % [] = average of all channels
EEG.setname = [file_name ' — Cleaned'];
EEG = eeg_checkset(EEG);

fprintf('  [Preprocessing] Complete.\n');

end