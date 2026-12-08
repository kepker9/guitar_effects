module i2s_receiver( //receives only left signal
    input logic clk, //CLOCK_50
    input logic reset, 
    input logic enable,

    input logic bclk, //when to read, AUD_BCLK
    input logic lrck, //which channel to read (left only), AUD_ADCLRCK
    input logic adc_data, //actual guitar input, AUD_ADCDAT

    output logic signed [15:0] sample,
    output logic sample_valid
);

    //synchronize all the registers
    logic bclk_helper, bclk_sync;
	 logic bclk_prev; //detects when bclk changes from 0 to 1 to detect rising edge
    logic lrck_helper, lrck_sync;
    logic data_helper, data_sync;

    logic bclk_rising;
    assign bclk_rising = bclk_sync && !bclk_prev;

    always_ff @(posedge clk) begin
		if (reset) begin
			bclk_helper <= 0;
			bclk_sync <= 0;
			bclk_prev <= 0;

			lrck_helper <= 0;
			lrck_sync <= 0;

			data_helper <= 0;
			data_sync <= 0;
		end
		else begin
			bclk_helper <= bclk;
			bclk_sync <= bclk_helper;
			bclk_prev <= bclk_sync;

			lrck_helper <= lrck;
			lrck_sync <= lrck_helper;

			data_helper <= adc_data;
			data_sync <= data_helper;
		end
	end

	 
	 
	 
    logic previous_lrck;
    logic receiving; //whether we are in left channel, or waiting to be in left channel

    logic [15:0] shift_register;
    logic [3:0] bit_counter;

    always_ff @(posedge clk) begin

        if (reset || !enable) begin
            previous_lrck <= 0;
            receiving <= 0;

            shift_register <= 0;
            bit_counter <= 0;

            sample <= 0;
            sample_valid <= 0;
        end

        else begin

            sample_valid <= 0;

            if (bclk_rising) begin

                previous_lrck <= lrck_sync;

                //detect channel transition
                if (lrck_sync != previous_lrck) begin

                    bit_counter <= 0;
                    shift_register <= 0;

                    //only receive left channel
                    receiving <= !lrck_sync;

                end

                else if (receiving) begin

                    // shift in one incoming bit
                    shift_register <= {shift_register[14:0], data_sync};

                    if (bit_counter == 4'd15) begin
                        sample <= {shift_register[14:0], data_sync};

                        sample_valid <= 1;
                        receiving <= 0;
                    end
                    else begin
                        bit_counter <= bit_counter + 1'b1;
                    end
                end
            end
        end
    end

endmodule
