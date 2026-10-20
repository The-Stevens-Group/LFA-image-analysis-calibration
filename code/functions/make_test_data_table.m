function T = make_test_data_table(fileIDs, actual, predicted, intensity, outlierFlags, concUnit, qdrConc, inferenceStatus)
% One row per independent test strip, including excluded/unplottable samples.
% Keep predictions for known and unknown samples. Plot known samples at their
% supplied concentration. QDR status qualifies predictions without suppressing them.
    if nargin < 7, qdrConc = []; end
    if nargin < 8, inferenceStatus = strings(0,1); end
    intensity = intensity(:);
    n = numel(intensity);
    actual = actual(:);
    predicted = predicted(:);
    fileIDs = string(fileIDs(:));
    outlierFlags = logical(outlierFlags(:));
    assert(numel(fileIDs) == n && numel(actual) == n && ...
        numel(predicted) == n && numel(outlierFlags) == n, ...
        'make_test_data_table:SizeMismatch', 'Test arrays must have one entry per strip.');

    known = isfinite(actual) & actual >= 0;
    concentration = actual;
    concentration(~known) = predicted(~known);
    source = repmat("unavailable", n, 1);
    source(known) = "actual";
    hasPrediction = isfinite(predicted) & predicted >= 0;
    source(~known & hasPrediction) = "predicted";
    status = repmat("outside_inference_range", n, 1);
    status(hasPrediction) = "predicted";
    if ~isempty(inferenceStatus)
        assert(numel(inferenceStatus) == n, ...
            'make_test_data_table:SizeMismatch', 'Inference status must have one entry per strip.');
        status = string(inferenceStatus(:));
    end
    status(~isfinite(intensity)) = "invalid_intensity";
    qdrStatus = repmat("no_prediction", n, 1);
    qdrStatus(hasPrediction) = "QDR_unavailable";
    if numel(qdrConc) == 2 && all(isfinite(qdrConc)) && ...
            qdrConc(1) >= 0 && qdrConc(2) >= qdrConc(1)
        qdrStatus(hasPrediction) = "within_QDR";
        qdrStatus(hasPrediction & predicted < qdrConc(1)) = "below_QDR";
        qdrStatus(hasPrediction & predicted > qdrConc(2)) = "above_QDR";
    end
    included = ~outlierFlags & isfinite(intensity);
    stripInFile = zeros(n, 1);
    for k = 1:n
        stripInFile(k) = nnz(fileIDs(1:k) == fileIDs(k));
    end
    T = table((1:n)', fileIDs, stripInFile, actual, predicted, concentration, ...
        source, repmat(string(concUnit), n, 1), intensity, outlierFlags, included, status, ...
        'VariableNames', {'strip_index','source_file','strip_in_file', ...
        'actual_concentration','predicted_concentration','plotted_concentration', ...
        'concentration_source','concentration_unit','testline_int','outlier_flag', ...
        'included','inference_status'});
    T.qdr_status = qdrStatus;
end
