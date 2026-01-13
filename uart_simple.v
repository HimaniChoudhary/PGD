// uart_simple.v
module uart_simple #(
  parameter integer CLKS_PER_BIT = 868
)(
  input  wire       clk,
  input  wire       rstn,
  input  wire       enable,

  input  wire       rxd,
  output wire       txd,

  output reg [7:0]  rx_data,
  output reg        rx_valid,

  input  wire [7:0] tx_data,
  input  wire       tx_valid,
  output reg        tx_busy
);

  // ---------------- RX ----------------
  localparam RX_IDLE=0, RX_START=1, RX_DATA=2, RX_STOP=3;
  reg [1:0] rx_state;
  reg [$clog2(CLKS_PER_BIT)-1:0] rx_clk_cnt;
  reg [2:0] rx_bit_idx;
  reg [7:0] rx_shift;

  always @(posedge clk) begin
    if (!rstn) begin
      rx_state <= RX_IDLE; rx_clk_cnt <= 0; rx_bit_idx <= 0;
      rx_shift <= 0; rx_data <= 0; rx_valid <= 0;
    end else begin
      rx_valid <= 1'b0;

      if (!enable) begin
        rx_state <= RX_IDLE;
        rx_clk_cnt <= 0;
        rx_bit_idx <= 0;
      end else begin
        case (rx_state)
          RX_IDLE: begin
            if (rxd == 1'b0) begin
              rx_state <= RX_START;
              rx_clk_cnt <= 0;
            end
          end
          RX_START: begin
            if (rx_clk_cnt == (CLKS_PER_BIT/2)) begin
              if (rxd == 1'b0) begin
                rx_state <= RX_DATA;
                rx_clk_cnt <= 0;
                rx_bit_idx <= 0;
              end else begin
                rx_state <= RX_IDLE;
              end
            end else rx_clk_cnt <= rx_clk_cnt + 1;
          end
          RX_DATA: begin
            if (rx_clk_cnt == CLKS_PER_BIT-1) begin
              rx_clk_cnt <= 0;
              rx_shift[rx_bit_idx] <= rxd;
              if (rx_bit_idx == 3'd7) rx_state <= RX_STOP;
              else rx_bit_idx <= rx_bit_idx + 1;
            end else rx_clk_cnt <= rx_clk_cnt + 1;
          end
          RX_STOP: begin
            if (rx_clk_cnt == CLKS_PER_BIT-1) begin
              rx_state <= RX_IDLE;
              rx_clk_cnt <= 0;
              rx_data <= rx_shift;
              rx_valid <= 1'b1;
            end else rx_clk_cnt <= rx_clk_cnt + 1;
          end
        endcase
      end
    end
  end

  // ---------------- TX ----------------
  localparam TX_IDLE=0, TX_START=1, TX_DATA=2, TX_STOP=3;
  reg [1:0] tx_state;
  reg [$clog2(CLKS_PER_BIT)-1:0] tx_clk_cnt;
  reg [2:0] tx_bit_idx;
  reg [7:0] tx_shift;
  reg       tx_line;

  assign txd = tx_line;

  always @(posedge clk) begin
    if (!rstn) begin
      tx_state <= TX_IDLE; tx_clk_cnt <= 0; tx_bit_idx <= 0;
      tx_shift <= 0; tx_line <= 1'b1; tx_busy <= 1'b0;
    end else begin
      if (!enable) begin
        tx_state <= TX_IDLE;
        tx_line <= 1'b1;
        tx_busy <= 1'b0;
      end else begin
        case (tx_state)
          TX_IDLE: begin
            tx_busy <= 1'b0;
            tx_line <= 1'b1;
            if (tx_valid) begin
              tx_shift <= tx_data;
              tx_state <= TX_START;
              tx_clk_cnt <= 0;
              tx_busy <= 1'b1;
            end
          end
          TX_START: begin
            tx_line <= 1'b0;
            if (tx_clk_cnt == CLKS_PER_BIT-1) begin
              tx_clk_cnt <= 0;
              tx_state <= TX_DATA;
              tx_bit_idx <= 0;
            end else tx_clk_cnt <= tx_clk_cnt + 1;
          end
          TX_DATA: begin
            tx_line <= tx_shift[tx_bit_idx];
            if (tx_clk_cnt == CLKS_PER_BIT-1) begin
              tx_clk_cnt <= 0;
              if (tx_bit_idx == 3'd7) tx_state <= TX_STOP;
              else tx_bit_idx <= tx_bit_idx + 1;
            end else tx_clk_cnt <= tx_clk_cnt + 1;
          end
          TX_STOP: begin
            tx_line <= 1'b1;
            if (tx_clk_cnt == CLKS_PER_BIT-1) begin
              tx_clk_cnt <= 0;
              tx_state <= TX_IDLE;
            end else tx_clk_cnt <= tx_clk_cnt + 1;
          end
        endcase
      end
    end
  end

endmodule
