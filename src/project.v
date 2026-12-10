// 0-4 mutate notes, 5 doubles twists, 6 doubles tempo, 7 pauses.
// Pipeline latency: two pixel clocks, including the output register.
// Video and audio advance together. One new pixel enters on every clock.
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

  // Only the first synchronizer stage sees the asynchronous switch pins.
  (* async_reg = "true" *) reg [7:0] ui_meta, ui_sync;
  always @(posedge clk) begin
    if (!rst_n) begin
      ui_meta <= 8'd0;
      ui_sync <= 8'd0;
    end else begin
      ui_meta <= ui_in;
      ui_sync <= ui_meta;
    end
  end

  // Snapshot the synchronized switches once per frame during blanking.
  // Keep the original tempo convention: use the previous frame's speed.
  reg [7:0] t, keys;
  always @(posedge clk) begin
    if (!rst_n) begin t <= 0; keys <= 0; end
    else if (x == 0 && y == 480) begin
      keys <= ui_sync;
      if (!ui_sync[7]) t <= t + (keys[6] ? 8'd2 : 8'd1);
    end
  end

  // The same three bits determine a note's pitch, height and colour.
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
  assign uio_oe = 8'h80;

  // Stage 1: compute the helix geometry and the pixel's drawing flags.
  // Fold the phase into a quarter wave and approximate a sine with shifts.
  wire [8:0] phase = (keys[5] ? {x[7:0],1'b0} : x[8:0]) + {t,1'b0};
  wire [6:0] q = phase[7] ? ~phase[6:0] : phase[6:0];
  wire [7:0] radius = q < 48 ? {1'b0,q} + {2'b0,q[6:1]} :
                      q < 80 ? {1'b0,q} + 8'd24 :
                      q < 112 ? {2'b0,q[6:1]} + 8'd64 :
                                {3'b0,q[6:2]} + 8'd92;
  wire [8:0] dy = y[8:0] - 9'd240;
  wire [7:0] d = dy[8] ? ~dy[7:0] : dy[7:0];
  wire [3:0] dx = x[4] ? x[3:0] : ~x[3:0];
  wire front = dy[8] ^ phase[7];
  wire pink = dy[8] ^ phase[8];
  wire [2:0] row = ~y[5:3];
  wire score = lane && y[9:6] == 6 && row == pitch && y[2:0] < 5;
  wire star = (x[5:1] == (y[8:4] ^ x[9:5])) &&
              (y[5:1] == {x[7:5],y[7:6]});

  // All stage 1 values belong to the same pixel. Only the timing and
  // sound flags need reset. active1 masks the data while the pipe fills.
  reg [7:0] radius1, d1;
  reg [2:0] pitch1;
  reg front1, pink1, upper1, hit1, mark1, dot1, rung1, beam1, star1;
  reg hs1, vs1, active1, sound1;
  always @(posedge clk) begin
    radius1 <= radius;
    d1 <= d;
    pitch1 <= pitch;
    front1 <= front;
    pink1 <= pink;
    upper1 <= dy[8];
    hit1 <= hit;
    mark1 <= score && dx < 11;
    dot1 <= hit && dx < 5 && d < 7;
    rung1 <= lane && dx < 3 && d > 2;
    beam1 <= hit && dx < 9 && d < 144;
    star1 <= star;
    if (!rst_n) begin
      {hs1, vs1, active1, sound1} <= 4'b1100;
    end else begin
      {hs1, vs1, active1, sound1} <= {hs, vs, active, sound};
    end
  end

  // Stage 2: compare the stored geometry and select the foreground colour.
  // One subtraction gives both the inside flag and the distance.
  // For negative differences, inverting the low bits gives |delta|-1.
  // Reduce the thresholds by one on that side to keep every pixel exact.
  wire [8:0] delta = {1'b0,d1} - {1'b0,radius1};
  wire inner = delta[8];
  wire [7:0] inner_gap = ~delta[7:0];
  wire [7:0] outer_gap = delta[7:0];
  wire in_core = inner ? (front1 ? inner_gap < 4 : inner_gap < 2)
                       : (front1 ? outer_gap < 5 : outer_gap < 3);
  wire in_edge = inner ? (front1 ? inner_gap < 9 : inner_gap < 5)
                       : (front1 ? outer_gap < 10 : outer_gap < 6);
  wire [5:0] dye = pink1 ? 6'b110110 : 6'b001111;
  wire [5:0] ink = {pitch1[2:1], ~pitch1[2:1], 1'b1, pitch1[0]};
  reg [5:0] rgb;
  always @* begin
    rgb = 6'd0;
    if (active1) begin
      if (mark1) rgb = hit1 ? 6'h3f : ink;
      else if (dot1) rgb = 6'h3f;
      else if (in_core) rgb = hit1 ? 6'h3f : dye;
      else if (in_edge) rgb = pink1 ? 6'h21 : 6'h06;
      else if (rung1 && inner)
        rgb = hit1 ? 6'h3f : (upper1 ? ink : {ink[3:2],ink[5:4],ink[1:0]});
      else if (beam1) rgb = 6'h01;
      else if (star1) rgb = 6'h16;
    end
  end

  // Register every VGA pin and the audio bit on the same clock edge.
  reg [7:0] vga_out;
  reg audio_out;
  always @(posedge clk) begin
    if (!rst_n) begin
      vga_out <= 8'h88;  // Inactive sync pulses, black picture.
      audio_out <= 1'b0;
    end else begin
      vga_out <= {hs1,rgb[0],rgb[2],rgb[4],vs1,rgb[1],rgb[3],rgb[5]};
      audio_out <= sound1;
    end
  end
  assign uo_out = vga_out;
  assign uio_out = {audio_out, 7'b0};
endmodule
`default_nettype wire
