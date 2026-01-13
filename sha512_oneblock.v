// sha512_oneblock.v
// Computes SHA-512 for exactly ONE 1024-bit block (assumed already padded).
// digest512 = H0||H1||...||H7 (512 bits)
// Reference flow matches SHA-512 description in your report. :contentReference[oaicite:2]{index=2}

module sha512_oneblock(
  input  wire        clk,
  input  wire        rstn,
  input  wire        start,
  input  wire [1023:0] block1024,
  output reg         busy,
  output reg         done,
  output reg [511:0] digest512
);

  // Initial hash values (IV) SHA-512
  localparam [63:0] H0I = 64'h6a09e667f3bcc908;
  localparam [63:0] H1I = 64'hbb67ae8584caa73b;
  localparam [63:0] H2I = 64'h3c6ef372fe94f82b;
  localparam [63:0] H3I = 64'ha54ff53a5f1d36f1;
  localparam [63:0] H4I = 64'h510e527fade682d1;
  localparam [63:0] H5I = 64'h9b05688c2b3e6c1f;
  localparam [63:0] H6I = 64'h1f83d9abfb41bd6b;
  localparam [63:0] H7I = 64'h5be0cd19137e2179;

  // K constants (80)
  reg [63:0] K [0:79];
  initial begin
    K[ 0]=64'h428a2f98d728ae22; K[ 1]=64'h7137449123ef65cd; K[ 2]=64'hb5c0fbcfec4d3b2f; K[ 3]=64'he9b5dba58189dbbc;
    K[ 4]=64'h3956c25bf348b538; K[ 5]=64'h59f111f1b605d019; K[ 6]=64'h923f82a4af194f9b; K[ 7]=64'hab1c5ed5da6d8118;
    K[ 8]=64'hd807aa98a3030242; K[ 9]=64'h12835b0145706fbe; K[10]=64'h243185be4ee4b28c; K[11]=64'h550c7dc3d5ffb4e2;
    K[12]=64'h72be5d74f27b896f; K[13]=64'h80deb1fe3b1696b1; K[14]=64'h9bdc06a725c71235; K[15]=64'hc19bf174cf692694;
    K[16]=64'he49b69c19ef14ad2; K[17]=64'hefbe4786384f25e3; K[18]=64'h0fc19dc68b8cd5b5; K[19]=64'h240ca1cc77ac9c65;
    K[20]=64'h2de92c6f592b0275; K[21]=64'h4a7484aa6ea6e483; K[22]=64'h5cb0a9dcbd41fbd4; K[23]=64'h76f988da831153b5;
    K[24]=64'h983e5152ee66dfab; K[25]=64'ha831c66d2db43210; K[26]=64'hb00327c898fb213f; K[27]=64'hbf597fc7beef0ee4;
    K[28]=64'hc6e00bf33da88fc2; K[29]=64'hd5a79147930aa725; K[30]=64'h06ca6351e003826f; K[31]=64'h142929670a0e6e70;
    K[32]=64'h27b70a8546d22ffc; K[33]=64'h2e1b21385c26c926; K[34]=64'h4d2c6dfc5ac42aed; K[35]=64'h53380d139d95b3df;
    K[36]=64'h650a73548baf63de; K[37]=64'h766a0abb3c77b2a8; K[38]=64'h81c2c92e47edaee6; K[39]=64'h92722c851482353b;
    K[40]=64'ha2bfe8a14cf10364; K[41]=64'ha81a664bbc423001; K[42]=64'hc24b8b70d0f89791; K[43]=64'hc76c51a30654be30;
    K[44]=64'hd192e819d6ef5218; K[45]=64'hd69906245565a910; K[46]=64'hf40e35855771202a; K[47]=64'h106aa07032bbd1b8;
    K[48]=64'h19a4c116b8d2d0c8; K[49]=64'h1e376c085141ab53; K[50]=64'h2748774cdf8eeb99; K[51]=64'h34b0bcb5e19b48a8;
    K[52]=64'h391c0cb3c5c95a63; K[53]=64'h4ed8aa4ae3418acb; K[54]=64'h5b9cca4f7763e373; K[55]=64'h682e6ff3d6b2b8a3;
    K[56]=64'h748f82ee5defb2fc; K[57]=64'h78a5636f43172f60; K[58]=64'h84c87814a1f0ab72; K[59]=64'h8cc702081a6439ec;
    K[60]=64'h90befffa23631e28; K[61]=64'ha4506cebde82bde9; K[62]=64'hbef9a3f7b2c67915; K[63]=64'hc67178f2e372532b;
    K[64]=64'hca273eceea26619c; K[65]=64'hd186b8c721c0c207; K[66]=64'heada7dd6cde0eb1e; K[67]=64'hf57d4f7fee6ed178;
    K[68]=64'h06f067aa72176fba; K[69]=64'h0a637dc5a2c898a6; K[70]=64'h113f9804bef90dae; K[71]=64'h1b710b35131c471b;
    K[72]=64'h28db77f523047d84; K[73]=64'h32caab7b40c72493; K[74]=64'h3c9ebe0a15c9bebc; K[75]=64'h431d67c49c100d4c;
    K[76]=64'h4cc5d4becb3e42b6; K[77]=64'h597f299cfc657e2a; K[78]=64'h5fcb6fab3ad6faec; K[79]=64'h6c44198c4a475817;
  end

  // Message schedule W[0..79]
  reg [63:0] W [0:79];

  // Working vars
  reg [63:0] a,b,c,d,e,f,g,h;
  reg [63:0] H0,H1,H2,H3,H4,H5,H6,H7;
  reg [6:0]  t; // 0..79

  function [63:0] ROTR(input [63:0] x, input integer n);
    begin ROTR = (x >> n) | (x << (64-n)); end
  endfunction
  function [63:0] SHR(input [63:0] x, input integer n);
    begin SHR = (x >> n); end
  endfunction
  function [63:0] Ch(input [63:0] x,y,z);
    begin Ch = (x & y) ^ (~x & z); end
  endfunction
  function [63:0] Maj(input [63:0] x,y,z);
    begin Maj = (x & y) ^ (x & z) ^ (y & z); end
  endfunction
  function [63:0] SIG0(input [63:0] x);
    begin SIG0 = ROTR(x,28) ^ ROTR(x,34) ^ ROTR(x,39); end
  endfunction
  function [63:0] SIG1(input [63:0] x);
    begin SIG1 = ROTR(x,14) ^ ROTR(x,18) ^ ROTR(x,41); end
  endfunction
  function [63:0] sig0(input [63:0] x);
    begin sig0 = ROTR(x,1) ^ ROTR(x,8) ^ SHR(x,7); end
  endfunction
  function [63:0] sig1(input [63:0] x);
    begin sig1 = ROTR(x,19) ^ ROTR(x,61) ^ SHR(x,6); end
  endfunction

  integer i;

  // FSM
  localparam IDLE=0, LOAD=1, EXPAND=2, ROUND=3, FINAL=4;
  reg [2:0] state;

  reg start_d;
  always @(posedge clk) start_d <= start;

  always @(posedge clk) begin
    if (!rstn) begin
      state <= IDLE;
      busy <= 1'b0;
      done <= 1'b0;
      digest512 <= 512'd0;
      t <= 0;
    end else begin
      done <= 1'b0;

      case (state)
        IDLE: begin
          busy <= 1'b0;
          if (start && !start_d) begin
            state <= LOAD;
            busy  <= 1'b1;
          end
        end

        LOAD: begin
          // Load W[0..15] from block (big-endian 64-bit words)
          for (i=0; i<16; i=i+1) begin
            W[i] <= block1024[1023 - (i*64) -: 64];
          end

          // Init hash state
          H0<=H0I; H1<=H1I; H2<=H2I; H3<=H3I;
          H4<=H4I; H5<=H5I; H6<=H6I; H7<=H7I;

          // Init working vars
          a<=H0I; b<=H1I; c<=H2I; d<=H3I;
          e<=H4I; f<=H5I; g<=H6I; h<=H7I;

          t <= 16;
          state <= EXPAND;
        end

        EXPAND: begin
          // Expand W[16..79]
          W[t] <= sig1(W[t-2]) + W[t-7] + sig0(W[t-15]) + W[t-16];
          if (t == 79) begin
            t <= 0;
            state <= ROUND;
          end else begin
            t <= t + 1;
          end
        end

        ROUND: begin
          // One round per cycle
          // T1 = h + SIG1(e) + Ch(e,f,g) + K[t] + W[t]
          // T2 = SIG0(a) + Maj(a,b,c)
          // update a..h
          reg [63:0] T1, T2;
          T1 = h + SIG1(e) + Ch(e,f,g) + K[t] + W[t];
          T2 = SIG0(a) + Maj(a,b,c);

          h <= g;
          g <= f;
          f <= e;
          e <= d + T1;
          d <= c;
          c <= b;
          b <= a;
          a <= T1 + T2;

          if (t == 79) begin
            state <= FINAL;
          end else begin
            t <= t + 1;
          end
        end

        FINAL: begin
          // Add this block's hash to result
          H0 <= H0 + a; H1 <= H1 + b; H2 <= H2 + c; H3 <= H3 + d;
          H4 <= H4 + e; H5 <= H5 + f; H6 <= H6 + g; H7 <= H7 + h;

          digest512 <= {H0 + a, H1 + b, H2 + c, H3 + d, H4 + e, H5 + f, H6 + g, H7 + h};
          done <= 1'b1;
          busy <= 1'b0;
          state <= IDLE;
        end
      endcase
    end
  end

endmodule
