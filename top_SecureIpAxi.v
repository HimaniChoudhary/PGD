
// AXI4-Lite register map (32-bit):
// 0x000 CTRL   [0]=start_sha, [1]=uart_enable, [2]=lock_en
// 0x004 STATUS [0]=sha_busy, [1]=sha_done, [2]=locked
// 0x010..0x08C MSG[0..31]  (32 words = 1024-bit message block, pre-padded)
// 0x100..0x13C DIGEST[0..15] (16 words = 512-bit digest)
//
// When lock_en=1, UART enable is gated by a digest-derived policy.

module top_SecureIpAxi #(
  parameter integer C_S_AXI_ADDR_WIDTH = 12,
  parameter integer C_S_AXI_DATA_WIDTH = 32,
  parameter integer UART_CLKS_PER_BIT  = 868  // example for 100MHz/115200
)(
  input  wire                         aclk,
  input  wire                         aresetn,

  // AXI4-Lite slave interface
  input  wire [C_S_AXI_ADDR_WIDTH-1:0] s_axi_awaddr,
  input  wire                         s_axi_awvalid,
  output wire                         s_axi_awready,
  input  wire [C_S_AXI_DATA_WIDTH-1:0] s_axi_wdata,
  input  wire [C_S_AXI_DATA_WIDTH/8-1:0] s_axi_wstrb,
  input  wire                         s_axi_wvalid,
  output wire                         s_axi_wready,
  output wire [1:0]                   s_axi_bresp,
  output wire                         s_axi_bvalid,
  input  wire                         s_axi_bready,

  input  wire [C_S_AXI_ADDR_WIDTH-1:0] s_axi_araddr,
  input  wire                         s_axi_arvalid,
  output wire                         s_axi_arready,
  output wire [C_S_AXI_DATA_WIDTH-1:0] s_axi_rdata,
  output wire [1:0]                   s_axi_rresp,
  output wire                         s_axi_rvalid,
  input  wire                         s_axi_rready,

  // UART pins
  input  wire                         uart_rxd,
  output wire                         uart_txd
);

  // -------------------------
  // Registers
  // -------------------------
  reg [31:0] ctrl;
  reg [31:0] status;

  reg [31:0] msg_words [0:31];
  wire [1023:0] msg_block = {
    msg_words[0],  msg_words[1],  msg_words[2],  msg_words[3],
    msg_words[4],  msg_words[5],  msg_words[6],  msg_words[7],
    msg_words[8],  msg_words[9],  msg_words[10], msg_words[11],
    msg_words[12], msg_words[13], msg_words[14], msg_words[15],
    msg_words[16], msg_words[17], msg_words[18], msg_words[19],
    msg_words[20], msg_words[21], msg_words[22], msg_words[23],
    msg_words[24], msg_words[25], msg_words[26], msg_words[27],
    msg_words[28], msg_words[29], msg_words[30], msg_words[31]
  };

  wire sha_start = ctrl[0];
  wire uart_en_sw = ctrl[1];
  wire lock_en = ctrl[2];

  // -------------------------
  // SHA-512 core
  // -------------------------
  wire        sha_busy, sha_done;
  wire [511:0] sha_digest;

  sha512_oneblock u_sha (
    .clk(aclk),
    .rstn(aresetn),
    .start(sha_start),
    .block1024(msg_block),
    .busy(sha_busy),
    .done(sha_done),
    .digest512(sha_digest)
  );

  // status bits
  always @(posedge aclk) begin
    if (!aresetn) begin
      status <= 32'd0;
    end else begin
      status[0] <= sha_busy;
      status[1] <= sha_done;
      // status[2] "locked" from policy below
    end
  end

  // -------------------------
  // Digest-derived "lock policy" (practical signature enforcement)
  // Example: require digest[511:504] == 8'hA5 to enable UART.
  // Replace with your own buyer/vendor signature rule.
  // -------------------------
  wire digest_ok = (sha_digest[511:504] == 8'hA5);
  wire locked    = lock_en & ~digest_ok;

  always @(posedge aclk) begin
    if (!aresetn) status[2] <= 1'b0;
    else          status[2] <= locked;
  end

  wire uart_enable = uart_en_sw & ~locked;

  // -------------------------
  // UART instance
  // -------------------------
  wire [7:0] rx_data;
  wire       rx_valid;
  reg  [7:0] tx_data;
  reg        tx_valid;
  wire       tx_busy;

  uart_simple #(
    .CLKS_PER_BIT(UART_CLKS_PER_BIT)
  ) u_uart (
    .clk(aclk),
    .rstn(aresetn),
    .enable(uart_enable),
    .rxd(uart_rxd),
    .txd(uart_txd),
    .rx_data(rx_data),
    .rx_valid(rx_valid),
    .tx_data(tx_data),
    .tx_valid(tx_valid),
    .tx_busy(tx_busy)
  );

  // Simple echo when enabled
  always @(posedge aclk) begin
    if (!aresetn) begin
      tx_data  <= 8'd0;
      tx_valid <= 1'b0;
    end else begin
      tx_valid <= 1'b0;
      if (uart_enable && rx_valid && !tx_busy) begin
        tx_data  <= rx_data;
        tx_valid <= 1'b1;
      end
    end
  end

  // -------------------------
  // AXI4-Lite slave (minimal, single-beat)
  // -------------------------
  axi4lite_slave_min #(
    .ADDR_WIDTH(C_S_AXI_ADDR_WIDTH),
    .DATA_WIDTH(C_S_AXI_DATA_WIDTH)
  ) u_axi (
    .clk(aclk),
    .rstn(aresetn),

    .awaddr(s_axi_awaddr),
    .awvalid(s_axi_awvalid),
    .awready(s_axi_awready),
    .wdata(s_axi_wdata),
    .wstrb(s_axi_wstrb),
    .wvalid(s_axi_wvalid),
    .wready(s_axi_wready),
    .bresp(s_axi_bresp),
    .bvalid(s_axi_bvalid),
    .bready(s_axi_bready),

    .araddr(s_axi_araddr),
    .arvalid(s_axi_arvalid),
    .arready(s_axi_arready),
    .rdata(s_axi_rdata),
    .rresp(s_axi_rresp),
    .rvalid(s_axi_rvalid),
    .rready(s_axi_rready),

    // register access callbacks
    .reg_wr_en(reg_wr_en),
    .reg_wr_addr(reg_wr_addr),
    .reg_wr_data(reg_wr_data),
    .reg_wr_strb(reg_wr_strb),

    .reg_rd_en(reg_rd_en),
    .reg_rd_addr(reg_rd_addr),
    .reg_rd_data(reg_rd_data)
  );

  wire        reg_wr_en;
  wire [11:0] reg_wr_addr;
  wire [31:0] reg_wr_data;
  wire [3:0]  reg_wr_strb;

  wire        reg_rd_en;
  wire [11:0] reg_rd_addr;
  reg  [31:0] reg_rd_data;

  integer i;

  // Writes
  always @(posedge aclk) begin
    if (!aresetn) begin
      ctrl <= 32'd0;
      for (i=0; i<32; i=i+1) msg_words[i] <= 32'd0;
    end else if (reg_wr_en) begin
      case (reg_wr_addr)
        12'h000: ctrl <= reg_wr_data; // CTRL
        default: begin
          // MSG window 0x010..0x08C (32 words)
          if (reg_wr_addr >= 12'h010 && reg_wr_addr <= 12'h08C) begin
            msg_words[(reg_wr_addr - 12'h010) >> 2] <= reg_wr_data;
          end
        end
      endcase
    end
  end

  // Reads
  always @(*) begin
    reg_rd_data = 32'd0;
    case (reg_rd_addr)
      12'h000: reg_rd_data = ctrl;
      12'h004: reg_rd_data = status;
      default: begin
        if (reg_rd_addr >= 12'h010 && reg_rd_addr <= 12'h08C) begin
          reg_rd_data = msg_words[(reg_rd_addr - 12'h010) >> 2];
        end else if (reg_rd_addr >= 12'h100 && reg_rd_addr <= 12'h13C) begin
          // DIGEST window (16 words)
          reg_rd_data = sha_digest[511 - (((reg_rd_addr-12'h100)>>2)*32) -: 32];
        end
      end
    endcase
  end

endmodule
