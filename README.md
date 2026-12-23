# Fractal FPGA

A Mandelbrot renderer written in SystemVerilog. There is no processor and no software: the circuit computes every pixel, stores the frame and drives a VGA monitor, zooming in a little more each frame.

![Zoom rendered by simulating the RTL](docs/zoom.gif)

*Rendered by simulating the RTL. Every pixel was checked against a reference model.*

## How it works

```
 200 MHz render clock                              |  25 MHz pixel clock
                                                   |
 zoom_ctrl -> dispatcher -> 8 engines -> merge -> async FIFO -> double buffer -> palette -> VGA
     ^                     (8 threads each)        |                 |
     +-------------- toggle synchronizer <---------+---- frame shown +
```

| File | What it does |
|------|--------------|
| `rtl/mandel_engine.sv` | 8-stage pipeline shared by 8 pixels, so it finishes one iteration every clock |
| `rtl/mandel_renderer.sv` | Hands pixels to 8 engines and merges the out-of-order results |
| `rtl/async_fifo.sv` | Dual-clock FIFO with Gray-code pointers |
| `rtl/vga_display.sv` | Double-buffered 320x240 framebuffer shown at 640x480, swapped during vertical blanking |
| `rtl/zoom_ctrl.sv` | Picks the view for each frame |
| `rtl/top_basys3.sv` | Clocks and pins for the Digilent Basys 3 |

Math is signed 25-bit fixed point (Q4.21), up to 255 iterations per pixel.

![Async FIFO waveform](docs/vivado_waveform.png)

![Six stages of the zoom](docs/fractal_showcase.png)

## Results

Vivado 2026.2, Artix-7 XC7A35T (speed grade -1), after place and route:

| | |
|---|---|
| Render clock | 200 MHz, timing met (0.213 ns setup slack) |
| Throughput | 7.95 to 7.97 iterations per clock out of 8, about 1.6 billion per second |
| Compute time per frame | 7.2 ms average, 10.2 ms worst, over 51 zoom frames |
| DSP slices | 51 of 90 |
| LUTs | 2,677 of 20,800 |
| Block RAM | 48.5 of 50 |

It has been simulated and built to a bitstream, but **not yet tested on a physical board**.

## Verification

* **FIFO:** 200,000 random items over 4 clock ratios, checked against a queue.
* **Renderer:** every pixel compared with an independent reference model, with and without 85% random output stalls.
* **Full system:** checks VGA sync timing, then captures a frame from the VGA pins and compares all 307,200 pixels.

## A bug worth knowing about

The first version produced correct pictures but ran at 0.98 iterations per clock instead of 8. The dispatcher visited each engine every 8 clocks, and each engine's ring was also 8 stages long, so it always met the same slot and the other seven stayed empty. A one-entry input buffer per engine broke the lockstep and made it about 8 times faster.

## Run it

Needs Vivado and Git Bash. Set `VIVADO_BIN` if Vivado is not in `C:\AMDDesignTools\2026.2`.

```
scripts/run_tests.sh        # all simulations, about 2 minutes
scripts/render_zoom.sh      # renders docs/zoom.gif
mkdir -p build/fpga && cd build/fpga && vivado -mode batch -source ../../scripts/build.tcl
```
