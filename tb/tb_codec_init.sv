// ============================================================================
// tb_codec_init.sv
// AI-GENERATED (Claude, 2026-12-10): testbench for codec_initializer +
// i2c_master, with a behavioral fake WM8731 on an open-drain I2C bus.
// Checks: every write's 24 bits, the START/STOP framing, that SDA changes
// only while SCL is low (except START/STOP), config_done, and NACK handling.
// ============================================================================
`timescale 1ns/1ps
module tb_codec_init;

    logic clk = 0;
    always #10 clk = ~clk;                 // 50 MHz

    logic rst;
    logic analog_bypass;

    // open-drain bus with pull-ups
    tri1 sda_bus;
    tri1 scl_bus;

    logic sda_pull_low, scl_out;
    logic slave_pull_low = 0;
    assign sda_bus = sda_pull_low   ? 1'b0 : 1'bz;
    assign sda_bus = slave_pull_low ? 1'b0 : 1'bz;
    assign scl_bus = scl_out        ? 1'bz : 1'b0;   // SCL released when high

    logic       i2c_start, i2c_busy, i2c_done, i2c_error;
    logic [6:0] reg_addr;
    logic [8:0] reg_data;
    logic       config_done, config_error;
    logic [3:0] step;

    // fast SCL in simulation: 2.5 MHz (QUARTER = 5 clk cycles)
    i2c_master #(.CLK_HZ(50_000_000), .SCL_HZ(2_500_000)) u_i2c (
        .clk, .rst,
        .start(i2c_start), .reg_addr, .reg_data,
        .busy(i2c_busy), .done(i2c_done), .error(i2c_error),
        .sda_in(sda_bus), .sda_pull_low, .scl(scl_out)
    );

    codec_initializer #(.STARTUP_CYCLES(20)) u_init (
        .clk, .rst, .analog_bypass,
        .i2c_start, .reg_addr, .reg_data,
        .i2c_busy, .i2c_done, .i2c_error,
        .config_done, .config_error, .step
    );

    // ---------------- fake WM8731 ----------------
    int   nack_on_write = -1;   // which write the slave should NACK (byte 2)
    int   write_count   = 0;
    int   bit_count;
    logic [27:0] shift;         // 3 x (8 bits + ACK) + STOP rise
    logic [23:0] received [0:15];
    logic in_frame = 0;
    int   errors = 0;

    // START: SDA falls while SCL high.  STOP: SDA rises while SCL high.
    always @(negedge sda_bus) if (scl_bus === 1'b1) begin
        in_frame  = 1;
        bit_count = 0;
        shift     = '0;
    end
    always @(posedge sda_bus) if (scl_bus === 1'b1 && in_frame) begin
        in_frame = 0;
        // 27 clocks (3 bytes + 3 ACKs) + 1 more: SCL rises before SDA in STOP
        if (bit_count != ((write_count == nack_on_write) ? 19 : 28)) begin
            $display("ERROR: STOP after %0d clocks", bit_count);
            errors++;
        end
        received[write_count] = {shift[27:20], shift[18:11], shift[9:2]};
        if (shift[19] !== 1'b0 && nack_on_write != write_count) begin $display("ERROR: write %0d byte 1 not ACKed", write_count); errors++; end
        write_count++;
    end

    // sample on SCL rising edge (28 bits: 3x(8 data + ACK) + STOP rise)
    always @(posedge scl_bus) if (in_frame) begin
        shift = {shift[25:0], sda_bus};
        bit_count++;
    end

    // drive ACK during the 9th, 18th, 27th clock (set after SCL falls)
    always @(negedge scl_bus) if (in_frame) begin
        if (bit_count == 8 || bit_count == 17 || bit_count == 26) begin
            // NACK byte 2 of the chosen write (device address byte still ACKed)
            slave_pull_low = !(bit_count == 17 && write_count == nack_on_write);
        end else begin
            slave_pull_low = 0;
        end
    end

    // SDA changing while SCL is high in mid-frame would look like a START or
    // STOP, which breaks the 28-clock count checked above.

    // ---------------- expected writes ----------------
    function automatic logic [23:0] word(input logic [6:0] r, input logic [8:0] d);
        return {7'b0011010, 1'b0, r, d};
    endfunction

    logic [23:0] expected [0:9];
    task automatic load_expected(input logic bypass);
        expected[0] = word(7'd15, 9'h000);
        expected[1] = word(7'd6,  9'h012);
        expected[2] = word(7'd0,  9'h117);
        expected[3] = word(7'd2,  9'h179);
        expected[4] = word(7'd4,  bypass ? 9'h00A : 9'h012);
        expected[5] = word(7'd5,  9'h000);
        expected[6] = word(7'd7,  9'h042);
        expected[7] = word(7'd8,  9'h000);
        expected[8] = word(7'd9,  9'h001);
        expected[9] = word(7'd6,  9'h002);
    endtask

    task automatic run(input logic bypass, input int nack_at);
        analog_bypass = bypass;
        nack_on_write = nack_at;
        write_count   = 0;
        load_expected(bypass);
        rst = 1; repeat (5) @(posedge clk); rst = 0;
        wait (config_done || config_error);
        repeat (20) @(posedge clk);
    endtask

    initial begin
        // ---- test 1: digital passthrough config ----
        run(0, -1);
        if (!config_done) begin $display("ERROR: config_done not set"); errors++; end
        if (write_count != 10) begin $display("ERROR: %0d writes (expected 10)", write_count); errors++; end
        for (int i = 0; i < 10; i++)
            if (received[i] !== expected[i]) begin
                $display("ERROR: write %0d got %h expected %h", i, received[i], expected[i]); errors++;
            end
        $display("test 1 (digital): %0d writes checked", write_count);

        // ---- test 2: analog bypass config ----
        run(1, -1);
        if (!config_done || received[4] !== expected[4]) begin
            $display("ERROR: bypass config wrong (R4 = %h)", received[4]); errors++;
        end
        $display("test 2 (bypass): R4 word = %h", received[4]);

        // ---- test 3: codec NACKs write #3 ----
        run(0, 3);
        if (!config_error || step != 4'd3 || config_done) begin
            $display("ERROR: NACK not handled (error=%b step=%0d done=%b)", config_error, step, config_done); errors++;
        end
        $display("test 3 (NACK on write 3): config_error=%b step=%0d", config_error, step);

        if (errors == 0) $display("ALL TESTS PASSED");
        else             $display("%0d ERRORS", errors);
        $finish;
    end

    initial begin #20_000_000; $display("TIMEOUT"); $finish; end
endmodule
