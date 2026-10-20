README - Figures Folder

This folder contains main-text and supplementary figure folders for the manuscript.

Contents:
---------

Figure_*/
  Main-text figure folders.

Supplementary_Figure_*/
  Supplementary figure folders.

Each figure folder may contain:
- assembled figure files
- subfigure folders
- figure-specific MATLAB scripts
- raw exported subfigure files

Regenerating figures:
---------------------

Some figure scripts depend on processed .mat files stored under ../data/processed_data/. These processed files are generated outputs and are not tracked on GitHub.

Before regenerating figures, first run the relevant processing scripts in ../code/:

      process_data_40nm_AuNP
      process_empirical_lod_40nm_AuNP
      process_data_80nm_AuNP
      process_data_80nm_10_AuNP_conc_int_table
      process_data_single_LFA_images

After the required processed data have been generated, run the figure-specific MATLAB scripts located in the corresponding figure subfolders.

Run processing and figure scripts with MATLAB's current folder at the repository
root and code/ and code/functions/ on the MATLAB path. For Figure S7, run the
40 nm calibration processor first, then the empirical LoD-validation processor.

Figure/data mapping:
--------------------

- Figure 3 and supplementary Figures S4-S6 use the processed 40 nm calibration.
- Figure 4 uses its included observations (fitMask), fitted GP, LoD and QDR.
- Figure S7 loads the empirical response densities and fixed LC from
  data/processed_data/40nm_AuNP/LoD_validation/empirical_lod_40nm_AuNP.mat.
- Figure S8A, S8B and S8C use the 80 nm scanner, 80 nm table and single-strip
  processed bundles, respectively.

Figure scripts load processed results without refitting the calibration.
See each figure folder's README for its inputs and outputs.

Notes:
------

- Figure scripts assume that the repository folder structure is preserved.
- Raw figure exports and assembled SVG files are included where relevant.
- If a figure script cannot find a processed .mat file, regenerate the required processed data using the corresponding processing script in ../code/.
