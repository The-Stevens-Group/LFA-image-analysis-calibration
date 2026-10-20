README - Functions Folder

Reusable MATLAB functions called by LFAnalytics, processing scripts and figure scripts.
For arguments and outputs, see each function's help text.

Image analysis:
---------------

processLFA.m                    - Load images, extract strips and assign concentrations.
deskewStrips.m                  - Align extracted strips and create strip masks.
computeBlankLatent.m            - Estimate the blank-image representation.
computeTestlineLatent.m         - Estimate the test-line representation.
detectTestlineMasks.m           - Locate calibration test lines and build score maps.
detectTestlineMasksInference.m  - Locate test lines using the saved calibration representation.
standardizeTestlineMask.m       - Apply a consistent test-line quantification window.

Calibration:
------------

GP_heteroscedasticity_fit.m     - Fit the calibration mean and response-variance models.
GP_heteroscedasticity_predict.m - Predict responses and associated uncertainty.
estimate_QDR.m                 - Estimate the quantifiable dynamic range.
bootstrap_lod.m                - Estimate a LoD confidence interval by stratified resampling.

Test data and export:
---------------------

make_test_data_table.m         - Assemble test-sample results and status flags.
plot_test_data.m               - Add test samples to calibration plots.
export_data.m                  - Export calibration figures, results and test data.

Plot formatting:
----------------

setNiceLogTicks.m              - Format concentration-axis ticks.
not_so_tight.m                 - Adjust plot margins.
