% --- Motor Physical Parameters ---
R   = 1.2;        % Line-to-line resistance (Ohms)
L   = 2.5e-3;     % Line-to-line inductance (H)
Kt  = 0.05;       % Torque constant (N*m / A)
Ke  = 0.05;       % Back-EMF constant (V / (rad/s))
J   = 4.5e-5;     % Rotor inertia (kg*m^2)
B   = 1.2e-4;     % Viscous damping (N*m*s / rad)
p   = 4;          % Pole pairs
Vdc = 24.0;       % DC supply bus voltage (V)

% Safe starting gains
Kp_val = uint8(1);                  % Start with Kp = 1
Ki_val = uint8(0);                  % Keep Ki = 0 for now
Speed_to_int8 = 0.5;
FPGA_to_Volts = 24.0 / 256.0;       % Maps 8-bit proportional output to 24V
% --- Transfer Function Denominator/Numerator ---
num_plant = Kt;
den_plant = [L*J, (L*B + R*J), (R*B + Kt*Ke)];

% Normalized coefficients for stable numerical integration
num_norm = num_plant / (L*J);       % = 444444.4
den_norm = den_plant / (L*J);       % = [1.0, 482.67, 23502.2]

% --- FPGA Fixed-Point Gains & Sample Time ---
% For your 8-bit FPGA multipliers:
Kp_val = uint8(25);      % 0 to 127
Ki_val = uint8(8);       % 0 to 127
Ts     = 1e-4;           % 100 microseconds (10 kHz control cycle)

% --- Scaling Factors ---
% Speed range: 0 to 250 rad/s (~2400 RPM).
% Error scaler maps speed error (rad/s) into int8 [-128, 127]:
Speed_to_int8 = 0.5;      % e.g., 200 rad/s error * 0.5 = 100 (fits cleanly in int8)

% pi_out (sfix18) scaler maps the FPGA output to Motor Voltage [0 to Vdc]:
FPGA_to_Volts = Vdc / 4096; % Adjusts 18-bit MAC magnitude to 0-24V