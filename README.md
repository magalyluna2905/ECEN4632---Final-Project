# Infrared Photoplethysmography and Heart Rate Estimation

**Author:** Magaly Luna  
**Course:** ECEN 4632  
**Instructor:** Dr. Santos  
**Semester:** Fall 2026  
**GitHub Repository:** https://github.com/magalyluna2905/ECEN4632---Final-Project/tree/main 
---

## 1. Introduction

As an electrical and computer engineering student interested in biomedical devices, I wanted to explore how digital signal processing could be applied to physiological signals. For this project, I developed an infrared photoplethysmography (PPG) circuit to measure heart rate.

One of the main challenges was obtaining a distinguishable heartbeat signal from the photodiode. I implemented two digital filters and three methods of estimating heart rate:

- Conventional peak detection
- FFT-based estimation
- Elgendi's Event-Related Moving Averages (ERMA) algorithm

The estimated heart rates were compared against a commercial pulse oximeter.

### Background

Photoplethysmography (PPG) is a noninvasive optical measurement technique commonly used in pulse oximeters and wearable devices. A photodiode detects changes in light intensity caused by changes in blood volume.

A typical PPG waveform has a repeating pulse for each heartbeat, as shown in Figure 1. The shape and amplitude can vary between measurements.

<img width="1650" height="1102" alt="image" src="https://github.com/user-attachments/assets/d91a591f-b560-40fd-83a9-d52e83df64a3" />


*Figure 1. Illustration of a singular typical PPG waveform.*

According to Allen [1], the PPG signal consists of two components:

- **AC component:** Variations associated with each heartbeat.
- **DC component:** The baseline of the signal.

PPG measurements can be obtained using two configurations:

- **Transmissive:** The LED and photodiode are positioned on opposite sides of the tissue.
- **Reflective:** The LED and photodiode are positioned on the same side of the tissue.

<img width="624" alt="PPG signal" src="https://github.com/user-attachments/assets/e5336c62-f596-4145-b7e2-2fd5a8183b55" />

<img width="634" alt="PPG configurations" src="https://github.com/user-attachments/assets/1ed48bb7-3cf1-433d-9713-7d0e52a20c81" />

*Figure 2. PPG signal components and sensing configurations [2].*

For this project, I used a transmissive configuration with infrared light and focused on extracting the AC component for heart rate estimation.

Unlike a conventional pulse oximeter, which uses two wavelengths to estimate oxygen saturation, this project only measures heart rate.

---

## 2. Methodology

### Hardware

The following components were used to construct the PPG circuit.

| Component | Model or Value |
|---|---|
| Infrared LED | SFH 4544 |
| Photodiode | BPV22F |
| Operational amplifier | LF411 |
| LED resistor | 220 Ω |
| Feedback resistor | 1 MΩ |
| Positive supply | +5 V |
| Negative supply | -5 V |
| Data acquisition | Analog Discovery 2 |
| Reference device | Commercial pulse oximeter |

The infrared LED was powered using the 5 V supply of the Analog Discovery 2. The photodiode produces a small current depending on the amount of light it receives.

I used an LF411 operational amplifier to convert this current into a measurable voltage. The LF411 has a low input bias current, which is useful when measuring small currents [4].

<img width="921" height="660" alt="Circuit schematic" src="https://github.com/user-attachments/assets/7c5928de-a37e-4eb4-87e4-8d25d5191459" />

*Figure 3. Infrared LED and LF411 transimpedance amplifier circuit.*

The circuit was assembled on a breadboard with the LED and photodiode positioned on opposite sides of the finger.

<img width="1116" height="1078" alt="Experimental setup" src="https://github.com/user-attachments/assets/c9cf844b-d94c-4a03-8296-db014e0899cb" />
*Figure 4a. Experimental PPG measurement setup.*
<img width="1114" height="832" alt="image" src="https://github.com/user-attachments/assets/da316d62-e4a4-4488-8e3d-2bab35d6575c" />

*Figure 4b. Experimental PPG measurement setup with AD2.*

### Data Acquisition

The Analog Discovery 2 was used to measure the output voltage of the amplifier through Channel 1 in WaveForms.

The sampling frequency was set to 1.6 kHz. The oscilloscope display window was adjusted throughout testing to better observe the signal.

A WaveForms script automatically saves the acquired data to a CSV file. MATLAB reads the file and processes each new recording. A separate ready file indicates when WaveForms has finished writing the data.

The sampling frequency and acquisition duration are calculated using:

**Fs = 1 / Ts**

**T = N / Fs**

where Fs is the sampling frequency, Ts is the median sampling period, N is the number of samples, and T is the recording duration.

The system processes one recording at a time, allowing for near-real-time heart rate estimation.

### Digital Signal Processing

#### Moving Average FIR Filter

