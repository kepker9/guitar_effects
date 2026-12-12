module guitar_effects (
    // CODEC PINS
    input  logic AUD_BCLK,
    output logic AUD_XCK,
    input  logic AUD_ADCLRCK,
    input  logic AUD_DACLRCK,
    input  logic AUD_ADCDAT,
    output logic AUD_DACDAT,
    // I2C pins
    inout  wire  FPGA_I2C_SDAT,
    output logic FPGA_I2C_SCLK,
    // CONTROLS
    input  logic       CLOCK_50,
    input  logic [9:0] SW,
    input  logic [3:0] KEY,
    output logic [9:0] LEDR
);  
    logic RESET, ENABLE; // global RESET and ENABLE switches
    logic analog_bypass;
    logic pll_locked;

    logic sda_in;
    logic sda_pull_low, scl;
    assign FPGA_I2C_SDAT = sda_pull_low ? 1'b0 : 1'bz; // i2c tri state
    assign sda_in        = FPGA_I2C_SDAT;
    assign FPGA_I2C_SCLK = scl;

    // I2C <=> CODEC pins
    logic       i2c_start;
    logic [6:0] reg_addr;
    logic [8:0] reg_data;
    logic       i2c_busy, i2c_done, i2c_error;
    logic       config_done, config_error;
    logic [3:0] config_step;

    // I2S TX/RX
    logic               i2s_enable;
    logic signed [15:0] rx_sample, tx_sample;
    logic               rx_valid,  tx_valid;

    assign i2s_enable = ENABLE && config_done;

    i2c_master i2c_master0 (
        .clk(CLOCK_50),
        .rst(RESET),
        .start(i2c_start),
        .reg_addr(reg_addr),
        .reg_data(reg_data),
        .busy(i2c_busy), .done(i2c_done), .error(i2c_error),
        .sda_in(sda_in), 
        .sda_pull_low(sda_pull_low), .scl(scl)
    );
    
    codec_initializer codec_initializer0 (
        .clk(CLOCK_50),
        .rst(RESET | ~pll_locked),
        .analog_bypass(analog_bypass),
        .i2c_start(i2c_start),
        .reg_addr(reg_addr),
        .reg_data(reg_data),
        .i2c_busy(i2c_busy), .i2c_done(i2c_done), .i2c_error(i2c_error),
        .config_done(config_done), .config_error(config_error),
        .step(config_step)
    );

    i2s_transmitter i2s_tx0 (
        .clk(CLOCK_50),
        .reset(RESET),
        .enable(i2s_enable),
        .bclk(AUD_BCLK),
        .lrck(AUD_DACLRCK),
        .dac_data(AUD_DACDAT),
        .sample(tx_sample),
        .sample_valid(tx_valid)
    );

    i2s_receiver i2s_rx0 (
        .clk(CLOCK_50),
        .reset(RESET),
        .enable(i2s_enable),
        .bclk(AUD_BCLK),
        .lrck(AUD_ADCLRCK),
        .adc_data(AUD_ADCDAT),
        .sample(rx_sample),
        .sample_valid(rx_valid)
    );

    // PEDAL/EFFECTS LOGIC
    localparam logic [2:0] FX_CLEAN = 3'd0;
    localparam logic [2:0] FX_DIST  = 3'd1;
    localparam logic [2:0] FX_TREM  = 3'd2;
	 
    logic [2:0] fx_select;
    always_comb begin
        if      (SW[0]) fx_select = FX_DIST;
        else if (SW[1]) fx_select = FX_TREM;
        else            fx_select = FX_CLEAN;
    end
	
    // distortion
    logic signed [15:0] dist_sample;
    logic               dist_valid;

    distortion dist0 (
        .clk(CLOCK_50), .reset(RESET),
        .enable(1'b1), .gain(3'd7),
        .sample_in(rx_sample), .sample_valid(rx_valid),
        .sample_out(dist_sample), .out_valid(dist_valid)
    );
	 
	 // tremolo
    logic signed [15:0] trem_sample;
    logic               trem_valid;

    tremolo trem0 (
        .clk(CLOCK_50), .reset(RESET),
        .enable(1'b1),
        .sample_in(rx_sample), .sample_valid(rx_valid),
        .sample_out(trem_sample), .out_valid(trem_valid)
    );

    // effect selector
    always_comb begin
        case (fx_select)
            FX_DIST: begin tx_sample = dist_sample; tx_valid = dist_valid; end
				FX_TREM: begin tx_sample = trem_sample; tx_valid = trem_valid; end
            default: begin tx_sample = rx_sample;   tx_valid = rx_valid;   end
        endcase
    end

    // RESET SYNC
    logic [1:0] sync_reg;
    always_ff @(posedge CLOCK_50) begin
        sync_reg <= {sync_reg[0], KEY[3]};
    end
    // PLL
    audio_pll pll0 (
        .refclk(CLOCK_50), .rst(1'b0), .outclk_0(AUD_XCK), .locked(pll_locked)
    );

    // BOARD ASSIGNMENTS
    assign RESET         = ~sync_reg[1];
    assign ENABLE        = SW[9];
    assign analog_bypass = SW[8];
    assign LEDR[9:0]     = {config_done, config_error, pll_locked, {3{1'b0}}, config_step};

endmodule 