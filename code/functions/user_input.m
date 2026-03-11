function [alpha_error, beta_error, export_path, figure_name, ...
          units_figure, w, h, export_format, resolution, conc_unit, overlay_LDR] = user_input()
% USER_INPUT
% Defines user-specified parameters for LFIA strip analysis and export.
%
% Outputs:
%   alpha_error   - significance level for CI (e.g., 0.05 → 95% CI)
%   beta_error    - significance level for LoD (e.g., 0.05)
%   export_path   - folder where results are saved
%   figure_name   - base filename for exported figure
%   units_figure  - units for figure size ('centimeters', 'inches', etc.)
%   w, h          - figure width and height (in units_figure)
%   export_format - output figure format ('svg','png','pdf',…)
%   resolution    - export resolution in DPI (numeric)

    % ---------- Uncertainty settings ----------
    alpha_error = 0.05;   % for CI (two-sided)
    beta_error  = 0.05;   % for LoD (false negative rate)

    % ---------- Export settings ----------
    % Where to save CSVs and figures
    % base_dir    = 'C:\Users\sgadmin\Desktop\LIFA_image_analysis';
    base_dir    = 'C:\Users\carle\Projects';
    project_dir = 'Automated Analysis of LFIA strips';
    export_path = fullfile(base_dir, project_dir,'export');
    conc_unit = 'ng/mL';

    % Figure file base name (without extension)
    figure_name = 'calibration';

    % Figure sizing
    units_figure = 'centimeters'; % 'centimeters' | 'inches' | 'pixels'
    w = 15;   % width
    h = 7;    % height

    % Figure export format and resolution
    export_format = 'svg';  % 'svg' | 'png' | 'pdf' | etc.
    resolution    = 1200;   % DPI (numeric)

    % overlay linear dynamic range (LDR) on the figure
    overlay_LDR = true;


    % ---------- Ensure export folder exists ----------
    if ~exist(export_path, 'dir')
        mkdir(export_path);
    end
end
