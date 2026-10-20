classdef LFAnalytics < handle
    % Simple MATLAB UI for LFAnalytics.
    %
    % How to use:
    % 1) Save this file as LFAnalytics.m
    % 2) In MATLAB, run: app = LFAnalytics;
    % 3) Click "Browse..." to select your data folder (e.g., data/raw_data/120nm_10_PtNC)
    % 4) Click "Run Pipeline". The left pane shows the first loaded strip; the right
    % pane shows the final GP fit plot.

    properties (Access = private)
        % UI components
        UIFigure matlab.ui.Figure
        Grid matlab.ui.container.GridLayout % main 3x3 grid
        ControlPanel matlab.ui.container.Panel % spans row 1, cols 1-3
        DataLabel matlab.ui.control.Label
        DataField matlab.ui.control.EditField
        BrowseButton matlab.ui.control.Button
        RunButton matlab.ui.control.Button
        SettingsButton matlab.ui.control.Button
        ExportButton matlab.ui.control.Button

        % Test-data UI components
        TestDataLabel matlab.ui.control.Label
        TestDataField matlab.ui.control.EditField
        TestBrowseButton matlab.ui.control.Button
        OverlayTestButton matlab.ui.control.Button

        WindowParams struct = struct( ...
            'windows_bar_ofst', 100, ...
            'height_ofst', 150, ...
            'width_porp', 0.7 ...
        );


        % Header row (row 2): navigator hint + global status
        NavHintLabel matlab.ui.control.Label % over navigator
        StatusLabel matlab.ui.control.Label % over image/plot


        % Row 3 content: navigator (col 1), image (col 2), plot (col 3)
        FileList matlab.ui.control.ListBox
        ImageAxes matlab.ui.control.UIAxes
        PlotAxes matlab.ui.control.UIAxes

        % Data
        ImageFiles string = strings(0,1) % absolute paths
        ImageDir string = "" % chosen directory


        % Cached pipeline inputs/outputs
        RawStrips
        x
        BBoxes double = []          % Mx4 [x y w h] for all strips
        FileIDs cell = {}

        % Control logics
        NeedsReloadProcessLFA logical = true   % first run should load once
        LastLoadedDir string = ""

        CurrentBB0 double = []     % mapped bboxes for the currently previewed file
        CurrentIdxs double = []    % global indices for those boxes (into RawStrips/BBoxes)


        TestInt double = []  

        HasExtractedIntensities logical = false

        % Interactivity helpers for strip clicking
        RotatedStrips
        StripMasks

        StdTestlineMasks cell = {}   % Mx1 cell, each logical mask in STRIP coords
        ScoreMaps        cell = {}   % Mx1 cell, each 2D double score map (same size as strip)
        ScoreMapCLim     double = []   % [global_min, global_max] for consistent color scaling
        OutlierFlags struct = struct('auto',[],'override',[],'final',[])

        % User-configurable parameters for plotting
        PlotParams struct = struct( ...
            'alpha_error', 0.05, ...
            'beta_error',  0.05, ...
            'max_cv', 0.2, ...
            'figure_name', 'Calibration', ...
            'conc_unit', 'ng/mL', ...
            'overlay_QDR', true, ...
            'lod_bootstrap_reps', 10, ...
            'lod_bootstrap_seed', 1 ...
        );

        ExportParams struct = struct( ...
            'units_figure','centimeters', ...
            'def_w', 15, ...
            'def_h', 7, ...
            'export_format', 'svg', ...
            'resolution',  1200 ...
        );

        % Handles & indices for click-on-marker logic
        CalibrationUsedLineHandle matlab.graphics.chart.primitive.Line = matlab.graphics.chart.primitive.Line.empty
        CalibrationOutlierLineHandle matlab.graphics.chart.primitive.Line = matlab.graphics.chart.primitive.Line.empty

        % --- For right-click context menu on calibration markers ---
        CalContextMenu matlab.ui.container.ContextMenu
        MenuMarkOutlier  matlab.ui.container.Menu
        MenuUnmark     matlab.ui.container.Menu

        % Last-picked point (resolved at menu-open or left-click)
        LastClickedCalIdx   double = []   % index within USED (blue) points
        LastClickedGlobalIx double = []   % global strip index
        ModelDirty logical = false   % set true after user override; reset to false after Run

        % Varibles defined to support export
        Export_xx double = []
        Export_y_hat double = []
        Export_lower_bound double = []
        Export_upper_bound double = []

        Export_LC double = -Inf
        Export_LoD double = -Inf
        Export_LoD_boot_ci double = [NaN NaN]
        Export_LoD_boot_reps double = 0
        Export_LoD_boot_seed double = NaN

        Export_theta_main_hat double = []
        Export_theta_aux_hat double = []

        Export_kernel function_handle 

        Export_alpha_error double = -Inf
        Export_beta_error double = -Inf
        Export_max_cv double = -Inf

        Export_overlay_QDR logical = false
        Export_figure_name string = ''
        Export_conc_unit string = ''

        Export_qdr_x double = []
        Export_qdr_conc double = -Inf

        
        % ---------- Test / inference data ----------
        % Original test image files
        TestImageFiles string = strings(0,1)
        TestImageDir string = ""

        % Cropped test strips
        TestRawStrips = {}
        TestBBoxes double = []
        TestFileIDs cell = {}

        % Image-processing results for test strips
        TestRotatedStrips = {}
        TestStripMasks = {}
        TestStdTestlineMasks cell = {}
        TestScoreMaps cell = {}

        TestSampleInt double = []
        TestOutlierFlags logical = []
        LastClickedTestIdx double = []
        TestOverlayVisible logical = false
        
        % Actual concentrations, if supplied with the test data.
        % NaN means the concentration is unknown.
        TestActualConc double = []

        % Predicted concentrations for all independent test samples
        TestPredictedConc double = []
        TestInferenceStatus string = strings(0,1)

        % True if usable test data have been loaded/processed
        HasTestData logical = false

        % True if at least some test samples have supplied concentrations
        TestHasKnownConcentrations logical = false

        % Bounding-box cache for the currently displayed test image
        TestCurrentBB0 double = []
        TestCurrentIdxs double = []

        % Dataset currently displayed in ImageAxes: "fit" or "test"
        CurrentPreviewDataset string = "fit"

        % Plot handle for overlaid test points
        TestPlotHandle matlab.graphics.chart.primitive.Line = ...
            matlab.graphics.chart.primitive.Line.empty

        % ---------- Cached calibration image model ----------
        CalBlankLatent double = []
        CalBlankMean double = []
        CalTestlineLatent double = []
        CalBrightMeanDefl double = []

        CalPriorBins double = []
        CalPriorRel double = []

        % Calibration-derived standardized test-line dimensions
        CalTestlineWidth double = NaN
        CalTestlineHeight double = NaN

        % Indicates that the calibration pipeline completed successfully
        HasCalibrationModel logical = false

        % ---------- Combined FIT / TEST navigator ----------
        FileListDatasetType string = strings(0,1)
        FileListDatasetIndex double = []

        

        % Paths (initialized later)
        projectRoot string
        codePath string
        fnPath string

        % Window positioning
        qdrEdgeColor = [0.10 0.50 0.10];
    end

    % ---------- Public constructor ----------
    methods
        function self = LFAnalytics()
            % Add paths automatically
            % Compute paths at runtime
            self.projectRoot = fileparts(mfilename('fullpath'));
            self.codePath    = fullfile(self.projectRoot, '');
            self.fnPath      = fullfile(self.codePath, 'functions');

            % Add paths automatically
            addpath(self.projectRoot);
            addpath(self.codePath);
            addpath(self.fnPath);

            % Build the UI and set an initial status message
            self.buildUI_();
        
        end
    end

    methods (Access = private)
        function buildUI_(self)
            % --- Figure ---
            scrsz = get(groot, 'ScreenSize');

            wp = self.WindowParams;
            pos = [1, wp.windows_bar_ofst, scrsz(3), scrsz(4)-wp.height_ofst];
            self.UIFigure = uifigure('Name','LFAnalytics','Position',pos);
            % flip the figure pointer to 'hand'
            self.UIFigure.WindowButtonMotionFcn = @(src,evt) self.onPointerMove_(src,evt);
            
            self.UIFigure.Color = [1 1 1];

            % --- Main Grid ---
            % 3 rows: controls (fixed) + headers (fixed) + content (flex)
            % 3 columns: navigator (fixed 260 px), image (7x), plot (5x)
            self.Grid = uigridlayout(self.UIFigure,[3 3]);
            %self.Grid.RowHeight = {80, 28, '1x'};
            self.Grid.RowHeight = {120, 28, '1x'};
            self.Grid.ColumnWidth = {260, '7x', '5x'};
            self.Grid.Padding = [10 10 10 10];
            self.Grid.RowSpacing = 8; self.Grid.ColumnSpacing = 10;

            % --- Control Panel (row 1) ---
            self.ControlPanel = uipanel(self.Grid,'Title','Controls');
            self.ControlPanel.Layout.Row = 1; self.ControlPanel.Layout.Column = [1 3];
            self.ControlPanel.FontWeight = 'bold';
            self.ControlPanel.BackgroundColor = [1 1 1];

            % g = uigridlayout(self.ControlPanel,[1 6]);
            % g.RowHeight = {30};
            % g.ColumnWidth = {90, '1x', 120, 140, 140, 140};
            % g.Padding = [10 10 10 10]; g.RowSpacing = 8; g.ColumnSpacing = 8;

            g = uigridlayout(self.ControlPanel,[2 6]);

            g.RowHeight = {30, 30};
            g.ColumnWidth = {90, '1x', 120, 140, 140, 140};

            g.Padding = [10 10 10 10];
            g.RowSpacing = 8;
            g.ColumnSpacing = 8;


            self.DataLabel = uilabel(g,'Text','Data folder:');
            self.DataLabel.Layout.Row = 1; self.DataLabel.Layout.Column = 1;


            self.DataField = uieditfield(g,'text');
            self.DataField.Placeholder = 'e.g. C:/.../data/raw_data/120nm_10_PtNC';
            self.DataField.Layout.Row = 1; self.DataField.Layout.Column = 2;
            self.DataField.Editable = 'off';


            self.BrowseButton = uibutton(g,'Text','Browse...','ButtonPushedFcn',@(s,e) self.onBrowse_());
            self.BrowseButton.Layout.Row = 1; self.BrowseButton.Layout.Column = 3;


            self.RunButton = uibutton(g,'Text','Run Pipeline','ButtonPushedFcn',@(s,e) self.onRun_());
            self.RunButton.Layout.Row = 1; self.RunButton.Layout.Column = 4;
            self.RunButton.FontWeight = 'bold';

            self.SettingsButton = uibutton(g, 'Text','Settings', 'ButtonPushedFcn', @(s,e) self.onConfig_());
            self.SettingsButton.Layout.Row = 1;
            self.SettingsButton.Layout.Column = 5;

            self.ExportButton = uibutton(g,'Text','Export','ButtonPushedFcn',@(s,e) self.onExportPlots_());
            self.ExportButton.Layout.Row = 1; self.ExportButton.Layout.Column = 6;
            self.ExportButton.IconAlignment = 'left';
            
            self.ExportButton.Enable = 'off';

            % ---------- Test data controls ----------

            self.TestDataLabel = uilabel(g, 'Text', 'Test data folder:');
            self.TestDataLabel.Layout.Row = 2;
            self.TestDataLabel.Layout.Column = 1;


            self.TestDataField = uieditfield(g, 'text');
            self.TestDataField.Placeholder = ...
                'e.g. C:/.../data/raw_data/Test Samples';
            self.TestDataField.Layout.Row = 2;
            self.TestDataField.Layout.Column = 2;
            self.TestDataField.Editable = 'off';


            self.TestBrowseButton = uibutton(g, ...
                'Text', 'Browse...', ...
                'ButtonPushedFcn', @(s,e) self.onBrowseTest_());

            self.TestBrowseButton.Layout.Row = 2;
            self.TestBrowseButton.Layout.Column = 3;

            % Test loading is unavailable until calibration has been run
            self.TestBrowseButton.Enable = 'off';


            self.OverlayTestButton = uibutton(g, ...
                'Text', 'Overlay Test Points', ...
                'ButtonPushedFcn', @(s,e) self.onOverlayTest_());

            self.OverlayTestButton.Layout.Row = 2;
            self.OverlayTestButton.Layout.Column = 4;

            % No test results exist initially
            self.OverlayTestButton.Enable = 'off';


            % --- Header row (row 2) ---
            % Left header: hint above navigator
            self.NavHintLabel = uilabel(self.Grid,'Text','Click a file in the following to preview');
            self.NavHintLabel.Layout.Row = 2; self.NavHintLabel.Layout.Column = 1;
            self.RunButton.FontWeight = 'bold';
            self.NavHintLabel.HorizontalAlignment = 'left';


            % Right header: status above image/plot spaGive nning columns 2-3
            self.StatusLabel = uilabel(self.Grid,'Text','Status: Ready.');
            self.StatusLabel.Layout.Row = 2; self.StatusLabel.Layout.Column = 2;
            self.StatusLabel.FontWeight = 'bold';
            self.StatusLabel.HorizontalAlignment = 'center';
            self.StatusLabel.FontColor = [0 0 0.5]; 


            % --- Navigator (row 3, col 1) ---
            self.FileList = uilistbox(self.Grid,'ValueChangedFcn',@(s,e) self.onSelectFile_());
            self.FileList.Layout.Row = 3; self.FileList.Layout.Column = 1;
            self.FileList.Multiselect = false;
            self.FileList.Items = {};
            self.FileList.FontName = 'Consolas';


            % --- Image Axes (row 3, col 2) ---
            self.ImageAxes = uiaxes(self.Grid);
            self.ImageAxes.Layout.Row = 3; self.ImageAxes.Layout.Column = 2;
            xlabel(self.ImageAxes,''); ylabel(self.ImageAxes,'');
            self.ImageAxes.Box = 'on';
            axis(self.ImageAxes,'image');
            pbaspect(self.ImageAxes,[7 5 1]);

            % enable click picking on the image
            self.ImageAxes.PickableParts = 'all';
            self.ImageAxes.ButtonDownFcn = @(s,e) self.onImageClick_(s,e);



            % --- Plot Axes (row 3, col 3) ---
            self.PlotAxes = uiaxes(self.Grid);
            self.PlotAxes.Layout.Row = 3; self.PlotAxes.Layout.Column = 3;
            title(self.PlotAxes, sprintf('Final fit / confidence\n'));
            xlabel(self.PlotAxes, self.concentrationAxisLabel_(self.PlotParams.conc_unit));
            ylabel(self.PlotAxes,'Intensity');
            grid(self.PlotAxes,'on'); box(self.PlotAxes,'on');


        end

        function onBrowse_(self)
            oldWS = self.UIFigure.WindowStyle;
            try
                self.UIFigure.WindowStyle = 'normal';
                drawnow;
            catch
            end

            d = uigetdir(pwd,'Select LFA data folder');
            try
                self.UIFigure.WindowStyle = oldWS;
                drawnow;
            catch
            end
            self.bringToFront_();

            if isnumeric(d) && d == 0
                return; % canceled
            end

            % clear previous stuff
            self.clearAllState_()
            disp("[" + string(datetime('now','Format','yyyy-MM-dd HH:mm:ss')) + ...
                "] Loading, please don't press anything...");

            self.ImageDir = string(d);
            self.DataField.Value = char(self.ImageDir);
            self.populateFileList_();

            % mark that a fresh run should re-execute processLFA
            self.NeedsReloadProcessLFA = true;
        end

        function onBrowseTest_(self)

            % Test data can only be loaded after a valid calibration run
            if ~self.HasCalibrationModel
                uialert(self.UIFigure, ...
                    'Please run the calibration pipeline before loading test data.', ...
                    'Calibration required');
                return;
            end

            % Temporarily allow the folder-selection dialog to appear normally
            oldWS = self.UIFigure.WindowStyle;

            try
                self.UIFigure.WindowStyle = 'normal';
                drawnow;
            catch
            end

            testDir = uigetdir(pwd, 'Select test data folder');

            try
                self.UIFigure.WindowStyle = oldWS;
                drawnow;
            catch
            end

            self.bringToFront_();

            % User cancelled
            if isnumeric(testDir) && testDir == 0
                return;
            end

            % -------------------------------------------------------------
            % Clear PREVIOUS TEST DATA only.
            %
            % Do NOT call clearAllState_() here because that would also
            % destroy the calibration/training model.
            % -------------------------------------------------------------
            self.resetTestState_();
            
            self.updateCombinedFileList_();
            self.onSelectFile_();

            % resetTestState_ disables the test browse button,
            % but the calibration model is still valid.
            self.TestBrowseButton.Enable = 'on';


            % Store selected folder
            self.TestImageDir = string(testDir);
            self.TestDataField.Value = char(self.TestImageDir);

            self.setBusy_('Loading test data...');
            disp("Loading test data...");

            try

                [testRawStrips, testX, testBBoxes, testFileIDs] = ...
                    processLFA(testDir, [], [], true);

            catch ME

                self.setReady_();

                uialert(self.UIFigure, ...
                    sprintf('Error loading test data:\n%s', ME.message), ...
                    'Test data error');

                % Keep test functionality available because calibration
                % itself is still valid.
                self.TestBrowseButton.Enable = 'on';

                return;
            end


            % Make sure something was actually detected
            if isempty(testRawStrips)

                self.setReady_();

                uialert(self.UIFigure, ...
                    'No valid LFA strips were detected in the selected test folder.', ...
                    'No test strips');

                self.TestBrowseButton.Enable = 'on';

                return;
            end


            % -------------------------------------------------------------
            % Store test dataset separately from calibration data
            % -------------------------------------------------------------
            self.TestRawStrips = testRawStrips;
            self.TestActualConc = testX(:);
            self.TestBBoxes = testBBoxes;
            self.TestFileIDs = testFileIDs;
            self.TestOutlierFlags = false(numel(testX), 1);

            % -------------------------------------------------------------
            % Process the loaded test strips using the calibration image model
            % -------------------------------------------------------------
            try
                self.processTestImages_();

            catch ME

                self.setReady_();

                uialert(self.UIFigure, ...
                    sprintf('Error processing test images:\n%s', ME.message), ...
                    'Test processing error');

                self.TestBrowseButton.Enable = 'on';

                return;

            end

            % -------------------------------------------------------------
            % Extract test-line intensities
            % -------------------------------------------------------------
            try

                self.setBusy_('Extracting test-line intensities...');
                disp("Extracting test-line intensities...");

                self.computeTestIntensities_();

                % ---------------------------------------------------------
                % Predict concentration ONLY for samples whose actual
                % concentration was not supplied.
                % ---------------------------------------------------------
                self.setBusy_('Evaluating test samples...');
                disp("Evaluating test samples...");

                self.predictTestConcentrations_();

            catch ME

                self.setReady_();

                uialert(self.UIFigure, ...
                    sprintf('Error evaluating test samples:\n%s', ME.message), ...
                    'Test inference error');

                self.TestBrowseButton.Enable = 'on';

                return;

            end


            % -------------------------------------------------------------
            % Build list of ORIGINAL image files in the test directory.
            %
            % This is separate from TestFileIDs:
            %   TestImageFiles = one entry per source image
            %   TestFileIDs    = one entry per detected strip
            % -------------------------------------------------------------
            exts = ["*.png", "*.jpg", "*.jpeg", "*.tif", "*.tiff", "*.bmp"];

            S = [];

            for k = 1:numel(exts)
                S = [S; dir(fullfile(self.TestImageDir, exts(k)))]; %#ok<AGROW>
            end

            if ~isempty(S)

                [~, order] = sort(lower({S.name}));
                S = S(order);

                self.TestImageFiles = strings(numel(S), 1);

                for k = 1:numel(S)
                    self.TestImageFiles(k) = ...
                        string(fullfile(S(k).folder, S(k).name));
                end

            else

                self.TestImageFiles = strings(0,1);

            end


            % -------------------------------------------------------------
            % Determine whether actual test concentrations were supplied
            % -------------------------------------------------------------
            self.TestHasKnownConcentrations = ...
                any(isfinite(self.TestActualConc));


            % Test images are loaded
            self.HasTestData = true;

            % The overlay must stay disabled until processing is complete
            self.OverlayTestButton.Enable = 'on';
            self.TestBrowseButton.Enable = 'on';

            % We will rebuild the combined FIT/TEST FileList below
            self.updateCombinedFileList_();
            self.onOverlayTest_();


            nTotal = numel(self.TestSampleInt);

            knownMask = isfinite(self.TestActualConc);

            predMask = isfinite(self.TestPredictedConc);

            failedMask = ~isfinite(self.TestPredictedConc);

            nKnown  = sum(knownMask);
            nPred   = sum(predMask);
            nFailed = sum(failedMask);

            if nFailed == 0

                self.setReady_(sprintf( ...
                    ['Test processing complete: %d strip(s), ', ...
                    '%d known concentration(s), %d predicted.'], ...
                    nTotal, nKnown, nPred));

            else

                self.setReady_(sprintf( ...
                    ['Test processing complete: %d strip(s), ', ...
                    '%d known, %d predicted, %d outside inference range.'], ...
                    nTotal, nKnown, nPred, nFailed));

            end

        end

        function updateCombinedFileList_(self)

            % -------------------------------------------------------------
            % Get fitting/training filenames
            % -------------------------------------------------------------
            fitNames = strings(numel(self.ImageFiles), 1);

            for k = 1:numel(self.ImageFiles)
                [~, name, ext] = fileparts(self.ImageFiles(k));
                fitNames(k) = string(name) + string(ext);
            end

            % -------------------------------------------------------------
            % BEFORE test data are loaded:
            % preserve original navigator appearance.
            %
            % Do NOT display [FIT].
            % -------------------------------------------------------------
            if isempty(self.TestImageFiles)

                self.FileList.Items = cellstr(fitNames);

                self.FileListDatasetType = ...
                    repmat("fit", numel(fitNames), 1);

                self.FileListDatasetIndex = ...
                    (1:numel(fitNames)).';

                if ~isempty(fitNames)
                    self.FileList.Value = char(fitNames(1));
                end

                return;
            end


            % -------------------------------------------------------------
            % AFTER test data have been loaded:
            %
            % FIT files always on TOP
            % TEST files always on BOTTOM
            % -------------------------------------------------------------

            testNames = strings(numel(self.TestImageFiles), 1);

            for k = 1:numel(self.TestImageFiles)
                [~, name, ext] = fileparts(self.TestImageFiles(k));
                testNames(k) = string(name) + string(ext);
            end


            fitDisplay  = "[FIT] "  + fitNames;
            testDisplay = "[TEST] " + testNames;

            displayItems = [
                fitDisplay
                testDisplay
            ];


            self.FileList.Items = cellstr(displayItems);


            % Dataset type for every displayed navigator item
            self.FileListDatasetType = [
                repmat("fit",  numel(fitNames), 1)
                repmat("test", numel(testNames), 1)
            ];


            % Dataset-local source-image index
            self.FileListDatasetIndex = [
                (1:numel(fitNames)).'
                (1:numel(testNames)).'
            ];


            % Default selection remains the first fitting image
            if ~isempty(displayItems)
                self.FileList.Value = char(displayItems(1));
            end

        end

        function invalidateTestPredictions_(self)

            % -------------------------------------------------------------
            % Remove plotted test markers
            % -------------------------------------------------------------
            if ~isempty(self.TestPlotHandle)

                validHandles = self.TestPlotHandle( ...
                    isvalid(self.TestPlotHandle));

                if ~isempty(validHandles)
                    delete(validHandles);
                end

            end

            self.TestPlotHandle = ...
                matlab.graphics.chart.primitive.Line.empty;


            % -------------------------------------------------------------
            % The measured TEST intensity remains valid.
            %
            % Only the inferred concentration depends on the GP fit.
            % -------------------------------------------------------------
            if isempty(self.TestActualConc)

                self.TestPredictedConc = [];

            else

                self.TestPredictedConc = ...
                    nan(size(self.TestActualConc));

            end


            % Test images/intensities are still cached, but the complete
            % inference result is no longer valid until the GP is refitted.
            self.TestInferenceStatus = repmat("calibration_needs_refit", ...
                numel(self.TestSampleInt), 1);
            self.HasTestData = false;


            % -------------------------------------------------------------
            % Disable test overlay until Run Pipeline is completed again
            % -------------------------------------------------------------
            if ~isempty(self.OverlayTestButton) && ...
            isvalid(self.OverlayTestButton)

                self.OverlayTestButton.Enable = 'off';

            end

        end

        function populateFileList_(self)
            if self.ImageDir == "" || ~isfolder(self.ImageDir)
                self.FileList.Items = {};
                self.ImageFiles = strings(0,1);
                return;
            end
            
            exts = ["*.png","*.jpg","*.jpeg","*.tif","*.tiff","*.bmp"];

            S = [];  % collect dir() structs
            for k = 1:numel(exts)
                S = [S; dir(fullfile(self.ImageDir, exts(k)))];
            end
            % Sort by name, then build full paths
            if isempty(S)
                self.FileList.Items = {};
                self.ImageFiles = strings(0,1);
                tablePath = self.findCalibrationTable_(self.ImageDir);
                if tablePath ~= ""
                    self.setStatus_(sprintf('Calibration table found: %s. Click Run Pipeline to fit.', tablePath));
                else
                    self.setStatus_('No image files found.');
                end
                return;
            end
            [~,idx] = sort(lower({S.name})); S = S(idx);
            self.ImageFiles = strings(numel(S),1);
            for i = 1:numel(S)
                self.ImageFiles(i) = string(fullfile(S(i).folder,S(i).name));
            end
            % self.FileList.Items = cellstr(string({S.name}));
            % self.FileList.Value = self.FileList.Items{1};
            % self.onSelectFile_();

            % Build navigator using the common helper.
            % If no test data exist, filenames remain unprefixed.
            self.updateCombinedFileList_();

            if ~isempty(self.FileList.Items)
                self.onSelectFile_();
            end
        end

        function processTestImages_(self)

            % -------------------------------------------------------------
            % Check that calibration image representation exists
            % -------------------------------------------------------------
            if isempty(self.CalBlankLatent) || ...
            isempty(self.CalBlankMean) || ...
            isempty(self.CalTestlineLatent) || ...
            isempty(self.CalBrightMeanDefl)

                error(['Calibration image model is unavailable. ', ...
                    'Run the calibration pipeline using image data first.']);
            end


            if isempty(self.CalPriorBins) || isempty(self.CalPriorRel)

                error('Calibration test-line spatial prior is unavailable.');

            end


            if ~isfinite(self.CalTestlineWidth) || ...
            ~isfinite(self.CalTestlineHeight)

                error('Calibration test-line window geometry is unavailable.');

            end


            if isempty(self.TestRawStrips)

                error('No test strips have been loaded.');

            end


            % -------------------------------------------------------------
            % Same image-processing parameters used during calibration
            % -------------------------------------------------------------
            maskThreshold = 30;
            minArea       = 1000;
            erosionRadius = 10;
            postBlurSigma = 2;


            % -------------------------------------------------------------
            % 1) Deskew test strips
            % -------------------------------------------------------------
            self.setBusy_('Deskewing test strips...');
            disp("Deskewing test strips...");


            [rotatedStrips, stripMasks] = ...
                deskewStrips( ...
                    self.TestRawStrips, ...
                    maskThreshold, ...
                    minArea, ...
                    erosionRadius);


            self.TestRotatedStrips = rotatedStrips;
            self.TestStripMasks    = stripMasks;


            % -------------------------------------------------------------
            % 2) Generate score maps and detector masks using the
            %    CALIBRATION representation
            % -------------------------------------------------------------
            self.setBusy_('Detecting test lines using calibration model...');
            disp("Detecting test lines using calibration model...");


            [scoreMaps, testlineMasks, ~, ~, ~, ~] = ...
                detectTestlineMasksInference( ...
                    rotatedStrips, ...
                    stripMasks, ...
                    self.CalBlankLatent, ...
                    self.CalBlankMean, ...
                    self.CalTestlineLatent, ...
                    self.CalBrightMeanDefl, ...
                    self.CalPriorBins, ...
                    self.CalPriorRel, ...
                    postBlurSigma, ...
                    self.CalTestlineWidth);


            self.TestScoreMaps = scoreMaps;


            % -------------------------------------------------------------
            % 3) Standardize test-line masks using CALIBRATION geometry
            % -------------------------------------------------------------
            self.setBusy_('Standardizing test-line masks...');
            disp("Standardizing test-line masks...");


            N = numel(testlineMasks);


            % These are NOT calibration outlier flags.
            %
            % For test/inference samples we use the positive, signed
            % calibration score direction.
            testOutlierFlags = false(N,1);


            % x is unused when fixed geometry is supplied, but it must
            % still have the correct length for the function's input check.
            dummyX = nan(N,1);


            [stdTestlineMasks, ~, ~] = ...
                standardizeTestlineMask( ...
                    testlineMasks, ...
                    scoreMaps, ...
                    testOutlierFlags, ...
                    dummyX, ...
                    self.CalTestlineWidth, ...
                    self.CalTestlineHeight);


            self.TestStdTestlineMasks = stdTestlineMasks;

        end

        function computeTestIntensities_(self)

            N = numel(self.TestStdTestlineMasks);

            testInt = nan(N,1);

            for i = 1:N

                M = self.TestStdTestlineMasks{i};
                S = self.TestScoreMaps{i};

                if isempty(M) || isempty(S)
                    continue;
                end

                if any(M(:))
                    testInt(i) = mean(S(M));
                end

            end

            self.TestSampleInt = testInt;

        end

        function [predConc, status] = inferConcentrationFromIntensity_(self, measuredIntensity)
            predConc = NaN;
            status = "outside_inference_range";
            if ~isscalar(measuredIntensity) || ~isfinite(measuredIntensity)
                status = "invalid_intensity";
                return;
            end
            if isempty(self.Export_xx) || isempty(self.Export_y_hat)
                status = "calibration_unavailable";
                return;
            end

            % Invert consecutive rising segments of the fitted curve. QDR
            % describes precision and does not restrict concentration estimates.
            [xGrid, order] = sort(self.Export_xx(:));
            yGrid = self.Export_y_hat(order);
            yGrid = yGrid(:);
            if numel(xGrid) < 2, return; end
            dx = diff(xGrid);
            dy = diff(yGrid);
            valid = isfinite(xGrid(1:end-1)) & isfinite(xGrid(2:end)) & ...
                isfinite(yGrid(1:end-1)) & isfinite(yGrid(2:end)) & dx > 0;
            rising = valid & dy > 0;
            crosses = rising & measuredIntensity >= yGrid(1:end-1) & ...
                measuredIntensity <= yGrid(2:end);
            % A flat segment or multiple distinct rising intersections cannot
            % supply a unique estimate. Do not bridge gaps or extrapolate.
            flatHit = valid & dy == 0 & measuredIntensity == yGrid(1:end-1);
            rows = find(crosses);
            roots = xGrid(rows) + ...
                (measuredIntensity-yGrid(rows)).*dx(rows)./dy(rows);
            if any(flatHit)
                status = "ambiguous_inference";
                return;
            end
            if isempty(roots), return; end
            tolerance = 1e-10*max(1, max(abs(roots)));
            if max(roots)-min(roots) > tolerance
                status = "ambiguous_inference";
                return;
            end
            predConc = 10.^roots(1)-1;
            if ~isfinite(predConc) || predConc < 0
                predConc = NaN;
                return;
            end
            status = "predicted";
        end

        function predictTestConcentrations_(self)
            n = numel(self.TestSampleInt);
            if numel(self.TestActualConc) ~= n
                error('Number of test concentrations must match the test intensities.');
            end
            predicted = nan(n,1);
            status = strings(n,1);
            % Predict both known and unknown test samples. Known values remain
            % independent labels for plotting and comparison with predictions.
            for i = 1:n
                [predicted(i), status(i)] = self.inferConcentrationFromIntensity_( ...
                    self.TestSampleInt(i));
            end
            self.TestPredictedConc = predicted;
            self.TestInferenceStatus = status;
        end
            
        function onRun_(self)
            inputPath = strtrim(self.DataField.Value);
            if isempty(inputPath) || ~(isfolder(inputPath) || isfile(inputPath))
                uialert(self.UIFigure,'Please select a valid data folder or calibration table file.','Input not found');
                return;
            end

            % A new calibration fit is being generated.
            % Test loading should not be available until this run succeeds.
            self.HasCalibrationModel = false;
            self.ModelDirty = true;
            self.ExportButton.Enable = 'off';
            self.invalidateTestPredictions_();

            if ~isempty(self.TestBrowseButton) && isvalid(self.TestBrowseButton)
                self.TestBrowseButton.Enable = 'off';
            end

            if ~isempty(self.OverlayTestButton) && isvalid(self.OverlayTestButton)
                self.OverlayTestButton.Enable = 'off';
            end

            if isfile(inputPath)
                [dataDir, ~, ext] = fileparts(inputPath);
                if ~ismember(lower(string(ext)), [".csv", ".xlsx"])
                    uialert(self.UIFigure,'Calibration table input must be a .csv or .xlsx file.','Unsupported file type');
                    return;
                end
                tablePath = string(inputPath);
            else
                dataDir = inputPath;
                tablePath = self.findCalibrationTable_(dataDir);
            end
            useTableInput = tablePath ~= "";

            % decide whether to (re)load
            mustLoadProcessLFA = ~self.HasExtractedIntensities && (self.NeedsReloadProcessLFA || ~strcmp(self.LastLoadedDir, string(dataDir)) || isempty(self.RawStrips));

            if useTableInput
                self.setBusy_('Loading concentration-response table...'); disp("Loading concentration-response table...");

                try
                    [self.x, self.TestInt, self.FileIDs, tableOutlierFlags] = self.loadCalibrationTable_(tablePath);
                    self.HasExtractedIntensities = true;
                    self.RawStrips = {};
                    self.BBoxes = [];
                    self.RotatedStrips = {};
                    self.StripMasks = {};
                    self.StdTestlineMasks = {};
                    self.ScoreMaps = {};
                    self.ScoreMapCLim = [];
                    self.OutlierFlags.auto = false(numel(self.x), 1);
                    self.OutlierFlags.override = zeros(numel(self.x), 1, 'int8');
                    self.OutlierFlags.auto = logical(tableOutlierFlags(:));
                    self.OutlierFlags.final = logical(tableOutlierFlags(:));
                    self.LastLoadedDir = string(dataDir);
                    self.NeedsReloadProcessLFA = false;
                    self.FileList.Items = {};
                    self.ImageFiles = strings(0, 1);
                    self.setStatus_(sprintf('Loaded %d rows from %s.', numel(self.x), tablePath));
                catch ME
                    self.setReady_();
                    uialert(self.UIFigure, sprintf('Error loading calibration table: %s', ME.message), 'Table input error');
                    return;
                end
            elseif mustLoadProcessLFA
                self.setBusy_('Loading strips...');disp("Loading strips...");
                
                try
                    [self.RawStrips, self.x, self.BBoxes, self.FileIDs] = processLFA(dataDir);
                    self.LastLoadedDir = string(dataDir);
                    self.NeedsReloadProcessLFA   = false;   % weâ€™re up-to-date now
                catch ME
                    self.setReady_();
                    uialert(self.UIFigure, sprintf('Error in processLFA: %s', ME.message), 'Pipeline error');
                    return;

                end

                if isempty(self.FileList.Items)
                    self.populateFileList_();
                end
            else
                % optional: let the user know weâ€™re reusing cached data
                self.setStatus_('Reusing previously loaded data (no reload needed).');
                disp("Reusing previously loaded data (no reload needed).");
            end

                
                
            
            % Reuse cached data; only reload if user typed a different folder
            % dataDir = string(self.DataField.Value);
            if useTableInput
                if isempty(self.x) || isempty(self.TestInt)
                    uialert(self.UIFigure,'The selected table did not contain usable concentration-response data.','No data loaded');
                    self.setReady_();
                    return;
                end
            elseif isempty(self.RawStrips) || isempty(self.x)
                uialert(self.UIFigure,'Please click Browse... to load a data folder first.','No data loaded');
                self.setReady_();
                return;
            end

            try
                needsImageProcessing = ~useTableInput && ~self.HasExtractedIntensities;

                if needsImageProcessing
                    self.setBusy_('Deskewing and masking strips...');disp("Deskewing and masking strips...");
                    maskThreshold = 30;
                    minArea       = 1000;
                    erosionRadius = 10;
    
                    [rotatedStrips, stripMasks] = deskewStrips(self.RawStrips, maskThreshold, minArea, erosionRadius);
                        
                    self.RotatedStrips = rotatedStrips;
                    self.StripMasks   = stripMasks;
    
                    self.setBusy_('Computing blank latent (SVD)...');disp("Computing blank latent (SVD)...");
                    preBlurSigma = 2;
                    [blankLatent, blankMean] = computeBlankLatent(rotatedStrips, stripMasks, self.x, preBlurSigma, maskThreshold, minArea);
                
                    self.setBusy_('Computing test-line latent (SVD)...');disp("Computing test-line latent (SVD)...");
                    [testlineLatent, brightMeanDefl] = computeTestlineLatent( ...
                        rotatedStrips, stripMasks, self.x, ...
                        blankLatent, blankMean, ...
                        preBlurSigma, maskThreshold, minArea);
    
                    self.setBusy_('Detecting test-line masks...');disp("Detecting test-line masks...");
                    postBlurSigma = 2;
                    %[scoreMaps, testlineMasks, peakColumns, profiles, baselines, diffs, priorBins, priorRel, outlierFlags] = ...
                    [scoreMaps, testlineMasks, peakColumns, profiles, baselines, diffs, ...
                        priorBins, priorRel, outlierFlags, signedTestlineLatent] = ...
                        detectTestlineMasks( rotatedStrips, stripMasks, self.x, ...
                                             blankLatent, blankMean, ...
                                             testlineLatent, brightMeanDefl, ...
                                             postBlurSigma, maskThreshold, minArea);

                    % ---------- Cache calibration-derived image representation ----------
                    % These quantities will later be reused for TEST images.
                    self.CalBlankLatent = blankLatent;
                    self.CalBlankMean   = blankMean;

                    % IMPORTANT: use the SIGNED latent returned by detectTestlineMasks
                    self.CalTestlineLatent = signedTestlineLatent;

                    self.CalBrightMeanDefl = brightMeanDefl;

                    % Spatial prior learned from the calibration data
                    self.CalPriorBins = priorBins;
                    self.CalPriorRel  = priorRel;

    
                    self.setBusy_('Standardizing test-line masks...');disp("Standardizing test-line masks...");
                    [stdTestlineMasks, ~, ~] = standardizeTestlineMask( ...
                        testlineMasks, scoreMaps, outlierFlags, self.x);

                    % ---------- Learn standardized window geometry ----------
                    maskWidths  = [];
                    maskHeights = [];

                    for k = 1:numel(stdTestlineMasks)

                        M = stdTestlineMasks{k};

                        if isempty(M) || ~any(M(:))
                            continue;
                        end

                        maskWidths(end+1,1)  = sum(any(M,1)); %#ok<AGROW>
                        maskHeights(end+1,1) = sum(any(M,2)); %#ok<AGROW>
                    end

                    if isempty(maskWidths) || isempty(maskHeights)
                        error('Could not determine calibration test-line window dimensions.');
                    end

                    self.CalTestlineWidth  = round(median(maskWidths));
                    self.CalTestlineHeight = round(median(maskHeights));
    
                    self.StdTestlineMasks = stdTestlineMasks;
                    self.ScoreMaps = scoreMaps;
                    % Global score map range for consistent color scaling
                    allVals = cellfun(@(S) [min(S(:)); max(S(:))], scoreMaps, 'UniformOutput', false);
                    allVals = cell2mat(allVals);
                    self.ScoreMapCLim = [min(allVals), max(allVals)];
                    self.OutlierFlags.auto = logical(outlierFlags);
    
                    N = numel(self.OutlierFlags.auto);
                    if isempty(self.OutlierFlags.override) || numel(self.OutlierFlags.override) ~= N
                        self.OutlierFlags.override = zeros(N,1,'int8');   % -1 keep, 0 none, +1 out
                    end
    
                    self.OutlierFlags.final = ( self.OutlierFlags.auto | (self.OutlierFlags.override==+1) ) ...
                        & ~(self.OutlierFlags.override==-1);
    
                    % Compute intensities
                    N = numel(stdTestlineMasks); 
                    testInt = nan(N,1);
                    for i = 1:N
                        M = stdTestlineMasks{i}; 
                        S = scoreMaps{i};
                        if ~isempty(M) && any(M(:))
                            testInt(i) = mean( S(M) );
                        end
                    end
    
                    % Cache it for later model refits and repaints
                    self.TestInt = testInt;
                    self.HasExtractedIntensities = true;
                elseif ~useTableInput
                    self.setStatus_('Reusing extracted intensities; refitting calibration model.');
                    disp("Reusing extracted intensities; refitting calibration model.");
                end

                testInt = self.TestInt;
                

                % GP fit
                self.setBusy_('Fitting GP with heteroscedastic noise...');disp("Fitting GP with heteroscedastic noise...");

                % Define kernel
                kernel = @(xi,xj,theta) theta(2)^2 * exp(-0.5 * (xi - xj').^2 / theta(1)^2);

                % -------- Use user-configurable params from self.PlotParams --------
                p = self.PlotParams;
                alpha_error   = p.alpha_error;
                beta_error    = p.beta_error;
                max_cv        = p.max_cv;
                figure_name   = p.figure_name;
                conc_unit     = p.conc_unit;
                overlay_QDR   = p.overlay_QDR;
                lod_boot_reps = self.getPlotParam_(p, 'lod_bootstrap_reps', 10);
                lod_boot_seed = self.getPlotParam_(p, 'lod_bootstrap_seed', 1);

                % --- build masks from the FINAL outlier flags (merged auto + overrides) ---
                N = numel(self.x);
                gf = false(N,1);
                if isstruct(self.OutlierFlags) && ~isempty(self.OutlierFlags.final)
                    nF = numel(self.OutlierFlags.final);
                    gf(1:min(N,nF)) = logical(self.OutlierFlags.final(1:min(N,nF)));
                end

                usedMask = ~gf & isfinite(self.x(:)) & isfinite(self.TestInt(:));
                x_used = log10(self.x(usedMask)+1);
                y_used = self.TestInt(usedMask);

                % outliers by flag (x must be finite), and the subset we can plot (needs TestInt too)
                outlierMaskAll        = gf & isfinite(self.x(:));
                outlierMaskAllFinite  = outlierMaskAll & isfinite(self.TestInt(:));
                outlierIdxsFinite     = find(outlierMaskAllFinite);

                xx = linspace(log10(0+1), max(log10(self.x(usedMask)+1)),1000)';
                rng(lod_boot_seed, 'twister');
                gpModel = GP_heteroscedasticity_fit(x_used, y_used, [], ...
                    struct('seed', 104729), struct('seed', 130363));
                [y_hat, CI, ~, ~, var_total] = ...
                    GP_heteroscedasticity_predict(gpModel, xx, alpha_error);
                theta_main_hat = gpModel.meanGP.theta_hat;
                theta_aux_hat = gpModel.varianceGP.theta_hat;

                lower_bound = y_hat-CI;
                upper_bound = y_hat+CI;

                [LoD, LC] = self.estimateLoDFromFit_(xx, y_hat, var_total, alpha_error, beta_error);

                lod_boot_ci = [NaN NaN];
                lod_boot_done = 0;
                if lod_boot_reps > 0
                    self.setBusy_('Estimating LoD bootstrap interval...');
                    disp('Estimating LoD bootstrap interval...');
                    [lod_boot_ci, lod_boot_done] = bootstrap_lod( ...
                        x_used, y_used, xx, alpha_error, beta_error, ...
                        lod_boot_reps, lod_boot_seed);
                end
                
                % Estimate Quantifiable Dynamic Range (QDR)
                [qdr_conc, qdr_x, idx_range, info_qdr] = estimate_QDR( ...
                    xx, y_hat, var_total, ...
                    'LoD_x', LoD, ...
                    'MaxCV', max_cv, ...
                    'Alpha', alpha_error);

                % Plot
                % --- Colorblind-safe palette & styles ---
                col.blue   = [0 0.447 0.741];     % calibration points
                col.red    = [0.850 0.325 0.098]; % GP mean (keep red)  â† set to col.teal if you prefer
                col.teal   = [0 0.620 0.451];     % (alt GP mean)
                col.gray   = [0.55 0.55 0.55];    % LC
                col.black  = [0.10 0.10 0.10];    % LoD
                col.qdrFill= [0.86 0.94 0.86];    % QDR fill
                col.qdrEdge= self.qdrEdgeColor;  
                %col.qdrEdge= [0.10 0.50 0.10];    % QDR edge lines
                
                MS = 6;         % marker size
                LW = 1.8;       % main line width
                LW_Thick = 2.6; % LoD emphasis
                CIalpha = 0.15; % CI opacity
                
                gpColor = col.red; % or: gpColor = col.teal;

                cla(self.PlotAxes,'reset');
                self.PlotAxes.NextPlot = 'add';
                grid(self.PlotAxes,'on'); box(self.PlotAxes,'on');

                % PLOT the blue markers and keep the handle
                pnt_h = plot(self.PlotAxes, log10(self.x(usedMask)+1), testInt(usedMask), 'o', ...
                    'MarkerFaceColor', col.blue, 'MarkerEdgeColor','k', ...
                    'MarkerSize', MS, 'LineWidth', 0.5, 'DisplayName','Calibration');

                % Make only these markers clickable
                if ~useTableInput
                    set(pnt_h, 'HitTest', 'on', 'PickableParts', 'all', ...
                        'ButtonDownFcn', @(src,evt) self.onCalibrationMarkerClick_(src, evt));
                end

                % Remember handle + mapping for the callback
                self.CalibrationUsedLineHandle = pnt_h;
                usedGlobalIdx = find(usedMask);
                pnt_h.UserData = struct('globalIdx', usedGlobalIdx);


                % ---- Right-click context menu for USED (blue) points ----
                if isempty(self.CalContextMenu) || ~isvalid(self.CalContextMenu)
                    self.CalContextMenu = uicontextmenu(self.UIFigure, 'Tag','CalibContext');

                    self.MenuMarkOutlier = uimenu(self.CalContextMenu, ...
                        'Text','Mark as outlier', ...
                        'MenuSelectedFcn', @(~,~) self.applyOutlierFlagFromLastPick_(true));

                    self.MenuUnmark = uimenu(self.CalContextMenu, ...
                        'Text','Unmark outlier', ...
                        'MenuSelectedFcn', @(~,~) self.applyOutlierFlagFromLastPick_(false));

                end

                % Attach the menu to the BLUE markers line
                self.CalibrationUsedLineHandle.UIContextMenu = self.CalContextMenu;

                % --- plot outliers (grey), only those with plottable intensities ---
                pntg_h = plot(self.PlotAxes, log10(self.x(outlierIdxsFinite)+1), self.TestInt(outlierIdxsFinite), 's', ...
                    'MarkerFaceColor',[0.8 0.8 0.8], 'MarkerEdgeColor','k', ...
                    'MarkerSize', MS, 'LineWidth', 0.5, 'DisplayName','Outlier');

                if ~useTableInput
                    set(pntg_h, 'HitTest','on','PickableParts','all', ...
                        'ButtonDownFcn', @(s,e) self.onCalibrationMarkerClick_(s,e), ...
                        'UIContextMenu', self.CalContextMenu);
                end

                self.CalibrationOutlierLineHandle = pntg_h;
                if ~isempty(outlierIdxsFinite)
                    pntg_h.UserData = struct('globalIdx', outlierIdxsFinite);
                end

                
                plot(self.PlotAxes, xx, y_hat,  '-', 'Color', gpColor, 'LineWidth', LW, 'DisplayName','GP mean');

                bnd_h = fill(self.PlotAxes, [xx; flipud(xx)], [lower_bound; flipud(upper_bound)], ...
                    gpColor, 'FaceAlpha', CIalpha, 'EdgeColor', 'none', ...
                    'DisplayName', sprintf('%.1f%% CI', (1 - alpha_error)*100));
                uistack(bnd_h,'bottom');

                ax_lim = not_so_tight('Y', self.PlotAxes);

               
                line(self.PlotAxes, [ax_lim(1), ax_lim(2)], [LC, LC], ...
                        'Color', col.gray, 'LineStyle', ':', 'LineWidth', 1.2, 'DisplayName','LC');

                line(self.PlotAxes, [LoD, LoD], [ax_lim(3), ax_lim(4)], ...
                        'Color', col.black, 'LineStyle','--', 'LineWidth', LW_Thick, 'DisplayName','LoD');

                self.addLoDLabel_(self.PlotAxes, LoD, conc_unit);
                    
                

                % plot Quantifiable Dynamic Range (QDR) if overlay_QDR == true
                if overlay_QDR
                   if exist('qdr_x','var') && all(isfinite(qdr_x))
                        qdrLabel = sprintf('QDR (max CV %.3g%%)', max_cv*100);
                        % shaded band (behind points/CI)
                        hp = patch(self.PlotAxes, ...
                            [qdr_x(1) qdr_x(2) qdr_x(2) qdr_x(1)], ...
                            [ax_lim(3) ax_lim(3) ax_lim(4) ax_lim(4)], ...
                            col.qdrFill, ...
                            'FaceAlpha', 0.35, 'EdgeColor','none', 'DisplayName',qdrLabel);
                        uistack(hp,'bottom');
                
                        % end markers
                        line(self.PlotAxes,[qdr_x(1) qdr_x(1)], [ax_lim(3) ax_lim(4)], ...
                            'Color', col.qdrEdge, 'LineStyle','-', 'LineWidth', LW, 'HandleVisibility','off');
                        line(self.PlotAxes,[qdr_x(2) qdr_x(2)], [ax_lim(3) ax_lim(4)], ...
                            'Color', col.qdrEdge, 'LineStyle','-', 'LineWidth', LW, 'HandleVisibility','off');
                   end
                end

                legend(self.PlotAxes, 'Location','northwest','Box','on');
                uistack(pntg_h, 'top');
                uistack(pnt_h, 'top')

                hold(self.PlotAxes,'off');
                grid(self.PlotAxes,'on'); 
                box(self.PlotAxes,'on'); 
                axis(self.PlotAxes,'square');

                if isempty(figure_name)
                    self.PlotAxes.Title.Interpreter = 'none';
                    self.PlotAxes.Title.String = sprintf('GP fit with confidence interval\n');
                else
                    self.PlotAxes.Title.Interpreter = 'none';
                    self.PlotAxes.Title.String = sprintf('%s: GP fit with confidence interval\n', figure_name);
                end
                xlabel(self.PlotAxes, self.concentrationAxisLabel_(conc_unit));
                setNiceLogTicks(self.PlotAxes, self.x(usedMask));
                ylabel(self.PlotAxes,'Test line intensity [a.u.]');

                % Buffer variables used by the export function.
                self.Export_xx            = xx;
                self.Export_y_hat         = y_hat;
                self.Export_lower_bound   = lower_bound;
                self.Export_upper_bound   = upper_bound;

                self.Export_LC            = LC;
                self.Export_LoD           = LoD;
                self.Export_LoD_boot_ci   = lod_boot_ci;
                self.Export_LoD_boot_reps = lod_boot_done;
                self.Export_LoD_boot_seed = lod_boot_seed;

                self.Export_theta_main_hat= theta_main_hat;
                self.Export_theta_aux_hat = theta_aux_hat;

                self.Export_kernel        = kernel;

                % Export uses the parameters from the last completed pipeline run.
                self.Export_alpha_error   = alpha_error;
                self.Export_beta_error    = beta_error;
                self.Export_max_cv         = max_cv;
                self.Export_overlay_QDR   = overlay_QDR;
                self.Export_figure_name   = figure_name;
                self.Export_conc_unit     = conc_unit;


                self.Export_qdr_x         = qdr_x;
                self.Export_qdr_conc      = qdr_conc;
                
                % Only enable the export button when the pipline is fully run
                self.ModelDirty = false;
                self.ExportButton.Enable = 'on';

                % -------------------------------------------------------------
                % Re-evaluate previously loaded test samples against the newly
                % fitted calibration model.
                %
                % We do NOT need to re-read the test images because their measured
                % intensities are already cached.
                % -------------------------------------------------------------
                self.refreshTestPredictions_();

                % -------------------------------------------------------------
                % Raw-image TEST processing is possible only if this calibration
                % was itself generated from image data and therefore contains the
                % required image representation.
                % -------------------------------------------------------------
                self.HasCalibrationModel = ...
                    ~useTableInput && ...
                    ~isempty(self.CalBlankLatent) && ...
                    ~isempty(self.CalBlankMean) && ...
                    ~isempty(self.CalTestlineLatent) && ...
                    ~isempty(self.CalBrightMeanDefl) && ...
                    ~isempty(self.CalPriorBins) && ...
                    ~isempty(self.CalPriorRel) && ...
                    isfinite(self.CalTestlineWidth) && ...
                    isfinite(self.CalTestlineHeight);

                % Test data may now be loaded
                if ~isempty(self.TestBrowseButton) && isvalid(self.TestBrowseButton)
                    %self.TestBrowseButton.Enable = 'on';
                    if self.HasCalibrationModel
                        self.TestBrowseButton.Enable = 'on';
                    else
                        self.TestBrowseButton.Enable = 'off';
                    end
                end

                % No test results yet, so overlay remains disabled
                if ~self.HasTestData
                    self.OverlayTestButton.Enable = 'off';
                end

            catch ME
                uialert(self.UIFigure, sprintf('Run pipeline failed:\n%s', ME.message), 'Run pipeline error');
                fprintf('Run pipeline failed: %s\n', ME.message)
                self.setReady_('Run pipeline failed.');
                return;
            end


            self.onSelectFile_();
            uiconfirm(self.UIFigure, 'Processing complete!', 'Done', ...
                        'Options', {'OK'}, ...
                        'DefaultOption', 'OK', ...
                        'Icon', 'success');

            self.setReady_('Status: Ready.');

        end

        % function onSelectFile_(self, highlightGlobalIdx)

        %     if nargin < 2
        %         highlightGlobalIdx = [];
        %     end

        %     % Display selected image in preview
        %     if isempty(self.FileList.Items)
        %         return;
        %     end

        %     selName = string(self.FileList.Value);
        %     if selName == ""
        %         return;
        %     end

        %     idx = find(selName == string(self.FileList.Items), 1, 'first');
        %     if isempty(idx) || idx < 1 || idx > numel(self.ImageFiles)
        %         return;
        %     end

        %     fpath = self.ImageFiles(idx);
        %     try
        %         I = self.safeReadImage_(fpath);
        %         [H0, W0, ~] = size(I);
        %         hImg = imagesc(self.ImageAxes, I);
                
        %         % Make the image clickable: enable mouse hit detection and trigger
        %         % self.onImageClick_ when the user clicks anywhere on the image.
        %         set(hImg,'HitTest','on','PickableParts','all','ButtonDownFcn',@(s,e) self.onImageClick_(s,e));
                
        %         axis(self.ImageAxes,'image');
        %         pbaspect(self.ImageAxes,[7 5 1]);
        %         colormap(self.ImageAxes, gray);
        %         self.setStatus_(sprintf('Previewing: %s', selName));

        %         % Determine if processLFA rotated this file (grid sidecar + W0>H0)
        %         [folder, base, ~] = fileparts(char(fpath));
        %         isGrid   = (exist(fullfile(folder, [base '.xlsx']), 'file') == 2) || ...
        %                    (exist(fullfile(folder, [base '.csv']), 'file') == 2);
        %         didCW90  = isGrid && (W0 > H0);        % matches processLFA's imrotate(..., -90)
        %         angleApplied = -90 * double(didCW90);  % -90 if rotated, else 0

        %         % Overlay mapped bboxes that belong to this file
        %         if ~isempty(self.BBoxes) && ~isempty(self.FileIDs)
        %             delete(findall(self.ImageAxes,'Type','rectangle'));
        %             hold(self.ImageAxes,'on');
        %             mask = strcmp(string(self.FileIDs), string(selName));
        %             if any(mask)
        %                 BBrot = self.BBoxes(mask, :);                        % in rotated frame
        %                 idxs  = find(mask);                                % global indices
        %                 BB0   = self.mapBoxesFromRotatedToOriginal_(BBrot, H0, W0, angleApplied);
        %                 for r = 1:size(BB0,1)
        %                     rectangle(self.ImageAxes, 'Position', BB0(r,:), ...
        %                         'EdgeColor','y','LineWidth',1.2, 'HitTest','off');

        %                     if ~isempty(highlightGlobalIdx) && (idxs(r) == highlightGlobalIdx)
        %                         rectangle(self.ImageAxes, 'Position', BB0(r,:), ...
        %                         'EdgeColor','g','LineWidth',2.5, 'HitTest','off');
        %                     end

        %                 end                       

        %                 % cache for fast clicks
        %                 self.CurrentBB0  = BB0;
        %                 self.CurrentIdxs = idxs;
        %             end
        %             hold(self.ImageAxes,'off');


        %         end

        %     catch ME
        %         fprintf('Preview failed: %s\n', ME.message)
        %         self.setStatus_(sprintf('Preview failed: %s', ME.message));
        %     end
        % end

        function onSelectFile_(self, highlightGlobalIdx)

            if nargin < 2
                highlightGlobalIdx = [];
            end

            % -------------------------------------------------------------
            % Nothing selected
            % -------------------------------------------------------------
            if isempty(self.FileList.Items)
                return;
            end

            selDisplay = string(self.FileList.Value);

            if selDisplay == ""
                return;
            end


            % -------------------------------------------------------------
            % Find the selected navigator row
            % -------------------------------------------------------------
            listPos = find( ...
                selDisplay == string(self.FileList.Items), ...
                1, ...
                'first');

            if isempty(listPos)
                return;
            end


            % -------------------------------------------------------------
            % Determine whether this is FIT or TEST data
            % -------------------------------------------------------------
            if numel(self.FileListDatasetType) < listPos || ...
            numel(self.FileListDatasetIndex) < listPos

                % Fallback for the old navigator before test data exist
                datasetType = "fit";
                localFileIdx = listPos;

            else

                datasetType = ...
                    self.FileListDatasetType(listPos);

                localFileIdx = ...
                    self.FileListDatasetIndex(listPos);

            end


            % -------------------------------------------------------------
            % Select dataset-specific arrays
            % -------------------------------------------------------------
            switch datasetType

                case "fit"

                    if localFileIdx < 1 || ...
                    localFileIdx > numel(self.ImageFiles)
                        return;
                    end

                    fpath   = self.ImageFiles(localFileIdx);
                    allBB   = self.BBoxes;
                    allIDs  = self.FileIDs;


                case "test"

                    if localFileIdx < 1 || ...
                    localFileIdx > numel(self.TestImageFiles)
                        return;
                    end

                    fpath   = self.TestImageFiles(localFileIdx);
                    allBB   = self.TestBBoxes;
                    allIDs  = self.TestFileIDs;


                otherwise

                    return;

            end


            % Remember which dataset is currently being displayed
            self.CurrentPreviewDataset = datasetType;


            try

                % ---------------------------------------------------------
                % Read original source image
                % ---------------------------------------------------------
                I = self.safeReadImage_(fpath);

                [H0, W0, ~] = size(I);


                cla(self.ImageAxes);

                hImg = imagesc(self.ImageAxes, I);

                set(hImg, ...
                    'HitTest','on', ...
                    'PickableParts','all', ...
                    'ButtonDownFcn',@(s,e) self.onImageClick_(s,e));
                if datasetType == "test"
                    hImg.ContextMenu = self.testContextMenu_(hImg);
                end


                axis(self.ImageAxes,'image');
                pbaspect(self.ImageAxes,[7 5 1]);
                colormap(self.ImageAxes, gray);


                self.setStatus_(sprintf( ...
                    'Previewing: %s', ...
                    selDisplay));


                % ---------------------------------------------------------
                % Get the RAW filename without [FIT]/[TEST] prefix.
                %
                % FileIDs contains the original filename.
                % ---------------------------------------------------------
                [~, sourceBase, sourceExt] = ...
                    fileparts(char(fpath));

                sourceName = ...
                    string(sourceBase) + string(sourceExt);


                % ---------------------------------------------------------
                % Determine whether processLFA rotated the original image.
                %
                % Existing processLFA behaviour:
                % a per-holder concentration grid causes a landscape image
                % to be rotated clockwise before strip extraction.
                % ---------------------------------------------------------
                [folder, base, ~] = fileparts(char(fpath));

                isGrid = ...
                    exist(fullfile(folder, [base '.xlsx']), 'file') == 2 || ...
                    exist(fullfile(folder, [base '.csv']),  'file') == 2;

                didCW90 = isGrid && (W0 > H0);

                angleApplied = -90 * double(didCW90);


                % Clear old preview cache
                self.CurrentBB0  = [];
                self.CurrentIdxs = [];

                delete(findall(self.ImageAxes,'Type','rectangle'));


                % ---------------------------------------------------------
                % Draw bounding boxes belonging to this source image
                % ---------------------------------------------------------
                if ~isempty(allBB) && ~isempty(allIDs)

                    mask = strcmp( ...
                        string(allIDs), ...
                        sourceName);

                    if any(mask)

                        BBrot = allBB(mask, :);

                        % Dataset-local strip indices
                        idxs = find(mask);

                        BB0 = self.mapBoxesFromRotatedToOriginal_( ...
                            BBrot, ...
                            H0, ...
                            W0, ...
                            angleApplied);


                        hold(self.ImageAxes,'on');


                        for r = 1:size(BB0,1)

                            % Normal detected strip
                            rectangle( ...
                                self.ImageAxes, ...
                                'Position', BB0(r,:), ...
                                'EdgeColor',self.stripBoxColor_(idxs(r), datasetType), ...
                                'LineWidth',1.2, ...
                                'HitTest','off');


                            % Highlight requested strip
                            if ~isempty(highlightGlobalIdx) && ...
                            idxs(r) == highlightGlobalIdx

                                rectangle( ...
                                    self.ImageAxes, ...
                                    'Position',BB0(r,:), ...
                                    'EdgeColor','g', ...
                                    'LineWidth',2.5, ...
                                    'HitTest','off');

                            end

                        end


                        hold(self.ImageAxes,'off');


                        % Cache boxes and indices for image clicking
                        self.CurrentBB0  = BB0;
                        self.CurrentIdxs = idxs;

                    end

                end


            catch ME

                fprintf('Preview failed: %s\n', ME.message);

                self.setStatus_(sprintf( ...
                    'Preview failed: %s', ...
                    ME.message));

            end

        end

        function BB0 = mapBoxesFromRotatedToOriginal_(~, BBrot, H0, W0, angleApplied)
        % Convert [x y w h] from the rotated detection frame back to the ORIGINAL image.
        % H0 = original image height (rows), W0 = original image width (cols).
            switch angleApplied
                case 0
                    BB0 = BBrot;

                case -90   % detection ran on image rotated 90Â° CW (imrotate(..., -90))
                    % Inverse point map: x0 = y_r,  y0 = H0 - x_r + 1
                    xr = BBrot(:,1);  yr = BBrot(:,2);  wr = BBrot(:,3);  hr = BBrot(:,4);
                    x0 = yr;
                    y0 = H0 - (xr + wr) + 1;   % <-- use H0 (height), NOT W0
                    w0 = hr;
                    h0 = wr;
                    BB0 = [x0 y0 w0 h0];

                case 90    % detection ran on image rotated 90Â° CCW (imrotate(..., +90))
                    % Inverse point map: x0 = W0 - y_r + 1,  y0 = x_r
                    xr = BBrot(:,1);  yr = BBrot(:,2);  wr = BBrot(:,3);  hr = BBrot(:,4);
                    x0 = W0 - (yr + hr) + 1;   % <-- use W0 (width)
                    y0 = xr;
                    w0 = hr;
                    h0 = wr;
                    BB0 = [x0 y0 w0 h0];

                otherwise
                    error('Unsupported angle %g. Handle 0, -90, or +90.', angleApplied);
            end
        end


        function I = safeReadImage_(~, fpath)
            % Read first frame if multi-page TIFF; otherwise imread
            [~,~,ext] = fileparts(char(fpath));
            ext = lower(ext);
            switch ext
                case {'.tif','.tiff'}
%                     t = Tiff(char(fpath),'r');
%                     I = t.read();
%                     t.close();
                    info = imfinfo(char(fpath));
                    I = imread(char(fpath), 'Index', 1, 'Info', info);
                otherwise
                    I = imread(char(fpath));
            end
        end

        function onImageClick_(self, ~, ~)
            try
                % Fast-path guards
                % if isempty(self.RawStrips) || isempty(self.CurrentBB0) || isempty(self.CurrentIdxs)
                %     self.setStatus_('No strip boxes for the current preview.'); return;
                % end

                % ---------------------------------------------------------
                % Fast-path guards
                % ---------------------------------------------------------
                if isempty(self.CurrentBB0) || isempty(self.CurrentIdxs)

                    self.setStatus_( ...
                        'No strip boxes for the current preview.');

                    return;

                end


                % ---------------------------------------------------------
                % Select dataset currently shown in ImageAxes
                % ---------------------------------------------------------
                datasetType = self.CurrentPreviewDataset;


                if datasetType == "test"

                    rawStrips = self.TestRawStrips;
                    rotatedStrips = self.TestRotatedStrips;

                    stripMasks = self.TestStripMasks;
                    stdMasks   = self.TestStdTestlineMasks;
                    scoreMaps  = self.TestScoreMaps;

                else

                    rawStrips = self.RawStrips;
                    rotatedStrips = self.RotatedStrips;

                    stripMasks = self.StripMasks;
                    stdMasks   = self.StdTestlineMasks;
                    scoreMaps  = self.ScoreMaps;

                end


                if isempty(rawStrips)

                    self.setStatus_( ...
                        'No strip data for the current preview.');

                    return;

                end

                % ensure the cache matches the currently highlighted file
                selName = string(self.FileList.Value);
                if selName == ""; self.setStatus_('No file selected.'); return; end

                % click position in preview coords
                cp = self.ImageAxes.CurrentPoint;  
                cx = cp(1,1);  cy = cp(1,2);

                % hit-test against cached boxes
                BB0 = self.CurrentBB0;
                inside = cx >= BB0(:,1) & cx <= (BB0(:,1)+BB0(:,3)) & ...
                            cy >= BB0(:,2) & cy <= (BB0(:,2)+BB0(:,4));
                hit = find(inside, 1, 'first');

                if isempty(hit)
                    self.setStatus_('Clicked outside all detected strips.'); return;
                end

                % Global strip index (matches RawStrips/BBoxes/FileIDs/etc.)
                gidx = self.CurrentIdxs(hit);
                if datasetType == "test"
                    self.LastClickedTestIdx = gidx;
                    if strcmp(self.UIFigure.SelectionType, 'alt')
                        return;
                    end
                else
                    self.LastClickedGlobalIx = gidx;
                end

                % ---- Gather data for visualization ----
                % 1) Strip image: prefer deskewed/rotated if available
                Istrip = [];
                % if ~isempty(self.RotatedStrips) && numel(self.RotatedStrips) >= gidx && ~isempty(self.RotatedStrips{gidx})
                %     Istrip = self.RotatedStrips{gidx};
                % elseif numel(self.RawStrips) >= gidx && ~isempty(self.RawStrips{gidx})
                %     Istrip = self.RawStrips{gidx};
                % else
                %     self.setStatus_(sprintf('No image for strip %d.', gidx)); return;
                % end

                if ~isempty(rotatedStrips) && ...
                    numel(rotatedStrips) >= gidx && ...
                    ~isempty(rotatedStrips{gidx})

                    Istrip = rotatedStrips{gidx};

                elseif numel(rawStrips) >= gidx && ...
                    ~isempty(rawStrips{gidx})

                    Istrip = rawStrips{gidx};

                else

                    self.setStatus_(sprintf( ...
                        'No image for strip %d.', ...
                        gidx));

                    return;

                end

                % 2) Standardized test-line mask (fallback to StripMasks if no standardized one)
                mask_i = [];
                % if isprop(self,'StdTestlineMasks') && ~isempty(self.StdTestlineMasks) ...
                %         && numel(self.StdTestlineMasks) >= gidx
                %     mask_i = self.StdTestlineMasks{gidx};
                % elseif ~isempty(self.StripMasks) && numel(self.StripMasks) >= gidx
                %     mask_i = self.StripMasks{gidx};
                % end
                if ~isempty(stdMasks) && ...
                numel(stdMasks) >= gidx && ...
                ~isempty(stdMasks{gidx})

                    mask_i = stdMasks{gidx};

                elseif ~isempty(stripMasks) && ...
                    numel(stripMasks) >= gidx

                    mask_i = stripMasks{gidx};

                end

                % 3) Score map ( fall back to mask as proxy if absent)
                scoreMap = [];
                % if isprop(self,'ScoreMaps') && ~isempty(self.ScoreMaps) ...
                %         && numel(self.ScoreMaps) >= gidx && ~isempty(self.ScoreMaps{gidx})
                %     scoreMap = self.ScoreMaps{gidx};
                % elseif ~isempty(mask_i)
                %     scoreMap = double(mask_i);   % simple proxy visualization
                % else
                %     % Should be gray, but just in case
                %     if ndims(Istrip) == 3
                %         scoreMap = zeros(size(rgb2gray(Istrip)), 'double');
                %     else
                %         scoreMap = zeros(size(Istrip), 'double');
                %     end
                % end
                if ~isempty(scoreMaps) && ...
                numel(scoreMaps) >= gidx && ...
                ~isempty(scoreMaps{gidx})

                    scoreMap = scoreMaps{gidx};

                elseif ~isempty(mask_i)

                    scoreMap = double(mask_i);

                else

                    if ndims(Istrip) == 3
                        scoreMap = zeros( ...
                            size(rgb2gray(Istrip)), ...
                            'double');
                    else
                        scoreMap = zeros( ...
                            size(Istrip), ...
                            'double');
                    end

                end

                % 4) Outlier flag (optional)
                %isOutlier = self.outlierFlagAt_(gidx);
                isOutlier = self.outlierFlagAt_(gidx, datasetType);
                
                if isOutlier
                    rectColor = [0.8 0.8 0.8];
                    titleSuffix = '  (OUTLIER)';
                else
                    rectColor = 'r';        % calibration detail
                    if datasetType == "test"
                        rectColor = self.stripBoxColor_(gidx, datasetType);
                    end
                    titleSuffix = '';
                end

                        
                % 5) Concentration label (optional)
                concTxt = '';
                % if ~isempty(self.x) && numel(self.x) >= gidx && ~isempty(self.x(gidx))
                %     concTxt = sprintf('Conc = %.3g', self.x(gidx));
                % end

                if datasetType == "fit"

                    % Calibration/fitting concentration
                    if numel(self.x) >= gidx && ...
                    isfinite(self.x(gidx))

                        concTxt = sprintf( ...
                            'Conc = %.3g', ...
                            self.x(gidx));

                    end

                else

                    % ---------------------------------------------------------
                    % TEST sample
                    %
                    % Prefer supplied actual concentration.
                    % If unavailable, display inferred concentration.
                    % ---------------------------------------------------------
                    if numel(self.TestActualConc) >= gidx && ...
                    isfinite(self.TestActualConc(gidx))

                        concTxt = sprintf( ...
                            'Actual Conc = %.3g', ...
                            self.TestActualConc(gidx));


                    elseif numel(self.TestPredictedConc) >= gidx && ...
                        isfinite(self.TestPredictedConc(gidx))

                        concTxt = sprintf( ...
                            'Predicted Conc = %.3g', ...
                            self.TestPredictedConc(gidx));

                    else

                        concTxt = ...
                            'Concentration outside inference range';

                    end

                end

                % 6) Compute bbox from mask in *strip coordinates*
                bboxStrip = [];
                hasMask = ~isempty(mask_i) && any(mask_i(:));
                if hasMask
                    [r,c] = find(mask_i);
                    rowMin = min(r); 
                    rowMax = max(r);
                    colMin = min(c); 
                    colMax = max(c);
                    bboxStrip = [colMin, rowMin, colMax-colMin+1, rowMax-rowMin+1];  % [x y w h]
                end

                % ---- Build the figure with three stacked axes ----
                wp = self.WindowParams;
                scrsz = get(groot, 'ScreenSize');
                pos = [1, wp.windows_bar_ofst, scrsz(3)*wp.width_porp, scrsz(4)-wp.height_ofst];
                %f = uifigure('Name', sprintf('Strip details â€“ %s', selName), ...
                           %'Position', pos);
                %f.AutoResizeChildren = 'off';
                if datasetType == "test"
                    detailPrefix = 'TEST strip details';
                else
                    detailPrefix = 'FIT strip details';
                end

                f = uifigure( ...
                    'Name', sprintf('%s - %s', detailPrefix, selName), ...
                    'Position', pos, 'AutoResizeChildren','off');

                if datasetType == "test"
                    f.Tag = 'LFAnalyticsTestStripDetails';
                    f.UserData = struct('owner',self, 'index',gidx);
                    menu = uicontextmenu(f);
                    uimenu(menu, 'Text','Mark as outlier', ...
                        'MenuSelectedFcn',@(~,~) self.applyTestOutlierFlag_(gidx, true));
                    uimenu(menu, 'Text','Unmark outlier', ...
                        'MenuSelectedFcn',@(~,~) self.applyTestOutlierFlag_(gidx, false));
                end

                %f = uifigure('Name', sprintf('Strip details â€“ %s', selName), ...
                %            'Position', [120 120 820 650]);

                ax1 = uiaxes(f);
                ax2 = uiaxes(f);
                ax3 = uiaxes(f);
                if datasetType == "test"
                    ax1.ContextMenu = menu;
                    ax2.ContextMenu = menu;
                    ax3.ContextMenu = menu;
                end
                self.layoutStripDetailAxes_(f, ax1, ax2, ax3);
                f.SizeChangedFcn = @(src,evt) self.layoutAndAlignStripDetailAxes_(src, ax1, ax2, ax3);

                % --- Subplot 1: deskewed RGB strip with bbox ---
                imagesc(ax1, Istrip);
                axis(ax1,'normal'); colormap(ax1, gray);
                box(ax1,'on');
                ylabel(ax1,'Row Index');

                if ~isempty(concTxt)
                    ttl = concTxt; 
                else
                    ttl = 'Strip Unknown Concentration'; 
                end
                title(ax1, [ttl titleSuffix]);

                if hasMask
                    hold(ax1,'on');
                    rectangle(ax1,'Position',bboxStrip,'EdgeColor',rectColor,'LineWidth',2);
                    hold(ax1,'off');
                end

                % --- Subplot 2: score map with bbox ---
                imagesc(ax2, scoreMap); axis(ax2,'normal');
                box(ax2,'on');
                ylabel(ax2,'Row Index');
                if ~isempty(self.ScoreMapCLim)
                    clim(ax2, self.ScoreMapCLim);
                end
                title(ax2, ['Smoothed Score Map' titleSuffix]);
                if hasMask
                    hold(ax2,'on');
                    rectangle(ax2,'Position',bboxStrip,'EdgeColor',rectColor,'LineWidth',2);
                    hold(ax2,'off');
                end

                % --- Subplot 3: mean-row profile with bbox x-span highlighted ---
                S = double(scoreMap);
                W = size(S,2);
                prof = self.stripMeanProfile_(scoreMap, mask_i);
                profileYLim = self.stripProfileYLimits_(datasetType);

                plot(ax3, 1:W, prof, 'LineWidth', 1.2);
                grid(ax3,'on'); 
                box(ax3,'on');
                xlabel(ax3,'Column Index'); 
                ylabel(ax3,'Score Value');
                title(ax3, ['Mean Row Profile' titleSuffix]);
                if all(isfinite(profileYLim))
                    ylim(ax3, profileYLim);
                end

                if hasMask
                    hold(ax3,'on');
                    yl = ylim(ax3);
                    rectangle(ax3,'Position',[bboxStrip(1), yl(1), bboxStrip(3), yl(2)-yl(1)], ...
                            'EdgeColor',rectColor,'LineWidth',2);
                    hold(ax3,'off');
                end

                % Link x-axes like your script (axes must share limits to link)
                linkaxes([ax1, ax2, ax3], 'x');
                xlim(ax1, [1 W]);
                xlim(ax2, [1 W]);
                xlim(ax3, [1 W]);
                self.layoutAndAlignStripDetailAxes_(f, ax1, ax2, ax3);
                if datasetType == "test"
                    set(findall(f,'Type','image'), 'ContextMenu',menu);
                    set(findall(f,'Type','line'), 'ContextMenu',menu);
                    set(findall(f,'Type','rectangle'), 'ContextMenu',menu);
                end

            catch ME
                fprintf('Click error: %s\n', ME.message)
                self.setStatus_(sprintf('Click error: %s', ME.message));
            end

        end

        function layoutStripDetailAxes_(self, f, ax1, ax2, ax3) %#ok<INUSD>
            if ~isvalid(f) || ~isvalid(ax1) || ~isvalid(ax2) || ~isvalid(ax3)
                return;
            end

            figPos = f.Position;
            figW = figPos(3);
            figH = figPos(4);

            leftMargin = 75;
            rightMargin = 25;
            topMargin = 70;
            bottomMargin = 70;
            rowGap = 65;

            availH = figH - topMargin - bottomMargin - 2*rowGap;
            if availH < 270
                rowGap = 38;
                topMargin = 55;
                bottomMargin = 60;
                availH = figH - topMargin - bottomMargin - 2*rowGap;
            end

            axH = max(80, availH/3);
            axW = max(200, figW - leftMargin - rightMargin);

            y3 = bottomMargin;
            y2 = y3 + axH + rowGap;
            y1 = y2 + axH + rowGap;

            set([ax1 ax2 ax3], 'Units', 'pixels');
            for ax = [ax1 ax2 ax3]
                if isprop(ax, 'PositionConstraint')
                    ax.PositionConstraint = 'innerposition';
                end
            end
            ax1.Position = [leftMargin, y1, axW, axH];
            ax2.Position = [leftMargin, y2, axW, axH];
            ax3.Position = [leftMargin, y3, axW, axH];
        end

        function layoutAndAlignStripDetailAxes_(self, f, ax1, ax2, ax3)
            self.layoutStripDetailAxes_(f, ax1, ax2, ax3);
            drawnow;
            self.alignStripDetailInnerAxes_(ax1, ax2, ax3);
            drawnow;
            self.alignStripDetailInnerAxes_(ax1, ax2, ax3);
        end

        function alignStripDetailInnerAxes_(~, ax1, ax2, ax3)
            if ~isvalid(ax1) || ~isvalid(ax2) || ~isvalid(ax3)
                return;
            end

            try
                target = ax3.InnerPosition;
                ip1 = ax1.InnerPosition;
                ip2 = ax2.InnerPosition;

                ip1(1) = target(1);
                ip1(3) = target(3);
                ip2(1) = target(1);
                ip2(3) = target(3);

                ax1.InnerPosition = ip1;
                ax2.InnerPosition = ip2;
            catch
                % Some MATLAB releases do not allow setting InnerPosition on uiaxes.
            end
        end

        function label = concentrationAxisLabel_(~, concUnit)
            concUnit = strtrim(string(concUnit));
            if concUnit == ""
                label = 'Concentration';
            else
                label = sprintf('Concentration [%s]', concUnit);
            end
        end

        function color = stripBoxColor_(self, globalIdx, datasetType)
            color = 'y';
            if datasetType == "test", color = [0.494 0.184 0.556]; end
            if self.outlierFlagAt_(globalIdx, datasetType), color = [0.8 0.8 0.8]; end
        end

        function tf = outlierFlagAt_(self, globalIdx, datasetType)
            if nargin < 3, datasetType = "fit"; end
            tf = false;
            if ~(isscalar(globalIdx) && isfinite(globalIdx) && globalIdx >= 1)
                return;
            end

            if datasetType == "test"
                if numel(self.TestOutlierFlags) >= globalIdx
                    tf = self.TestOutlierFlags(globalIdx);
                end
                return;
            end
            if isstruct(self.OutlierFlags)
                if isfield(self.OutlierFlags, 'final') && numel(self.OutlierFlags.final) >= globalIdx
                    tf = logical(self.OutlierFlags.final(globalIdx));
                elseif isfield(self.OutlierFlags, 'auto') && numel(self.OutlierFlags.auto) >= globalIdx
                    tf = logical(self.OutlierFlags.auto(globalIdx));
                end
            elseif ~isempty(self.OutlierFlags) && numel(self.OutlierFlags) >= globalIdx
                tf = logical(self.OutlierFlags(globalIdx));
            end
        end

        function prof = stripMeanProfile_(~, scoreMap, mask_i)
            S = double(scoreMap);
            H = size(S,1);
            W = size(S,2);

            if ~isempty(mask_i) && any(mask_i(:))
                [r,~] = find(mask_i);
                rStart = max(1, min(r));
                rEnd = min(H, max(r));
            else
                rStart = 1;
                rEnd = H;
            end

            prof = mean(S(rStart:rEnd, :), 1);

            smoothWinFrac = 0.01;
            if smoothWinFrac > 0
                sw = max(3, round(W * smoothWinFrac));
                if mod(sw,2) == 0
                    sw = sw + 1;
                end
                prof = smoothdata(prof, 'movmean', sw);
            end
        end

        function yl = stripProfileYLimits_(self, datasetType)
            if nargin < 2, datasetType = "fit"; end
            maps = self.ScoreMaps;
            masks = self.StdTestlineMasks;
            stripMasks = self.StripMasks;
            if datasetType == "test"
                maps = self.TestScoreMaps;
                masks = self.TestStdTestlineMasks;
                stripMasks = self.TestStripMasks;
            end
            vals = [];
            for k = 1:numel(maps)
                if isempty(maps{k})
                    continue;
                end

                mask_i = [];
                if numel(masks) >= k
                    mask_i = masks{k};
                elseif numel(stripMasks) >= k
                    mask_i = stripMasks{k};
                end

                prof = self.stripMeanProfile_(maps{k}, mask_i);
                vals = [vals; prof(:)]; %#ok<AGROW>
            end

            vals = vals(isfinite(vals));
            if isempty(vals)
                yl = [NaN NaN];
                return;
            end

            yMin = min(vals);
            yMax = max(vals);
            span = yMax - yMin;
            if span <= 0
                pad = max(abs(yMax), 1) * 0.05;
            else
                pad = 0.05 * span;
            end
            yl = [yMin - pad, yMax + pad];
        end


        function onImageClickSimple_(self, ~, ~)
            % Open the rotated strip that corresponds to the currently previewed file
            try
                if isempty(self.RawStrips) || isempty(self.CurrentBB0) || isempty(self.CurrentIdxs)
                    self.setStatus_('No strip boxes for the current preview.'); return;
                end

                % ensure the cache matches the currently highlighted file
                selName = string(self.FileList.Value);
                if selName == ""; self.setStatus_('No file selected.'); return; end

                % click position in preview coords
                cp = self.ImageAxes.CurrentPoint;  
                cx = cp(1,1);  cy = cp(1,2);

                % hit-test against cached boxes
                BB0 = self.CurrentBB0;
                inside = cx >= BB0(:,1) & cx <= (BB0(:,1)+BB0(:,3)) & ...
                            cy >= BB0(:,2) & cy <= (BB0(:,2)+BB0(:,4));
                hit = find(inside, 1, 'first');

                if isempty(hit)
                    self.setStatus_('Clicked outside all detected strips.'); return;
                end

                % show the already-cropped strip (no re-calc, no re-read)
                gidx   = self.CurrentIdxs(hit);
                Istrip = self.RawStrips{gidx};

                f = uifigure('Name', sprintf('Cropped strip â€“ %s', selName), ...
                            'Position', [120 120 640 520]);
                ax = uiaxes(f); ax.Position = [20 20 600 480];
                imagesc(ax, Istrip); axis(ax,'image'); colormap(ax, gray);
                title(ax, sprintf('Strip %d  [x=%.0f y=%.0f w=%.0f h=%.0f]', gidx, BB0(hit,:)));

            catch ME
                fprintf('Click error: %s\n', ME.message)
                self.setStatus_(sprintf('Click error: %s', ME.message));

            end
            
        end

        function onConfig_(self)

            mainPos = self.UIFigure.Position;

            % Desired size of the new dialog
            dlgWidth = 400;
            dlgHeight = 430;

            dlgX = mainPos(1) + mainPos(3) - dlgWidth - 20;
            dlgY = mainPos(2) + (mainPos(4) - dlgHeight)/2;

            % Modal dialog to edit self.PlotParams
            dlg = uifigure('Name', 'GP Plot Settings', ...
               'Position', [dlgX dlgY dlgWidth dlgHeight], ...
               'WindowStyle', 'modal', 'Resize', 'off');


            gl = uigridlayout(dlg,[10 3]);
            gl.RowHeight    = repmat({32},1,10);
            gl.ColumnWidth  = {'1x', 10, 90};
            gl.Padding      = [12 12 12 12];
            gl.RowSpacing   = 8; gl.ColumnSpacing = 8;

            p = self.PlotParams;  % current values

            % --- Row helpers ---
            function [lbl,ctrl] = addText(row, txt, val)
                lbl = uilabel(gl,'Text',txt); lbl.Layout.Row=row; lbl.Layout.Column=[1 2];
                % Center text alignment
                lbl.HorizontalAlignment = 'center';   % left | center | right
                lbl.VerticalAlignment   = 'center';   % top | center | bottom

                ctrl = uieditfield(gl,'text','Value',char(string(val)));
                ctrl.Layout.Row=row; ctrl.Layout.Column=[3];
                ctrl.HorizontalAlignment='right';
            end

            function [lbl,ctrl] = addNum(row, txt, val)
                lbl = uilabel(gl,'Text',txt); lbl.Layout.Row=row; lbl.Layout.Column=[1 2];
                lbl.HorizontalAlignment = 'center';   % left | center | right
                lbl.VerticalAlignment   = 'center';   % top | center | bottom

                ctrl = uieditfield(gl,'numeric','Value',val);
                ctrl.Layout.Row=row; ctrl.Layout.Column=[3];
                ctrl.HorizontalAlignment='right';
            end

            function [lbl,ctrl] = addDrop(row, txt, items, val)
                lbl = uilabel(gl,'Text',txt); lbl.Layout.Row=row; lbl.Layout.Column=[1 2];
                lbl.HorizontalAlignment = 'center';   % left | center | right
                lbl.VerticalAlignment   = 'center';   % top | center | bottom

                ctrl = uidropdown(gl,'Items',items,'Value',val);
                ctrl.Layout.Row=row; ctrl.Layout.Column=[3];
            end
                        
            function [lbl, ctrl] = addCheck(row, txt, val)
                % Label (center its text)
                lbl = uilabel(gl, 'Text', txt, ...
                    'HorizontalAlignment', 'center', ...  % left | center | right
                    'VerticalAlignment',   'center');     % top  | center | bottom
                lbl.Layout.Row    = row;
                lbl.Layout.Column = 1;    % or [1 2] if you want it to span two columns

                % Holder panel in column 3 (no border, fills the cell)
                holder = uipanel(gl, 'BorderType', 'none');
                holder.Layout.Row    = row;
                holder.Layout.Column = 3;

                % Inner 3Ã—3 grid to center contents
                inner = uigridlayout(holder, [3 3]);
                inner.RowHeight     = {'1x','fit','1x'};
                inner.ColumnWidth   = {'1x','fit','1x'};
                inner.Padding       = [0 0 0 0];
                inner.RowSpacing    = 0;
                inner.ColumnSpacing = 0;

                % The checkbox itself (no text); place it in the middle cell
                ctrl = uicheckbox(inner, 'Text', '', 'Value', logical(val));
                ctrl.Layout.Row    = 2;
                ctrl.Layout.Column = 2;
            end
            
            
            % --- Fields ---
            [~, alphaEd ] = addNum(1, 'Alpha error (e.g., 0.05 â†’ 0.95 CI)', p.alpha_error);
            [~, betaEd  ] = addNum(2, 'Beta error (e.g., 0.05)', p.beta_error);
            [~, max_cvEd  ] = addNum(3, 'Max CV (e.g., 0.2)', p.max_cv);
            [~, concEd  ] = addText(4, 'Concentration unit', p.conc_unit);
            %[~, unitsDd ] = addDrop(4, 'Figure units', {'centimeters','inches','pixels'}, p.units_figure);
            [~, nameEd  ] = addText(5, 'Figure base name', p.figure_name);
            [~, qdrCb   ] = addCheck(6,'  Overlay QDR ', p.overlay_QDR);
            [~, bootEd  ] = addNum(7, 'LoD bootstrap replicates', self.getPlotParam_(p, 'lod_bootstrap_reps', 10));
            [~, seedEd  ] = addNum(8, 'LoD bootstrap seed', self.getPlotParam_(p, 'lod_bootstrap_seed', 1));

            note = uilabel(gl, ...
                'Text', 'Changes to these settings refit the calibration model from cached extracted intensities.', ...
                'HorizontalAlignment','center', ...
                'WordWrap','on', ...
                'FontAngle','italic');

            % gentle â€œnoteâ€ styling
            note.BackgroundColor = [1.00 0.97 0.85];   % light warm yellow
            note.FontColor       = [0.40 0.30 0.00];   % dark amber
            note.Layout.Row      = 9;
            note.Layout.Column   = [1 3];

            % Buttons row
            btnSave = uibutton(gl,'Text','Save & Exit','ButtonPushedFcn', @(~,~) onSaveConfig(), 'FontWeight', 'bold');
            btnSave.Layout.Row=10; btnSave.Layout.Column=1;
            btnCancel = uibutton(gl,'Text','Cancel','ButtonPushedFcn', @(~,~) delete(dlg));
            btnCancel.Layout.Row=10; btnCancel.Layout.Column=3;


            function onSaveConfig()
                % Read & validate
                a = alphaEd.Value;  
                b = betaEd.Value;
                max_cv = max_cvEd.Value;
                lodBootReps = round(bootEd.Value);
                lodBootSeed = round(seedEd.Value);

                if ~isscalar(a) || a<=0 || a>=1
                    uialert(dlg,'Significance level for CI must be in (0,1).','Invalid value'); return;
                end
                if ~isscalar(b) || b<=0 || b>=1
                    uialert(dlg,'Significance level for LoD must be in (0,1).','Invalid value'); return;
                end
                if ~isscalar(lodBootReps) || lodBootReps < 0
                    uialert(dlg,'LoD bootstrap replicates must be 0 or greater.','Invalid value'); return;
                end
                if ~isscalar(lodBootSeed) || lodBootSeed < 0
                    uialert(dlg,'LoD bootstrap seed must be 0 or greater.','Invalid value'); return;
                end

                % Persist PlotParams
                self.PlotParams = struct( ...
                    'alpha_error', a, ...
                    'beta_error',  b, ...
                    'max_cv', max_cv, ...
                    'figure_name', nameEd.Value, ...
                    'conc_unit', concEd.Value, ...
                    'overlay_QDR', logical(qdrCb.Value), ...
                    'lod_bootstrap_reps', lodBootReps, ...
                    'lod_bootstrap_seed', lodBootSeed ...
                );

                self.ModelDirty = true;

                % Existing test concentration predictions were produced using
                % the previous calibration model and are therefore stale.

                if ~isempty(self.TestBrowseButton) && isvalid(self.TestBrowseButton)
                    self.TestBrowseButton.Enable = 'off';
                end

                % Existing test overlay/predictions are also stale
                if ~isempty(self.OverlayTestButton) && isvalid(self.OverlayTestButton)
                    self.OverlayTestButton.Enable = 'off';
                end

                self.invalidateTestPredictions_();

                self.markPlotNeedsRerun_();
                if ~isempty(self.ExportButton) && isvalid(self.ExportButton)
                    self.ExportButton.Enable = 'off';
                end

                % Let user know
                self.setStatus_('Settings saved. Press Run Pipeline to refit the model.');
                delete(dlg);

            end

        end

        function onExportPlots_(self)
            if self.ModelDirty || isempty(self.Export_xx)
                self.setStatus_('Run Pipeline before exporting the current calibration.');
                return;
            end
                        
            % ---- Build dialog ----
            mainPos = self.UIFigure.Position;

            dlgWidth = 400;
            dlgHeight = 380;

            dlgX = mainPos(1) + mainPos(3) - dlgWidth - 20;
            dlgY = mainPos(2) + (mainPos(4) - dlgHeight)/2;

            % Modal dialog to edit self.PlotParams
            dlg = uifigure('Name', 'Export Plots', ...
               'Position', [dlgX dlgY dlgWidth dlgHeight], ...
               'WindowStyle', 'modal', 'Resize', 'off');

       
            % Layout grid
            gl = uigridlayout(dlg,[9 3]);
            gl.RowHeight    = repmat({32},1,9);
            gl.ColumnWidth  = {'1x', 10, 110};
            gl.Padding     = [12 12 12 12];
            gl.RowSpacing  = 8; 
            gl.ColumnSpacing = 8;


            p = self.PlotParams;

            defName  = '';
            if ~isempty(self.Export_figure_name) && self.Export_figure_name ~= ""
                defName = self.Export_figure_name;
            else
                defName = 'Calibration';
            end
            

            ep = self.ExportParams;

            % defaults (fallbacks)
            units = 'centimeters';
            defW  = 15;
            defH  = 7;
            defFmt= 'svg';
            defDPI= 1200;

            % override if fields exist and non-empty
            if isstruct(ep)
                if isfield(ep,'units_figure') && ~isempty(ep.units_figure), units  = ep.units_figure; end
                if isfield(ep,'def_w')        && ~isempty(ep.def_w),        defW   = ep.def_w;        end
                if isfield(ep,'def_h')        && ~isempty(ep.def_h),        defH   = ep.def_h;        end
                if isfield(ep,'export_format')&& ~isempty(ep.export_format),defFmt = ep.export_format;end
                if isfield(ep,'resolution')   && ~isempty(ep.resolution),   defDPI = ep.resolution;   end
            end


            % --- Row helpers ---
            function [lbl,ctrl] = addText(row, txt, val)
                lbl = uilabel(gl,'Text',txt); lbl.Layout.Row=row; lbl.Layout.Column=[1 2];
                % Center text alignment
                lbl.HorizontalAlignment = 'center';   % left | center | right
                lbl.VerticalAlignment   = 'center';   % top | center | bottom

                ctrl = uieditfield(gl,'text','Value',char(string(val)));
                ctrl.Layout.Row=row; ctrl.Layout.Column=[3];
                ctrl.HorizontalAlignment='right';
            end

            function [lbl,ctrl] = addNum(row, txt, val)
                lbl = uilabel(gl,'Text',txt); lbl.Layout.Row=row; lbl.Layout.Column=[1 2];
                lbl.HorizontalAlignment = 'center';   % left | center | right
                lbl.VerticalAlignment   = 'center';   % top | center | bottom

                ctrl = uieditfield(gl,'numeric','Value',val);
                ctrl.Layout.Row=row; ctrl.Layout.Column=[3];
                ctrl.HorizontalAlignment='right';
            end
            
            function [lbl,ctrl] = addDrop(row, txt, items, val)
                lbl = uilabel(gl,'Text',txt); lbl.Layout.Row=row; lbl.Layout.Column=[1 2];
                lbl.HorizontalAlignment = 'center';   % left | center | right
                lbl.VerticalAlignment   = 'center';   % top | center | bottom

                ctrl = uidropdown(gl,'Items',items,'Value',val);
                ctrl.Layout.Row=row; ctrl.Layout.Column=[3];
            end

            % ----- Fields (calibration-only) -----
            [~, nameEd]  = addText(1, 'Figure base name', defName);
            [~, unitsDd ] = addDrop(2, 'Figure units', {'centimeters','inches','pixels'}, units);
            [~, wEd]     = addNum (3, ['Width'], defW);
            [~, hEd]     = addNum (4, ['Height'],defH);
            [~, fmtDd]   = addDrop(5, 'Figure format', {'svg','png','pdf'}, defFmt);
            [~, dpiEd]   = addNum (6, 'Resolution (DPI)',    defDPI);

            note = uilabel(gl, ...
                'Text','Exports plots. Vector formats (svg/pdf) ignore DPI.', ...
                'HorizontalAlignment','center','WordWrap','on','FontAngle','italic');
            note.BackgroundColor = [0.98 0.98 1.00];
            note.FontColor       = [0.10 0.20 0.50];
            note.Layout.Row      = 8; note.Layout.Column = [1 3];

            btnSave = uibutton(gl,'Text','Export','ButtonPushedFcn', @(~,~) onExport(), 'FontWeight','bold');
            btnSave.Layout.Row = 9; 
            % btnSave.Layout.Column = 1;
            btnSave.Layout.Column = [1 3];

            %%%%%% Remove cancel button, it is causing weird issue
            % Basically, if the user clicks export, but doesn't select a folder in the browsing window
            % (which means the user will need to press cancel)
            % Then, if the user clicks cancel again in the export window
            % All window will be sent to back ... 

            % btnCancel = uibutton(gl,'Text','Cancel','ButtonPushedFcn', @(~,~) delete(dlg));
            % btnCancel.Layout.Row = 9; btnCancel.Layout.Column = 3;

            function onExport()
                try
                    figName = strtrim(nameEd.Value); 
                    if isempty(figName)
                        figName = 'Calibration'; 
                    end
                    W = wEd.Value;  
                    H = hEd.Value;
                    fmt = fmtDd.Value; 
                    dpi = dpiEd.Value;

                    if ~(isscalar(W) && W>0 && isfinite(W))
                        uialert(dlg,'Width must be a positive number.','Invalid value');
                        return; 
                    end
                    if ~(isscalar(H) && H>0 && isfinite(H))
                        uialert(dlg,'Height must be a positive number.','Invalid value'); 
                        return; 
                    end
                    if ~(isscalar(dpi) && dpi>0 && isfinite(dpi))
                        uialert(dlg,'DPI must be a positive number.','Invalid value'); 
                        return; 
                    end

                    % Add timestamp to filename
                    timestamp = datestr(now,'yyyy-mm-dd_HH-MM-SS');
                    suggestedName = sprintf('%s_%s', figName, timestamp);

                    % Save dialog
                    [selectedFile, selectedFolder] = uiputfile( ...
                        {['*.' fmt],[upper(fmt) ' file']}, ...
                        'Save calibration plots as...', ...
                        suggestedName);
                    
                    if isequal(selectedFile,0)
                        self.bringDlgToFront_(dlg)

                        return; % user cancelled
                    end

                    % To avoid double extensions like myPlot.png.png
                    [~, selectedFileNameOnly, ~] = fileparts(selectedFile);

                    % Export the plots and associated CSV files.
                    self.setBusy_('Exporting plots...');
                    export_data( ...
                        self.x, ...
                        self.TestInt, ...
                        self.OutlierFlags.final, ...
                        self.Export_xx, ...
                        self.Export_y_hat, ...
                        self.Export_lower_bound, ...
                        self.Export_upper_bound, ...
                        selectedFolder, ...
                        selectedFileNameOnly, ...
                        unitsDd.Value, ...
                        W, ...
                        H, ...
                        fmt, ...
                        dpi, ...
                        self.Export_LC, ...
                        self.Export_LoD, ...
                        self.Export_theta_main_hat, ...
                        self.Export_theta_aux_hat, ...
                        self.Export_kernel, ...
                        self.Export_alpha_error, ...
                        self.Export_beta_error, ...
                        self.Export_max_cv, ...
                        self.Export_conc_unit, ...
                        self.Export_qdr_x, ...
                        self.Export_qdr_conc, ...
                        self.Export_overlay_QDR, ...
                        self.Export_LoD_boot_ci, ...
                        self.Export_LoD_boot_reps, ...
                        self.Export_LoD_boot_seed, ...
                        self.testDataTable_() ...
                    );                    

                    % Persist ExportParams 
                    self.ExportParams = struct( ...
                        'units_figure', unitsDd.Value, ...
                        'def_w',        W, ...
                        'def_h',        H, ...
                        'export_format',fmt, ...
                        'resolution',   round(dpi));
                    
                    delete(dlg)

                    fprintf('\nFinish!\n')
                    self.bringToFront_();  
                    self.setReady_('Export plots finished!');                  

                catch ME
                    % Bring the main window to front first
                    self.bringDlgToFront_(dlg)
                    uialert(dlg, sprintf('Export failed:\n%s', ME.message), 'Export error');

                    fprintf('\nExport failed: %s\n', ME.message)
                    self.setReady_('Export plots Failed!');
                end

                
            end
            

        end

        function onCalibrationMarkerClick_(self, src, event)
            
            try
                % Basic guards
                if isempty(self.CalibrationUsedLineHandle) || ~isvalid(self.CalibrationUsedLineHandle)
                    return;
                end

                ax = ancestor(src, 'axes');  % should be self.PlotAxes
                if isempty(ax) || ~isvalid(ax)
                    return;
                end
                
                % Click location in data units
                pt = event.IntersectionPoint;
                clickedX = pt(1);
                clickedY = pt(2);

                % All data of the plotted blue points
                xData = src.XData(:);
                yData = src.YData(:);

                % Find nearest point in data space
                d2 = (xData - clickedX).^2 + (yData - clickedY).^2;
                [~, idxNearest] = min(d2);

                mapIdx = [];
                if isstruct(src.UserData) && isfield(src.UserData,'globalIdx')
                    mapIdx = src.UserData.globalIdx;            % per-series mapping
                end

                                
                if isempty(mapIdx) || idxNearest > numel(mapIdx)
                    self.setStatus_('Click mapping error: series index out of range.');
                    return;
                end

                selectedGlobalIdx = mapIdx(idxNearest);
                
                % Select the file and refresh the preview
                %selectedFileName = string(self.FileIDs{selectedGlobalIdx});
                %self.FileList.Value = selectedFileName;

                %self.onSelectFile_(selectedGlobalIdx);  % repaints rectangles for that image

                % -------------------------------------------------------------
                % Select the FIT source image corresponding to this calibration
                % strip, even when the navigator contains [FIT]/[TEST] labels.
                % -------------------------------------------------------------

                selectedFileName = string(self.FileIDs{selectedGlobalIdx});

                % Build filenames corresponding to self.ImageFiles
                fitNames = strings(numel(self.ImageFiles), 1);

                for k = 1:numel(self.ImageFiles)
                    [~, name, ext] = fileparts(self.ImageFiles(k));
                    fitNames(k) = string(name) + string(ext);

                end

                % Find which fitting source image contains this strip
                localFileIdx = find( ...
                    fitNames == selectedFileName, ...
                    1, ...
                    'first');

                if isempty(localFileIdx)
                    self.setStatus_(sprintf( ...
                        'Could not locate fitting source image: %s', ...
                        selectedFileName));
                    return;

                end

                % Find the corresponding row in the combined navigator
                navRow = find( ...
                    self.FileListDatasetType == "fit" & ...
                    self.FileListDatasetIndex == localFileIdx, ...
                    1, ...
                    'first');


                if isempty(navRow)
                    self.setStatus_( ...
                        'Could not locate fitting image in the navigator.');
                    return;

                end

                % Select the correct navigator entry
                self.FileList.Value = ...
                    self.FileList.Items{navRow};

                % Refresh image and highlight the selected calibration strip
                self.onSelectFile_(selectedGlobalIdx);


                % Specifically to handle right click
                self.LastClickedCalIdx   = idxNearest;
                self.LastClickedGlobalIx = selectedGlobalIdx;

            catch ME
                uialert(self.UIFigure, ...
                        sprintf('Marker click failed:\n%s', ME.message), ...
                        'Marker click error');
                %uialert(dlg, sprintf('Marker clicked failed:\n%s', ME.message), 'Marker click error');
            end

        end

        function applyOutlierFlagFromLastPick_(self, tf)
            if isempty(self.LastClickedGlobalIx)
                self.setStatus_('No calibration point selected.');
                return; 
            end
            self.applyOutlierFlag_(self.LastClickedGlobalIx, tf);
        end

        function applyOutlierFlag_(self, globalIdx, tf)

            if ~(isscalar(globalIdx) && globalIdx >= 1 && isfinite(globalIdx))
                self.setStatus_('Invalid calibration point selection.');
                return; 
            end

            % Ensure override length matches current strip count
            N = numel(self.x);
            if isempty(self.OutlierFlags.override) || numel(self.OutlierFlags.override) ~= N
                self.OutlierFlags.override = zeros(N,1,'int8');   % -1 keep, 0 none, +1 out
            end

            % Map click: tf==true => force OUT (+1), tf==false => force KEEP (-1)
            self.OutlierFlags.override(globalIdx) = int8( tf*2 - 1 );   % true->+1, false->-1

            % Rebuild final mask using current auto + overrides
            auto = false(N,1);
            if ~isempty(self.OutlierFlags.auto)
                auto(1:min(N,numel(self.OutlierFlags.auto))) = logical(self.OutlierFlags.auto(1:min(N,numel(self.OutlierFlags.auto))));
            end
            ovr  = self.OutlierFlags.override;  % int8
            self.OutlierFlags.final = ( auto | (ovr==+1) ) & ~(ovr==-1);

            self.ModelDirty = true;   % user changed outlier set; model not recomputed yet
            % Changing which calibration points are used changes the GP model,
            % so any previous test concentration predictions are now stale.

            if ~isempty(self.TestBrowseButton) && isvalid(self.TestBrowseButton)
                self.TestBrowseButton.Enable = 'off';
            end

            % Existing test overlay/predictions are also stale
            if ~isempty(self.OverlayTestButton) && isvalid(self.OverlayTestButton)
                self.OverlayTestButton.Enable = 'off';
            end

            self.invalidateTestPredictions_();

            % Two-line title to indicate the model wasnâ€™t recomputed yet
            if isempty(self.PlotAxes) || ~isvalid(self.PlotAxes)
                return;
            end
            baseTitle = 'GP fit with confidence interval';
            if isfield(self.PlotParams,'figure_name') && ~isempty(self.PlotParams.figure_name)
                baseTitle = sprintf('%s: %s', self.PlotParams.figure_name, baseTitle);
            end
            self.PlotAxes.Title.Interpreter = 'none';
            self.PlotAxes.Title.String = {baseTitle, 'NOT recalculated (press Run Pipeline to refit model)'};
            if ~isempty(self.ExportButton) && isvalid(self.ExportButton)
                self.ExportButton.Enable = 'off';
            end


            % Repaint only the calibration points (blue used vs grey outlier)
            self.refreshCalibrationPoints_();

            % Reattach context menu to the (possibly recreated) blue series
            if ~isempty(self.CalibrationUsedLineHandle) && isvalid(self.CalibrationUsedLineHandle) ...
                    && ~isempty(self.CalContextMenu) && isvalid(self.CalContextMenu)
                self.CalibrationUsedLineHandle.UIContextMenu = self.CalContextMenu;
            end

            % Status
            if tf
                tmp_str = 'OUTLIER (override)';
            else
                tmp_str = 'KEEP (override)';
            end
            self.setStatus_(sprintf('Strip %d â†’ %s', globalIdx, tmp_str));

            % Repaint only the calibration points (blue used vs grey outlier)
            self.refreshCalibrationPoints_();
            
            % Reattach context menu to the (possibly recreated) blue series
            if ~isempty(self.CalibrationUsedLineHandle) && isvalid(self.CalibrationUsedLineHandle) ...
                && ~isempty(self.CalContextMenu) && isvalid(self.CalContextMenu)
                self.CalibrationUsedLineHandle.UIContextMenu = self.CalContextMenu;
            end

            % Status
            if tf
                tmp_str = 'OUTLIER';
            else
                tmp_str = 'IN USE';
            end
            self.setStatus_(sprintf('Strip %d â†’ %s', globalIdx, tmp_str));
        end


        function markPlotNeedsRerun_(self)
            if isempty(self.PlotAxes) || ~isvalid(self.PlotAxes)
                return;
            end
            baseTitle = 'GP fit with confidence interval';
            if isfield(self.PlotParams,'figure_name') && ~isempty(self.PlotParams.figure_name)
                baseTitle = sprintf('%s: %s', self.PlotParams.figure_name, baseTitle);
            end
            self.PlotAxes.Title.Interpreter = 'none';
            self.PlotAxes.Title.String = {baseTitle, 'NOT recalculated (press Run Pipeline to refit model)'};
        end


        function refreshCalibrationPoints_(self)
            ax = self.PlotAxes;
            if isempty(ax) || ~isvalid(ax) || isempty(self.x), return; end

            % Remove previous point layers (keep GP/CI/QDR etc.)
            delete(findall(ax,'Type','line','-and','DisplayName','Calibration'));
            delete(findall(ax,'Type','line','-and','DisplayName','Outlier'));

            % Build masks from grouped struct: use the FINAL outlier mask
            N  = numel(self.x);
            gf = false(N,1);
            if isstruct(self.OutlierFlags) && ~isempty(self.OutlierFlags.final)
                nF = numel(self.OutlierFlags.final);
                gf(1:min(N,nF)) = logical(self.OutlierFlags.final(1:min(N,nF)));
            end

            % Only finite points are plottable
            usedMask  = ~gf & isfinite(self.x(:)) & isfinite(self.TestInt(:));
            outlierMask =  gf & isfinite(self.x(:)) & isfinite(self.TestInt(:));

            % y-values for scatter (reuse the intensity calc)
            y_used  = self.TestInt(usedMask);
            y_outlier = self.TestInt(outlierMask);

            % Plot
            col.blue = [0 0.447 0.741];
            hold(ax,'on');

            usedIdxs = find(usedMask); % It finds the indices of all elements that are true

            % USED (blue circles) â€” clickable
            pnt_h = plot(ax, log10(self.x(usedMask)+1), y_used, 'o', ...
                'MarkerFaceColor', col.blue, 'MarkerEdgeColor','k', ...
                'MarkerSize', 6, 'LineWidth', 0.5, 'DisplayName','Calibration');

            set(pnt_h, 'HitTest','on','PickableParts','all', ...
                'ButtonDownFcn', @(s,e) self.onCalibrationMarkerClick_(s,e), ...
                'UIContextMenu', self.CalContextMenu);

            self.CalibrationUsedLineHandle = pnt_h;

            if ~isempty(usedIdxs)
                pnt_h.UserData = struct('globalIdx', usedIdxs);
            end

            % OUTLIERS (grey squares) - clickable too
            outlierIdxs = find(outlierMask);
            pntg_h = plot(ax, log10(self.x(outlierMask)+1), y_outlier, 's', ...
                'MarkerFaceColor',[0.8 0.8 0.8], 'MarkerEdgeColor','k', ...
                'MarkerSize', 6, 'LineWidth', 0.5, 'DisplayName','Outlier');

            % Make them clickable & share same callback
            set(pntg_h, 'HitTest','on','PickableParts','all', ...
                'ButtonDownFcn', @(s,e) self.onCalibrationMarkerClick_(s,e), ...
                'UIContextMenu', self.CalContextMenu);  % right-click context menu too

            self.CalibrationOutlierLineHandle = pntg_h;

            if ~isempty(outlierIdxs)
                pntg_h.UserData = struct('globalIdx', outlierIdxs);
            end

            legend(ax, 'Location','northwest','Box','on');
            hold(ax,'off');
        end

        function onPointerMove_(self, src, ~)
            % Default pointer
            newPtr = 'arrow';

            try
                obj = hittest(src);   % graphics object under the cursor
                if isempty(obj) || ~isvalid(obj)
                    src.Pointer = newPtr;
                    return;
                end

                 % --- 1) Hover over calibration markers (blue or grey)
                overMarker = false;
                ln = ancestor(obj, 'matlab.graphics.chart.primitive.Line');

                % if ~isempty(ln) && isvalid(ln)
                %     if ( ~isempty(self.CalibrationUsedLineHandle)  && isvalid(self.CalibrationUsedLineHandle)  && isequal(ln, self.CalibrationUsedLineHandle) ) || ...
                %     ( ~isempty(self.CalibrationOutlierLineHandle) && isvalid(self.CalibrationOutlierLineHandle) && isequal(ln, self.CalibrationOutlierLineHandle) )
                %         overMarker = true;
                %     end
                % end

                if ~isempty(ln) && isvalid(ln)
                    % Calibration point?
                    overCalibrationMarker = ...
                        (~isempty(self.CalibrationUsedLineHandle) && ...
                        isvalid(self.CalibrationUsedLineHandle) && ...
                        isequal(ln, self.CalibrationUsedLineHandle)) || ...
                        (~isempty(self.CalibrationOutlierLineHandle) && ...
                        isvalid(self.CalibrationOutlierLineHandle) && ...
                        isequal(ln, self.CalibrationOutlierLineHandle));


                    % Test point?
                    overTestMarker = false;

                    if ~isempty(self.TestPlotHandle)

                        validTestHandles = ...
                            self.TestPlotHandle(isvalid(self.TestPlotHandle));

                        for k = 1:numel(validTestHandles)
                            if isequal(ln, validTestHandles(k))
                                overTestMarker = true;
                                break;
                            end

                        end
                    end

                    overMarker = ...
                        overCalibrationMarker || overTestMarker;

                end

                % --- 2) Hover over image with active boxes
                overImage = isequal(ancestor(obj,'matlab.ui.control.UIAxes'), self.ImageAxes);
                hasBoxes  = (~isempty(self.CurrentBB0) && size(self.CurrentBB0,1) > 0) || ...
                            ~isempty(findall(self.ImageAxes,'Type','rectangle'));
                
                % --- 3) Choose cursor
                if overMarker || (overImage && hasBoxes)
                    newPtr = 'hand';
                end


            catch
                % swallow any runtime hit test errors
            end

            if ~strcmp(src.Pointer, newPtr)
                src.Pointer = newPtr;
            end

        end

        function refreshTestPredictions_(self)
            if isempty(self.TestSampleInt), return; end
            try
                self.predictTestConcentrations_();
                self.HasTestData = true;
                self.OverlayTestButton.Enable = 'on';
                if self.TestOverlayVisible, self.onOverlayTest_(); end
            catch ME
                self.HasTestData = false;
                self.OverlayTestButton.Enable = 'off';
                fprintf('Could not refresh test predictions: %s\n', ME.message);
            end
        end

        function T = testDataTable_(self)
            n = numel(self.TestSampleInt);
            if n == 0
                T = table();
                return;
            end
            flags = self.TestOutlierFlags;
            if isempty(flags), flags = false(n, 1); end
            predicted = self.TestPredictedConc;
            if isempty(predicted), predicted = nan(n, 1); end
            T = make_test_data_table(self.TestFileIDs, self.TestActualConc, ...
                predicted, self.TestSampleInt, flags, self.Export_conc_unit, ...
                self.Export_qdr_conc, self.TestInferenceStatus);
            T.source_folder = repmat(self.TestImageDir, n, 1);
        end

        function menu = testContextMenu_(self, target)
            % Bind the clicked graphics object directly. R2022a supplies
            % ActionData without a ContextObject property to menu callbacks.
            % Remove menus whose marker/image was replaced during a refresh.
            menus = findall(self.UIFigure, 'Type','uicontextmenu', 'Tag','TestContext');
            for k = 1:numel(menus)
                if ~isgraphics(menus(k).UserData), delete(menus(k)); end
            end
            existing = target.ContextMenu;
            if ~isempty(existing) && isvalid(existing) && strcmp(existing.Tag,'TestContext')
                menu = existing;
                return;
            end
            menu = uicontextmenu(self.UIFigure, 'Tag','TestContext', ...
                'UserData',target, ...
                'ContextMenuOpeningFcn',@(~,~) self.onTestContextOpening_(target));
            uimenu(menu, 'Text','Mark as outlier', ...
                'MenuSelectedFcn',@(~,~) self.applyTestOutlierFromLastPick_(true));
            uimenu(menu, 'Text','Unmark outlier', ...
                'MenuSelectedFcn',@(~,~) self.applyTestOutlierFromLastPick_(false));
        end

        function onTestContextOpening_(self, src)
            % Resolve this menu's bound marker/image, rather than a stale pick.
            self.LastClickedTestIdx = [];
            if ~isgraphics(src), return; end
            cp = self.PlotAxes.CurrentPoint;
            if isgraphics(src, 'line') && isstruct(src.UserData) && ...
                    isfield(src.UserData, 'globalIdx')
                % Measure distances in axes fractions so response/concentration
                % units do not decide which nearby replicate gets selected.
                span = [diff(self.PlotAxes.XLim), diff(self.PlotAxes.YLim)];
                span(span == 0) = 1;
                d2 = ((src.XData(:)-cp(1,1))/span(1)).^2 + ...
                    ((src.YData(:)-cp(1,2))/span(2)).^2;
                [~, row] = min(d2);
                self.LastClickedTestIdx = src.UserData.globalIdx(row);
            elseif isgraphics(src, 'image') && self.CurrentPreviewDataset == "test"
                cp = self.ImageAxes.CurrentPoint;
                bb = self.CurrentBB0;
                inside = cp(1,1) >= bb(:,1) & cp(1,1) <= bb(:,1)+bb(:,3) & ...
                    cp(1,2) >= bb(:,2) & cp(1,2) <= bb(:,2)+bb(:,4);
                row = find(inside, 1);
                if ~isempty(row), self.LastClickedTestIdx = self.CurrentIdxs(row); end
            end
        end

        function applyTestOutlierFromLastPick_(self, tf)
            if isempty(self.LastClickedTestIdx)
                self.setStatus_('Right-click a test point or test strip first.');
                return;
            end
            self.applyTestOutlierFlag_(self.LastClickedTestIdx, tf);
        end

        function applyTestOutlierFlag_(self, idx, tf)
            n = numel(self.TestSampleInt);
            if ~(isscalar(idx) && isfinite(idx) && idx == fix(idx) && idx >= 1 && idx <= n)
                self.setStatus_('Invalid test strip selection.');
                return;
            end
            if numel(self.TestOutlierFlags) ~= n
                self.TestOutlierFlags = false(n, 1);
            end
            self.TestOutlierFlags(idx) = logical(tf);
            self.LastClickedTestIdx = idx;
            self.refreshTestStripDetails_(idx);
            % Test flags are independent of the calibration fit and its LoD/QDR.
            if self.HasTestData && ~self.ModelDirty && self.TestOverlayVisible
                self.onOverlayTest_();
            end
            if self.CurrentPreviewDataset == "test"
                self.onSelectFile_(idx);
            end
            state = 'IN USE';
            if tf, state = 'OUTLIER'; end
            self.setStatus_(sprintf('Test strip %d: %s. Calibration unchanged.', idx, state));
        end

        function refreshTestStripDetails_(self, idx)
            windows = findall(groot,'Type','figure','Tag','LFAnalyticsTestStripDetails');
            for k = 1:numel(windows)
                info = windows(k).UserData;
                if ~isequal(info.owner, self) || info.index ~= idx, continue; end
                excluded = self.TestOutlierFlags(idx);
                axesList = findall(windows(k),'Type','axes');
                for j = 1:numel(axesList)
                    titleText = erase(string(axesList(j).Title.String), '  (OUTLIER)');
                    if excluded, titleText = titleText + '  (OUTLIER)'; end
                    axesList(j).Title.String = titleText;
                end
                color = self.stripBoxColor_(idx, "test");
                set(findall(windows(k),'Type','rectangle'), 'EdgeColor',color);
            end
        end

        function onOverlayTest_(self)
            if ~self.HasTestData || isempty(self.TestSampleInt)
                self.setStatus_('No processed test data are available.');
                return;
            end
            if self.ModelDirty
                self.setStatus_('Run Pipeline to refit before overlaying test points.');
                return;
            end
            ax = self.PlotAxes;
            delete(findall(ax, 'Tag','LFAnalyticsTestPoints'));
            T = self.testDataTable_();
            self.TestPlotHandle = plot_test_data(ax, T, true);
            self.TestOverlayVisible = true;
            for k = 1:numel(self.TestPlotHandle)
                menu = self.testContextMenu_(self.TestPlotHandle(k));
                set(self.TestPlotHandle(k), 'HitTest','on', 'PickableParts','all', ...
                    'UIContextMenu',menu, 'ButtonDownFcn', ...
                    @(src,evt) self.onTestMarkerClick_(src,evt));
            end
            % Extend limits/ticks when test points lie beyond the calibration axes.
            valid = isfinite(T.plotted_concentration) & T.plotted_concentration >= 0 & ...
                isfinite(T.testline_int);
            if any(valid)
                xp = log10(T.plotted_concentration(valid)+1);
                yp = T.testline_int(valid);
                xl = ax.XLim; yl = ax.YLim;
                dx = max(diff(xl), eps); dy = max(diff(yl), eps);
                ax.XLim = [min(xl(1), min(xp)-0.02*dx), max(xl(2), max(xp)+0.02*dx)];
                ax.YLim = [min(yl(1), min(yp)-0.02*dy), max(yl(2), max(yp)+0.02*dy)];
                setNiceLogTicks(ax, [self.x(:); T.plotted_concentration(valid)]);
            end
            legend(ax, 'show');
            self.setStatus_(sprintf('Overlaid %d test points (%d flagged outliers).', ...
                nnz(valid), nnz(T.outlier_flag)));
        end

        function onTestMarkerClick_(self, src, event)

            try

                if isempty(src) || ~isvalid(src)
                    return;
                end

                % ---------------------------------------------------------
                % Find which marker in this plotted series was clicked
                % ---------------------------------------------------------
                pt = event.IntersectionPoint;

                clickedX = pt(1);
                clickedY = pt(2);


                xData = src.XData(:);
                yData = src.YData(:);


                if isempty(xData) || isempty(yData)
                    return;
                end


                % Nearest plotted marker
                d2 = ...
                    (xData - clickedX).^2 + ...
                    (yData - clickedY).^2;

                [~, idxNearest] = min(d2);


                % ---------------------------------------------------------
                % Convert plotted-point index back to TEST strip index
                % ---------------------------------------------------------
                if ~isstruct(src.UserData) || ...
                ~isfield(src.UserData, 'globalIdx')

                    self.setStatus_( ...
                        'Test point mapping information is missing.');

                    return;

                end


                mapIdx = src.UserData.globalIdx;


                if idxNearest > numel(mapIdx)

                    self.setStatus_( ...
                        'Test point mapping index is out of range.');

                    return;

                end

                selectedTestIdx = mapIdx(idxNearest);
                self.LastClickedTestIdx = selectedTestIdx;

                % ---------------------------------------------------------
                % Select corresponding [TEST] source image and highlight
                % the clicked strip
                % ---------------------------------------------------------
                self.selectTestStripInNavigator_(selectedTestIdx);

            catch ME

                uialert(self.UIFigure, ...
                    sprintf('Test marker click failed:\n%s', ME.message), ...
                    'Test marker error');

            end

        end

        function selectTestStripInNavigator_(self, testStripIdx)

            % -------------------------------------------------------------
            % Validate test-strip index
            % -------------------------------------------------------------
            if ~isscalar(testStripIdx) || ...
            testStripIdx < 1 || ...
            testStripIdx > numel(self.TestFileIDs)

                self.setStatus_( ...
                    'Invalid test strip index.');

                return;

            end


            % Source filename for this test strip
            selectedFileName = ...
                string(self.TestFileIDs{testStripIdx});


            % -------------------------------------------------------------
            % Find this source image inside TestImageFiles
            % -------------------------------------------------------------
            testNames = strings( ...
                numel(self.TestImageFiles), 1);


            for k = 1:numel(self.TestImageFiles)

                [~, name, ext] = ...
                    fileparts(self.TestImageFiles(k));

                testNames(k) = ...
                    string(name) + string(ext);

            end


            localFileIdx = find( ...
                testNames == selectedFileName, ...
                1, ...
                'first');


            if isempty(localFileIdx)

                self.setStatus_(sprintf( ...
                    'Could not locate test source image: %s', ...
                    selectedFileName));

                return;

            end


            % -------------------------------------------------------------
            % Find the corresponding row of the combined FileList
            % -------------------------------------------------------------
            navRow = find( ...
                self.FileListDatasetType == "test" & ...
                self.FileListDatasetIndex == localFileIdx, ...
                1, ...
                'first');


            if isempty(navRow)

                self.setStatus_( ...
                    'Could not locate the test image in the navigator.');

                return;

            end


            % -------------------------------------------------------------
            % Select [TEST] file
            % -------------------------------------------------------------
            self.FileList.Value = ...
                self.FileList.Items{navRow};


            % Refresh preview and highlight the clicked test strip
            self.onSelectFile_(testStripIdx);

            % -------------------------------------------------------------
            % Status message
            % -------------------------------------------------------------
            if numel(self.TestActualConc) >= testStripIdx && ...
            isfinite(self.TestActualConc(testStripIdx))

                self.setStatus_(sprintf( ...
                    'Selected TEST strip %d: actual concentration %.3g.', ...
                    testStripIdx, ...
                    self.TestActualConc(testStripIdx)));

            elseif numel(self.TestPredictedConc) >= testStripIdx && ...
                isfinite(self.TestPredictedConc(testStripIdx))

                self.setStatus_(sprintf( ...
                    'Selected TEST strip %d: predicted concentration %.3g.', ...
                    testStripIdx, ...
                    self.TestPredictedConc(testStripIdx)));

            else

                self.setStatus_(sprintf( ...
                    'Selected TEST strip %d.', ...
                    testStripIdx));

            end

        end

        function setBusy_(self, msg)
            if nargin < 2 || isempty(msg); msg = 'Working...'; end
            self.RunButton.Enable = 'off';
            self.StatusLabel.Text = msg;
            drawnow;
        end

        function setReady_(self,msg)
            if nargin < 2 || isempty(msg); msg = 'Ready.'; end
            self.RunButton.Enable = 'on';
            self.StatusLabel.Text = msg;
            drawnow;
        end

        function setStatus_(self,msg)
            self.StatusLabel.Text = msg;
            drawnow;
        end

        function tablePath = findCalibrationTable_(self, dataDir)
            tablePath = "";
            preferred = {'calibration_input.xlsx', 'calibration_input.csv', ...
                         'concentration_response.xlsx', 'concentration_response.csv', ...
                         'conc_response.xlsx', 'conc_response.csv'};

            for k = 1:numel(preferred)
                candidate = fullfile(dataDir, preferred{k});
                if exist(candidate, 'file') == 2
                    tablePath = string(candidate);
                    return;
                end
            end

            candidates = [dir(fullfile(dataDir, '*.xlsx')); dir(fullfile(dataDir, '*.csv'))];
            for k = 1:numel(candidates)
                candidate = fullfile(candidates(k).folder, candidates(k).name);
                try
                    T = readtable(candidate, 'TextType', 'string', 'VariableNamingRule', 'preserve');
                    if self.tableColumnIndex_(T.Properties.VariableNames, ["concentration","conc"]) > 0 && ...
                       self.tableColumnIndex_(T.Properties.VariableNames, ["testlineintensity","testline","response","intensity"]) > 0
                        tablePath = string(candidate);
                        return;
                    end
                catch
                end
            end
        end

        function [x, testInt, fileIDs, outlierFlags] = loadCalibrationTable_(self, tablePath)
            T = readtable(tablePath, 'TextType', 'string', 'VariableNamingRule', 'preserve');
            names = string(T.Properties.VariableNames);

            concIdx = self.tableColumnIndex_(names, ["concentration","conc"]);
            responseIdx = self.tableColumnIndex_(names, ["testlineintensity","testline","response","intensity"]);
            if concIdx == 0 || responseIdx == 0
                error('Table must contain concentration and response/intensity columns.');
            end

            x = self.tableColumnToDouble_(T{:, concIdx});
            testInt = self.tableColumnToDouble_(T{:, responseIdx});

            idIdx = self.tableColumnIndex_(names, ["id","file","filename","sample"]);
            if idIdx > 0
                fileIDs = cellstr(string(T{:, idIdx}));
            else
                fileIDs = arrayfun(@(k) sprintf('row_%03d', k), (1:height(T)).', 'UniformOutput', false);
            end

            outlierIdx = self.tableColumnIndex_(names, ["outlierflag","outlier","exclude","excluded"]);
            if outlierIdx > 0
                outlierVals = T{:, outlierIdx};
                if islogical(outlierVals)
                    outlierFlags = outlierVals(:);
                elseif isnumeric(outlierVals)
                    outlierFlags = outlierVals(:) ~= 0;
                else
                    outlierText = lower(string(outlierVals(:)));
                    outlierFlags = ismember(outlierText, ["true","t","yes","y","1","outlier","exclude","excluded"]);
                end
            else
                outlierFlags = false(height(T), 1);
            end

            valid = isfinite(x) & isfinite(testInt);
            if ~any(valid)
                error('No rows contained finite concentration and response values.');
            end
            if any(x(valid) < 0)
                error('Concentration values must be non-negative.');
            end

            x = x(valid);
            testInt = testInt(valid);
            fileIDs = fileIDs(valid);
            outlierFlags = outlierFlags(valid);
        end

        function idx = tableColumnIndex_(~, names, patterns)
            normalized = regexprep(lower(string(names)), '[^a-z0-9]', '');
            patterns = regexprep(lower(string(patterns)), '[^a-z0-9]', '');
            idx = 0;
            for p = 1:numel(patterns)
                hit = find(contains(normalized, patterns(p)), 1, 'first');
                if ~isempty(hit)
                    idx = hit;
                    return;
                end
            end
        end

        function values = tableColumnToDouble_(~, raw)
            if isnumeric(raw)
                values = double(raw(:));
            else
                values = str2double(string(raw(:)));
            end
        end

        function value = getPlotParam_(self, params, fieldName, defaultValue)
            %#ok<INUSD>
            if isstruct(params) && isfield(params, fieldName) && ~isempty(params.(fieldName))
                value = params.(fieldName);
            else
                value = defaultValue;
            end
        end

        function [LoD, LC] = estimateLoDFromFit_(self, xx, y_hat, var_total, alpha_error, beta_error)
            %#ok<INUSD>
            mu_blank = y_hat(1);
            sd_blank = sqrt(var_total(1));
            LC = mu_blank + norminv(1 - alpha_error) * sd_blank;

            sd_y = sqrt(var_total);
            power_det = 1 - normcdf((LC - y_hat) ./ sd_y);
            idx_LoD = find(power_det >= 1 - beta_error, 1, 'first');

            if isempty(idx_LoD)
                LoD = NaN;
            else
                LoD = xx(idx_LoD);
            end
        end


        function addLoDLabel_(self, ax, LoD, conc_unit)
            %#ok<INUSD>
            if ~isfinite(LoD)
                return;
            end

            lod_conc = 10.^LoD - 1;
            label = sprintf('LoD = %.3g %s', lod_conc, char(conc_unit));
            text(ax, 0.03, 0.94, label, ...
                'Units', 'normalized', ...
                'HorizontalAlignment', 'left', ...
                'VerticalAlignment', 'top', ...
                'BackgroundColor', 'w', ...
                'Margin', 4, ...
                'EdgeColor', [0.85 0.85 0.85], ...
                'Interpreter', 'none', ...
                'FontWeight', 'bold');
        end

        function clearAllState_(self)

            % Calibration is no longer valid
            self.HasCalibrationModel = false;

            % Cached calibration image model
            self.CalBlankLatent    = [];
            self.CalBlankMean      = [];
            self.CalTestlineLatent = [];
            self.CalBrightMeanDefl = [];

            self.CalPriorBins = [];
            self.CalPriorRel  = [];

            self.CalTestlineWidth  = NaN;
            self.CalTestlineHeight = NaN;

            % Test data depend on the calibration model,
            % so they must also be cleared.
            self.resetTestState_();
                        
            % Pipeline results
            self.RawStrips     = {};
            self.x             = [];
            self.BBoxes        = [];
            self.FileIDs       = {};
            self.RotatedStrips = {};
            self.StripMasks    = {};
            self.StdTestlineMasks = {};
            self.ScoreMaps = {};
            self.OutlierFlags       = [];

            % Cached per-preview state
            self.CurrentBB0    = [];
            self.CurrentIdxs   = [];
            self.CurrentPreviewDataset = "fit";

            self.TestInt = [];
            self.HasExtractedIntensities = false;

            % Control logics
            self.NeedsReloadProcessLFA = true;
            self.LastLoadedDir = "";

            % Variables needed to do exports
            self.Export_xx            = [];
            self.Export_y_hat         = [];
            self.Export_lower_bound   = [];
            self.Export_upper_bound   = [];

            self.Export_LC            = -Inf;
            self.Export_LoD           = -Inf;
            self.Export_LoD_boot_ci   = [NaN NaN];
            self.Export_LoD_boot_reps = 0;
            self.Export_LoD_boot_seed = NaN;

            self.Export_theta_main_hat= [];
            self.Export_theta_aux_hat = [];

            self.Export_kernel        = function_handle.empty;

            self.Export_alpha_error   = -Inf;
            self.Export_beta_error    = -Inf;
            self.Export_max_cv        = -Inf;
            self.Export_overlay_QDR   = false;
            self.Export_figure_name   = '';
            self.Export_conc_unit = '';

            self.Export_qdr_x         = [];
            self.Export_qdr_conc      = -Inf;

            self.OutlierFlags = struct('auto',[],'override',[],'final',[]);

            % File navigation
            self.ImageFiles    = strings(0,1);
            self.FileList.Items = {};

            % Clear visuals
            if ~isempty(self.ImageAxes) && isvalid(self.ImageAxes)
                cla(self.ImageAxes);                                  % clear image
                delete(findall(self.ImageAxes,'Type','rectangle'));   % clear overlays
                axis(self.ImageAxes,'image');
                pbaspect(self.ImageAxes,[7 5 1]);
                colormap(self.ImageAxes, gray);
            end
            if ~isempty(self.PlotAxes) && isvalid(self.PlotAxes)
                cla(self.PlotAxes,'reset');      % full reset clears lines, legend, styles
                legend(self.PlotAxes,'off');     % extra safety (handles lingering legends)
                title(self.PlotAxes, sprintf('Final fit / confidence\n'));
                xlabel(self.PlotAxes, self.concentrationAxisLabel_(self.PlotParams.conc_unit));
                ylabel(self.PlotAxes,'Intensity');
                grid(self.PlotAxes,'on'); box(self.PlotAxes,'on');
            end

            % Last-picked point in the plot(resolved at menu-open or left-click)
            self.LastClickedCalIdx = [];
            self.LastClickedGlobalIx = [] ;

            % Status
            self.setStatus_('Cleared previous data.');

            if ~isempty(self.ExportButton) && isvalid(self.ExportButton)
                self.ExportButton.Enable = 'off';
            end
        end

        function resetTestState_(self)
            % Old detail callbacks must not target row indices in a new dataset.
            windows = findall(groot,'Type','figure','Tag','LFAnalyticsTestStripDetails');
            for k = 1:numel(windows)
                if isequal(windows(k).UserData.owner, self), delete(windows(k)); end
            end

            % ---------- Test input ----------
            self.TestImageFiles = strings(0,1);
            self.TestImageDir   = "";

            % ---------- Test image-processing data ----------
            self.TestRawStrips = {};
            self.TestBBoxes    = [];
            self.TestFileIDs   = {};

            self.TestRotatedStrips    = {};
            self.TestStripMasks       = {};
            self.TestStdTestlineMasks = {};
            self.TestScoreMaps        = {};

            % ---------- Test results ----------
            self.TestSampleInt     = [];
            self.TestActualConc    = [];
            self.TestPredictedConc = [];
            self.TestInferenceStatus = strings(0,1);
            self.TestOutlierFlags = [];
            self.LastClickedTestIdx = [];
            self.TestOverlayVisible = false;

            self.HasTestData = false;
            self.TestHasKnownConcentrations = false;

            % ---------- Current preview cache ----------
            self.TestCurrentBB0  = [];
            self.TestCurrentIdxs = [];

            % ---------- Remove test points from calibration plot ----------
            % if ~isempty(self.TestPlotHandle) && isvalid(self.TestPlotHandle)
            %     delete(self.TestPlotHandle);
            % end

            % self.TestPlotHandle = ...
            %     matlab.graphics.chart.primitive.Line.empty;
            if ~isempty(self.TestPlotHandle)
                validHandles = self.TestPlotHandle( ...
                    isvalid(self.TestPlotHandle));

                if ~isempty(validHandles)
                    delete(validHandles);
                end

            end

            self.TestPlotHandle = ...
                matlab.graphics.chart.primitive.Line.empty;

            % ---------- Navigator mappings ----------
            self.FileListDatasetType  = strings(0,1);
            self.FileListDatasetIndex = [];

            % ---------- Test-data field ----------
            if ~isempty(self.TestDataField) && isvalid(self.TestDataField)
                self.TestDataField.Value = '';
            end

            % ---------- Disable test controls ----------
            if ~isempty(self.TestBrowseButton) && isvalid(self.TestBrowseButton)
                self.TestBrowseButton.Enable = 'off';
            end

            if ~isempty(self.OverlayTestButton) && isvalid(self.OverlayTestButton)
                self.OverlayTestButton.Enable = 'off';
            end

        end


        function bringToFront_(self)
            try
                oldWS = self.UIFigure.WindowStyle;
                self.UIFigure.WindowStyle = 'alwaysontop';
                drawnow; 
                pause(0.02);             % allow the window manager to process
                self.UIFigure.WindowStyle = oldWS;
                drawnow;
            catch
                % Fallback for older MATLAB releases.
                try
                    show(self.UIFigure); 
                end     % often brings a uifigure to front
            end
        end

        function bringDlgToFront_(self, dlg)
            % Bring a dialog (uifigure or uiprogressdlg, etc.) to the front.

            if nargin < 2 || isempty(dlg) || ~isvalid(dlg)
                return;   % silently fail if no dialog passed
            end

            try
                oldWS = self.UIFigure.WindowStyle;
                oldDlgS = dlg.WindowStyle;

                self.UIFigure.WindowStyle = 'alwaysontop';
                dlg.WindowStyle = 'alwaysontop';

                drawnow; 
                pause(0.02);      
                self.UIFigure.WindowStyle = oldWS;
                dlg.WindowStyle = oldDlgS;
                
                drawnow;
            catch
                % Fallback for older MATLAB releases.
                try
                    show(self.UIFigure); 
                    show(dlg);
                end     % often brings a uifigure to front
            end

        end

    end


end