A moving average filter was implemented to smooth the signal by averaging consecutive samples. This technique was also used by Jhuma et al. [2].

**y[n] = (1/M) × Σ x[n-k], for k = 0 to M-1**

A window duration of 50 ms was selected.

**M = round(0.05 × Fs)**

At a sampling frequency of 1,600 Hz, this corresponds to 80 samples.

This filter reduces rapid fluctuations but does not remove the DC offset.

#### Butterworth IIR Filter

A Butterworth bandpass filter was implemented to remove the DC offset and reduce baseline drift and unwanted frequency components.

The cutoff frequencies of 0.5 Hz and 8 Hz were selected based on the work of Elgendi et al. [3].

MATLAB's `butter()` function was used with an order parameter of 2. The `filtfilt()` function was used to avoid shifting the peaks in time.

Both filters were applied separately to the raw signal. The Butterworth-filtered signal was used for heart rate estimation because it also reduced baseline drift.

#### FFT Analysis

The Fast Fourier Transform (FFT) was used to observe the frequency content of the raw and Butterworth-filtered signals.

The mean was removed from each signal, and a Hann window was applied to reduce spectral leakage.

The frequency-bin spacing is calculated as:

**Δf = Fs / N = 1 / T**

Longer recordings provide smaller frequency bins, which is useful when estimating heart rate.

### Heart Rate Estimation

#### Method 1: Conventional Peak Detection

MATLAB's `findpeaks()` function was used to detect peaks in the filtered PPG signal.

The minimum peak prominence was set to 25% of the signal's amplitude range. A minimum peak distance based on a maximum heart rate of 180 BPM was also included to avoid counting multiple peaks within the same heartbeat.

Heart rate is calculated using:

**BPM = 60 / median(Δt)**

where Δt is the time between consecutive peaks in seconds.

Intervals corresponding to heart rates outside 40–180 BPM are rejected. At least two valid intervals are required.

#### Method 2: FFT Estimation

This method was based on the frequency-domain approach used by Jhuma et al. [2].

Instead of detecting individual peaks, the FFT is used to find the dominant frequency between 0.667 Hz and 3 Hz, corresponding to 40–180 BPM.

**BPM = 60 × f**

where f is the dominant frequency in Hz.

#### Method 3: Elgendi ERMA Algorithm

The third method was adapted from Elgendi et al. [3], an algorithm developed specifically for detecting peaks in PPG signals.

The algorithm works as follows:

1. Set negative values of the filtered signal to zero and square the remaining values.
2. Calculate two moving averages.
3. Calculate a dynamic threshold.
4. Identify regions where the short moving average exceeds the threshold.
5. Detect the maximum of the filtered signal within each accepted region.

The following parameters were used:

| Parameter | Value |
|---|---|
| Short moving average | 111 ms |
| Long moving average | 667 ms |
| Threshold coefficient | 0.02 |

The threshold is calculated as:

**Threshold = Long Moving Average + 0.02 × Mean of Squared Signal**

Unlike conventional peak detection, the threshold changes depending on the surrounding signal.

My implementation also rejects regions that are too short, peaks near the recording boundaries, and peaks that are too close together.

Heart rate is calculated using the median time between detected peaks, just like conventional peak detection.

### Software Implementation and Reproduction

Required software:

- MATLAB with Signal Processing Toolbox
- Digilent WaveForms

To reproduce this project:

1. Assemble the circuit according to Figure 3.
2. Connect the amplifier output to Channel 1 of the AD2 and connect the common ground.
3. Configure the power supplies and set the sampling frequency to 1.6 kHz.
4. Download the MATLAB and WaveForms scripts from this repository.
5. Change the project directory in both scripts to match your computer.
6. Run the MATLAB script to initialize the folders.
7. Run the WaveForms acquisition script.
8. Position the finger between the LED and photodiode.
9. Observe the MATLAB dashboard and compare the estimated heart rate with a commercial pulse oximeter.

The MATLAB program requires at least five seconds of data before calculating BPM. The raw recordings and BPM estimates are automatically saved for later analysis.

---

## 3. Results

### Signal Acquisition and Filtering

Initially, I had difficulty obtaining a distinguishable heartbeat signal from the photodiode. After introducing the LF411 amplifier and applying digital filtering, I was able to obtain a signal suitable for heart rate estimation.

One issue observed during testing was baseline drift. This occurs when the baseline voltage of the signal gradually changes over time, as shown in Figure 5.

<img width="2026" height="596" alt="Screenshot 2026-12-08 030000" src="https://github.com/user-attachments/assets/d00f903e-4a1a-4e26-bda3-40468c56d7f8" />


*Figure 5. Baseline drift observed in the moving average PPG signal on the left, and filtered signal without baseline drift with and Butterworth filter on the right.*

The following figure shows the complete MATLAB dashboard, including the raw signal, filtered signals, FFT analysis, and heart rate estimation methods.

