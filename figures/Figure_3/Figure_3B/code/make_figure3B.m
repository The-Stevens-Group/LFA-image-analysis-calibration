% Figure 3B — RAW scan with per-strip ROI overlay (no numbering), SVG only.
% - Canvas size from user_input()
% - Uses Calibration_01.tif and its saved per-strip ROIs
% - Maps bboxes back to RAW coords if processLFA rotated the image
% - Adds a physical 1 cm scale bar (A4 assumption)
% - Exports to figures/Figure_3/Figure_3B/raw_figure/raw_figure3B.svg
% Run from PROJECT ROOT.

clear; close all; clc;

%% Paths
root   = pwd;
addpath(genpath(fullfile(root,'code','functions')));

rawDir  = fullfile(root,'data','raw_data','40nm_AuNP','calibration');
procDir = fullfile(root,'data','processed_data','40nm_AuNP');
outdir  = fullfile(root,'figures','Figure_3','Figure_3B','raw_figure');
if ~exist(outdir,'dir'), mkdir(outdir); end

stem    = {'Calibration_01.tif'};
imgPath = fullfile(rawDir, stem{1});

%% RAW image (for display) + orientation info
Iraw = imread(imgPath);
[H0, W0, ~] = size(Iraw);

%% Load Processed Data
load(fullfile(procDir,'processed_40nm_AuNP.mat'), 'bboxes', 'fileIDs');

%% Map bboxes to RAW coordinates if processLFA rotated image (CW 90° when W0>H0)
boxes_raw = bboxes(ismember(fileIDs, stem), :);   % start from saved bboxes

isGrid       = exist(fullfile(rawDir, 'Calibration_01.xlsx'), 'file') == 2;
didRotateCW  = isGrid && (W0 > H0);               % matches processLFA logic

if didRotateCW
    % For CW 90°: rotated (x',y') -> original (x,y):
    %   x = W0 - y' + 1
    %   y = x'
    for k = 1:size(boxes_raw,1)
        xr = boxes_raw(k,1); yr = boxes_raw(k,2);
        wr = boxes_raw(k,3); hr = boxes_raw(k,4);

        Crot = [xr,       yr;        ...
                xr+wr,    yr;        ...
                xr+wr,    yr+hr;     ...
                xr,       yr+hr];    % [x' y'] corners in rotated image

        x_orig = W0 - Crot(:,2) + 1; % columns in original
        y_orig = Crot(:,1);          % rows in original

        x0 = min(x_orig);  y0 = min(y_orig);
        w0 = max(x_orig) - x0;  h0 = max(y_orig) - y0;
        boxes_raw(k,:) = [x0, y0, w0, h0];
    end
end

% Clamp to image bounds
if ~isempty(boxes_raw)
    boxes_raw(:,1) = max(1, min(boxes_raw(:,1), W0-1));
    boxes_raw(:,2) = max(1, min(boxes_raw(:,2), H0-1));
    boxes_raw(:,3) = max(1, min(boxes_raw(:,3), W0 - boxes_raw(:,1)));
    boxes_raw(:,4) = max(1, min(boxes_raw(:,4), H0 - boxes_raw(:,2)));
end

%% Draw figure
fig = figure;
ax  = axes('Parent', fig, 'Position',[0 0 1 1]);
imshow(Iraw,'Parent',ax); hold(ax,'on'); axis(ax,'off');

% Per-strip boxes (thin cyan)
for k = 1:size(boxes_raw,1)
    rectangle('Parent',ax,'Position',boxes_raw(k,:), ...
        'EdgeColor',[0 0.8 1], 'LineWidth',0.75);
end

%% A4-based scale bar: 1 cm (10 mm) on the image
% --- knobs you can tweak ---
BAR_POS         = 'SE';   % 'SE','SW','NE','NW'
BAR_MARGIN_PCT  = 0.06;   % e.g., 0.04 = 4% inset from edges
BAR_MARGIN_PX   = 0;      % set >0 to use absolute pixels instead of %
LABEL_CM        = true;   % show "1 cm" label

% pixels-per-mm from A4 assumption (portrait vs landscape)
if W0 >= H0, mmW = 297; else, mmW = 210; end
px_per_mm_x = W0 / mmW;

cm_len_px = round(10 * px_per_mm_x);           % 1 cm
bar_ht    = max(2, round(0.004 * H0));         % ~0.4% of height

% margin (choose px override if provided)
m = round(BAR_MARGIN_PCT * min(H0, W0));
if BAR_MARGIN_PX > 0, m = BAR_MARGIN_PX; end
m = max(m, 12);                                 % at least 12 px inset

% ensure bar fits between margins
cm_len_px = min(cm_len_px, W0 - 2*m - 2);

% choose anchor
switch upper(BAR_POS)
    case 'SE', x_bar = W0 - m - cm_len_px; y_bar = H0 - m - bar_ht;
    case 'SW', x_bar = m;                   y_bar = H0 - m - bar_ht;
    case 'NE', x_bar = W0 - m - cm_len_px; y_bar = m;
    case 'NW', x_bar = m;                   y_bar = m;
    otherwise,  x_bar = W0 - m - cm_len_px; y_bar = H0 - m - bar_ht;
end

% draw bar (inside bounds)
x_bar = max(2, min(x_bar, W0 - cm_len_px - 2));
y_bar = max(2, min(y_bar, H0 - bar_ht - 2));
rectangle('Parent',ax,'Position',[x_bar, y_bar, cm_len_px, bar_ht], ...
    'FaceColor',[1 1 1], 'EdgeColor',[1 1 1], 'LineWidth',0.75);

% label (above for south anchors, below for north anchors)
if LABEL_CM
    if any(BAR_POS == 'S'), y_text = y_bar - max(6, round(0.008*H0));
    else,                    y_text = y_bar + bar_ht + max(6, round(0.008*H0));
    end
    y_text = max(2, min(y_text, H0-2));
    text(ax, x_bar + cm_len_px/2, y_text, '1 cm', ...
        'Color','w','FontSize',7,'FontWeight','bold', ...
        'HorizontalAlignment','center','VerticalAlignment','baseline');
end

% ---- set target width, compute height from aspect ratio ----
W_in  = 3.25;                            % << set your desired width here
pos = get(fig,'position');
ratio = pos(3) / pos(4);       % image width/height (pixels)
H_in  = W_in / ratio;
% ---- size the figure exactly ----
set(fig, 'Units','inches');
pos = get(fig,'Position');               % keep current x,y
set(fig, 'Position', [pos(1) pos(2) W_in H_in]);
%% Save SVG only (vector)
svgPath = fullfile(outdir,'raw_figure3B.svg');
set(fig,'Renderer','painters','InvertHardcopy','off');  % keep on-screen colors, vector text
set(ax,'Clipping','off');  % avoid accidental clipping of the label
print(fig, svgPath, '-dsvg');

fprintf('[OK] Figure 3B written (SVG): %s\n', svgPath);
