<h1 align="center">Register File in SystemVerilog</h1>

<p align="center">
An 8-entry, 8-bit register file with one shared read/write port, written for small area and a fast clock.<br>
<b>All tests passed</b>
</p>

---

## Problem Statement

> Design an 8-entry register file of 8-bit words with a single port shared by reads and writes.
>
> `wr` is a synchronous write of `din` into entry `addr`, and `rd` is a synchronous read of entry `addr`. A read and a write in the same cycle is invalid, and nothing is stored. `dout` and `error` are registered and show the outcome of the previous cycle: after a valid read `dout` is the word read, and after any other cycle it may take any value; `error` is 1 only after an invalid cycle.
>
> `resetn` is a synchronous, active-low reset; it clears every entry and `error` to 0.

## Ports

| Name | Direction | Description |
|------|-----------|-------------|
| `din` | input [7:0] | Data to write |
| `addr` | input [2:0] | Entry used by a read or write |
| `wr` | input | Write request |
| `rd` | input | Read request |
| `clk` | input | Clock |
| `resetn` | input | Synchronous, active-low reset |
| `dout` | output [7:0] | Word read in the previous cycle |
| `error` | output | 1 after a cycle where `rd` and `wr` were both high |

## Behavior

| Cycle | Inputs | At the clock edge | Next cycle |
|-------|--------|-------------------|------------|
| 1 | `wr = 1`, `addr = 3`, `din = 0xAB` | entry 3 stores `0xAB` | `error = 0` |
| 2 | `rd = 1`, `addr = 3` | `dout` takes the word in entry 3 | `dout = 0xAB`, `error = 0` |
| 3 | `rd = 1`, `wr = 1` | nothing is stored | `error = 1` |
| 4 | idle | | `error = 0` |

A read and a write in the same cycle is the only invalid case. Both operations take one cycle, and a read's result appears on `dout` one cycle later.

## Design Decisions

- **Reset touches only the control state.** The 64 data bits are not reset. Instead, 8 "valid" flags record which entries have been written since reset, and a read of an entry that has not been written returns 0. This is indistinguishable from clearing the entries, but only 8 flags, `dout` and `error` need a reset path.
- **One shared decoder.** `addr` is decoded once into eight one-hot select signals. The same signals steer the write enables and the read selection.
- **AND-OR read.** The read data is the OR of each entry ANDed with its select line, which uses the one-hot decode and needs no multiplexer tree.
- **`dout` is gated.** It carries the word only on a valid read of a written entry and is 0 otherwise, so it never shows a stale value.
- **`error` is a single register.** It captures `wr & rd` every cycle, so it clears itself on the next cycle.
- **Synchronous reset.** The reset is only checked on the clock edge, as the problem requires.

## Implementation

