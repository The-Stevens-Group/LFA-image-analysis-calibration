README - Code Folder

This folder contains MATLAB code for automated lateral flow assay image analysis, test-line quantification, uncertainty-aware calibration modelling, graphical user interface operation, and export of calibration results.

Contents:
---------

run_LFApp.m
  Launcher script for opening LFApp and adding the code and functions folders to the MATLAB path.

LFApp.m
  Graphical user interface for loading image folders or concentration-response tables, extracting test-line responses, fitting calibration models, estimating LoD and QDR, optionally estimating bootstrap LoD confidence intervals, and exporting results.

process_data_40nm_AuNP.m
  Processes the 40 nm AuNP lateral flow assay dataset from scanner-acquired multi-strip images.

process_data_80nm_AuNP.m
  Processes the 80 nm AuNP lateral flow assay dataset from scanner-acquired multi-strip images.

process_data_80nm_10_AuNP_conc_int_table.m
  Processes the 80 nm AuNP concentration-response dataset from an imported concentration/intensity table.

process_data_single_LFA_images.m
  Processes single-strip lateral flow assay images with one strip per image.

functions/
  Custom MATLAB functions used by the image-analysis, calibration, QDR/LoD, bootstrap, and export workflows.

Usage:
------

To launch the graphical user interface, open MATLAB in this folder and run:

      run_LFApp

To regenerate processed data for figure generation, run the relevant processing script:

      process_data_40nm_AuNP
      process_data_80nm_AuNP
      process_data_80nm_10_AuNP_conc_int_table
      process_data_single_LFA_images

The processing scripts save generated .mat files under ../data/processed_data/. If the required output folders do not exist, the scripts create them automatically.

Notes:
------

- Scripts assume that the repository folder structure is preserved.
- Raw input data are stored in ../data/raw_data/.
- Processed .mat files are generated outputs and are not tracked on GitHub.
- GUI exports are saved to the user-selected export folder.
- LoD bootstrap confidence intervals are optional in LFApp and are controlled by the LoD bootstrap replicate setting. The default is 0 replicates, meaning bootstrapping is off until enabled.

System Requirements:
--------------------

The code was developed and tested in MATLAB R2022a. Required MATLAB toolboxes:

- Image Processing Toolbox
- Statistics and Machine Learning Toolbox
- Optimization Toolbox
