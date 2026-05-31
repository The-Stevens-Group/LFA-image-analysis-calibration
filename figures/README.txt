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
      process_data_80nm_AuNP
      process_data_80nm_10_AuNP_conc_int_table
      process_data_single_LFA_images

After the required processed data have been generated, run the figure-specific MATLAB scripts located in the corresponding figure subfolders.

Notes:
------

- Figure scripts assume that the repository folder structure is preserved.
- Raw figure exports and assembled SVG files are included where relevant.
- If a figure script cannot find a processed .mat file, regenerate the required processed data using the corresponding processing script in ../code/.