<img width="2774" height="1692" alt="Screenshot 2026-12-08 020039" src="https://github.com/user-attachments/assets/b8e6609d-910a-4d21-882a-96c090eb6def" />


*Figure 6. PPG signal processing and heart rate estimation results.*

The moving average filter smooths the raw signal, but the baseline drift remains. The Butterworth filter removes the DC offset and reduces baseline drift, making the individual heartbeats easier to identify.

The raw FFT also shows a frequency component at 60 Hz, likely caused by electrical interference. After filtering, the dominant frequency within the heart rate range is approximately 1.17 Hz.

For the recording shown in Figure 6, the estimated heart rates were:

- Conventional peak detection: 67.3 BPM
- FFT estimation: 70.3 BPM
- Elgendi ERMA: 69.4 BPM

All three methods produced similar estimates for this recording.

### Heart Rate Estimation Results

Six measurements were collected, three while sitting and three while standing. The results were compared against a commercial pulse oximeter.

| Trial | Condition | Reference BPM | Conventional BPM | FFT BPM | Elgendi BPM |
|---|---|---|---|---|---|
| 1 | Sitting | 102 | 103.6 | 105.5 | 103.6 |
| 2 | Sitting | 83 | 83.5 | 82.2 | 83.7 |
| 3 | Sitting | 94 | 97.6 | 93.8 | 95.6 |
| 4 | Standing | 101 | 101.6 | 93.8 | 98.7 |
| 5 | Standing | 113 | 113.6 | 105.5 | 113.6 |
| 6 | Standing | 102 | 102.8 | 105.5 | 102.8 |

The mean absolute error (MAE) was calculated to determine how far each method's estimates were from the reference measurements on average.

**Absolute Error = |Estimated BPM - Reference BPM|**

**MAE = Sum of Absolute Errors / Number of Measurements**

| Method | Mean Absolute Error |
|---|---|
| Conventional peak detection | 1.28 BPM |
| FFT estimation | 3.78 BPM |
| Elgendi ERMA | 1.27 BPM |

Conventional peak detection and Elgendi's algorithm performed similarly, with mean absolute errors of approximately 1.3 BPM.

The FFT method produced larger errors. One possible reason is its limited frequency resolution. Several measurements returned the same FFT estimates even when the reference heart rate was different.

Although Elgendi had the lowest mean absolute error, the difference between Elgendi and conventional peak detection was very small. More measurements would be needed to determine whether one consistently performs better.

### Challenges and Limitations

The most difficult part of this project was obtaining a reliable signal from the photodiode. Finger positioning, movement, ambient light, and electrical noise affected the measurements. For my system, the lightest finger movement impacted the signal significantly and produced incorrect BPM estimations.

There were also instances where all three algorithms returned NaN. This can occur when the acquisition duration is shorter than five seconds or the sampling frequency is too high.

### Comparison with Literature

Jhuma et al. [2] used moving average filtering, Butterworth filtering, and FFT-based heart rate estimation. In my project, the filters were applied separately to observe their effects on the PPG signal.

My implementation of Elgendi's algorithm [3] follows the same general approach of using two moving averages and a dynamic threshold to detect peaks.

Both conventional peak detection and the adapted Elgendi algorithm produced estimates close to the reference measurements. However, differences in hardware, testing conditions, and dataset size prevent a direct comparison with the published results.

---

## 4. Conclusion

For this project, I developed an infrared PPG acquisition circuit and implemented two digital filters and three heart rate estimation methods in MATLAB.

The Butterworth filter was effective at isolating the heartbeat signal. Conventional peak detection and Elgendi's algorithm performed similarly, with mean absolute errors of approximately 1.3 BPM. The FFT method had a larger mean absolute error of 3.78 BPM.

One of the main things I learned was how much the quality of the original signal affects digital signal processing.

If I continued working on this project, I would improve the sensor positioning, reduce noise, increase the acquisition duration to improve FFT resolution, and collect more experimental data.

I would also like to incorporate a red LED alongside the infrared LED to investigate blood oxygen saturation measurements.

---

## 5. References

[1] J. Allen, "Photoplethysmography and its application in clinical physiological measurement," Physiological Measurement, 2007.

https://doi.org/10.1088/0967-3334/28/3/R01

[2] Jhuma et al., "A Hybrid Photoplethysmography (PPG) Sensor System Design for Heart Rate Monitoring," Sensors, 2024.

https://doi.org/10.3390/s24237634

[3] M. Elgendi et al., "Systolic Peak Detection in Acceleration Photoplethysmograms Measured from Emergency Responders in Tropical Conditions," PLOS ONE, 2013.

https://doi.org/10.1371/journal.pone.0076585

[4] Texas Instruments, LF411 Operational Amplifier Datasheet.

https://www.ti.com/lit/ds/symlink/lf411.pdf
