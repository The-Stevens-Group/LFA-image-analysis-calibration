classdef LFIAApp < handle
    % Simple MATLAB UI to run the LFIA pipeline.
    %
    % How to use:
    % 1) Save this file as LFIAApp.m
    % 2) In MATLAB, run: app = LFIAApp;
    % 3) Click "Browse..." to select your data folder (e.g., data/raw_data/120nm_10_PtNC)
    % 4) Click "Run Pipeline". The left pane shows the first loaded strip; the right
    % pane shows the final GP fit plot.
    %
    % Notes:
    % - This UI expects your pipeline helper functions (processLFIA, deskewStrips,
    % computeBlankLatent, computeTestlineLatent, detectTestlineMasks,
    % standardizeTestlineMask, GP_heteroscedasticity, not_so_tight) to be on the MATLAB path.
    % If they are not, uncomment the addpath lines in onRun_ to point to your project.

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
        NeedsReloadProcessLFIA logical = true   % first run should load once
        LastLoadedDir string = ""

        CurrentBB0 double = []     % mapped bboxes for the currently previewed file
        CurrentIdxs double = []    % global indices for those boxes (into RawStrips/BBoxes)

        TestInt double = []  

        % Interactivity helpers for strip clicking
        RotatedStrips
        StripMasks

        StdTestlineMasks cell = {}   % Mx1 cell, each logical mask in STRIP coords
        ScoreMaps        cell = {}   % Mx1 cell, each 2D double score map (same size as strip)
        ScoreMapCLim     double = []   % [global_min, global_max] for consistent color scaling
        GhostFlags struct = struct('auto',[],'override',[],'final',[])

        % User-configurable parameters for plotting
        PlotParams struct = struct( ...
            'alpha_error', 0.05, ...
            'beta_error',  0.05, ...
            'max_cv', 0.2, ...
            'figure_name', 'Calibration', ...
            'conc_unit', 'ng/mL', ...
            'overlay_LDR', true ...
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
        CalibrationGhostLineHandle matlab.graphics.chart.primitive.Line = matlab.graphics.chart.primitive.Line.empty

            %'export_path', fullfile(pwd, 'export'), ...
            %'w', 15, ...
            %'h', 7, ...
            %'export_format','svg', ...
            %'resolution', 1200, ...

        % --- For right-click context menu on calibration markers ---
        CalContextMenu matlab.ui.container.ContextMenu
        MenuMarkGhost  matlab.ui.container.Menu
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

        Export_theta_main_hat double = []
        Export_theta_aux_hat double = []

        Export_kernel function_handle 

        Export_alpha_error double = -Inf
        Export_beta_error double = -Inf
        Export_max_cv double = -Inf

        Export_overlay_LDR logical = false
        Export_figure_name string = ''
        Export_conc_unit string = ''

        Export_ldr_x double = []
        Export_ldr_conc double = -Inf

        % Paths (initialized later)
        projectRoot string
        codePath string
        fnPath string

        % Hack variables:
        ldrEdgeColor = [0.10 0.50 0.10];
    end

    % ---------- Public constructor ----------
    methods
        function self = LFIAApp()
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
            self.UIFigure = uifigure('Name','LFIA Pipeline','Position',pos);
%             self.UIFigure = uifigure('Name','LFIA Pipeline','Position',[60 60 1820 720]);
            % flip the figure pointer to 'hand'
            self.UIFigure.WindowButtonMotionFcn = @(src,evt) self.onPointerMove_(src,evt);
            
            self.UIFigure.Color = [1 1 1];

            % --- Main Grid ---
            % 3 rows: controls (fixed) + headers (fixed) + content (flex)
            % 3 columns: navigator (fixed 260 px), image (7x), plot (5x)
            self.Grid = uigridlayout(self.UIFigure,[3 3]);
            self.Grid.RowHeight = {80, 28, '1x'};
            self.Grid.ColumnWidth = {260, '7x', '5x'};
            self.Grid.Padding = [10 10 10 10];
            self.Grid.RowSpacing = 8; self.Grid.ColumnSpacing = 10;

            % --- Control Panel (row 1) ---
            self.ControlPanel = uipanel(self.Grid,'Title','Controls');
            self.ControlPanel.Layout.Row = 1; self.ControlPanel.Layout.Column = [1 3];
            self.ControlPanel.FontWeight = 'bold';
            self.ControlPanel.BackgroundColor = [1 1 1];

            g = uigridlayout(self.ControlPanel,[1 6]);
            g.RowHeight = {30};
            g.ColumnWidth = {90, '1x', 120, 140, 140, 140};
            g.Padding = [10 10 10 10]; g.RowSpacing = 8; g.ColumnSpacing = 8;


            self.DataLabel = uilabel(g,'Text','Data folder:');
            self.DataLabel.Layout.Row = 1; self.DataLabel.Layout.Column = 1;


            self.DataField = uieditfield(g,'text');
            self.DataField.Placeholder = 'e.g. C:/.../data/raw_data/120nm_10_PtNC';
            self.DataField.Layout.Row = 1; self.DataField.Layout.Column = 2;


            self.BrowseButton = uibutton(g,'Text','Browse...','ButtonPushedFcn',@(s,e) self.onBrowse_());
            self.BrowseButton.Layout.Row = 1; self.BrowseButton.Layout.Column = 3;


            self.RunButton = uibutton(g,'Text','Run Pipeline','ButtonPushedFcn',@(s,e) self.onRun_());
            self.RunButton.Layout.Row = 1; self.RunButton.Layout.Column = 4;
            self.RunButton.FontWeight = 'bold';

            self.SettingsButton = uibutton(g, 'Text','Plot Settings...', 'ButtonPushedFcn', @(s,e) self.onConfig_());
            self.SettingsButton.Layout.Row = 1;
            self.SettingsButton.Layout.Column = 5;

            self.ExportButton = uibutton(g,'Text','Export Plots','ButtonPushedFcn',@(s,e) self.onExportPlots_());
            self.ExportButton.Layout.Row = 1; self.ExportButton.Layout.Column = 6;
            self.ExportButton.IconAlignment = 'left';
            
            self.ExportButton.Enable = 'off';


            % --- Header row (row 2) ---
            % Left header: hint above navigator
            self.NavHintLabel = uilabel(self.Grid,'Text','Click a file in the following to preview');
            self.NavHintLabel.Layout.Row = 2; self.NavHintLabel.Layout.Column = 1;
            self.RunButton.FontWeight = 'bold';
            self.NavHintLabel.HorizontalAlignment = 'left';


            % Right header: status above image/plot spanning columns 2-3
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
            % title(self.ImageAxes,'Preview');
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
            xlabel(self.PlotAxes,'log10(x+1)'); ylabel(self.PlotAxes,'Intensity');
            grid(self.PlotAxes,'on'); box(self.PlotAxes,'on');


        end

        function onBrowse_(self)
            d = uigetdir(pwd,'Select LFIA data folder');
            if isnumeric(d) && d == 0
                self.bringToFront_();   % reclaim focus if user cancelled
                return; % canceled
            end

            % clear previous stuff
            self.clearAllState_()
            disp("[" + string(datetime('now','Format','yyyy-MM-dd HH:mm:ss')) + ...
                "] Loading, please don't press anything...");

            self.ImageDir = string(d);
            self.DataField.Value = char(self.ImageDir);
            self.populateFileList_();

            % % Load/cached inputs for this folder
            % self.setBusy_('Loading strips...');
            % try
            %     [self.RawStrips, self.x, self.BBoxes, self.FileIDs] = processLFIA(self.ImageDir);
            %     self.setStatus_(sprintf('Loaded %d strips from %s', numel(self.x), self.ImageDir));
            % catch ME
            %     self.setReady_();
            %     uialert(self.UIFigure, sprintf('Error in processLFIA: %s', ME.message), 'Pipeline error');
            %     return;
            % end
            % self.setReady_();

            % mark that a fresh run should re-execute processLFIA
            self.NeedsReloadProcessLFIA = true;

            self.bringToFront_();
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
                self.setStatus_('No image files found.');
                return;
            end
            [~,idx] = sort(lower({S.name})); S = S(idx);
            self.ImageFiles = strings(numel(S),1);
            for i = 1:numel(S)
                self.ImageFiles(i) = string(fullfile(S(i).folder,S(i).name));
            end
            self.FileList.Items = cellstr(string({S.name}));
            self.FileList.Value = self.FileList.Items{1};
            self.onSelectFile_();
        end
            
        function onRun_(self)
            dataDir = strtrim(self.DataField.Value);
            if isempty(dataDir) || ~isfolder(dataDir)
                uialert(self.UIFigure,'Please select a valid data folder.','Folder not found');
                return;
            end

            % decide whether to (re)load
            mustLoadProcessLFIA = self.NeedsReloadProcessLFIA || ~strcmp(self.LastLoadedDir, string(dataDir)) || isempty(self.RawStrips);

            if mustLoadProcessLFIA
                self.setBusy_('Loading strips...');disp("Loading strips...");
                
                try
                    [self.RawStrips, self.x, self.BBoxes, self.FileIDs] = processLFIA(dataDir);
                    self.LastLoadedDir = string(dataDir);
                    self.NeedsReloadProcessLFIA   = false;   % we’re up-to-date now

                catch ME
                    self.setReady_();
                    uialert(self.UIFigure, sprintf('Error in processLFIA: %s', ME.message), 'Pipeline error');
                    return;

                end

                if isempty(self.FileList.Items)
                    self.populateFileList_();
                end
            else
                % optional: let the user know we’re reusing cached data
                self.setStatus_('Reusing previously loaded data (no reload needed).');
                disp("Reusing previously loaded data (no reload needed).");
            end

                
                
            
            % Reuse cached data; only reload if user typed a different folder
            % dataDir = string(self.DataField.Value);
            % if dataDir ~= "" && dataDir ~= self.ImageDir
            %     self.ImageDir = dataDir;
            %     self.clearAllState_();
            %     self.populateFileList_();

            %     self.setBusy_('Loading strips...');
            %     try
            %         self.setBusy_('Loading strips...');disp("Loading strips...");
            %         [self.RawStrips, self.x, self.BBoxes, self.FileIDs] = processLFIA(self.ImageDir);
            %     catch ME
            %         self.setReady_();
            %         uialert(self.UIFigure, sprintf('Error in processLFIA: %s', ME.message), 'Pipeline error');
            %         return;
            %     end
            %     self.setReady_();
            % end

            if isempty(self.RawStrips) || isempty(self.x)
                uialert(self.UIFigure,'Please click Browse... to load a data folder first.','No data loaded');
                self.setReady_();
                return;
            end

            % if isempty(self.FileList.Items)
            %     self.populateFileList_();
            % end

            try
                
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
                [scoreMaps, testlineMasks, peakColumns, profiles, baselines, diffs, priorBins, priorRel, ghostFlags] = ...
                    detectTestlineMasks( rotatedStrips, stripMasks, self.x, ...
                                         blankLatent, blankMean, ...
                                         testlineLatent, brightMeanDefl, ...
                                         postBlurSigma, maskThreshold, minArea);

                self.setBusy_('Standardizing test-line masks...');disp("Standardizing test-line masks...");
                [stdTestlineMasks, ~, ~] = standardizeTestlineMask( ...
                    testlineMasks, scoreMaps, ghostFlags, self.x);

                self.StdTestlineMasks = stdTestlineMasks;
                self.ScoreMaps = scoreMaps;
                % Global score map range for consistent color scaling
                allVals = cellfun(@(S) [min(S(:)); max(S(:))], scoreMaps, 'UniformOutput', false);
                allVals = cell2mat(allVals);
                self.ScoreMapCLim = [min(allVals), max(allVals)];
                self.GhostFlags.auto = logical(ghostFlags);

                N = numel(self.GhostFlags.auto);
                if isempty(self.GhostFlags.override) || numel(self.GhostFlags.override) ~= N
                    self.GhostFlags.override = zeros(N,1,'int8');   % -1 keep, 0 none, +1 out
                end

                self.GhostFlags.final = ( self.GhostFlags.auto | (self.GhostFlags.override==+1) ) ...
                    & ~(self.GhostFlags.override==-1);

                % Keep existing downstream code working: use local ghostFlags = final
%                 ghostFlags = self.GhostFlags.final;

                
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

                % Cache it for later repaints
                self.TestInt = testInt;
                

                % GP fit
                self.setBusy_('Fitting GP with heteroscedastic noise...');disp("Fitting GP with heteroscedastic noise...");

                % Define kernel
                kernel = @(xi,xj,theta) theta(2)^2 * exp(-0.5 * (xi - xj').^2 / theta(1)^2);

                %%%%%%%%%%%% must be supplied as user input %%%%%%%%%%%%
                %[alpha_error, beta_error, export_path, figure_name, ...
                       %units_figure, w, h, export_format, resolution, conc_unit, overlay_LDR] = user_input();
                %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
                % -------- Use user-configurable params from self.PlotParams --------
                p = self.PlotParams;
                alpha_error   = p.alpha_error;
                beta_error    = p.beta_error;
                max_cv        = p.max_cv;
                %export_path   = p.export_path;
                figure_name   = p.figure_name;
                %units_figure  = p.units_figure;
                %w             = p.w;
                %h             = p.h;
                %export_format = p.export_format;
                %resolution    = p.resolution;
                conc_unit     = p.conc_unit;
                overlay_LDR   = p.overlay_LDR;

                % --- build masks from the FINAL ghost flags (merged auto + overrides) ---
                N = numel(self.x);
                gf = false(N,1);
                if isstruct(self.GhostFlags) && ~isempty(self.GhostFlags.final)
                    nF = numel(self.GhostFlags.final);
                    gf(1:min(N,nF)) = logical(self.GhostFlags.final(1:min(N,nF)));
                end

                usedMask = ~gf & isfinite(self.x(:)) & isfinite(self.TestInt(:));

                % ghosts by flag (x must be finite), and the subset we can plot (needs TestInt too)
                ghostMaskAll        = gf & isfinite(self.x(:));
                ghostMaskAllFinite  = ghostMaskAll & isfinite(self.TestInt(:));
                ghostIdxsFinite     = find(ghostMaskAllFinite);

                xx = linspace(log10(0+1), max(log10(self.x(usedMask)+1)),1000)';
                [y_hat, CI, theta_main_hat, theta_aux_hat, var_total,~] = GP_heteroscedasticity( ...
                    log10(self.x(usedMask)+1), self.TestInt(usedMask), kernel, xx, alpha_error);

                lower_bound = y_hat-CI;
                upper_bound = y_hat+CI;

                % Blank distribution (assumed to be the first grid point xx(1))
                mu_blank = y_hat(1);
                sd_blank = sqrt(var_total(1));                 % predictive SD at blank
                
                % Critical level LC in score space: P(Y > LC | blank) = alpha_error
                LC = mu_blank + norminv(1 - alpha_error) * sd_blank;
                
                % Detection power curve as a function of concentration grid xx
                sd_y      = sqrt(var_total);                  % predictive SD at each xx
                power_det = 1 - normcdf( (LC - y_hat) ./ sd_y );  % P(Y > LC | c)

                % LoD = smallest concentration where power >= 1 - beta_error
                idx_LoD = find(power_det >= 1 - beta_error, 1, 'first');
                LoD     = xx(idx_LoD);   % note: LoD is on the same (log10) scale as xx
                
                % Estimate Linear Dynamic Range (LDR)
                [ldr_conc, ldr_x, idx_range, info_ldr] = estimate_LDR( ...
                    xx, y_hat, var_total, ...
                    'LoD_x', LoD, ...
                    'MaxCV', max_cv);

                % Plot
                % --- Colorblind-safe palette & styles ---
                col.blue   = [0 0.447 0.741];     % calibration points
                col.red    = [0.850 0.325 0.098]; % GP mean (keep red)  ← set to col.teal if you prefer
                col.teal   = [0 0.620 0.451];     % (alt GP mean)
                col.gray   = [0.55 0.55 0.55];    % LC
                col.black  = [0.10 0.10 0.10];    % LoD
                col.ldrFill= [0.86 0.94 0.86];    % LDR fill
                col.ldrEdge= self.ldrEdgeColor;  
                %col.ldrEdge= [0.10 0.50 0.10];    % LDR edge lines
                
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
                set(pnt_h, 'HitTest', 'on', 'PickableParts', 'all', ...
                    'ButtonDownFcn', @(src,evt) self.onCalibrationMarkerClick_(src, evt));

                % Remember handle + mapping for the callback
                self.CalibrationUsedLineHandle = pnt_h;
                %self.CalibrationUsedGlobalIdx  = usedGlobalIdx;
                usedGlobalIdx = find(usedMask);
                pnt_h.UserData = struct('globalIdx', usedGlobalIdx);


                % ---- Right-click context menu for USED (blue) points ----
                if isempty(self.CalContextMenu) || ~isvalid(self.CalContextMenu)
                    self.CalContextMenu = uicontextmenu(self.UIFigure, 'Tag','CalibContext');

                    self.MenuMarkGhost = uimenu(self.CalContextMenu, ...
                        'Text','Mark as outlier', ...
                        'MenuSelectedFcn', @(~,~) self.applyGhostFlagFromLastPick_(true));

                    self.MenuUnmark = uimenu(self.CalContextMenu, ...
                        'Text','Unmark outlier', ...
                        'MenuSelectedFcn', @(~,~) self.applyGhostFlagFromLastPick_(false));

                end

                % Attach the menu to the BLUE markers line
                self.CalibrationUsedLineHandle.UIContextMenu = self.CalContextMenu;

                % --- plot ghosts (grey), only those with plottable intensities ---
                pntg_h = plot(self.PlotAxes, log10(self.x(ghostIdxsFinite)+1), self.TestInt(ghostIdxsFinite), 's', ...
                    'MarkerFaceColor',[0.8 0.8 0.8], 'MarkerEdgeColor','k', ...
                    'MarkerSize', MS, 'LineWidth', 0.5, 'DisplayName','Outlier');

                set(pntg_h, 'HitTest','on','PickableParts','all', ...
                    'ButtonDownFcn', @(s,e) self.onCalibrationMarkerClick_(s,e), ...
                    'UIContextMenu', self.CalContextMenu);

                self.CalibrationGhostLineHandle = pntg_h;
                if ~isempty(ghostIdxsFinite)
                    pntg_h.UserData = struct('globalIdx', ghostIdxsFinite);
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

                    
                

                % plot Linear Dynamic Range (LDR) if overlay_LDR == true
                if overlay_LDR
                   if exist('ldr_x','var') && all(isfinite(ldr_x))
                        % shaded band (behind points/CI)
                        hp = patch(self.PlotAxes, ...
                            [ldr_x(1) ldr_x(2) ldr_x(2) ldr_x(1)], ...
                            [ax_lim(3) ax_lim(3) ax_lim(4) ax_lim(4)], ...
                            col.ldrFill, ...
                            'FaceAlpha', 0.35, 'EdgeColor','none', 'DisplayName','QDR');
                        uistack(hp,'bottom');
                
                        % end markers
                        line(self.PlotAxes,[ldr_x(1) ldr_x(1)], [ax_lim(3) ax_lim(4)], ...
                            'Color', col.ldrEdge, 'LineStyle','-', 'LineWidth', LW, 'HandleVisibility','off');
                        line(self.PlotAxes,[ldr_x(2) ldr_x(2)], [ax_lim(3) ax_lim(4)], ...
                            'Color', col.ldrEdge, 'LineStyle','-', 'LineWidth', LW, 'HandleVisibility','off');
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
                xlabel(self.PlotAxes,['Conc [', conc_unit, ']']);
                setNiceLogTicks(self.PlotAxes, self.x(usedMask));
                ylabel(self.PlotAxes,'Test line intensity [a.u.]');

                % Buffer some variables to support Carl's export_data function
                self.Export_xx            = xx;
                self.Export_y_hat         = y_hat;
                self.Export_lower_bound   = lower_bound;
                self.Export_upper_bound   = upper_bound;

                self.Export_LC            = LC;
                self.Export_LoD           = LoD;

                self.Export_theta_main_hat= theta_main_hat;
                self.Export_theta_aux_hat = theta_aux_hat;

                self.Export_kernel        = kernel;

                % It is better to use the temp buffered alpha beta error
                % This is because if the user change any entires in the 
                % `Plot Setting`, it wouldn't be reflected stright away 
                % when user click export
                self.Export_alpha_error   = alpha_error;
                self.Export_beta_error    = beta_error;
                self.Export_max_cv         = max_cv;
                self.Export_overlay_LDR   = overlay_LDR;
                self.Export_figure_name   = figure_name;
                self.Export_conc_unit     = conc_unit;


                self.Export_ldr_x         = ldr_x;
                self.Export_ldr_conc      = ldr_conc;
                
                % Only enable the export button when the pipline is fully run
                self.ExportButton.Enable = 'on';

            catch ME
                uialert(dlg, sprintf('Run pipeline failed:\n%s', ME.message), 'Run pipeline error');
                fprintf('Run pipeline failed: %s\n', ME.message)
            end


            self.onSelectFile_();
            uiconfirm(self.UIFigure, 'Processing complete!', 'Done', ...
                        'Options', {'OK'}, ...
                        'DefaultOption', 'OK', ...
                        'Icon', 'success');

            self.setReady_('Status: Ready.');

        end

        function onSelectFile_(self, highlightGlobalIdx)

            if nargin < 2
                highlightGlobalIdx = [];
            end

            % Display selected image in preview
            if isempty(self.FileList.Items)
                return;
            end

            selName = string(self.FileList.Value);
            if selName == ""
                return;
            end

            idx = find(selName == string(self.FileList.Items), 1, 'first');
            if isempty(idx) || idx < 1 || idx > numel(self.ImageFiles)
                return;
            end

            fpath = self.ImageFiles(idx);
            try
                I = self.safeReadImage_(fpath);
                [H0, W0, ~] = size(I);
                hImg = imagesc(self.ImageAxes, I);
                
                % Make the image clickable: enable mouse hit detection and trigger
                % self.onImageClick_ when the user clicks anywhere on the image.
                set(hImg,'HitTest','on','PickableParts','all','ButtonDownFcn',@(s,e) self.onImageClick_(s,e));
                
                axis(self.ImageAxes,'image');
                pbaspect(self.ImageAxes,[7 5 1]);
                colormap(self.ImageAxes, gray);
                self.setStatus_(sprintf('Previewing: %s', selName));

                % Determine if processLFIA rotated this file (grid sidecar + W0>H0)
                [folder, base, ~] = fileparts(char(fpath));
                isGrid   = (exist(fullfile(folder, [base '.xlsx']), 'file') == 2);
                didCW90  = isGrid && (W0 > H0);        % matches processLFIA's imrotate(..., -90)
                angleApplied = -90 * double(didCW90);  % -90 if rotated, else 0

                % Overlay mapped bboxes that belong to this file
                if ~isempty(self.BBoxes) && ~isempty(self.FileIDs)
                    delete(findall(self.ImageAxes,'Type','rectangle'));
                    hold(self.ImageAxes,'on');
                    mask = strcmp(string(self.FileIDs), string(selName));
                    if any(mask)
                        BBrot = self.BBoxes(mask, :);                        % in rotated frame
                        idxs  = find(mask);                                % global indices
                        BB0   = self.mapBoxesFromRotatedToOriginal_(BBrot, H0, W0, angleApplied);
                        for r = 1:size(BB0,1)
                            rectangle(self.ImageAxes, 'Position', BB0(r,:), ...
                                'EdgeColor','y','LineWidth',1.2, 'HitTest','off');

                            if ~isempty(highlightGlobalIdx) && (idxs(r) == highlightGlobalIdx)
                                rectangle(self.ImageAxes, 'Position', BB0(r,:), ...
                                'EdgeColor','g','LineWidth',2.5, 'HitTest','off');
                            end

                        end                       

                        % cache for fast clicks
                        self.CurrentBB0  = BB0;
                        self.CurrentIdxs = idxs;
                    end
                    hold(self.ImageAxes,'off');


                end




            catch ME
                fprintf('Preview failed: %s\n', ME.message)
                self.setStatus_(sprintf('Preview failed: %s', ME.message));
            end
        end

        function BB0 = mapBoxesFromRotatedToOriginal_(~, BBrot, H0, W0, angleApplied)
        % Convert [x y w h] from the rotated detection frame back to the ORIGINAL image.
        % H0 = original image height (rows), W0 = original image width (cols).
            switch angleApplied
                case 0
                    BB0 = BBrot;

                case -90   % detection ran on image rotated 90° CW (imrotate(..., -90))
                    % Inverse point map: x0 = y_r,  y0 = H0 - x_r + 1
                    xr = BBrot(:,1);  yr = BBrot(:,2);  wr = BBrot(:,3);  hr = BBrot(:,4);
                    x0 = yr;
                    y0 = H0 - (xr + wr) + 1;   % <-- use H0 (height), NOT W0
                    w0 = hr;
                    h0 = wr;
                    BB0 = [x0 y0 w0 h0];

                case 90    % detection ran on image rotated 90° CCW (imrotate(..., +90))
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

                % Global strip index (matches RawStrips/BBoxes/FileIDs/etc.)
                gidx = self.CurrentIdxs(hit);

                % ---- Gather data for visualization ----
                % ---- Extended from Carl's code: visualizeTestlineLocations.m
                % 1) Strip image: prefer deskewed/rotated if available
                Istrip = [];
                if ~isempty(self.RotatedStrips) && numel(self.RotatedStrips) >= gidx && ~isempty(self.RotatedStrips{gidx})
                    Istrip = self.RotatedStrips{gidx};
                elseif numel(self.RawStrips) >= gidx && ~isempty(self.RawStrips{gidx})
                    Istrip = self.RawStrips{gidx};
                else
                    self.setStatus_(sprintf('No image for strip %d.', gidx)); return;
                end

                % 2) Standardized test-line mask (fallback to StripMasks if no standardized one)
                mask_i = [];
                if isprop(self,'StdTestlineMasks') && ~isempty(self.StdTestlineMasks) ...
                        && numel(self.StdTestlineMasks) >= gidx
                    mask_i = self.StdTestlineMasks{gidx};
                elseif ~isempty(self.StripMasks) && numel(self.StripMasks) >= gidx
                    mask_i = self.StripMasks{gidx};
                end

                % 3) Score map ( fall back to mask as proxy if absent)
                scoreMap = [];
                if isprop(self,'ScoreMaps') && ~isempty(self.ScoreMaps) ...
                        && numel(self.ScoreMaps) >= gidx && ~isempty(self.ScoreMaps{gidx})
                    scoreMap = self.ScoreMaps{gidx};
                elseif ~isempty(mask_i)
                    scoreMap = double(mask_i);   % simple proxy visualization
                else
                    % Should be gray, but just in case
                    if ndims(Istrip) == 3
                        scoreMap = zeros(size(rgb2gray(Istrip)), 'double');
                    else
                        scoreMap = zeros(size(Istrip), 'double');
                    end
                end

                % 4) Ghost flag (optional)
                isGhost = false;
                if isprop(self,'GhostFlags') && ~isempty(self.GhostFlags) && numel(self.GhostFlags) >= gidx
                    isGhost = logical(self.GhostFlags(gidx));
                end
                
                if isGhost
                    rectColor = 'm';        % magenta
                    titleSuffix = '  (GHOST)';
                else
                    rectColor = 'r';        % red
                    titleSuffix = '';
                end

                        
                % 5) Concentration label (optional)
                concTxt = '';
                if ~isempty(self.x) && numel(self.x) >= gidx && ~isempty(self.x(gidx))
                    concTxt = sprintf('Conc = %.3g', self.x(gidx));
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
                f = uifigure('Name', sprintf('Strip details – %s', selName), ...
                           'Position', pos);

                %f = uifigure('Name', sprintf('Strip details – %s', selName), ...
                %            'Position', [120 120 820 650]);

                % Layout via uigridlayout for clean sizing
                gl = uigridlayout(f,[3 1]);
                %gl.RowHeight = {300, 300, 200};
                gl.RowHeight = {'0.8x','0.8x','0.8x'};
                gl.ColumnWidth = {'1x'};

                ax1 = uiaxes(gl); ax1.Layout.Row = 1; ax1.Layout.Column = 1;
                ax2 = uiaxes(gl); ax2.Layout.Row = 2; ax2.Layout.Column = 1;
                ax3 = uiaxes(gl); ax3.Layout.Row = 3; ax3.Layout.Column = 1;

                % --- Subplot 1: deskewed RGB strip with bbox ---
                imagesc(ax1, Istrip);
                axis(ax1,'image'); colormap(ax1, gray);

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
                imagesc(ax2, scoreMap); axis(ax2,'image');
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
                % Ensure scoreMap is 2D double
                S = double(scoreMap);
                H = size(S,1); 
                W = size(S,2);
                
                % Use the *lane rows* from the standardized mask bbox
                if hasMask
                    rStart = max(1, bboxStrip(2));
                    rEnd   = min(H, bboxStrip(2) + bboxStrip(4) - 1);
                else
                    rStart = 1;
                    rEnd   = H;
                end
                
                % Lane-restricted profile (same rows the standardizer/quant uses)
                prof = mean(S(rStart:rEnd, :), 1);
                
                % Optional: same smoothing as the standardizer (0.01 of columns)
                smoothWinFrac = 0.01;             % set to 0 if you disabled it there
                if smoothWinFrac > 0
                    sw = max(3, round(W * smoothWinFrac));
                    if mod(sw,2)==0, sw = sw+1; end     % make odd
                    prof = smoothdata(prof, 'movmean', sw);
                end

                plot(ax3, 1:W, prof, 'LineWidth', 1.2);
                grid(ax3,'on'); 
                xlabel(ax3,'Column Index'); 
                ylabel(ax3,'Score Value');
                title(ax3, ['Mean Row Profile' titleSuffix]);

                if hasMask
                    hold(ax3,'on');
                    yl = ylim(ax3);
                    rectangle(ax3,'Position',[bboxStrip(1), yl(1), bboxStrip(3), yl(2)-yl(1)], ...
                            'EdgeColor',rectColor,'LineWidth',2);
                    hold(ax3,'off');
                    xlim(ax3, [1 size(S,2)]);
                end

                % Link x-axes like your script (axes must share limits to link)
                linkaxes([ax1, ax2, ax3], 'x');

            catch ME
                fprintf('Click error: %s\n', ME.message)
                self.setStatus_(sprintf('Click error: %s', ME.message));
            end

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

                f = uifigure('Name', sprintf('Cropped strip – %s', selName), ...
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
            dlgHeight = 350;

            dlgX = mainPos(1) + mainPos(3) - dlgWidth - 20;
            dlgY = mainPos(2) + (mainPos(4) - dlgHeight)/2;

            % Modal dialog to edit self.PlotParams
            dlg = uifigure('Name', 'GP Plot Settings', ...
               'Position', [dlgX dlgY dlgWidth dlgHeight], ...
               'WindowStyle', 'modal', 'Resize', 'off');


            gl = uigridlayout(dlg,[8 3]);
            gl.RowHeight    = repmat({32},1,12);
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

                % Inner 3×3 grid to center contents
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
            [~, alphaEd ] = addNum(1, 'Alpha error (e.g., 0.05 → 0.95 CI)', p.alpha_error);
            [~, betaEd  ] = addNum(2, 'Beta error (e.g., 0.05)', p.beta_error);
            [~, max_cvEd  ] = addNum(3, 'Max CV (e.g., 0.2)', p.max_cv);
            [~, concEd  ] = addText(4, 'Concentration unit', p.conc_unit);
            %[~, unitsDd ] = addDrop(4, 'Figure units', {'centimeters','inches','pixels'}, p.units_figure);
            [~, nameEd  ] = addText(5, 'Figure base name', p.figure_name);
            [~, ldrCb   ] = addCheck(6,'  Overlay LDR ', p.overlay_LDR);

            note = uilabel(gl, ...
                'Text', 'Changes to these settings require rerunning the pipeline to take effect.', ...
                'HorizontalAlignment','center', ...
                'WordWrap','on', ...
                'FontAngle','italic');

            % gentle “note” styling
            note.BackgroundColor = [1.00 0.97 0.85];   % light warm yellow
            note.FontColor       = [0.40 0.30 0.00];   % dark amber
            note.Layout.Row      = 7;
            note.Layout.Column   = [1 3];

            % Buttons row
            btnSave = uibutton(gl,'Text','Save & Exit','ButtonPushedFcn', @(~,~) onSaveConfig(), 'FontWeight', 'bold');
            btnSave.Layout.Row=8; btnSave.Layout.Column=1;
            btnCancel = uibutton(gl,'Text','Cancel','ButtonPushedFcn', @(~,~) delete(dlg));
            btnCancel.Layout.Row=8; btnCancel.Layout.Column=3;


            function onSaveConfig()
                % Read & validate
                a = alphaEd.Value;  
                b = betaEd.Value;
                max_cv = max_cvEd.Value;

                if ~isscalar(a) || a<=0 || a>=1
                    uialert(dlg,'Significance level for CI must be in (0,1).','Invalid value'); return;
                end
                if ~isscalar(b) || b<=0 || b>=1
                    uialert(dlg,'Significance level for LoD must be in (0,1).','Invalid value'); return;
                end

                % Persist PlotParams
                self.PlotParams = struct( ...
                    'alpha_error', a, ...
                    'beta_error',  b, ...
                    'max_cv', max_cv, ...
                    'figure_name', nameEd.Value, ...
                    'conc_unit', concEd.Value, ...
                    'overlay_LDR', logical(ldrCb.Value) ...
                );

                % Let user know
                self.setStatus_('Settings saved.');
                delete(dlg);

            end

        end

        function onExportPlots_(self)
                        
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
            gl.RowHeight    = repmat({32},1,12);
            gl.ColumnWidth  = {'1x', 10, 110};
            gl.Padding     = [12 12 12 12];
            gl.RowSpacing  = 8; 
            gl.ColumnSpacing = 8;


            p = self.PlotParams;

            defName  = '';
            %if isfield(p,'figure_name') && ~isempty(p.figure_name)
            if ~isempty(self.Export_figure_name) && self.Export_figure_name ~= ""
                defName = self.Export_figure_name;
                %defName = p.figure_name;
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
            unitString = unitsDd.Value;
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
                        % Bring the main window to front first
                        % self.bringToFront_()

                        % % Then bring the export window to the front
                        % oldStyle = dlg.WindowStyle;
                        % dlg.WindowStyle = 'alwaysontop';
                        % drawnow;
                        % pause(0.02);                  % give the window manager a moment
                        % dlg.WindowStyle = oldStyle;    % usually 'modal'
                        % drawnow;
                        self.bringDlgToFront_(dlg)

                        return; % user cancelled
                    end

                    %disp(selectedFile);
                    %disp(selectedFolder);

                    % To avoid double extensions like myPlot.png.png
                    [~, selectedFileNameOnly, ~] = fileparts(selectedFile);

                    % Call Carl's export_data function
                    self.setBusy_('Exporting plots...');
                    export_data( ...
                        self.x, ...
                        self.TestInt, ...
                        self.GhostFlags.final, ...
                        self.Export_xx, ...
                        self.Export_y_hat, ...
                        self.Export_lower_bound, ...
                        self.Export_upper_bound, ...
                        selectedFolder, ...
                        selectedFileNameOnly, ...
                        unitString, ...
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
                        self.Export_ldr_x, ...
                        self.Export_ldr_conc, ...
                        self.Export_overlay_LDR ...
                    );                    

                    % Persist ExportParams 
                    self.ExportParams = struct( ...
                        'units_figure', units, ...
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

                % Map to global strip index (corresponds to RawStrips/BBoxes/FileIDs/etc.)
                %if isempty(self.CalibrationUsedGlobalIdx) 
                    %self.setStatus_('onCalibrationMarkerClick_: Missing Global Index for x');
                    %return;
                %end

                %if idxNearest > numel(self.CalibrationUsedGlobalIdx)
                    %self.setStatus_('onCalibrationMarkerClick_: idxNearest is larger than the available index');
                    %return;
                %end

                mapIdx = [];
                if isstruct(src.UserData) && isfield(src.UserData,'globalIdx')
                    mapIdx = src.UserData.globalIdx;            % per-series mapping
                end

                                
                if isempty(mapIdx) || idxNearest > numel(mapIdx)
                    self.setStatus_('Click mapping error: series index out of range.');
                    return;
                end

                %selectedGlobalIdx = self.CalibrationUsedGlobalIdx(idxNearest);
                selectedGlobalIdx = mapIdx(idxNearest);
                
                % Select the file and refresh the preview
                selectedFileName = string(self.FileIDs{selectedGlobalIdx});
                self.FileList.Value = selectedFileName;

                self.onSelectFile_(selectedGlobalIdx);  % repaints rectangles for that image


                % Specifically to handle right click
                self.LastClickedCalIdx   = idxNearest;
                self.LastClickedGlobalIx = selectedGlobalIdx;

                % Check click type: left/right/double
                clickType = self.UIFigure.SelectionType;

                % Only do the following when it is right click, because
                % it will then handled in applyGhostFlagFromLastPick_
                if strcmp(clickType, 'alt')

                    isGhost = false;
                    if ~isempty(self.GhostFlags) && numel(self.GhostFlags) >= selectedGlobalIdx
                        isGhost = logical(self.GhostFlags(selectedGlobalIdx));
                        disp("Right clicked on strip " + num2str(selectedGlobalIdx) + ...
                             ", it is outlier? " + string(isGhost))
                    end
                    %if ~isempty(self.MenuMarkGhost) && isvalid(self.MenuMarkGhost)
                        %self.MenuMarkGhost.Enable = matlab.lang.OnOffSwitchState(~isGhost);
                    %end
                    %if ~isempty(self.MenuUnmark) && isvalid(self.MenuUnmark)
                        %self.MenuUnmark.Enable = matlab.lang.OnOffSwitchState(isGhost);
                    %end
                end

            catch ME
                uialert(dlg, sprintf('Marker clicked failed:\n%s', ME.message), 'Marker click error');
            end

        end

        function applyGhostFlagFromLastPick_(self, tf)
            if isempty(self.LastClickedGlobalIx)
                disp("Error: empty self.LastClickedGlobalIx");
                return; 
            end
            self.applyGhostFlag_(self.LastClickedGlobalIx, tf);
        end

        function applyGhostFlag_(self, globalIdx, tf)

            if ~(isscalar(globalIdx) && globalIdx >= 1 && isfinite(globalIdx))
                disp("Error: globalIdx in applyGhostFlag_()");
                return; 
            end

            % Set flag
            % Ensure override length matches current strip count
            N = numel(self.x);
            if isempty(self.GhostFlags.override) || numel(self.GhostFlags.override) ~= N
                self.GhostFlags.override = zeros(N,1,'int8');   % -1 keep, 0 none, +1 out
            end

            % Map click: tf==true => force OUT (+1), tf==false => force KEEP (-1)
            self.GhostFlags.override(globalIdx) = int8( tf*2 - 1 );   % true->+1, false->-1

            % Rebuild final mask using current auto + overrides
            auto = false(N,1);
            if ~isempty(self.GhostFlags.auto)
                auto(1:min(N,numel(self.GhostFlags.auto))) = logical(self.GhostFlags.auto(1:min(N,numel(self.GhostFlags.auto))));
            end
            ovr  = self.GhostFlags.override;  % int8
            self.GhostFlags.final = ( auto | (ovr==+1) ) & ~(ovr==-1);

            self.ModelDirty = true;   % user changed outlier set; model not recomputed yet

            % Two-line title to indicate the model wasn’t recomputed yet
            baseTitle = 'GP fit with confidence interval';
            if isfield(self.PlotParams,'figure_name') && ~isempty(self.PlotParams.figure_name)
                baseTitle = sprintf('%s: %s', self.PlotParams.figure_name, baseTitle);
            end
            self.PlotAxes.Title.Interpreter = 'none';
            self.PlotAxes.Title.String = {baseTitle, 'NOT recalculated (press Run Pipeline!)'};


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
            self.setStatus_(sprintf('Strip %d → %s', globalIdx, tmp_str));

            % Repaint only the calibration points (blue used vs grey ghost)
            self.refreshCalibrationPoints_();
            
            % Reattach context menu to the (possibly recreated) blue series
            if ~isempty(self.CalibrationUsedLineHandle) && isvalid(self.CalibrationUsedLineHandle) ...
                && ~isempty(self.CalContextMenu) && isvalid(self.CalContextMenu)
                self.CalibrationUsedLineHandle.UIContextMenu = self.CalContextMenu;
            end

            % Status
            if tf
                disp("Applying outlier for the strip "+ num2str(globalIdx))
                tmp_str = 'OUTLIER';
            else
                disp("Unmark outlier for the strip "+ num2str(globalIdx))
                tmp_str = 'IN USE';
            end
            self.setStatus_(sprintf('Strip %d → %s', globalIdx, tmp_str));
        end


        function refreshCalibrationPoints_(self)
            ax = self.PlotAxes;
            if isempty(ax) || ~isvalid(ax) || isempty(self.x), return; end

            % Remove previous point layers (keep GP/CI/LDR etc.)
            delete(findall(ax,'Type','line','-and','DisplayName','Calibration'));
            delete(findall(ax,'Type','line','-and','DisplayName','Outlier'));

            % Build masks from grouped struct: use the FINAL ghost mask
            N  = numel(self.x);
            gf = false(N,1);
            if isstruct(self.GhostFlags) && ~isempty(self.GhostFlags.final)
                nF = numel(self.GhostFlags.final);
                gf(1:min(N,nF)) = logical(self.GhostFlags.final(1:min(N,nF)));
            end

            % Only finite points are plottable
            usedMask  = ~gf & isfinite(self.x(:)) & isfinite(self.TestInt(:));
            ghostMask =  gf & isfinite(self.x(:)) & isfinite(self.TestInt(:));

            % y-values for scatter (reuse the intensity calc)
            y_used  = self.TestInt(usedMask);
            y_ghost = self.TestInt(ghostMask);

            % Plot
            col.blue = [0 0.447 0.741];
            hold(ax,'on');

            usedIdxs = find(usedMask); % It finds the indices of all elements that are true

            % USED (blue circles) — clickable
            pnt_h = plot(ax, log10(self.x(usedMask)+1), y_used, 'o', ...
                'MarkerFaceColor', col.blue, 'MarkerEdgeColor','k', ...
                'MarkerSize', 6, 'LineWidth', 0.5, 'DisplayName','Calibration');

            set(pnt_h, 'HitTest','on','PickableParts','all', ...
                'ButtonDownFcn', @(s,e) self.onCalibrationMarkerClick_(s,e), ...
                'UIContextMenu', self.CalContextMenu);

            self.CalibrationUsedLineHandle = pnt_h;
            %self.CalibrationUsedGlobalIdx  = find(usedMask);

            if ~isempty(usedIdxs)
                pnt_h.UserData = struct('globalIdx', usedIdxs);
            end

            % GHOST (grey squares) — clickable too
            ghostIdxs = find(ghostMask);
            pntg_h = plot(ax, log10(self.x(ghostMask)+1), y_ghost, 's', ...
                'MarkerFaceColor',[0.8 0.8 0.8], 'MarkerEdgeColor','k', ...
                'MarkerSize', 6, 'LineWidth', 0.5, 'DisplayName','Outlier');

            % Make them clickable & share same callback
            set(pntg_h, 'HitTest','on','PickableParts','all', ...
                'ButtonDownFcn', @(s,e) self.onCalibrationMarkerClick_(s,e), ...
                'UIContextMenu', self.CalContextMenu);  % right-click context menu too

            self.CalibrationGhostLineHandle = pntg_h;

            if ~isempty(ghostIdxs)
                pntg_h.UserData = struct('globalIdx', ghostIdxs);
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

                if ~isempty(ln) && isvalid(ln)
                    if ( ~isempty(self.CalibrationUsedLineHandle)  && isvalid(self.CalibrationUsedLineHandle)  && isequal(ln, self.CalibrationUsedLineHandle) ) || ...
                    ( ~isempty(self.CalibrationGhostLineHandle) && isvalid(self.CalibrationGhostLineHandle) && isequal(ln, self.CalibrationGhostLineHandle) )
                        overMarker = true;
                    end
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

        function clearAllState_(self)
            % Pipeline results
            self.RawStrips     = {};
            self.x             = [];
            self.BBoxes        = [];
            self.FileIDs       = {};
            self.RotatedStrips = {};
            self.StripMasks    = {};
            self.StdTestlineMasks = {};
            self.ScoreMaps = {};
            self.GhostFlags       = [];

            % Cached per-preview state
            self.CurrentBB0    = [];
            self.CurrentIdxs   = [];

            self.TestInt = [];

            % Control logics
            self.NeedsReloadProcessLFIA = true;
            self.LastLoadedDir = "";

            % Variables needed to do exports
            self.Export_xx            = [];
            self.Export_y_hat         = [];
            self.Export_lower_bound   = [];
            self.Export_upper_bound   = [];

            self.Export_LC            = -Inf;
            self.Export_LoD           = -Inf;

            self.Export_theta_main_hat= [];
            self.Export_theta_aux_hat = [];

            self.Export_kernel        = function_handle.empty;

            self.Export_alpha_error   = -Inf;
            self.Export_beta_error    = -Inf;
            self.Export_max_cv        = -Inf;
            self.Export_overlay_LDR   = false;
            self.Export_figure_name   = '';
            self.Export_conc_unit = '';

            self.Export_ldr_x         = [];
            self.Export_ldr_conc      = -Inf;

            self.GhostFlags = struct('auto',[],'override',[],'final',[]);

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
                % hack to remove those lines
                % delete(findall(self.PlotAxes, 'Color', self.ldrEdgeColor));
                % cla(self.PlotAxes);
                cla(self.PlotAxes,'reset');      % full reset clears lines, legend, styles
                legend(self.PlotAxes,'off');     % extra safety (handles lingering legends)
                title(self.PlotAxes, sprintf('Final fit / confidence\n'));
                xlabel(self.PlotAxes,'log10(x+1)');
                ylabel(self.PlotAxes,'Intensity');
                grid(self.PlotAxes,'on'); box(self.PlotAxes,'on');
            end

            %self.CalibrationUsedGlobalIdx = [];   % maps each blue point to global strip index
            
            % Last-picked point in the plot(resolved at menu-open or left-click)
            self.LastClickedCalIdx = [];
            self.LastClickedGlobalIx = [] ;

            % Status
            self.setStatus_('Cleared previous data.');

            if ~isempty(self.ExportButton) && isvalid(self.ExportButton)
                self.ExportButton.Enable = 'off';
            end
        end


        function bringToFront_(self)
            try
                oldWS = self.UIFigure.WindowStyle;
                self.UIFigure.WindowStyle = 'alwaysontop';
                drawnow; 
                pause(0.02);             % allow the window manager to process
                self.UIFigure.WindowStyle = oldWS; % restore whatever it was ('normal' usually)
                drawnow;
            catch
                % Fallbacks for older releases:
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
                       % allow the window manager to process
                self.UIFigure.WindowStyle = oldWS; % restore whatever it was ('normal' usually)
                dlg.WindowStyle = oldDlgS;
                
                drawnow;
            catch
                % Fallbacks for older releases:
                try
                    show(self.UIFigure); 
                    show(dlg);
                end     % often brings a uifigure to front
            end

        end

    end


end
