
%% REAL-TIME PPG SIGNAL PROCESSING
% Analog Discovery 2 + WaveForms
% Infrared LED + Photodiode + LF411

% The goal of this project is to collect a PPG signal using
% an infrared LED, photodiode, LF411 and Analog Discovery 2.
%
% This code is used to compare different methods of filtering the
% signal and estimating heart rate from the same data.
%
% References used for this project:
%
% [1] Elgendi et al. (2013), Systolic Peak Detection in
%     Acceleration Photoplethysmograms.
%     https://doi.org/10.1371/journal.pone.0076585
%
% [2] Allen, J. (2007), Photoplethysmography and Its
%     Application in Clinical Physiological Measurement.
%     https://doi.org/10.1088/0967-3334/28/3/R01
%
% [3] Jhuma et al. (2024), A Hybrid Photoplethysmography
%     (PPG) Sensor System Design for Heart Rate Monitoring.
%     https://doi.org/10.3390/s24237634
%
% [4] Texas Instruments, LF411 Operational Amplifier Datasheet.
%     https://www.ti.com/lit/ds/symlink/lf411.pdf

%% Waveform script
%{ 
// INFRARED PPG ACQUISITION
// Analog Discovery 2 + MATLAB

var folder = "C:/Users/magal/Desktop/MATLAB/DSP FALL2026/PPG Project/Live_Data/";

var liveFile = folder + "PPG_live.csv";
var readyFile = folder + "PPG_live.csv.ready";

var block = 0;
var session = new Date().getTime();

print("Starting PPG acquisition...");

while (true) {

    // Tell MATLAB to wait
    File(readyFile).write("BUSY");

    // Acquire oscilloscope data
    Scope1.single();

    if (!Scope1.wait()) {
        break;
    }

    // Get Channel 1 voltage data
    var data = Scope1.Channel1.data;

    // Read actual sampling frequency
    var Fs = Scope1.Time.Rate.real;

    if (data.length < 20 || Fs <= 0) {
        print("Invalid acquisition.");

        if (!wait(0.2)) {
            break;
        }

        continue;
    }

    // Create CSV data
    var rows = ["Time_s,Voltage_V"];

    for (var i = 0; i < data.length; i++) {

        var t = i / Fs;

        rows.push(t + "," + data[i]);
    }

    // Save completed acquisition
    File(liveFile).write(rows.join("\n"));

    block++;

    // Tell MATLAB the data is ready
    File(readyFile).write(session + "_" + block);

    print("Block: " + block +
          " | Samples: " + data.length +
          " | Fs: " + Fs + " Hz");

    if (!wait(0.5)) {
        break;
    }
}

print("PPG acquisition stopped.");

%}


clear;
clc;
close all;

%% 1. Project folders

root = 'C:/Users/magal/Desktop/MATLAB/DSP FALL2026/PPG Project';

liveFolder = fullfile(root,'Live_Data');
recordingFolder = fullfile(root,'Recordings');
processedFolder = fullfile(root,'Processed_Data');
figuresFolder = fullfile(root,'Figures');

folders = {liveFolder,recordingFolder, ...
           processedFolder,figuresFolder};

for i = 1:length(folders)
    if ~isfolder(folders{i})
        mkdir(folders{i});
    end
end

liveFile = fullfile(liveFolder,'PPG_live.csv');
readyFile = fullfile(liveFolder,'PPG_live.csv.ready');

session = datestr(now,'yyyymmdd_HHMMSS');

recordingFile = fullfile(recordingFolder, ...
    ['PPG_recording_' session '.csv']);

resultsFile = fullfile(processedFolder, ...
    ['PPG_results_' session '.csv']);

writecell({'Block','Time_s','Voltage_V'},recordingFile);

writecell({'Block','Fs','Duration_s','Peak_BPM', ...
    'FFT_BPM','ERMA_BPM','Reference_BPM', ...
    'Peak_Error_pct','FFT_Error_pct','ERMA_Error_pct'}, ...
    resultsFile);

