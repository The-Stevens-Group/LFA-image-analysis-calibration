README - Code Folder

MATLAB code for LFA image analysis, calibration, prediction and result export.

Contents:
---------

run_LFAnalytics.m
  Launches the LFAnalytics graphical interface.

LFAnalytics.m
  Interactive image analysis, calibration, test-sample prediction and export.

process_data_40nm_AuNP.m
  Processes the 40 nm calibration images and saves figure-ready results.

process_empirical_lod_40nm_AuNP.m
  Processes independent LoD-validation strips using the saved calibration.
  Saves responses, the fraction below LC and data for Figure S7.

process_data_80nm_AuNP.m
  Processes scanner-acquired 80 nm AuNP images.

process_data_80nm_10_AuNP_conc_int_table.m
  Processes the 80 nm concentration-response table.

process_data_single_LFA_images.m
  Processes single-strip LFA images.

functions/
  Reusable analysis and plotting functions. See functions/README.txt.

Usage:
------

Open MATLAB in the repository root and add the source folders:

      addpath(fullfile(pwd,'code'),fullfile(pwd,'code','functions'))

Run run_LFAnalytics to open the interface, or run the relevant processing script.
For empirical LoD validation, run process_data_40nm_AuNP first, followed by
process_empirical_lod_40nm_AuNP. Figure scripts load the saved processed results.

Inputs and outputs:
-------------------

- Raw data: data/raw_data/. The 40 nm data are separated into calibration,
  LoD_validation and inference folders.
- Processed results: data/processed_data/. These are generated locally.
- Manual 40 nm exclusions are specified by image filename and within-image
  strip number. Saved fitMask identifies observations included in calibration.
- In LFAnalytics, load test images after calibration. Known concentrations use their
  supplied labels; unknown concentrations are predicted using the saved model.
- Export saves figures and CSV files, including test results when loaded.

Requirements:
-------------

MATLAB R2022a with Image Processing Toolbox, Statistics and Machine Learning
Toolbox, and Optimization Toolbox.
