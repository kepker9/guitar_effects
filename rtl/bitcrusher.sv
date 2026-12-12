module bitcrusher (
    input logic clk,
    input logic reset,
    input logic enable,

    input logic signed [15:0] sample_in,
    input logic sample_valid,

    output logic signed [15:0] sample_out,
    output logic out_valid
);

    logic signed [15:0] output_signal;


    //reduce audio resolution to 6 bits
    always_comb begin
        output_signal = {sample_in[15:10], 10'b0};
    end
	 

	 
	 
	 
	 
    always_ff @(posedge clk) begin
        if (reset) begin
            sample_out <= 0;
            out_valid <= 0;
        end

        else begin
            out_valid <= sample_valid;

            if (sample_valid) begin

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


	
