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
  Raw scanner-acquired images for the 40 nm AuNP lateral flow assay dataset.
  Each image has an associated concentration-layout file.

80nm_AuNP/
  Raw scanner-acquired images for the 80 nm AuNP lateral flow assay dataset.
  Each image has an associated concentration-layout file.

80nm_10_AuNP/
  Raw scanner-acquired images for the 80 nm AuNP concentration-response dataset.
  Each image has an associated concentration-layout file.

80nm_10_AuNP_conc_int_table/
  Imported concentration-response data for the 80 nm AuNP assay.
  Contains calibration_input.csv for direct calibration without image analysis.

Single LFA Images/
  Raw single-strip lateral flow assay images with one strip per image.
  Concentration metadata are stored in LFA Concentrations.xlsx.

Generating processed data:
--------------------------

Processed .mat files are not tracked on GitHub because they are generated outputs and may be large. To generate them locally, run the relevant scripts in ../code/:

      process_data_40nm_AuNP
      process_data_80nm_AuNP
      process_data_80nm_10_AuNP_conc_int_table
      process_data_single_LFA_images

The scripts create the required processed_data/ subfolders automatically if they do not already exist.

Notes:
------

- The repository folder structure should be preserved for the processing scripts to run without modification.
- Concentration-layout files are required for assigning concentrations to strips in scanner-acquired images.
- Processed .mat files are used by several figure-generation scripts.
- Large processed outputs should be regenerated locally or obtained from the associated data archive, if provided.
