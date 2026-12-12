module delay (
    input logic clk,
    input logic reset,
    input logic enable,

    input logic signed [15:0] sample_in,
    input logic sample_valid,

    output logic signed [15:0] sample_out,
    output logic out_valid
);

endmodule


