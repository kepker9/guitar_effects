module distortion (
	input logic clk,
	input logic reset,
	input logic enable,
	
	input logic signed [15:0] sample_in,
	input logic sample_valid,
	
	output logic signed [15:0] sample_out,
	output logic out_valid
);

	
	logic signed [15:0] threshold = 16'sd32767; //2^15-1
	logic signed [22:0] amplified;
	logic signed [15:0] output_signal;
	
	
	
	//amplifying the signal and then cutting it at the threshold
	always_comb begin

		amplified = sample_in <<< 3'd5;
		
		if (amplified > threshold) begin
			output_signal = threshold;
		end
		else if (amplified < -threshold) begin
			output_signal = -threshold;
		end
		else begin
			output_signal = amplified;
		end

	end
	
	
	always_ff @(posedge clk) begin
		if (reset) begin
			sample_out <= 0;
			out_valid <= 0;
		end
		
		else begin
			out_valid<=sample_valid;
			
			if(sample_valid) begin 
			
				if (enable) begin
					sample_out <= output_signal;
				end
				else begin
					sample_out <= sample_in;
				end
			end
		end
			
	end

	
endmodule