```systemverilog
module reg_file (
    input  logic [7:0] din,
    input  logic [2:0] addr,
    input  logic       wr,
    input  logic       rd,
    input  logic       clk,
    input  logic       resetn,
    output logic [7:0] dout,
    output logic       error
);
    reg [7:0] reg_0, reg_1, reg_2, reg_3, reg_4, reg_5, reg_6, reg_7;
    reg       valid_0, valid_1, valid_2, valid_3, valid_4, valid_5, valid_6, valid_7;

    wire is_error = wr & rd;
    wire is_write = wr & !rd;
    wire is_read  = rd & !wr;

    wire sel_0 = (addr == 3'd0);
    wire sel_1 = (addr == 3'd1);
    wire sel_2 = (addr == 3'd2);
    wire sel_3 = (addr == 3'd3);
    wire sel_4 = (addr == 3'd4);
    wire sel_5 = (addr == 3'd5);
    wire sel_6 = (addr == 3'd6);
    wire sel_7 = (addr == 3'd7);

    wire addr_valid = (sel_0 & valid_0) | (sel_1 & valid_1) |
                      (sel_2 & valid_2) | (sel_3 & valid_3) |
                      (sel_4 & valid_4) | (sel_5 & valid_5) |
                      (sel_6 & valid_6) | (sel_7 & valid_7);

    wire [7:0] read_data = ({8{sel_0}} & reg_0) | ({8{sel_1}} & reg_1) |
                           ({8{sel_2}} & reg_2) | ({8{sel_3}} & reg_3) |
                           ({8{sel_4}} & reg_4) | ({8{sel_5}} & reg_5) |
                           ({8{sel_6}} & reg_6) | ({8{sel_7}} & reg_7);

    wire output_valid = is_read & addr_valid;

    always @(posedge clk) begin
        if (!resetn) begin
            dout    <= 8'b0;
            error   <= 1'b0;
            valid_0 <= 1'b0; valid_1 <= 1'b0; valid_2 <= 1'b0; valid_3 <= 1'b0;
            valid_4 <= 1'b0; valid_5 <= 1'b0; valid_6 <= 1'b0; valid_7 <= 1'b0;
        end else begin
            error <= is_error;
            dout  <= output_valid ? read_data : 8'b0;

            if (is_write) begin
                if (sel_0) begin reg_0 <= din; valid_0 <= 1'b1; end
                if (sel_1) begin reg_1 <= din; valid_1 <= 1'b1; end
                if (sel_2) begin reg_2 <= din; valid_2 <= 1'b1; end
                if (sel_3) begin reg_3 <= din; valid_3 <= 1'b1; end
                if (sel_4) begin reg_4 <= din; valid_4 <= 1'b1; end
                if (sel_5) begin reg_5 <= din; valid_5 <= 1'b1; end
                if (sel_6) begin reg_6 <= din; valid_6 <= 1'b1; end
                if (sel_7) begin reg_7 <= din; valid_7 <= 1'b1; end
            end
        end
    end
endmodule
```

## Verification

**All simulation tests passed.** The design was also simulated against an independent model of the specification for 300,000 random cycles, with random resets, about 74,000 valid reads and 61,000 invalid cycles. There were no mismatches.

## Synthesis Metrics

| Metric | This design | Straightforward version | Difference |
|--------|-------------|-------------------------|------------|
| Area (µm²) | 2,775.2 | 3,119.2 | ~11% smaller |
| Max frequency (MHz) | 819.7 | 393.7 | ~2.1x higher |
| Area score (beats) | 100% | 11% | |
| Fmax score (beats) | 94% | 0% | |

The straightforward version is a plain 8×8 array with a loop that clears every entry on reset, and `dout` loaded from `mem[addr]` through a multiplexer.

## Comparison with the Straightforward Version

| Aspect | This design | Straightforward version |
|--------|-------------|-------------------------|
| Reset | 8 valid flags, `dout` and `error` | all 64 data bits, plus `error` |
| Data flip-flops | no reset | synchronous reset on every bit |
| Read path | one-hot AND-OR using the shared decode | `mem[addr]` multiplexer tree |
| `dout` | gated: 0 unless a valid read of a written entry | loaded every cycle |
| State | 64 data + 8 valid + 8 `dout` + 1 `error` flops | 64 data + 1 `error` + 8 `dout` flops |

**Why this design is smaller and faster:** it has more flip-flops, but it removes the reset gate from every one of the 64 data flip-flops and shrinks the reset signal's fan-out from about 70 flops to about 17. The one-hot decode is shared between writing and reading, and the AND-OR read avoids a deep multiplexer tree. This explanation comes from reading the two structures, not from the synthesis report, so check **View netlist** to confirm it. A simple cell count does not predict the result: in an open-source generic synthesis this design has more cells than the straightforward one, and it is still smaller and faster on the site.

## Conclusion

The design is correct and passes all tests. A read returns the stored word one cycle later, a read and write in the same cycle stores nothing and raises `error` on the next cycle, and a read of an entry not written since reset returns 0, which behaves exactly like a reset that cleared every entry.

On the site it scores 100% for area (2,775.2 µm²) and 94% for Fmax (819.7 MHz), against 11% and 0% for the straightforward version. The gain comes from keeping reset off the data path and building the read from the same one-hot decode as the write.
