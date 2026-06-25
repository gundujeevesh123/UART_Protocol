# UART Protocol Design in VHDL

A Universal Asynchronous Receiver/Transmitter (UART) implemented in VHDL, built as a set of finite-state machines and verified by simulation in ModelSim. The design transmits and receives 8-bit serial data, supports configurable baud rates, and detects framing errors.

This project was completed as part of a Digital Electronics & VLSI internship (Project: *Design of UART Protocol in VHDL*).

---

## Overview

UART is a widely used serial communication protocol that sends data one bit at a time over a single line, framed by a start bit and a stop bit. This implementation contains four design units plus a self-checking testbench, all in a single file (`uart.vhd`):

| Module | Role |
|---|---|
| `baud_gen` | Generates a 16× oversampling tick that sets the baud rate |
| `uart_tx` | Transmitter FSM — converts a parallel byte into a serial bit stream |
| `uart_rx` | Receiver FSM — reconstructs a byte from the serial line and flags framing errors |
| `uart_top` | Top module that wires the three together |
| `tb_uart` | Loopback testbench that sends a byte and verifies it is received correctly |

---

## Features

- **FSM-based TX and RX** — each uses a four-state machine: `idle → start → data → stop`.
- **Configurable baud rate** — set by a single divisor generic (`DVSR`).
- **16× oversampling receiver** — samples each incoming bit in its middle for noise immunity.
- **Framing-error detection** — `frame_err` asserts if the stop bit is not valid (error handling).
- **Self-checking testbench** — automatically confirms the received byte matches the sent byte and prints a PASS/FAIL result.

---

## Frame Format

```
 ___      ___ ___ ___ ___ ___ ___ ___ ___      ____
    \____/ D0  D1  D2  D3  D4  D5  D6  D7 \____/
   start  <------ 8 data bits (LSB first) -----> stop
```

- 1 start bit (line goes low)
- 8 data bits, least significant bit first
- 1 stop bit (line returns high)
- No parity

---

## How It Works

The baud generator divides the system clock to produce 16 ticks per bit. The transmitter walks through its states on these ticks, driving the start bit, then each data bit (LSB first), then the stop bit. The receiver waits for the falling edge of the start bit, then samples each bit at its midpoint using the same tick, shifting the bits into a register. After the final bit, it checks the stop bit — if it is not high, `frame_err` is raised.

**Baud rate configuration:** `DVSR = clock_frequency / (16 × baud_rate)`.
For example, a 50 MHz clock at 9600 baud gives `DVSR = 326`. (The testbench uses a small `DVSR` so the simulation runs quickly.)

---

## Repository Structure

```
.
├── uart.vhd                      # All design units + testbench
├── simulation_transcript.png     # ModelSim transcript showing the PASS result
├── simulation_waveform.png       # Waveform showing the byte sent and received
└── README.md
```

---

## How to Simulate (ModelSim)

1. Open ModelSim and create a project; add `uart.vhd`.
2. Compile the file (`Compile → Compile Selected`).
3. In the **Library** tab, expand `work`, right-click `tb_uart` → **Simulate**.
4. Add the signals to the wave window:
   ```
   add wave sim:/tb_uart/*
   ```
5. Run the simulation:
   ```
   run -all
   ```

The testbench is self-stopping and self-checking.

---

## Simulation Results

The testbench transmits the byte `0xA5` (`10100101`), loops the transmitter output back into the receiver input, and checks the result.

- The transcript prints: **`PASS: byte 0xA5 sent and received correctly.`**
- The waveform shows `din` and `dout` both equal to `10100101`, confirming the byte was transmitted and received without error.
- `frame_err = 0`, confirming a valid stop bit was detected.

![Transcript](simulation_transcript.png)
![Waveform](simulation_waveform.png)

---

## Tools Used

- **Language:** VHDL
- **Simulator:** ModelSim - Intel FPGA Starter Edition 2020.1

---

## Possible Extensions

- Add a parity bit and parity-error detection.
- Add TX/RX FIFO buffers.
- Synthesize and deploy on an FPGA board (e.g., using Quartus or Vivado).
- Connect to a PC and test live over a serial terminal (e.g., Tera Term / PuTTY) at 9600 baud, 8 data bits, no parity, 1 stop bit.
