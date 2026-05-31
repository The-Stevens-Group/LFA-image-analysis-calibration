README - Data Folder

This folder contains raw and processed datasets used for lateral flow assay image analysis, test-line quantification, and calibration modeling.

Contents:
---------

data/
  |--- raw_data/
  |      |--- 40nm_AuNP/
  |      |      - Raw scanner-acquired images for the 40 nm AuNP lateral flow assay dataset (scanner, multiple strips per image).
  |      |      - Each .tif image has an associated .xlsx concentration-layout file.
  |      |
  |      |--- 80nm_10_AuNP/
  |      |      - Raw scanner-acquired image for the 80 nm AuNP lateral flow assay dataset (scanner, multiple strips per image).
  |      |      - The .tif image has an associated .xlsx concentration-layout file.
  |      |
  |      |--- 80nm_10_AuNP_conc_int_table/
  |      |      - Imported concentration-response data for the 80 nm AuNP assay.
  |      |      - Contains calibration_input.csv for direct calibration without image analysis.
  |      |      - The ImageJ results folder contains externally extracted intensity values.
  |      |
  |      |--- Single LFA Images/
  |      |      - Raw single-strip lateral flow assay images (phone image acquisition, one strip per image).
  |      |      - Concentration metadata are stored in LFA Concentrations.xlsx.
  |      |
  |      |--- do not include/
  |             - Internal material that is not part of the reproducibility dataset.
  |
  |--- processed_data/
         |--- 40nm_AuNP/
         |      - Processed output for the 40 nm AuNP scanner-acquired dataset.
         |      - Main file: processed_40nm_AuNP.mat
         |
         |--- 80nm_AuNP/
         |      - Processed output for the 80 nm AuNP scanner-acquired dataset.
         |      - Main file: processed_80nm_AuNP.mat
         |
         |--- 80nm_10_AuNP_conc_int_table/
         |      - Processed output for the 80 nm AuNP pre-extracted concentration-response table dataset.
         |      - Main file: processed_80nm_10_AuNP_conc_int_table.mat
         |
         |--- Single LFA Images/
                - Processed output for the single-strip phone-image dataset.
                - Main file: processed_single_LFA_images.mat

Usage:
------

- Raw scanner-acquired datasets with multiple strips per image are processed using:
      ../code/process_data_40nm_AuNP.m
      ../code/process_data_80nm_AuNP.m

- Imported concentration-response table data are processed using:
      ../code/process_data_80nm_10_AuNP_conc_int_table.m

- Single-strip phone-image data are processed using:
      ../code/process_data_single_LFA_images.m

Notes:
------

- The folder structure should be preserved for the processing scripts to run without modification.
- Concentration-layout files are required for assigning concentrations to strips in scanner-acquired images.
- Processed .mat files are used for figure generation, calibration modeling, and software demonstration.
- The processed data include model outputs used to estimate LoD, QDR, and figure-ready regression results.

Contact:
--------

For questions or reproducibility inquiries, contact:
Carl Emil Aae Eskildsen