D-SPIN: Six-Step BLDC Motor Speed Controller with FPGA-Accelerated Vedic Multiplier
An advanced hardware-software co-design of a hard real-time closed-loop speed controller for a sensored Brushless DC (BLDC) motor. This project offloads high-speed Proportional-Integral (PI) arithmetic onto a custom logic datapath within a low-power FPGA, eliminating sequential software latency and processing jitter.
Targeting the Vicharak Shrike-Fi hybrid development board, the system splits operations between an ESP32-S3 microcontroller (software commutation domain) and a Renesas ForgeFPGA SLG47910 (hardware arithmetic acceleration domain).
---
🚀 Architectural Overview
In hard real-time digital control systems, any processing latency acts as pure transport lag ($e^{-s	au_d}$). In the frequency domain, this dead-time causes linear phase decay, directly eating into the system's phase margin. Traditional microcontroller-only implementations process control loops sequentially, introducing non-deterministic execution jitter and context-switching overhead.
D-SPIN addresses this structural bottleneck by mapping the discrete-time PI recurrence equation into physical combinational logic on an FPGA co-processor via an SPI interface.
System Allocation Matrix
ESP32-S3 (Software Domain): Captures three spatial 120°-spaced Hall-effect sensor transitions, computes instantaneous rotor velocity, processes a 6-step trapezoidal lookup table to handle phase commutation, and calculates the error vector ($e[n] = \omega_{ref} - \omega_{act}$).
Renesas ForgeFPGA (Hardware Accelerator Domain): Implements a custom 337-LUT arithmetic core consisting of signed recursive Vedic Multipliers (Urdhva-Tiryagbhyam matrix) and unrolled Kogge-Stone Parallel-Prefix Adders to process the MAC (Multiply-Accumulate) engine deterministically within a sub-100ns propagation window.
---
🛠️ VLSI Micro-Architecture Design
The FPGA acceleration block bypasses traditional vendor IP blocks and generic sequential array structures:
1. Vedic Multiplier (`signed_vedic_mult8x8`)
Based on the Urdhva-Tiryagbhyam ("Vertically and Crosswise") sutra.
Implemented hierarchically: an 8×8 signed multiplication grid built out of four 4×4 multiplier cells, which recursively decompose into 2×2 base combinational blocks.
Structure breaks down deep sequential multiplication arrays into shallow, parallelized logic layers, accelerating critical path execution.
2. Kogge-Stone Adder (`kogge_stone_adder_8/16/18`)
A parallel-prefix carry-lookahead architecture utilized for all internal accumulation and structural gain-summation steps.
Computes carry generation equations simultaneously across $\log_2(N)$ stages rather than letting carry bits ripple sequentially one bit at a time.
Trades wiring routing density for exceptionally minimal propagation delays.
3. Hardware Anti-Windup Clamping
Built directly into the 16-bit hardware accumulator state register to block mathematical two's complement wrap-around during saturation:
```verilog
wire is_pos_overflow = (!integral_reg[15] && !error_ext[15] && integral_sum_raw[15]);
wire signed [15:0] clamped_integral = is_pos_overflow ? 16'sh7FFF :
                                      (integral_sum_raw[15] ? 16'sh0000 : integral_sum_raw);
```
---
📊 Control Systems Specifications & Metrics
The system was cross-evaluated using an ideal continuous Linear Time-Invariant (LTI) mathematical baseline alongside non-linear fixed-point hardware variables (`int8` errors, `int16` integrators) in Simulink.
Open-Loop Plant Characterization
$$G(s) = \frac{K_t}{LJs^2 + (LB + RJ)s + (RB + K_tK_e)} = \frac{5000}{s^2 + 240.05s + 262}$$
Configured Loop Parameters: $K_p = 3$, $K_i = 2$
Gain Crossover Frequency ($\omega_{gc}$): 60.83 rad/s
Theoretical Gain Margin ($G_m$): $\infty$ dB
Theoretical Phase Margin ($P_m$): 76.12° (Predicting an ideal damping ratio $\zeta = 0.76$ with $<2%$ linear overshoot)
The Saturated Real-Time Transient Paradox
While continuous-time equations verify absolute loop stability, the non-linear hardware simulation reveals an effective degradation to $\zeta  pprox 0.37$ with 42.5% transient overshoot peaking at 285 RPM.
This behavior is caused by Integrator Windup. When the 200 RPM step is injected, it instantly saturates the fixed-width 8-bit input register of the FPGA. The forward control signal stays pinned at its maximum limit while the internal 16-bit hardware accumulator continues to wind up unchecked, forcing the physical response to overshoot while the register slowly unwinds.
---
⚖️ System Evaluation: Pros & Cons
Advantages
Sub-100ns Core Arithmetic Execution: The Vedic and Kogge-Stone hardware datapath eliminates processing bottlenecks within the computational layer.
Hard Real-Time Determinism: Offloading the PI recurrence relation removes MCU context-switching jitter and interrupt priority conflicts.
Highly Optimized Silicon Footprint: Synthesizes down to only 337 / 1,120 LUTs on the resource-constrained Renesas ForgeFPGA fabric, leaving significant headroom for expansion.
Hardware-Aware Design Validation: The diagnostic outports (`error`, `integral_reg`) allow real-time probing of internal state registers during live hardware verification loops.
Limitations
Inter-Chip Interconnect Bottleneck: While the FPGA computes logic instantly, serial transmission overhead over the SPI bus introduces a minor transport lag dead-time ($e^{-s	au_d}$).
Quantization Granularity Noise: Truncating continuous signals into rigid 8-bit spaces (`int8`) injects non-linear quantization boundaries, introducing minor limit cycle oscillations near steady state.
Low-Speed Observability Lag: Relying on simple 120° physical Hall sensors restricts rotor position visibility to 60 electrical degree blocks. At low RPMs, feedback resolution is limited, degrading phase margins during startup.
---
🔮 Scope & Future Work
SPI Core Upgrades to Parallel QSPI / Memory Mapping: Replace the current serial SPI interface with a High-Speed Parallel Bus or Quad-SPI interface to fully minimize communication transport lag.
FPGA Commutation Implementation: Migrate the ESP32's 6-step commutation table and Hall sensor state machines directly into hardware logic on the FPGA, achieving a single-chip hardware-enclosed driver loop.
Fixed-Point Bit Width Optimization: Upscale the input tracking registers from `int8` to `int16` spaces to eliminate quantization limits and prevent limit cycle oscillations.
Dynamic Anti-Windup Clamping Tuning: Refine the hardware register clamp parameters to dynamically adapt to variable voltage saturation thresholds.
---

---
📜 References
Implementation of Vedic Multiplier using Kogge-Stone Adder, IEEE.
BLDC Motor Control using a Complex Programmable Logic Device with Hall-Sensors, 2024.
Renesas Electronics, ForgeFPGA SLG47910 Datasheet and Application Note AN-FG-009.
