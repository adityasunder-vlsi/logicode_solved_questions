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
  logic       full;   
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
    shift         <= {shift[6:0], din_serial};   
    dout_parallel <= shift;
  end
endmodule
