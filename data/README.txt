README - Data Folder

This folder contains raw input data and metadata used for lateral flow assay image analysis, test-line quantification, and calibration modelling.

Contents:
---------

raw_data/
  Raw images, concentration-layout files, concentration-response tables, and metadata required by the processing scripts.

processed_data/
  Generated processed .mat files. This folder is created locally by the processing scripts and is not tracked on GitHub.

Raw-data structure:
-------------------

40nm_AuNP/
  calibration/: scanner images and matching concentration maps used to fit
    the image representation, GP calibration, LC, LoD and QDR.
  LoD_validation/: independent images and matching maps used to assess
    detection against the fixed calibration LC.
  inference/: example images for concentration prediction in LFAnalytics;
    concentration maps are optional for unknown samples.

The unlabeled inference/8.88_01.tif is copied from the calibration folder to
demonstrate unknown-concentration input; it is not an independent validation
sample. The 23.28 ng/mL inference example uses the LoD-validation image and
does not constitute a second independent experiment.

80nm_10_AuNP/
  Raw scanner-acquired images read by process_data_80nm_AuNP.m.
  Each image has an associated concentration-layout file.

80nm_10_AuNP_conc_int_table/
  Imported concentration-response data for the 80 nm AuNP assay.
  Contains calibration_input.csv for direct calibration without image analysis.

Single LFA Images/
  Raw single-strip lateral flow assay images with one strip per image.
  Concentration metadata are stored in LFA Concentrations.xlsx.

Generating processed data:
--------------------------

Processed .mat files are not tracked on GitHub because they are generated outputs
and may be large. From the repository root, add code/ and code/functions/ to the
MATLAB path and run the relevant scripts:

      process_data_40nm_AuNP
      process_empirical_lod_40nm_AuNP
      process_data_80nm_AuNP
      process_data_80nm_10_AuNP_conc_int_table
      process_data_single_LFA_images

The scripts create the required processed_data/ subfolders automatically if they do not already exist.

The 40 nm calibration bundle is saved as
processed_data/40nm_AuNP/processed_40nm_AuNP.mat. Run its processing script before
the empirical LoD-validation script, which saves a MAT bundle and two CSV files
under processed_data/40nm_AuNP/LoD_validation/.

Notes:
------

- The repository folder structure should be preserved for the processing scripts to run without modification.
- Concentration-layout files are required for assigning concentrations to strips in scanner-acquired images.
- Processed .mat files are used by several figure-generation scripts.
- Large processed outputs should be regenerated locally or obtained from the associated data archive, if provided.
