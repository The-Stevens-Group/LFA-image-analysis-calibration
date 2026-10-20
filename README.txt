README - LFA Image Analysis and Calibration Repository

This repository contains MATLAB code, raw/example data, figure-generation scripts, tables, and exported example outputs associated with the manuscript:
"Data Analytical Tools for Robust Lateral Flow Assay Development: Automated Image Analysis and Uncertainty-Aware Calibration"

The repository serves two purposes:
1. To provide the LFAnalytics graphical user interface for automated LFA image analysis and uncertainty-aware calibration.
2. To provide the code and file structure needed to reproduce the analyses and figures reported in the manuscript.

Contents:
---------

code/
  MATLAB source code, LFAnalytics GUI, processing scripts, and helper functions.

data/
  Raw input data and metadata required by the processing scripts.
  Processed .mat files are not tracked on GitHub and are generated locally.

figures/
  Figure-specific MATLAB scripts and assembled figure files.

tables/
  Supplementary table files.

export/
  Example outputs exported by LFAnalytics.

Usage:
------

Open MATLAB in the repository root and add the source folders to the path:

      addpath(fullfile(pwd,'code'),fullfile(pwd,'code','functions'))

To launch LFAnalytics, run:

      run_LFAnalytics

To reproduce manuscript figures from the GitHub repository:

1. Keep MATLAB's current folder at the repository root. Run the relevant processing scripts in code/ to generate processed .mat files.
2. The processing scripts create the required data/processed_data/ subfolders automatically.
3. Run the figure-specific scripts located in the corresponding figures/ subfolders.

For the 40 nm dataset, calibration images and maps belong in
data/raw_data/40nm_AuNP/calibration. Independent LoD-validation data belong in
the sibling LoD_validation folder; unlabeled test images can be kept in inference.
Run process_data_40nm_AuNP before process_empirical_lod_40nm_AuNP. Figure S7
plots the empirical response distribution; Figure S8 contains the additional
80 nm and single-strip calibration examples.

Processed data:
---------------

The data/processed_data/ folder is generated output and is not tracked on GitHub because processed .mat files can be large. To regenerate these files, run the relevant processing scripts in code/.

Software and data availability:
-------------------------------

The LFAnalytics software can be used directly from this repository. An earlier software-only release is archived separately on Zenodo. Large generated data files and full reproducibility data may be archived separately on Zenodo.

The bundled heteroscedastic GP functions match GP_heteroscedasticity v4.0.1
(https://doi.org/10.5281/zenodo.23510560). This version constrains the variance
GP length scale using the spacing between distinct standardized predictor
levels, unless an explicit lower bound is supplied.

System Requirements:
--------------------

The code was developed and tested in MATLAB R2022a. Required MATLAB toolboxes:

- Image Processing Toolbox
- Statistics and Machine Learning Toolbox
- Optimization Toolbox

Contact:
--------

For questions or reproducibility inquiries, contact:
Carl Emil Aae Eskildsen
