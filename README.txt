README - Project Repository

This repository contains data, MATLAB code, figures, supplementary design files, and manuscript files for the manuscript:
"Data Analytical Tools for Robust Lateral Flow Assay Development: Automated Image Analysis and Uncertainty-Aware Calibration"

Contents:
---------

data/
  |--- raw_data/
  |      - Original image data and associated concentration metadata.
  |      - Includes scanner-acquired multi-strip LFA images, single-strip LFA images, and imported concentration-response table input.
  |
  |--- processed_data/
         - Processed image-analysis outputs and calibration-ready data.
         - Includes extracted test-line responses, processed datasets, fitted model inputs/outputs, and values used for figure generation.

code/
  |--- functions/
  |      - Custom MATLAB functions used by the image-analysis, calibration, QDR/LoD, bootstrap, and export workflows.
  |
  |--- LFApp.m
  |      - Graphical user interface for image analysis, calibration, settings, bootstrap LoD uncertainty, and result export.
  |
  |--- run_LFApp.m
  |      - Launcher script for opening LFApp and adding the required code folders to the MATLAB path.
  |
  |--- process_data_40nm_AuNP.m
  |      - Processes the 40 nm AuNP lateral flow assay dataset (scanner, multiple strips per image).
  |
  |--- process_data_80nm_AuNP.m
  |      - Processes the 80 nm AuNP lateral flow assay dataset (scanner, multiple strips per image).
  |
  |--- process_data_80nm_10_AuNP_conc_int_table.m
  |      - Processes the 80 nm AuNP concentration-response dataset from an imported concentration/intensity table.
  |
  |--- process_data_single_LFA_images.m
         - Processes single-strip lateral flow assay images (phone, one strip per image).

figures/
  - Contains folders for main-text figures and supplementary figures.
  - Figure folders contain figure-specific code, raw exported figure files, and/or final assembled figure files where applicable.

tables/
  - Contains one subfolder per table.

export/
  - Contains example outputs exported by the software, including calibration plots, calibration_data.csv, model_estimates.csv, and model_metadata.csv.
  - Export metadata include settings, LoD, bootstrap LoD confidence intervals when enabled, QDR limits, and fitted GP hyperparameters.

supplementary_holder_design_files/
  - Contains CAD and laser-cutting files for the batch strip holder.

lab_notebook/
  - Contains lab notebooks for experiments presented in the paper.

coauthor_approvals/
  - Contains emails from all co-authors approving manuscript submission.

Manuscript files:
-----------------
- Main manuscript document:
      2026-EskildsenSadler-AnalyticalChemistry-manuscript.docx

- Supporting Information document:
      2026-EskildsenSadler-AnalyticalChemistry-SupportingInformation.docx

Usage:
------

- To reproduce the image analysis and calibration workflow, run the relevant MATLAB processing script from code/.
- To launch the graphical user interface, run the launcher script from code/:
      run_LFApp.m

- To reproduce a specific figure, run the MATLAB script located in the code/ subfolder of the corresponding figure folder.
- Processed outputs and exported calibration results are saved to the relevant data/, figures/, or export/ folders.
- See README.txt files inside individual subfolders for details on folder-specific contents.

Contact:
--------

For questions or reproducibility inquiries, contact:
Carl Emil Aae Eskildsen