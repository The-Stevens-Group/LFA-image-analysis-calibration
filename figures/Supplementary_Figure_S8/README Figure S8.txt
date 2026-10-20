Figure S8: Additional calibration examples

Run MATLAB from the repository root with code/ and code/functions/ on the path.
Generate the processed data before running each panel script:

S8A: code/process_data_80nm_AuNP.m
     Reads data/raw_data/80nm_10_AuNP/.
     Saves data/processed_data/80nm_AuNP/processed_80nm_AuNP.mat.
     Plot: Figure_S8A/code/make_Figure_S8A.m.

S8B: code/process_data_80nm_10_AuNP_conc_int_table.m
     Reads data/raw_data/80nm_10_AuNP_conc_int_table/calibration_input.csv.
     Saves data/processed_data/80nm_10_AuNP_conc_int_table/
     processed_80nm_10_AuNP_conc_int_table.mat.
     Plot: Figure_S8B/code/make_Figure_S8B.m.

S8C: code/process_data_single_LFA_images.m
     Reads data/raw_data/Single LFA Images/ and its concentration lookup.
     Saves data/processed_data/Single LFA Images/processed_single_LFA_images.mat.
     Plot: Figure_S8C/code/make_Figure_S8C.m.

The panel scripts load processed results and export SVGs to their respective
raw_figure folders.

The final Figure S8 layout is assembled and adjusted in Inkscape and saved as
SVG/TIFF. Figure S7 presents the separate empirical 40 nm LoD assessment.
