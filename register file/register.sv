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
  logic [7:0] mem [8];
  logic [7:0] din_q;
  logic [2:0] addr_q;
  logic       wr_q, rd_q;

  always_ff @(posedge clk) begin
    din_q  <= din;
    addr_q <= addr;
    if (!resetn) begin
      wr_q <= 1'b0;
      rd_q <= 1'b0;
      for (int i = 0; i < 8; i++) mem[i] <= 8'd0;
    end else begin
      wr_q <= wr;
      rd_q <= rd;
      if (wr_q & ~rd_q) mem[addr_q] <= din_q;   
    end
  end

  assign dout  = mem[addr_q];   
  assign error = wr_q & rd_q;
endmodule
