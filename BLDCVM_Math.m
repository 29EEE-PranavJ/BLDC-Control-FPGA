% Project: FPGA-Accelerated BLDC Controller Analysis
% Purpose: Linear Analysis (Root Locus, Bode, Polar) for Hardcore Evaluation

clear; clc; close all;

%% 1. System Parameters & Plant Transfer Function
% Replace these with your actual motor's estimated physical constants
R = 1.2;      % Phase resistance (Ohms)
L = 0.005;    % Phase inductance (Henries)
J = 0.002;    % Rotor inertia (kg*m^2)
B = 0.0001;   % Viscous friction coefficient
Kt = 0.05;    % Torque constant (N*m/A)
Ke = 0.05;    % Back-EMF constant (V/rad/s)

% Plant Transfer Function calculation:
% G_plant(s) = Kt / [L*J*s^2 + (L*B + R*J)*s + (R*B + Kt*Ke)]
num_plant = Kt;
den_plant = [L*J, (L*B + R*J), (R*B + Kt*Ke)];
G_plant = tf(num_plant, den_plant);

fprintf('--- Plant Transfer Function G(s) ---\n');
display(G_plant);

%% 2. PI Controller Transfer Function
% Using your current verified gains
Kp = 3;
Ki = 2;
G_controller = tf([Kp, Ki], [1, 0]); % Kp + Ki/s = (Kp*s + Ki)/s

fprintf('--- Controller Transfer Function C(s) ---\n');
display(G_controller);

%% 3. Open-Loop and Closed-Loop Systems
L_loop = G_controller * G_plant; % Open-loop Transfer Function
T_cl = feedback(L_loop, 1);      % Closed-loop Transfer Function (Negative feedback)

%% 4. Stability Margin Calculation (Bode Analysis)
[Gm, Pm, Wpc, Wgc] = margin(L_loop);

% Convert Gain Margin from absolute value to Decibels (dB)
Gm_dB = 20*log10(Gm);

fprintf('--- Stability Margins ---\n');
fprintf('Gain Margin (GM): %.2f dB (at Wpc = %.2f rad/s)\n', Gm_dB, Wpc);
fprintf('Phase Margin (PM): %.2f degrees (at Wgc = %.2f rad/s)\n', Pm, Wgc);

%% 5. Comprehensive Graphics Generation

% Figure 1: Root Locus with Exact Closed-Loop Pole Locations
figure('Name', 'Root Locus Analysis', 'NumberTitle', 'off');
rlocus(L_loop);
hold on;
cl_poles = pole(T_cl);
plot(real(cl_poles), imag(cl_poles), 'rs', 'MarkerSize', 10, 'LineWidth', 2, ...
     'DisplayName', 'Operating Closed-Loop Poles');
title('System Root Locus with Current Closed-Loop Pole Locations');
grid on;
legend show;

% Figure 2: Bode Plot with Margins Marked
figure('Name', 'Bode Stability Analysis', 'NumberTitle', 'off');
bode(L_loop);
grid on;
title(sprintf('Bode Plot (GM = %.1fdB, PM = %.1f^{\\circ})', Gm_dB, Pm));
% Standard control systems tool to automatically annotate Gm and Pm visually:
margin(L_loop); 

% Figure 3: Native Concentric Polar Grid Nyquist Analysis
figure('Name', 'Nyquist Polar Analysis', 'NumberTitle', 'off');

% Generate high-density frequency vector for smooth curvature
w_vector = logspace(-2, 4, 3000);
[mag_raw, phase_deg_raw] = freqresp(L_loop, w_vector);
mag_vec   = squeeze(mag_raw);
phase_rad = deg2rad(squeeze(phase_deg_raw)); % polarplot requires radians

% Plot the actual Open-Loop Frequency Path
polarplot(phase_rad, mag_vec, 'LineWidth', 2.5, 'Color', '#1f77b4', 'DisplayName', 'L(j\omega) Path');
hold on;

% Constrain the radial limit so the infinity tail at low freq doesn't squash the origin
radial_window_limit = 5.0; 
rlim([0, radial_window_limit]);

% Overlay the true mathematical Unity-Gain Circle (|L| = 1)
theta_circle = linspace(0, 2*pi, 500);
polarplot(theta_circle, ones(size(theta_circle)), 'r:', 'LineWidth', 1.5, 'DisplayName', 'Unity-Gain Limit (|L|=1)');

% Explicitly mark the absolute critical instability pivot point (-1, 0j)
polarplot(pi, 1, 'rx', 'MarkerSize', 12, 'LineWidth', 2.5, 'DisplayName', 'Critical Pivot (-1, 0j)');

title('Open-Loop Path Tracking Across Concentric Polar Grid');
ax = gca;
ax.ThetaZeroLocation = 'right'; % Aligns 0 degrees with positive real axis
ax.RAxisLocation = '90';        % Pushes radial numbers vertically out of the way
grid on;
legend('Location', 'southoutside', 'Orientation', 'horizontal');
