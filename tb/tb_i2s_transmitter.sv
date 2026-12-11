// ============================================================================
// tb_i2s_transmitter.sv
// AI-GENERATED (Claude, 2026-12-11): testbench for i2s_transmitter with a
// behavioral WM8731 (codec = master, I2S format, 16-bit words).
//
// Model codec:
//   - BCLK = 12.288 MHz / 4 = 3.072 MHz (period 325.52 ns), 32 BCLKs per channel
//   - LRCK changes LRCK_DELAY after a BCLK falling edge (left = LRCK low)
//   - reads DACDAT on BCLK rising edges; I2S: MSB on the 2nd rising edge
//     after the LRCK edge, then 15 more bits
//
// The test is repeated at several offsets between CLOCK_50 and the codec
// clocks, because the original transmitter's bug (checking LRCK on the BCLK
// falling edge) depended on that timing.
// Every received word (left and right) must equal the sample latched for
// that frame. Prints PASS / FAIL.
//
// Run (Icarus):  iverilog -g2012 -o sim_tx tb/tb_i2s_transmitter.sv rtl/i2s_transmitter.sv
//                vvp sim_tx
// To see the original bug, run it against the old version from git:
//   git show 57f104d:rtl/i2s_transmitter.sv > old_tx.sv
//   iverilog -g2012 -o sim_old tb/tb_i2s_transmitter.sv old_tx.sv
//   vvp sim_old
// ============================================================================
`timescale 1ps/1ps
module tb_i2s_transmitter;

    localparam int  BCLK_HALF   = 162_760;    // ps, half of 325.52 ns
    localparam int  LRCK_DELAY  = 5_000;      // ps after BCLK falls (check datasheet tDL)
    localparam int  FRAMES      = 200;        // stereo frames per offset
    localparam int  NUM_PHASES  = 8;

    // ---------------- 50 MHz system clock ----------------
    logic clk = 0;
    always #10_000 clk = ~clk;

    // ---------------- DUT ----------------
    logic reset = 1;
    logic bclk = 0, lrck = 0;
    logic signed [15:0] sample = 0;
    logic sample_valid = 0;
    logic dac_data;

    i2s_transmitter dut (
        .clk(clk), .reset(reset), .enable(1'b1),
        .bclk(bclk), .lrck(lrck),
        .sample(sample), .sample_valid(sample_valid),
        .dac_data(dac_data)
    );

    // ---------------- codec receiver model ----------------
    int   rise_idx;
    logic [15:0] rx;
    logic signed [15:0] expected;     // sample the DUT should send this frame
    logic checking = 0;
    int   good, bad;

    // Left word starts when LRCK falls; the DUT latches pending_sample then.
    always @(lrck) begin
        rise_idx = 0;
        if (lrck == 1'b0) expected = sample;
    end

    always @(posedge bclk) begin
        rise_idx++;
        if (rise_idx >= 2 && rise_idx <= 17) rx = {rx[14:0], dac_data};
        if (rise_idx == 17 && checking) begin
            if (rx === expected) good++;
            else begin
                bad++;
                if (bad <= 3)
                    $display("    mismatch (%s): got %h expected %h",
                             lrck ? "right" : "left", rx, expected);
            end
        end
    end

    // ---------------- sample source ----------------
    // A new random sample once per frame, part-way through the right channel
    // (like the receiver delivering a sample). Runs only while `running`.
    logic running = 0;
    always @(posedge lrck) if (running) begin
        #(5_000_000);
        @(posedge clk); sample = $urandom; sample_valid = 1;
        @(posedge clk); sample_valid = 0;
    end

    // ---------------- one run at a given offset ----------------
    task automatic run_at_offset(input int offset_ps);
        // reset everything, then start the codec clocks `offset_ps` later
        reset = 1; bclk = 0; lrck = 0; checking = 0; good = 0; bad = 0;
        sample = 0; sample_valid = 0;
        repeat (5) @(posedge clk);
        reset = 0;
        #(offset_ps);
        running = 1;

        // codec clocks: 32 BCLKs per channel, LRCK toggles just after a falling edge
        for (int f = 0; f < FRAMES; f++) begin
            for (int ch = 0; ch < 2; ch++) begin
                for (int b = 0; b < 32; b++) begin
                    #(BCLK_HALF) bclk = 1;
                    #(BCLK_HALF) bclk = 0;
                    if (b == 31) #(LRCK_DELAY) lrck = ~lrck;
                end
            end
            if (f == 2) checking = 1;   // skip the first frames (startup)
        end
        running = 0;
        #(10_000_000);                  // let any pending sample update finish
    endtask

    // ---------------- sweep offsets ----------------
    int total_bad = 0;
    int offset_ps;
    initial begin
        for (int p = 0; p < NUM_PHASES; p++) begin
            offset_ps = p * 20_000 / NUM_PHASES;       // spread across one 20 ns clk period
            run_at_offset(offset_ps);
            $display("offset %5.1f ns: %0d words ok, %0d bad", offset_ps / 1000.0, good, bad);
            total_bad += bad;
        end
        if (total_bad == 0) $display("PASS");
        else                $display("FAIL: %0d bad words", total_bad);
        $finish;
    end

endmodule
