<h1 align="center">Serial-to-Parallel Converter in SystemVerilog</h1>

<p align="center">
A lean serial-to-parallel converter that accepts bytes back to back and pulses <code>dout_valid</code> for one cycle per byte.<br>
<b>All tests passed</b>
</p>

---

## Problem Statement

> Design a serial-to-parallel converter. Each cycle `din_valid` is high, one bit is accepted from `din_serial`, and every 8 accepted bits form a byte, with the first received bit in the most significant position and the last in the least significant. Two cycles after the cycle in which a byte's 8th bit is accepted, the byte appears on `dout_parallel` and `dout_valid` is high for exactly that one cycle. Bytes may arrive back to back: the next valid bit after a byte's 8th starts the next byte. While `dout_valid` is low, `dout_parallel` may take any value.
>
> If `din_valid` deasserts at any point, the bit counter clears and accumulation restarts with the next valid bit. `rst_n` is an asynchronous active-low reset that clears `dout_valid` and all internal state.

## Ports

| Name | Direction | Description |
|------|-----------|-------------|
| `clk` | input | Clock |
| `rst_n` | input | Asynchronous, active-low reset |
| `din_serial` | input | Serial data bit |
| `din_valid` | input | The bit on `din_serial` counts only while this is high |
| `dout_parallel` | output [7:0] | The assembled byte (meaningful only while `dout_valid` is high) |
| `dout_valid` | output | One-cycle pulse when `dout_parallel` holds a new byte |

## Overview

Bits are shifted into an 8-bit register from the bottom, so earlier bits are pushed upward. After 8 valid shifts, the first bit sits in the most significant position and the last in the least significant, which gives the required bit order with no extra work.

```
bits in : 1 0 1 1 0 0 1 0   (first to last)
result  : 1 0 1 1 0 0 1 0 = 0xB2
```

A 3-bit counter tracks how many valid bits have been taken, and a one-bit flag marks the moment a byte completes.

## Design Decisions

- **The shift register shifts every cycle.** A junk bit shifted in on a cycle where `din_valid` is low is pushed out again, because the counter restarts after every gap. The 8 bits of a byte are always 8 consecutive valid cycles, so the result is correct, and the register needs no enable.
- **3-bit counter that wraps on its own.** It counts valid bits 0 to 7 and returns to 0 after the 8th, so the next valid bit starts the next byte with no idle cycle. It clears whenever `din_valid` is low.
- **A `full` flag delays the output.** It is set on the edge that accepts the 8th bit. On the next edge it drives `dout_valid`, which gives the required two-cycle latency, and it clears itself so the pulse is exactly one cycle wide.
- **`dout_parallel` copies the shift register on every cycle.** The spec lets it take any value while `dout_valid` is low, so it needs no enable. It holds the complete byte in the one cycle `dout_valid` is high.
- **Reset covers only the control state.** The counter, `full` and `dout_valid` are cleared asynchronously. The shift register and `dout_parallel` are not reset, because their contents never matter: 8 fresh bits overwrite the shift register before any byte is output.

## Implementation

```systemverilog
module serial2parallel (
    input  logic       clk,
    input  logic       rst_n,
    input  logic       din_serial,
    input  logic       din_valid,
    output logic [7:0] dout_parallel,
    output logic       dout_valid
);
  logic [2:0] count;
  logic [7:0] shift;
  logic       full;   // 8th bit accepted on the previous edge

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      count      <= 0;
      full       <= 0;
      dout_valid <= 0;
    end else begin
      dout_valid <= full;
      full       <= din_valid && count == 7;
      count      <= (din_valid && count != 7) ? count + 1'b1 : 3'd0;
    end
  end

  always_ff @(posedge clk) begin
    shift         <= {shift[6:0], din_serial};   // junk bits on invalid cycles are shifted out
    dout_parallel <= shift;
  end
endmodule
```

## Behavior

One byte with `din_valid` high for 8 consecutive cycles (`1, 0, 1, 1, 0, 0, 1, 0`):

| Clock edge | What happens | `dout_valid` after | `dout_parallel` after |
|------------|--------------|--------------------|-----------------------|
| 1 to 7 | bits 1 to 7 shifted in, counter counts up | 0 | not meaningful |
| 8 | 8th bit shifted in, `full` set, counter back to 0 | 0 | not meaningful |
| 9 | `full` drives the outputs | **1** | **`B2`** |
| 10 | `full` is already clear | 0 | not meaningful |

If `din_valid` stays high, the bit accepted on edge 9 is already bit 1 of the next byte, so bytes follow each other every 8 cycles with no gap.

## Verification

**All simulation tests passed**, including all-zeros and all-ones bytes, the known byte `0xA5`, `din_valid` dropping mid-byte, reset mid-byte, and two consecutive bytes (`0xC3` then `0x3C`) with no gap.

The design was also simulated against the reference for 300,000 random cycles, with `din_valid` mostly high and random asynchronous resets. `dout_valid` matched on every cycle, and `dout_parallel` matched on all 25,000+ byte pulses.

## Synthesis Metrics vs Reference

| Metric | This design | Reference | Difference |
|--------|-------------|-----------|------------|
| Area (µm²) | 376.6 | 747.0 | ~50% smaller |
| Max frequency (MHz) | 1,470.6 | 1,234.6 | ~19% higher |
| Area score (beats) | 98% | 45% | |
| Fmax score (beats) | 77% | 64% | |

## Comparison with the Reference

| Aspect | This design | Reference |
|--------|-------------|-----------|
| Counter | 3 bits, wraps on its own | 3 bits, wraps on its own |
| Completion flag | `full`, set on the 8th valid bit | `full`, set on the 8th valid bit |
| Shift register | Shifts every cycle, no reset | Shifts only when `din_valid`, with reset |
| `dout_parallel` | Copies the shift register every cycle, no reset | Loads only when `full`, with reset |
| Output timing | Two cycles after the 8th bit's cycle | Two cycles after the 8th bit's cycle |

The control logic is the same, and both give identical `dout_valid` timing and byte values. The difference is the data path: the reference gives its 16 data flip-flops a reset and an enable, and this design gives them neither.

**Why the area is half:** removing the asynchronous reset and the enable multiplexers from 16 of the 21 flip-flops makes each of them a plain flip-flop. The spec allows this, because `dout_parallel` is only meaningful while `dout_valid` is high. This explanation comes from reading the two structures, not from the synthesis report, so check **View netlist** to confirm it.

## Conclusion

The design is correct and passes all tests, including back-to-back bytes with no idle cycle. It matches the reference cycle for cycle on `dout_valid` and on every output byte.

Against the reference it is about half the area (376.6 vs 747.0 µm²) and faster (1,470.6 vs 1,234.6 MHz), with scores of 98% and 77% against 45% and 64%. The savings come from using the spec's freedom: the data path needs no reset and no enables, because only the control state decides when the output is valid.
