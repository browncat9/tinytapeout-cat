// DIGITAL DNA | a 16-step helix synthesizer
// 0-4 mutate notes, 5 doubles twists, 6 doubles tempo, 7 pauses. 
//hardwareinterface

`default_nettype none
module tt_um_browncat9_digitaldna(
  input wire [7:0] ui_in, output wire [7:0] uo_out,
  input wire [7:0] uio_in, output wire [7:0] uio_out,
  output wire [7:0] uio_oe, input wire ena, clk, rst_n
);
  wire [9:0] x, y;
  wire hs, vs, active;
  hvsync_generator sync_gen(
    .clk(clk), .reset(~rst_n), .hsync(hs), .vsync(vs),
    .display_on(active), .hpos(x), .vpos(y)
  );
  wire _unused = &{1'b0, ena, uio_in}; 

  // Change the score during vertical blanking. 
  //timecontroller
  reg [7:0] t, keys;
  always @(posedge clk) begin
    if (!rst_n) begin t <= 0; keys <= 0; end
    else if (x == 0 && y == 480) begin
      keys <= ui_in;
      if (!ui_in[7]) t <= t + (keys[6] ? 8'd2 : 8'd1);
    end
  end

  // The same three bits determine a note's pitch, height and colour. 
  //"genetic sequence generation"
  function [2:0] gene;
    input [3:0] n;
    input [4:0] k;
    begin
      gene = {n[1]^n[3], n[0]^n[2], n[1]^n[2]^n[3]}
           ^ k[2:0] ^ {k[3]&n[0], k[4]&n[1], k[3]&n[2]};
    end
  endfunction
  wire [3:0] col = x[8:5] - 4'd2;
  wire [2:0] pitch = gene(col, keys[4:0]);
  wire lane = x >= 64 && x < 576;
  wire hit = lane && col == t[7:4];

  // Pentatonic scale. Advance a phase accumulator once per scanline. 
  //audio synthesizer
  reg [6:0] inc;
  always @* begin
    case (gene(t[7:4], keys[4:0]))
      0: inc = 29;  // A3
      1: inc = 34;  // C4
      2: inc = 38;  // D4
      3: inc = 43;  // E4
      4: inc = 51;  // G4
      5: inc = 58;  // A4
      6: inc = 68;  // C5
      default: inc = 77; // D5
    endcase
  end
  reg [11:0] osc;
  always @(posedge clk) begin
    if (!rst_n) osc <= 0;
    else if (x == 0) osc <= osc + {5'b0, inc};
  end
  wire [7:0] decay = 8'd128 >> t[3:2];
  wire sound = !keys[7] && osc[11] && x < {2'b0, decay};
  assign uio_out = {sound, 7'b0};
  assign uio_oe = 8'h80;

  // Fold the phase into a quarter wave and approximate a sine with shifts.
  wire [8:0] phase = (keys[5] ? {x[7:0],1'b0} : x[8:0]) + {t,1'b0};
  wire [6:0] q = phase[7] ? ~phase[6:0] : phase[6:0];
  wire [7:0] radius = q < 48 ? {1'b0,q} + {2'b0,q[6:1]} :
                      q < 80 ? {1'b0,q} + 8'd24 :
                      q < 112 ? {2'b0,q[6:1]} + 8'd64 :
                                {3'b0,q[6:2]} + 8'd92;
  wire [8:0] dy = y[8:0] - 9'd240;
  wire [7:0] d = dy[8] ? ~dy[7:0] : dy[7:0];
  wire [7:0] gap = d > radius ? d - radius : radius - d;
  wire [3:0] dx = x[4] ? x[3:0] : ~x[3:0];
  wire front = dy[8] ^ phase[7];
  wire pink = dy[8] ^ phase[8];
  wire [5:0] dye = pink ? 6'b110110 : 6'b001111;
  wire [5:0] ink = {pitch[2:1], ~pitch[2:1], 1'b1, pitch[0]};
  wire [2:0] row = ~y[5:3];
  wire score = lane && y[9:6] == 6 && row == pitch && y[2:0] < 5;
  wire star = (x[5:1] == (y[8:4] ^ x[9:5])) &&
              (y[5:1] == {x[7:5],y[7:6]});

  // Draw from foreground to background. RGB has two bits per channel.
  reg [5:0] rgb;
  always @* begin
    rgb = 0;
    if (active) begin
      if (score && dx < 11) rgb = hit ? 6'h3f : ink;
      else if (hit && dx < 5 && d < 7) rgb = 6'h3f;
      else if (gap < (front ? 5 : 3)) rgb = hit ? 6'h3f : dye;
      else if (gap < (front ? 10 : 6)) rgb = pink ? 6'h21 : 6'h06;
      else if (lane && dx < 3 && d < radius && d > 2)
        rgb = hit ? 6'h3f : (dy[8] ? ink : {ink[3:2],ink[5:4],ink[1:0]});
      else if (hit && dx < 9 && d < 144) rgb = 6'h01;
      else if (star) rgb = 6'h16;
    end
  end
  assign uo_out = {hs,rgb[0],rgb[2],rgb[4],vs,rgb[1],rgb[3],rgb[5]};
endmodule
`default_nettype wire