%% 2. DSP parameters

f_low = 0.5;
f_high = 8;
filter_order = 2;

MA_window = 0.05;

min_BPM = 40;
max_BPM = 180;
min_duration = 5;

peak_prominence = 0.25;
polarity = 1;

% Elgendi algorithm parameters
peak_window = 0.111;
beat_window = 0.667;
beta = 0.02;

% Commercial pulse oximeter reading to Compare
reference_BPM = NaN;

save_figures = false;

%% 3. Create dashboard

fig = figure('Name','PPG Algorithm Comparison', ...
    'Color','w','NumberTitle','off', ...
    'Position',[50 50 1400 850]);

tiledlayout(3,3,'TileSpacing','compact');

titles = {'Raw PPG','Moving Average FIR', ...
    'Butterworth IIR','Raw FFT', ...
    'Conventional Peak Detection','Filtered FFT', ...
    'ERMA Squared Signal','ERMA Dynamic Threshold', ...
    'Elgendi Peak Detection'};

for i = 1:9

    ax(i) = nexttile;
    h(i) = plot(ax(i),nan,nan,'b','LineWidth',1.2);

    title(ax(i),titles{i});
    xlabel(ax(i),'Time (s)');
    ylabel(ax(i),'Voltage (V)');

    grid(ax(i),'on');
    hold(ax(i),'on');

end

xlabel(ax(4),'Frequency (Hz)');
xlabel(ax(6),'Frequency (Hz)');

ylabel(ax(4),'Magnitude (V)');
ylabel(ax(6),'Magnitude (V)');
ylabel(ax(7),'Voltage squared (V^2)');
ylabel(ax(8),'Voltage squared (V^2)');

set(h(2),'Color','m');
set(h(6),'Color','g');

% Peak markers
hPeak = plot(ax(5),nan,nan,'ro','MarkerFaceColor','r');
hFFT = plot(ax(6),nan,nan,'ro','MarkerFaceColor','r');
hERMA = plot(ax(9),nan,nan,'ro','MarkerFaceColor','r');

% ERMA moving averages and threshold
hBeat = plot(ax(8),nan,nan,'g');
hThreshold = plot(ax(8),nan,nan,'r--');

legend(ax(8),'MA Peak','MA Beat','Threshold');

% BPM display boxes
methodAxes = [5 6 9];

for i = 1:3

    txt(i) = text(ax(methodAxes(i)),0.98,0.97, ...
        'HR: -- BPM','Units','normalized', ...
        'VerticalAlignment','top', ...
        'HorizontalAlignment','right', ...
        'FontWeight','bold','FontSize',11, ...
        'BackgroundColor','w','EdgeColor','k', ...
        'Margin',5);

end

mainTitle = sgtitle('Waiting for WaveForms...');

lastID = '';
block = 0;

drawnow;

%% 4. Real-time acquisition

