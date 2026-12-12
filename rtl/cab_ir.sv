// cab_ir.sv
// AI-GENERATED SKELETON (Claude, 2026-12-11): ports, parameter and convolve
// instance.
//
// Cabinet-simulator effect. Same interface as the other effects
// (distortion, tremolo, bitcrusher, delay):
//   enable = 1 -> output = sample_in convolved with the cabinet IR
//   enable = 0 -> output = sample_in (bypass)
// The convolve engine always runs, so its delay line stays full and the
// effect sounds right the moment it is switched on.
module cab_ir #(
    parameter COEF_FILE = "../mif/cab_6db.hex"   // pick the IR / loudness here
) (
    input  logic               clk,
    input  logic               reset,
    input  logic               enable,

    input  logic signed [15:0] sample_in,
    input  logic               sample_valid,

    output logic signed [15:0] sample_out,
    output logic               out_valid
);

    // convolution engine, always running
    logic signed [15:0] conv_sample;
    logic               conv_valid;

    convolve #(.N(512), .ADDR_WIDTH(9), .COEF_FILE(COEF_FILE)) conv0 (
        .clk(clk), .rst(reset), .enable(1'b1),
        .sample_in(sample_in), .sample_valid(sample_valid),
        .sample_out(conv_sample), .out_valid(conv_valid)
    );

    // output select (registered, like the other effects)
    always_ff @(posedge clk) begin
        if (reset) begin
            sample_out <= '0;
            out_valid  <= 1'b0;
        end else begin
            if (enable) begin sample_out <= conv_sample; out_valid <= conv_valid;   end
            else        begin sample_out <= sample_in;   out_valid <= sample_valid; end
        end
    end

endmodule