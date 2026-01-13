// axi4lite_slave_min.v
module axi4lite_slave_min #(
  parameter integer ADDR_WIDTH = 12,
  parameter integer DATA_WIDTH = 32
)(
  input  wire                   clk,
  input  wire                   rstn,

  input  wire [ADDR_WIDTH-1:0]   awaddr,
  input  wire                   awvalid,
  output reg                    awready,

  input  wire [DATA_WIDTH-1:0]   wdata,
  input  wire [DATA_WIDTH/8-1:0] wstrb,
  input  wire                   wvalid,
  output reg                    wready,

  output reg  [1:0]             bresp,
  output reg                    bvalid,
  input  wire                   bready,

  input  wire [ADDR_WIDTH-1:0]   araddr,
  input  wire                   arvalid,
  output reg                    arready,

  output reg  [DATA_WIDTH-1:0]   rdata,
  output reg  [1:0]             rresp,
  output reg                    rvalid,
  input  wire                   rready,

  output reg                    reg_wr_en,
  output reg  [ADDR_WIDTH-1:0]  reg_wr_addr,
  output reg  [DATA_WIDTH-1:0]  reg_wr_data,
  output reg  [DATA_WIDTH/8-1:0] reg_wr_strb,

  output reg                    reg_rd_en,
  output reg  [ADDR_WIDTH-1:0]  reg_rd_addr,
  input  wire [DATA_WIDTH-1:0]  reg_rd_data
);

  reg aw_hs, w_hs, ar_hs;

  always @(posedge clk) begin
    if (!rstn) begin
      awready <= 1'b0; wready <= 1'b0; bvalid <= 1'b0; bresp <= 2'b00;
      arready <= 1'b0; rvalid <= 1'b0; rresp <= 2'b00; rdata <= {DATA_WIDTH{1'b0}};
      reg_wr_en <= 1'b0; reg_rd_en <= 1'b0;
    end else begin
      reg_wr_en <= 1'b0;
      reg_rd_en <= 1'b0;

      // WRITE address/data handshake
      awready <= ~bvalid;  // accept when not responding
      wready  <= ~bvalid;

      aw_hs <= awvalid & awready;
      w_hs  <= wvalid  & wready;

      if (aw_hs) reg_wr_addr <= awaddr;
      if (w_hs) begin
        reg_wr_data <= wdata;
        reg_wr_strb <= wstrb;
      end

      if (aw_hs & w_hs) begin
        reg_wr_en <= 1'b1;
        bvalid <= 1'b1;
        bresp  <= 2'b00; // OKAY
      end

      if (bvalid & bready) begin
        bvalid <= 1'b0;
      end

      // READ handshake
      arready <= ~rvalid;
      ar_hs <= arvalid & arready;

      if (ar_hs) begin
        reg_rd_en   <= 1'b1;
        reg_rd_addr <= araddr;
        rdata       <= reg_rd_data;
        rvalid      <= 1'b1;
        rresp       <= 2'b00;
      end

      if (rvalid & rready) begin
        rvalid <= 1'b0;
      end
    end
  end

endmodule
