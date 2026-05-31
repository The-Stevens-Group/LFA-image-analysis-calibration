README - LFA Image Analysis and Calibration Repository

This repository contains MATLAB code, raw/example data, figure-generation scripts, tables, and exported example outputs associated with the manuscript:
"Data Analytical Tools for Robust Lateral Flow Assay Development: Automated Image Analysis and Uncertainty-Aware Calibration"

The repository serves two purposes:
1. To provide the LFApp graphical user interface for automated LFA image analysis and uncertainty-aware calibration.
2. To provide the code and file structure needed to reproduce the analyses and figures reported in the manuscript.

Contents:
---------

code/
  MATLAB source code, LFApp GUI, processing scripts, and helper functions.

data/
  Raw input data and metadata required by the processing scripts.
  Processed .mat files are not tracked on GitHub and are generated locally.

figures/
  Figure-specific MATLAB scripts and assembled figure files.

tables/
  Supplementary table files.

export/
  Example outputs exported by LFApp.

Usage:
------

To launch LFApp, open MATLAB in the code/ folder and run:

      run_LFApp

To reproduce manuscript figures from the GitHub repository:

1. Run the relevant processing scripts in code/ to generate processed .mat files.
2. The processing scripts create the required data/processed_data/ subfolders automatically.
3. Run the figure-specific scripts located in the corresponding figures/ subfolders.

Processed data:
---------------

The data/processed_data/ folder is generated output and is not tracked on GitHub because processed .mat files can be large. To regenerate these files, run the relevant processing scripts in code/.

Software and data availability:
-------------------------------

The LFApp software can be used directly from this repository. A software-only archive of LFApp is provided separately on Zenodo. Large generated data files and full reproducibility data may be archived separately on Zenodo.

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
