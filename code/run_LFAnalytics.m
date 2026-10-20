% Launch LFAnalytics from the code folder.

codeDir = fileparts(mfilename('fullpath'));
funcDir = fullfile(codeDir, 'functions');

addpath(codeDir);
addpath(funcDir);

app = LFAnalytics; %#ok<NASGU>
