README - Code Folder

This folder contains MATLAB code for automated lateral flow assay image analysis, test-line quantification, uncertainty-aware calibration modeling, graphical user interface operation, and export of calibration results.

Contents:
---------

code/
  |--- run_LFApp.m
  |      - Launcher script for opening LFApp and adding the code and functions folders to the MATLAB path.
  |
  |--- LFApp.m
  |      - Graphical user interface for loading image folders or concentration-response tables, extracting test-line responses, fitting calibration models, estimating LoD and QDR, optionally estimating bootstrap LoD confidence intervals, and exporting results.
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
  |      - Processes single-strip lateral flow assay images (phone image acquisition, one strip per image).
  |
  |--- functions/
         |--- processLFA.m
         |      - Main image-loading and strip-detection function for scanner-acquired or image-folder inputs.
         |
         |--- deskewStrips.m
         |      - Deskews cropped strip images using the orientation of the detected strip mask.
         |
         |--- computeBlankLatent.m
         |      - Estimates the blank/background latent direction from zero-concentration strips.
         |
         |--- computeTestlineLatent.m
         |      - Estimates the test-line latent direction from high-concentration strips after blank/background deflation.
         |
         |--- detectTestlineMasks.m
         |      - Detects test-line regions using score maps, baseline-corrected column profiles, a data-driven position prior, and peak search.
         |
         |--- standardizeTestlineMask.m
         |      - Places standardized rectangular quantification windows used to extract mean score-map responses.
         |
         |--- GP_heteroscedasticity.m
         |      - Fits the heteroscedastic Gaussian process calibration model and returns predictive mean and uncertainty estimates.
         |
         |--- estimate_QDR.m
         |      - Estimates the quantifiable dynamic range from the predictive calibration model, LoD threshold, monotonicity, and concentration-domain precision criterion.
         |
         |--- export_data.m
         |      - Exports calibration data, model estimates, metadata, and figure outputs from the software workflow.
         |
         |--- setNiceLogTicks.m
         |      - Formats logarithmic axes for calibration and performance plots.
         |
         |--- not_so_tight.m
                - Utility function for adjusting figure axes and layout.

Usage:
------

- To process scanner-acquired datasets with multiple strips per image, run:
      process_data_40nm_AuNP.m
      process_data_80nm_AuNP.m

- To process an imported concentration/intensity table without image analysis, run:
      process_data_80nm_10_AuNP_conc_int_table.m

- To process single-strip images, run:
      process_data_single_LFA_images.m

- To use the graphical user interface, run:
      run_LFApp.m

Notes:
------

- Scripts assume that the repository folder structure is preserved.
- Raw input data are stored in ../data/raw_data/.
- Processed outputs are saved in ../data/processed_data/.
- GUI exports are saved to the user-selected export folder and include calibration plots, calibration data, model-estimate grids, and model metadata.
- LoD bootstrap confidence intervals are optional in LFApp and are controlled by the LoD bootstrap replicate setting. The default is 0 replicates, meaning bootstrapping is off until enabled.
- Figure-specific plotting scripts are stored in the relevant subfolders under ../figures/.

System Requirements:
--------------------

- The code was developed and tested in MATLAB R2022a.
- To run the scripts and graphical user interface, you need:
      - MATLAB R2022a or later
      - Image Processing Toolbox
      - Statistics and Machine Learning Toolbox
      - Optimization Toolbox

Contact:
--------

For questions or reproducibility inquiries, contact:
Carl Emil Aae Eskildsen