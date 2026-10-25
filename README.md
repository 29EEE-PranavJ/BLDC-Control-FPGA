# Six-Step BLDC Motor Speed Controller with FPGA-Accelerated Vedic Multiplier

This work is an advanced hardware-software co-design of a hard real-time, closed-loop speed controller for a sensored Brushless DC (BLDC) motor. By offloading high-speed Proportional-Integral (PI) arithmetic onto a custom logic datapath within a low-power FPGA, this architecture eliminates sequential software execution latency and processing jitter.

Targeting the **Vicharak Shrike-Fi** hybrid development board, the system balances operation domains between an **ESP32-S3 microcontroller** (handling software-driven 6-step trapezoidal commutation) and a **Renesas ForgeFPGA SLG47910** (acting as the hardware arithmetic acceleration domain).

---

## 🚀 Architectural Overview

In hard real-time digital control loops, processing latency translates directly to transport lag (\(e^{-s\tau}\)). In the frequency domain, this dead-time causes linear phase decay, significantly degrading the system's phase margin (\(P_m\)). Traditional MCU-only architectures process control equations sequentially, introducing non-deterministic execution jitter and context-switching overhead.

D-SPIN resolves this structural bottleneck by mapping the discrete-time PI recurrence equation into physical combinational logic on an FPGA co-processor via a synchronized serial interface.

### System Allocation Matrix

* **ESP32-S3 (Software Domain):** Captures physical \(120^\circ\)-spaced Hall-effect sensor transitions, tracks instantaneous rotor velocity (\(\omega_m\)), computes the error vector (\(e[n] = \omega_{\text{ref}} - \omega_m\)), and coordinates the 6-step trapezoidal commutation switching logic.
* **Renesas ForgeFPGA (Hardware Accelerator Domain):** Implements a custom 337-LUT arithmetic core consisting of signed recursive Vedic Multipliers and unrolled Kogge-Stone Parallel-Prefix Adders to compute the Multiply-Accumulate (MAC) engine deterministically within a sub-100ns propagation window.

### System Block Diagram

```text
[ Desired Speed ]
       |
       v
[ (+) -- Error Speed --> CONTROLLER (FPGA Core) -- duty_cycle --> [ Commutation Logic ]
  (-)                                                                  |
   ^                                                             (Gating Vector)
   |                                                                   |
   |                                                                   v
[ Moving Average ] <-- Measured speed <-- [ Hall Sensor ] <-- [ Three-Phase Inverter ]
       |                                                                   |
       |                                                                   v
       |                                                         [ 3 Phase BLDC Motor ]
       |                                                                   |
       +-------------------------------------------------------------------+
```

---

## 🛠️ VLSI Micro-Architecture Design

The FPGA acceleration block bypasses traditional sequential array configurations to optimize critical path delay down to the physical silicon limits:

### 1. Vedic Multiplier (`signed_vedic_mult8x8`)

Based on the *Urdhva-Tiryagbhyam* ("Vertically and Crosswise") sutra. It decomposes an \(8\times8\) signed multiplication grid hierarchically into four \(4\times4\) multiplier cells, which recursively break down into \(2\times2\) combinational base blocks. This pipeline structures deep sequential multiplier steps into shallow, parallelized logic layers, minimizing propagation path delays.

### 2. Kogge-Stone Parallel-Prefix Adder

Utilized for internal accumulation and structural gain summation. It computes carry generation equations simultaneously across \(\log_2(N)\) stages rather than permitting carry bits to ripple sequentially. This design trades wiring routing density for exceptionally minimal propagation lag.

### 3. Hardware Anti-Windup Clamping

Built directly into the 16-bit hardware accumulator state register to block mathematical two's complement wrap-around during actuator saturation:

```verilog
wire is_pos_overflow = (!integral_reg[15] && !error_ext[15] && integral_sum_raw[15]);

wire signed [15:0] clamped_integral = is_pos_overflow ? 16'sh7FFF :
                                      (integral_sum_raw[15] ? 16'sh0000 : integral_sum_raw);
```

---

## 📊 Control Systems Specifications & Analytical Proof

The physical plant is characterized using an authentic **Simscape Electrical Non-Linear Switched Network** consisting of a continuous multi-phase BLDC winding block and a 3-Phase MOSFET Inverter stage.

### Plant Open-Loop Macromodel Envelope

\[
G_p(s) = \frac{\Omega(s)}{V(s)} = \frac{K_t}{LJs^2 + (LB + RJ)s + (RB + K_t K_e)} = \frac{5000}{s^2 + 240.05s + 262}
\]

### Loop Design Metrics

* **Controller Form:** \(G_c(s) = K_p + \frac{K_i}{s} = \frac{3s + 2}{s}\)
* **Forward Path Loop Transfer Function:** \(G(s) = \frac{15000s + 10000}{s^3 + 240.05s^2 + 262s}\)
* **Gain Crossover Frequency (\(\omega_{gc}\)):** \(60.83 \text{ rad/s}\)
* **Theoretical Phase Margin (\(P_m\)):** \(76.12^\circ\) (\(\zeta \approx 0.76\) damping envelope baseline)
* **System Classification:** Type-1 System (Mathematically guarantees zero steady-state error \(\text{e}_{ss}=0\) for step and staircase profiles).

---

## 📈 Hardware Simulation & Verification

The closed-loop system was evaluated under a non-linear transient multi-step tracking scenario.

### Steady-State Realism Insight

When running the simulation without output conditioning, a high-frequency hunting band is observed near steady state. This is an authentic hardware phenomenon caused by:

1. **Quantization Granularity Noise:** The conversion of continuous physical variables into a rigid 8-bit tracking space (`int8`).
2. **Limit Cycle Oscillations:** Fixed-point boundary variations reacting to the sub-100ns propagation response of the Vedic combinational logic.

To model standard industrial data logging and telemetry protocols, an internal **Moving Average Block** (Window length = 32, Overlap = 31) acts as a software-defined digital filter to smooth measurement noise for telemetry visualization without compromising control loop execution speed.

---

## 📜 References

1. *Implementation of Vedic Multiplier using Kogge-Stone Adder*, IEEE.
2. *BLDC Motor Control using a Complex Programmable Logic Device with Hall-Sensors*, 2024.
3. *Six-Step Commutation of BLDC Motor Using Sensor Feedback*, MathWorks.
4. Renesas Electronics, *ForgeFPGA SLG47910 Datasheet and Application Note AN-FG*.
5. Vicharak, *7 Ways Your MCU Can Talk to FPGA: On Shrike*, Vicharak Blog, 2026.

## Author
Pranav J
