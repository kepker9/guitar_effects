// ============================================================================
// test_tone.sv
// AI-GENERATED (Claude, 2026-12-10): debug square-wave generator for testing
// the output path (i2s_transmitter -> DAC -> line-out) without any input.
//
// Timed only from clk (it does NOT use the receiver), so a tone proves the
// output side works even if line-in / i2s_receiver are broken.
//
// Frequency: the sign flips every HALF_PERIOD clk cycles.
//   f = CLK_HZ / (2 * HALF_PERIOD) = 50,000,000 / (2 * 56,818) = 440.0 Hz
// sample_valid pulses about once per audio sample:
//   50,000,000 / 1,041 = 48,031 pulses/s (close enough to 48 kHz; the
//   transmitter just keeps the most recent value).
// ============================================================================
module test_tone #(
    parameter int          CLK_HZ      = 50_000_000,
    parameter int          TONE_HZ     = 440,
    parameter int          SAMPLE_HZ   = 48_000,
    parameter logic signed [15:0] AMPLITUDE = 16'sd8000   // about 1/4 of full scale
) (
    input  logic               clk,
    input  logic               reset,      // synchronous, active-high
    output logic signed [15:0] sample,
    output logic               sample_valid
);

    localparam int HALF_PERIOD  = CLK_HZ / (2 * TONE_HZ);   // 56,818
    localparam int SAMPLE_CYCLES = CLK_HZ / SAMPLE_HZ;      // 1,041

    logic [$clog2(HALF_PERIOD)-1:0]   tone_cnt;
    logic [$clog2(SAMPLE_CYCLES)-1:0] samp_cnt;
    logic                             positive;

    always_ff @(posedge clk) begin
        if (reset) begin
            tone_cnt     <= '0;
            samp_cnt     <= '0;
            positive     <= 1'b1;
            sample_valid <= 1'b0;
        end else begin
            // square wave: flip sign every HALF_PERIOD cycles
            if (tone_cnt == HALF_PERIOD - 1) begin
                tone_cnt <= '0;
                positive <= ~positive;
            end else begin
                tone_cnt <= tone_cnt + 1'b1;
            end

            // one valid pulse per audio sample period
            sample_valid <= 1'b0;
            if (samp_cnt == SAMPLE_CYCLES - 1) begin
                samp_cnt     <= '0;
                sample_valid <= 1'b1;
            end else begin
                samp_cnt <= samp_cnt + 1'b1;
            end
        end
    end

    assign sample = positive ? AMPLITUDE : -AMPLITUDE;

endmodule
