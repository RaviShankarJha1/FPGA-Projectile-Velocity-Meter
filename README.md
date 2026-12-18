# FPGA Projectile Velocity Meter

**[Launch live demo ↗](https://ravishankarjha1.github.io/FPGA-Projectile-Velocity-Meter/)** — Change the interval between gates and inspect the UART frame.

A dual-gate velocity meter for Shrike Lite. The FPGA measures the interval between two active-low sensor transitions. The RP2040 checks the received packet and calculates average speed over the 2 cm gate spacing.

![The two-gate velocity meter during a bench test](docs/images/velocity-meter.jpg)

![A 50 MHz timer measures the interval between two falling edges. The RP2040 computes speed.](docs/architecture.svg)

## What the timer measures

[Verilog source](rtl/top.v) · [Arduino firmware](firmware/VelocityMeter/VelocityMeter.ino) · [Simulation](sim/tb.sv)

Both inputs idle high. Each passes through two flip-flops before falling-edge detection. A start edge begins a 32-bit count. The next stop edge captures the interval. The transmitter finishes the entire packet before the timer accepts another start.

| Quantity | Value |
| --- | --- |
| FPGA clock | 50 MHz, 20 ns per tick |
| Reported interval | Whole microseconds, truncated at 50 ticks per µs |
| Gate separation | 0.020 m, set by `DISTANCE_M` |
| Serial link | 115200 baud, 8 data bits, no parity, 1 stop bit |
| RP2040 Serial1 | GPIO 1 RX, GPIO 0 TX |

The firmware divides gate spacing in metres by elapsed time in seconds. An interval of 1,000 µs gives **20.00 m/s** or **72.00 km/h**. The FPGA tick period describes the internal clock. Sensor response and whole-microsecond truncation also affect measurement accuracy.

## UART packet

| Byte | Meaning | Example |
| --- | --- | --- |
| 0 | Header | `A5` |
| 1–4 | Unsigned elapsed microseconds, least significant byte first | `E8 03 00 00` |
| 5 | XOR of bytes 0–4 | `4E` |

The receiver skips bytes until it sees the header and rejects checksum failures. A zero interval prints an invalid measurement message.

## Run the simulation

From the repository root with Icarus Verilog installed, run

```sh
iverilog -g2012 -s tb -o meter.vvp rtl/top.v sim/tb.sv
vvp meter.vvp
```

The testbench samples the UART line and checks start bits, data, stop bits, checksum and automatic re-arming across three consecutive measurements. It expects 1,000 µs for 50,000 clocks, 1 µs for 50 clocks and 0 µs for 49 clocks. A successful run ends with `PASS`.

## Board integration

1. Supply the Shrike Lite pin constraints for the clock, gates, UART and enable signals. Build the FPGA design with `top` as the entry point.
2. Make the generated `FPGA_bitstream_MCU.bin` available to the Shrike flash library in your board project. The repository contains source only. Board constraints and a prebuilt bitstream are not included.
3. Open the sketch in the Arduino IDE with the RP2040 board support and Shrike library installed. Confirm the gate spacing and UART routing for your board.
4. Open the serial monitor at 115200 baud. The sketch loads the FPGA bitstream at startup and listens for measurement packets.

## Current limits

This revision uses UART for results. There is no SPI status interface or missing-stop timeout. If a stop edge never arrives, the timer keeps running and wraps after about 85.9 seconds. New start edges are ignored during measurement and transmission. The digital simulation does not establish physical measurement accuracy.
