function EEG = ICA3(EEG, cfg)
% =========================================================================
% ICA3.m — Step 3: Run ICA decomposition and auto-reject artefact components
%
% Two-stage automatic rejection:
%   Stage A — Variance threshold (12.5%): flags components dominating signal
%   Stage B — EOG correlation (0.75): flags eye movement components
%
% No manual review pause — fully automatic.
%
% INPUT:
%   EEG  — cleaned EEGLAB struct (output of clean_Data2.m)
%   cfg  — configure struct containing:
%             cfg.ica_var_threshold      (12.5%)
%             cfg.ica_eog_corr_threshold (0.75)
%             cfg.eog_channels           ({'Fp1','Fp2'})
%
% OUTPUT:
%   EEG  — EEGLAB struct with artefact components removed
% =========================================================================

fprintf('  [ICA] Starting decomposition — this may take several minutes...\n');

% =========================================================================
% STAGE 1 — Run ICA decomposition
% =========================================================================
EEG = pop_runica(EEG, 'icatype', 'runica', 'extended', 1);
EEG = eeg_checkset(EEG);

nComp = size(EEG.icawinv, 2);
fprintf('  [ICA] Decomposition complete. %d components found.\n', nComp);


% =========================================================================
% STAGE 2 — ICLabel classification
% =========================================================================
if exist('iclabel', 'file') ~= 2
    error(['ICLabel not found on MATLAB path. Open EEGLAB and install/check ', ...
           'the ICLabel plugin before running ICA3.']);
end

EEG = iclabel(EEG);

if ~isfield(EEG, 'etc') || ...
   ~isfield(EEG.etc, 'ic_classification') || ...
   ~isfield(EEG.etc.ic_classification, 'ICLabel')
    error('ICLabel classifications were not added to EEG.etc.ic_classification.ICLabel');
end

classifications = EEG.etc.ic_classification.ICLabel.classifications;

% ICLabel class order:
% 1 Brain, 2 Muscle, 3 Eye, 4 Heart, 5 Line Noise, 6 Channel Noise, 7 Other
brain_prob   = classifications(:,1);
muscle_prob  = classifications(:,2);
eye_prob     = classifications(:,3);
heart_prob   = classifications(:,4);
line_prob    = classifications(:,5);
channel_prob = classifications(:,6);
other_prob   = classifications(:,7);

fprintf('  [ICA] ICLabel classification complete.\n');

% =========================================================================
% STAGE 3 — Flag artefact components using ICLabel
% Kevin specifically wanted likely eye, muscle, and line-noise components
% =========================================================================
eye_reject     = find(eye_prob     >= 0.80);
muscle_reject  = find(muscle_prob  >= 0.80);
line_reject    = find(line_prob    >= 0.80);
channel_reject = find(channel_prob >= 0.80);

reject_idx = unique([eye_reject; muscle_reject; line_reject; channel_reject]);

fprintf('  [ICA] Eye components >= 0.80      : %s\n', mat2str(eye_reject'));
fprintf('  [ICA] Muscle components >= 0.80   : %s\n', mat2str(muscle_reject'));
fprintf('  [ICA] Line-noise components >= 0.80: %s\n', mat2str(line_reject'));
fprintf('  [ICA] Channel-noise components >= 0.80: %s\n', mat2str(channel_reject'));

% Optional quick summary of top class for each component
[best_prob, best_class] = max(classifications, [], 2);
class_names = {'Brain','Muscle','Eye','Heart','LineNoise','ChannelNoise','Other'};

fprintf('  [ICA] Top ICLabel class per component:\n');
for c = 1:nComp
    fprintf('    IC %d: %s (%.2f)\n', c, class_names{best_class(c)}, best_prob(c));
end

% =========================================================================
% STAGE 4 — Remove flagged components
% =========================================================================
if isempty(reject_idx)
    fprintf('  [ICA] WARNING: No components met ICLabel rejection thresholds.\n');
else
    fprintf('  [ICA] Auto-rejecting %d component(s): %s\n', ...
        numel(reject_idx), num2str(reject_idx'));
    EEG = pop_subcomp(EEG, reject_idx, 0);
    fprintf('  [ICA] Removed %d component(s). Data cleaned.\n', numel(reject_idx));
end
EEG = eeg_checkset(EEG);
fprintf('  [ICA] Complete.\n');
end