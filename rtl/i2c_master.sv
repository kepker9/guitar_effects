// ============================================================================
// i2c_master.sv
// AI-GENERATED (Claude, 2026-12-10): complete module.
// Temporary version so passthrough can be tested. The team plans to replace
// it with its own FSM-based design.
//
// Sends ONE write to a 2-wire (I2C) device such as the WM8731:
//   START | dev_addr[6:0] W=0 | ACK | reg_addr[6:0] reg_data[8] | ACK |
//         reg_data[7:0] | ACK | STOP
// The WM8731 control word is 7-bit register address + 9-bit data, so
// reg_data[8] rides in the low bit of byte 2.
//
// Open-drain SDA: this module never drives SDA high. `sda_pull_low` = 1
// means "pull SDA low"; 0 means "release" (the board pull-up makes it 1).
// The top level turns that into the actual pin:
//     assign FPGA_I2C_SDAT = sda_pull_low ? 1'b0 : 1'bz;
//     assign sda_in        = FPGA_I2C_SDAT;
//
// Timing: a divider makes a one-cycle `tick` 4 times per SCL period. Every
// bit (data, ACK, START, STOP) takes 4 ticks = 4 "phases":
//     phase 0: SCL low,  set SDA          (SDA only changes while SCL low)
//     phase 1: SCL rises
//     phase 2: SCL high, sample SDA       (middle of the high time)
//     phase 3: SCL falls, move on
// START and STOP are the only places SDA changes while SCL is high.
//
// Handshake with codec_initializer:
//   - Pulse `start` for one clk cycle while `busy` is 0. reg_addr/reg_data
//     are captured on that cycle. A `start` while busy is ignored.
//   - `done` pulses for one cycle at the end. `error` is valid on that same
//     cycle (1 = some byte was NACKed) and holds until the next start.
// Reset: `rst` is synchronous, active-high.
// ============================================================================
module i2c_master #(
    parameter int        CLK_HZ   = 50_000_000,
    parameter int        SCL_HZ   = 100_000,     // WM8731 max is 400 kHz
    parameter logic [6:0] DEV_ADDR = 7'b0011010   // WM8731 with CSB = 0
) (
    input  logic       clk,
    input  logic       rst,

    // codec_initializer side
    input  logic       start,
    input  logic [6:0] reg_addr,
    input  logic [8:0] reg_data,
    output logic       busy,
    output logic       done,
    output logic       error,

    // pin side (tristate lives in the top level)
    input  logic       sda_in,
    output logic       sda_pull_low,
    output logic       scl
);

    // ---------------- quarter-period tick ----------------
    // 50 MHz / (100 kHz * 4) = 125 clk cycles per quarter SCL period
    localparam int QUARTER = CLK_HZ / (SCL_HZ * 4);

    typedef enum logic [2:0] {IDLE, START, SEND_BIT, ACK_BIT, STOP, FINISH} state_t;
    state_t state;

    logic [$clog2(QUARTER)-1:0] div_cnt;
    logic tick;
    assign tick = (div_cnt == QUARTER - 1);

    always_ff @(posedge clk) begin
        if (rst || state == IDLE || state == FINISH) div_cnt <= '0;
        else if (tick)                               div_cnt <= '0;
        else                                         div_cnt <= div_cnt + 1'b1;
    end

    // ---------------- SDA input synchronizer ----------------
    logic sda_s1, sda_s2;
    always_ff @(posedge clk) begin
        sda_s1 <= sda_in;
        sda_s2 <= sda_s1;
    end

    // ---------------- main FSM ----------------
    logic [1:0]  phase;      // which quarter of the current bit
    logic [23:0] frame;      // the 3 bytes, shifted out MSB first
    logic [2:0]  bit_idx;    // 0..7 within the current byte
    logic [1:0]  byte_idx;   // 0..2
    logic        ack_fail;   // any NACK seen in this write

    assign busy = (state != IDLE);

    always_ff @(posedge clk) begin
        if (rst) begin
            state        <= IDLE;
            phase        <= 2'd0;
            scl          <= 1'b1;    // bus idle: both lines high
            sda_pull_low <= 1'b0;
            frame        <= '0;
            bit_idx      <= '0;
            byte_idx     <= '0;
            ack_fail     <= 1'b0;
            done         <= 1'b0;
            error        <= 1'b0;
        end else begin
            done <= 1'b0;            // default: one-cycle pulse

            case (state)
                IDLE: begin
                    scl          <= 1'b1;
                    sda_pull_low <= 1'b0;
                    phase        <= 2'd0;
                    if (start) begin
                        frame    <= {DEV_ADDR, 1'b0, reg_addr, reg_data}; // 7+1+7+9 = 24
                        bit_idx  <= '0;
                        byte_idx <= '0;
                        ack_fail <= 1'b0;
                        error    <= 1'b0;
                        state    <= START;
                    end
                end

                FINISH: begin
                    done  <= 1'b1;
                    error <= ack_fail;
                    state <= IDLE;
                end

                default: if (tick) begin
                    phase <= phase + 2'd1;   // wraps 3 -> 0; states change only at phase 3

                    case (state)
                        // SDA falls while SCL is high
                        START: case (phase)
                            2'd0: begin scl <= 1'b1; sda_pull_low <= 1'b0; end
                            2'd1: sda_pull_low <= 1'b1;          // START condition
                            2'd2: scl <= 1'b0;
                            2'd3: state <= SEND_BIT;
                        endcase

                        SEND_BIT: case (phase)
                            2'd0: sda_pull_low <= ~frame[23];   // 0 -> pull low, 1 -> release
                            2'd1: scl <= 1'b1;
                            2'd2: ;                              // hold SCL high
                            2'd3: begin
                                scl   <= 1'b0;
                                frame <= {frame[22:0], 1'b0};
                                if (bit_idx == 3'd7) begin
                                    bit_idx <= '0;
                                    state   <= ACK_BIT;
                                end else begin
                                    bit_idx <= bit_idx + 3'd1;
                                end
                            end
                        endcase

                        ACK_BIT: case (phase)
                            2'd0: sda_pull_low <= 1'b0;          // release so the codec can answer
                            2'd1: scl <= 1'b1;
                            2'd2: if (sda_s2 == 1'b0) ;          // ACK (codec pulled low)
                                  else ack_fail <= 1'b1;        // NACK (also catches x/z in sim)
                            2'd3: begin
                                scl <= 1'b0;
                                if (ack_fail || byte_idx == 2'd2) begin
                                    state <= STOP;
                                end else begin
                                    byte_idx <= byte_idx + 2'd1;
                                    state    <= SEND_BIT;
                                end
                            end
                        endcase

                        // SDA rises while SCL is high
                        STOP: case (phase)
                            2'd0: sda_pull_low <= 1'b1;          // SCL low, SDA low
                            2'd1: scl <= 1'b1;
                            2'd2: sda_pull_low <= 1'b0;          // STOP condition
                            2'd3: state <= FINISH;               // bus idle for a quarter
                        endcase

                        default: state <= IDLE;
                    endcase
                end
            endcase
        end
    end

endmodule
