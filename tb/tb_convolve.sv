// ============================================================================
// tb_convolve.sv
// AI-GENERATED (Claude, 2026-12-11): bit-exact testbench for convolve.sv.
//
// Feeds X_FILE into convolve one sample every ~1041 clk cycles (48 kHz at
// 50 MHz) and compares every out_valid output with Y_FILE, which
// scripts/gen_conv.py computes with the same fixed-point arithmetic.
//
// Run from the repo root:
//   python3 scripts/gen_conv.py
//   iverilog -g2012 -o sim_conv tb/tb_convolve.sv rtl/convolve.sv rtl/sync_ram.sv rtl/sync_rom.sv
//   vvp sim_conv
// Saturation test (IR 8x too loud):
//   iverilog -g2012 -o sim_conv -Ptb_convolve.TEST=\"hot\" tb/tb_convolve.sv rtl/convolve.sv rtl/sync_ram.sv rtl/sync_rom.sv
//   vvp sim_conv
// ============================================================================
`timescale 1ns/1ps
module tb_convolve;

    parameter TEST = "rand";                      // "rand" or "hot"
    localparam int NUM_SAMPLES = 1500;
    localparam int CYCLES_PER_SAMPLE = 1041;      // 50 MHz / 48 kHz

    // 50 MHz clock
    logic clk = 0;
    always #10 clk = ~clk;

    logic               rst = 1;
    logic signed [15:0] sample_in = 0;
    logic               sample_valid = 0;
    logic signed [15:0] sample_out;
    logic               out_valid;

    convolve #(
        .N(512), .ADDR_WIDTH(9),
        .COEF_FILE({"mif/conv_", TEST, "_h.hex"})
    ) dut (
        .clk(clk), .rst(rst), .enable(1'b1),
        .sample_in(sample_in), .sample_valid(sample_valid),
        .sample_out(sample_out), .out_valid(out_valid)
    );

    logic [15:0] x_vec [0:NUM_SAMPLES-1];
    logic [15:0] y_vec [0:NUM_SAMPLES-1];
    int outputs = 0, errors = 0;

    // inputs: drive on the falling edge so the DUT sees clean values at the rising edge
    initial begin
        $readmemh({"mif/conv_", TEST, "_x.hex"}, x_vec);
        $readmemh({"mif/conv_", TEST, "_y.hex"}, y_vec);
        repeat (5) @(posedge clk);
        rst = 0;
        for (int i = 0; i < NUM_SAMPLES; i++) begin
            @(negedge clk); sample_in = x_vec[i]; sample_valid = 1;
            @(negedge clk); sample_valid = 0;
            repeat (CYCLES_PER_SAMPLE - 2) @(negedge clk);
        end
        repeat (2000) @(posedge clk);

        $display("test \"%s\": %0d outputs, %0d mismatches", TEST, outputs, errors);
        if (outputs == NUM_SAMPLES && errors == 0) $display("PASS");
        else                                       $display("FAIL");
        $finish;
    end

    // checker
    always @(posedge clk) if (out_valid) begin
        if (sample_out !== $signed(y_vec[outputs])) begin
            errors++;
            if (errors <= 5)
                $display("  output %0d: got %0d, expected %0d",
                         outputs, sample_out, $signed(y_vec[outputs]));
        end
        outputs++;
    end

endmodule
