// ============================================================================
// codec_initializer.sv
// AI-GENERATED (Claude, 2026-12-10): complete module, including the register
// values (checked against the WM8731 datasheet register map; the team should
// re-check them, see docs/codec_registers.md).
//
// Configures the WM8731 by sending a fixed list of register writes, one
// at a time, through i2c_master. After the last write it raises
// config_done; if any write is NACKed it stops and raises config_error.
//
// Settings match the team's I2S modules:
//   - codec is MASTER (it drives BCLK, ADCLRCK, DACLRCK)
//   - I2S format, 16-bit words, left channel when LRCK = 0
//   - MCLK = 12.288 MHz from audio_pll, normal mode, 256 fs -> 48 kHz
//
// analog_bypass = 1 selects bring-up test mode: line-in goes straight to
// the output through the analog bypass path, so you hear the guitar with
// NO I2S involved. Hearing it proves MCLK + I2C + register writes work.
// analog_bypass = 0 is the normal digital path (ADC -> FPGA -> DAC).
// analog_bypass is read during configuration; press reset after changing it.
//
// Reset: `rst` is synchronous, active-high. Hold it high until the PLL is
// locked (e.g. rst = reset_button | ~pll_locked).
// ============================================================================
module codec_initializer #(
    // Wait after reset before the first write (1 ms at 50 MHz) so the
    // codec and MCLK have settled.
    parameter int STARTUP_CYCLES = 50_000
) (
    input  logic       clk,
    input  logic       rst,
    input  logic       analog_bypass,

    // to/from i2c_master
    output logic       i2c_start,
    output logic [6:0] reg_addr,
    output logic [8:0] reg_data,
    input  logic       i2c_busy,
    input  logic       i2c_done,
    input  logic       i2c_error,

    // status (put these on LEDs / 7-segment for debugging)
    output logic       config_done,
    output logic       config_error,
    output logic [3:0] step          // index of the current/last write
);

    localparam int NUM_WRITES = 10;

    // ---------------- register table ----------------
    // Each entry: 7-bit register address, 9-bit value.
    // See docs/codec_registers.md for the bit-by-bit reasons.
    always_comb begin
        case (step)
            4'd0: begin reg_addr = 7'd15; reg_data = 9'h000; end // R15 reset all registers
            4'd1: begin reg_addr = 7'd6;  reg_data = 9'h012; end // R6 power up all but mic; outputs still off
            4'd2: begin reg_addr = 7'd0;  reg_data = 9'h117; end // R0 line-in 0 dB, unmuted, copy to right (LRINBOTH)
            4'd3: begin reg_addr = 7'd2;  reg_data = 9'h179; end // R2 headphone 0 dB, copy to right (LRHPBOTH)
            4'd4: begin reg_addr = 7'd4;                         // R4 analog path
                        reg_data = analog_bypass ? 9'h00A        //   BYPASS=1, DACSEL=0, MUTEMIC=1, INSEL=line
                                                 : 9'h012; end   //   BYPASS=0, DACSEL=1, MUTEMIC=1, INSEL=line
            4'd5: begin reg_addr = 7'd5;  reg_data = 9'h000; end // R5 DAC unmuted, no de-emphasis, ADC HPF on
            4'd6: begin reg_addr = 7'd7;  reg_data = 9'h042; end // R7 MS=1 (master), IWL=16-bit, FORMAT=I2S, LRP=0
            4'd7: begin reg_addr = 7'd8;  reg_data = 9'h000; end // R8 normal mode, BOSR=0, SR=0000 -> 48 kHz @ 12.288 MHz
            4'd8: begin reg_addr = 7'd9;  reg_data = 9'h001; end // R9 ACTIVE=1 (after format + sampling are set)
            4'd9: begin reg_addr = 7'd6;  reg_data = 9'h002; end // R6 outputs on last (avoids pops)
            default: begin reg_addr = 7'd0; reg_data = 9'h000; end
        endcase
    end

    // ---------------- sequencer FSM ----------------
    typedef enum logic [2:0] {STARTUP, SEND, WAIT_DONE, NEXT, FINISHED, FAILED} state_t;
    state_t state;

    logic [$clog2(STARTUP_CYCLES+1)-1:0] wait_cnt;

    assign config_done  = (state == FINISHED);
    assign config_error = (state == FAILED);

    always_ff @(posedge clk) begin
        if (rst) begin
            state     <= STARTUP;
            step      <= 4'd0;
            wait_cnt  <= '0;
            i2c_start <= 1'b0;
        end else begin
            i2c_start <= 1'b0;   // default: one-cycle pulse

            case (state)
                STARTUP: begin
                    if (wait_cnt == STARTUP_CYCLES) state <= SEND;
                    else                            wait_cnt <= wait_cnt + 1'b1;
                end

                SEND: begin
                    if (!i2c_busy) begin
                        i2c_start <= 1'b1;   // i2c_master captures reg_addr/reg_data now
                        state     <= WAIT_DONE;
                    end
                end

                WAIT_DONE: begin
                    if (i2c_done) begin
                        if (i2c_error) state <= FAILED;
                        else           state <= NEXT;
                    end
                end

                NEXT: begin
                    if (step == NUM_WRITES - 1) begin
                        state <= FINISHED;
                    end else begin
                        step  <= step + 4'd1;
                        state <= SEND;
                    end
                end

                FINISHED: ;   // stay here; config_done = 1
                FAILED:   ;   // stay here; config_error = 1, `step` shows which write failed
                default:  state <= STARTUP;
            endcase
        end
    end

endmodule