while isgraphics(fig)

    % Wait for new WaveForms data
    if ~isfile(liveFile) || ~isfile(readyFile)
        pause(0.1);
        continue;
    end

    try
        ID = strtrim(fileread(readyFile));

        if isempty(ID) || strcmp(ID,'BUSY') || strcmp(ID,lastID)
            pause(0.1);
            continue;
        end

        data = readmatrix(liveFile);

        if ~strcmp(ID,strtrim(fileread(readyFile)))
            continue;
        end

    catch
        pause(0.1);
        continue;
    end

    lastID = ID;

    % Validate data
    if size(data,2) < 2
        continue;
    end

    data = data(all(isfinite(data(:,1:2)),2),:);

    if size(data,1) < 20
        continue;
    end

    t = data(:,1)-data(1,1);
    x = data(:,2);

    Ts = median(diff(t));
    Fs = 1/Ts;
    N = length(x);
    duration = N/Fs;

    if any(diff(t)<=0) || ~isfinite(Fs) || Fs<=2*f_high
        continue;
    end

    if max(abs(diff(t)-Ts)) > 0.01*Ts
        warning('Nonuniform sampling.');
        continue;
    end

    block = block+1;

    %% 5. FIR moving average filter

    M = min(N,max(1,round(MA_window*Fs)));

    b_MA = ones(1,M)/M;
    y_MA = filter(b_MA,1,x);

    y_MA(1:M-1) = NaN;

    %% 6. Butterworth IIR bandpass filter

    Wn = [f_low f_high]/(Fs/2);

    [z,p,k] = butter(filter_order,Wn,'bandpass');
    [sos,g] = zp2sos(z,p,k);

    y = filtfilt(sos,g,x);

    y_detect = polarity*y;

    %% 7. FFT analysis

    w = hann(N,'periodic');

    X = fft((x-mean(x)).*w);
    Y = fft((y-mean(y)).*w);

    f = Fs*(0:floor(N/2))/N;

    P_raw = abs(X(1:length(f)))/sum(w);
    P_filtered = abs(Y(1:length(f)))/sum(w);

    P_raw(2:ceil(N/2)) = 2*P_raw(2:ceil(N/2));
    P_filtered(2:ceil(N/2)) = ...
        2*P_filtered(2:ceil(N/2));

    %% 8. Method 1 - Conventional peak detection

    minDist = ceil(Fs*60/max_BPM);

    prominence = peak_prominence* ...
        (max(y_detect)-min(y_detect));

    locs = [];

    if prominence > 0 && duration >= min_duration

        [~,locs] = findpeaks(y_detect, ...
            'MinPeakDistance',minDist, ...
            'MinPeakProminence',prominence);

    end

    BPM_time = estimateBPM(t(locs),min_BPM,max_BPM);

    %% 9. Method 2 - FFT estimation

    HR_range = find(f >= min_BPM/60 & f <= max_BPM/60);

    BPM_fft = NaN;
    dominantFrequency = NaN;
    dominantMagnitude = NaN;

    if duration >= min_duration && ~isempty(HR_range)

        [peakMag,idx] = max(P_filtered(HR_range));

        if peakMag > 0

            dominantMagnitude = peakMag;
            dominantFrequency = f(HR_range(idx));
            BPM_fft = 60*dominantFrequency;

        end

    end

    %% 10. Method 3 - Elgendi ERMA algorithm
    % Adapted from Elgendi et al. (2013)

    % Rectification and squaring
    squared = max(y_detect,0).^2;

    % Odd moving average window lengths
    W1 = 2*floor(round(peak_window*Fs)/2)+1;
    W2 = 2*floor(round(beat_window*Fs)/2)+1;

    % Two moving averages
    MA_peak = movmean(squared,W1);
    MA_beat = movmean(squared,W2);

    % Dynamic threshold
    alpha = beta*mean(squared);
    threshold = MA_beat+alpha;

    % Identify potential heartbeat regions
    regions = MA_peak > threshold;

    edges = diff([false;regions(:);false]);

    starts = find(edges==1);
    stops = find(edges==-1)-1;

    ERMA_locs = [];

    if duration >= min_duration

        for i = 1:length(starts)

            if stops(i)-starts(i)+1 < W1
                continue;
            end

            % Maximum within valid region
            [~,idx] = max(y_detect(starts(i):stops(i)));

            peakIndex = starts(i)+idx-1;

            % Reject acquisition boundary peaks
            if peakIndex <= floor(W2/2) || ...
                    peakIndex > N-floor(W2/2)
                continue;
            end

            % Enforce minimum peak spacing
            if isempty(ERMA_locs) || ...
                    peakIndex-ERMA_locs(end)>=minDist

                ERMA_locs(end+1) = peakIndex;

            elseif y_detect(peakIndex)>y_detect(ERMA_locs(end))

                ERMA_locs(end) = peakIndex;

            end

        end

    end

    BPM_ERMA = estimateBPM(t(ERMA_locs),min_BPM,max_BPM);

    %% 11. Compare results

    BPM = [BPM_time BPM_fft BPM_ERMA];

    errors = [NaN NaN NaN];

    if isfinite(reference_BPM) && reference_BPM > 0
        errors = 100*abs(BPM-reference_BPM)/reference_BPM;
    end

    %% 12. Update graphs

    if ~isgraphics(fig)
        break;
    end

    plotX = {t,t,t,f,t,f,t,t,t};

    plotY = {x,y_MA,y,P_raw,y,P_filtered, ...
             squared,MA_peak,y};

    for i = 1:9
        set(h(i),'XData',plotX{i},'YData',plotY{i});
    end

    set(hPeak,'XData',t(locs),'YData',y(locs));

    set(hFFT,'XData',dominantFrequency, ...
        'YData',dominantMagnitude);

    set(hERMA,'XData',t(ERMA_locs), ...
        'YData',y(ERMA_locs));

    set(hBeat,'XData',t,'YData',MA_beat);
    set(hThreshold,'XData',t,'YData',threshold);

    for i = [1 2 3 5 7 8 9]
        xlim(ax(i),[0 t(end)]);
    end

    xlim(ax(4),[0 min(100,Fs/2)]);
    xlim(ax(6),[0 min(15,Fs/2)]);

    %% 13. Display BPM on each estimation graph

    labels = { ...
        sprintf('HR: %.1f BPM\nPeaks: %d', ...
            BPM_time,length(locs)), ...
        sprintf('HR: %.1f BPM\nFrequency: %.2f Hz', ...
            BPM_fft,dominantFrequency), ...
        sprintf('HR: %.1f BPM\nPeaks: %d', ...
            BPM_ERMA,length(ERMA_locs))};

    for i = 1:3

        if ~isfinite(BPM(i))
            labels{i} = 'HR: N/A';
        end

        if isfinite(reference_BPM) && reference_BPM>0

            labels{i} = sprintf( ...
                '%s\nRef: %.1f BPM\nError: %.2f%%', ...
                labels{i},reference_BPM,errors(i));

        end

        set(txt(i),'String',labels{i});

    end

    mainTitle.String = sprintf( ...
        'Peak: %.1f | FFT: %.1f | ERMA: %.1f BPM | Fs: %.0f Hz', ...
        BPM_time,BPM_fft,BPM_ERMA,Fs);

    drawnow;

    %% 14. Display and save results

    fprintf('\nAcquisition %d | Fs: %.1f Hz | Duration: %.2f s\n', ...
        block,Fs,duration);

    fprintf('Conventional: %.2f BPM\n',BPM_time);
    fprintf('FFT:          %.2f BPM\n',BPM_fft);
    fprintf('Elgendi ERMA: %.2f BPM\n',BPM_ERMA);

    % Save raw recording
    writematrix([repmat(block,N,1),t,x], ...
        recordingFile,'WriteMode','append');

    % Save comparison results
    writematrix([block,Fs,duration,BPM,reference_BPM,errors], ...
        resultsFile,'WriteMode','append');

    % Save latest processed acquisition
    save(fullfile(processedFolder,'PPG_processed.mat'), ...
        't','x','Fs','y','y_MA','f','P_raw','P_filtered', ...
        'squared','MA_peak','MA_beat','threshold', ...
        'locs','ERMA_locs','BPM','errors','reference_BPM', ...
        'BPM_time','BPM_fft','BPM_ERMA');

    % Optional dashboard screenshot
    if save_figures && isgraphics(fig)

        exportgraphics(fig,fullfile(figuresFolder, ...
            sprintf('PPG_%s_%04d.png',session,block)));

    end

    pause(0.1);

end

fprintf('\nPPG processing stopped.\n');

%% Function: Heart rate from peak intervals

function BPM = estimateBPM(peakTimes,min_BPM,max_BPM)

    BPM = NaN;

    intervals = diff(peakTimes);

    intervals = intervals(intervals>=60/max_BPM & ...
                          intervals<=60/min_BPM);

    if length(intervals)>=2
        BPM = 60/median(intervals);
    end

end
