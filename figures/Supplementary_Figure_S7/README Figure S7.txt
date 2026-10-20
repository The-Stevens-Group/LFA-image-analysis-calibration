Figure S7: Empirical assessment near the 40 nm AuNP LoD

Run from the repository root with code/ and code/functions/ on the MATLAB path:

1. code/process_data_40nm_AuNP.m
2. code/process_empirical_lod_40nm_AuNP.m
3. figures/Supplementary_Figure_S7/code/make_Figure_S7.m

Inputs:
-------

Independent images and concentration maps in data/raw_data/40nm_AuNP/LoD_validation.
Image quantification and LC use the saved calibration without refitting.

Processed data:
---------------

Saved under data/processed_data/40nm_AuNP/LoD_validation/:
- empirical_lod_40nm_AuNP.mat: processed responses, summaries and density curves.
- strip_responses_and_predictions.csv: results for individual strips.
- empirical_lod_summary.csv: results by concentration.

Figure:
-------

The normal distribution is fitted to empirical responses using maximum-likelihood
SD. Shading and its percentage label show the fitted probability below LC.
The label is read from the processed summary, not entered manually.
Strips must be independent physical replicates; a single concentration assesses
detection at that concentration rather than establishing a new LoD.

Outputs: raw_figure/Figure_S7.svg and raw_figure/Figure_S7.png.
