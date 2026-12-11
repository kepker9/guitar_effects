module i2s_transmitter(
	input logic clk, //CLOCK_50
	input logic reset,
	input logic enable,

	input logic bclk, //when to transmit, AUD_BCLK
	input logic lrck, //which channel to transmit, AUD_DACLRCK

	input logic signed [15:0] sample,
	input logic sample_valid,

	output logic dac_data //audio output, AUD_DACDAT
	);

	
	
//synchronize all the registers
    logic bclk_helper, bclk_sync;
	  logic bclk_prev; //detects when bclk changes from 0 to 1 to detect rising edge
    logic lrck_helper, lrck_sync;

    logic bclk_falling;
    assign bclk_falling = !bclk_sync && bclk_prev; //transmitter needs falling edges instead of rising
	 logic bclk_rising;
    assign bclk_rising = bclk_sync && !bclk_prev;

    always_ff @(posedge clk) begin
		if (reset) begin
			bclk_helper <= 0;
			bclk_sync <= 0;
			bclk_prev <= 0;

			lrck_helper <= 0;
			lrck_sync <= 0;
		end
		else begin
			bclk_helper <= bclk;
			bclk_sync <= bclk_helper;
			bclk_prev <= bclk_sync;

			lrck_helper <= lrck;
			lrck_sync <= lrck_helper;
		end
	end
	
	
	
	logic previous_lrck;
	logic transmitting;

	logic [15:0] shift_register;
	logic [3:0] bit_counter;

	logic signed [15:0] pending_sample;
	logic signed [15:0] frame_sample;
	
	
	
	always_ff @(posedge clk) begin
		if (reset || !enable) begin
			previous_lrck <= 0;
			transmitting <= 0;

			shift_register <= 0;
			bit_counter <= 0;

			pending_sample <= 0;
			frame_sample <= 0;
			dac_data <= 0;
		end
		
		else begin 
			if (sample_valid) begin
				pending_sample <= sample;
         end
			
			
		if (bclk_falling) begin
		    if (transmitting) begin
				dac_data <= shift_register[15];
				shift_register <= {shift_register[14:0], 1'b0};
				
				if (bit_counter == 4'd15) begin
					transmitting <= 0;

				end
				else begin
					bit_counter <= bit_counter + 1'b1;
				end
			 end
			
			 else begin
				dac_data <= 0;
			 end
		end
			
		if (bclk_rising) begin
			previous_lrck <= lrck_sync;
			
			if (lrck_sync != previous_lrck) begin
				bit_counter <= 0;
				transmitting <= 1;
				
				if (lrck_sync == 0) begin //left channel
				
					frame_sample <= pending_sample;
					shift_register <= pending_sample;
					
				end
				
				else begin //right channel
					shift_register <= frame_sample;
				end
				
			end
			
		end
	end
	
end
endmodule
	
