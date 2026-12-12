module tremolo (
    input logic clk,
    input logic reset,
    input logic enable,

    input logic signed [15:0] sample_in,
    input logic sample_valid,

    output logic signed [15:0] sample_out,
    output logic out_valid
);

    logic signed [9:0] gain;
    logic increasing;
    logic [4:0] sample_counter;

    logic signed [25:0] product;
    logic signed [15:0] output_signal;


    //apply gain to the incoming audio
    always_comb begin
        product = sample_in * gain;
        output_signal = product >>> 8;
    end


    //generating triangular waveform for gain
    always_ff @(posedge clk) begin
        if (reset) begin
            gain <= 10'sd256;
            increasing <= 0;
            sample_counter <= 0;
        end

        else if (sample_valid) begin

            if (sample_counter == 5'd18) begin
                sample_counter <= 0;

                if (increasing) begin
                    gain <= gain + 10'sd1;

                    if (gain == 10'sd255) begin
                        increasing <= 0;
                    end
                end

                else begin
                    gain <= gain - 10'sd1;

                    if (gain == 10'sd51) begin
                        increasing <= 1;
                    end
                end
            end

            else begin
                sample_counter <= sample_counter + 1'b1;
            end
        end
    end


    //output processed or original audio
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
