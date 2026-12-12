// AI-assisted implementation

module delay (
    input logic clk,
    input logic reset,
    input logic enable,

    input logic signed [15:0] sample_in,
    input logic sample_valid,

    output logic signed [15:0] sample_out,
    output logic out_valid
);

    logic [13:0] pointer;
    logic write_en;

    logic signed [15:0] dry_sample;
    logic signed [15:0] delayed_sample;
    logic signed [16:0] mixed_sample;

    logic buffer_filled;
    logic pending;


    //instantiate memory
    sync_ram #(
        .DATA_WIDTH(16),
        .ADDR_WIDTH(14)
    ) delay_ram (
        .clk(clk),
        .write_en(write_en),
        .addr(pointer),
        .wdata(dry_sample),
        .rdata(delayed_sample)
    );


    //enable writing during the second clock cycle
    assign write_en = pending && !reset;


    //combine original audio with delayed audio
    always_comb begin
        if (buffer_filled) begin
            mixed_sample = dry_sample + (delayed_sample >>> 1);
        end
        else begin
            mixed_sample = dry_sample;
        end
    end


    //control memory and output audio
    always_ff @(posedge clk) begin
        if (reset) begin
            pointer <= 0;
            buffer_filled <= 0;
            pending <= 0;

            dry_sample <= 0;
            sample_out <= 0;
            out_valid <= 0;
        end

        else begin
            out_valid <= 0;

            //first cycle: receive sample and read memory
            if (sample_valid && !pending) begin
                dry_sample <= sample_in;
                pending <= 1;
            end

            //second cycle: write memory and output audio
            else if (pending) begin
                pending <= 0;
                out_valid <= 1;

                //increment pointer
                if (pointer == 14'd11999) begin
                    pointer <= 0;
                    buffer_filled <= 1;
                end
                else begin
                    pointer <= pointer + 1'b1;
                end

                //apply delay with overflow protection
                if (enable) begin

                    if (mixed_sample > 17'sd32767) begin
                        sample_out <= 16'sd32767;
                    end

                    else if (mixed_sample < -17'sd32768) begin
                        sample_out <= 16'sh8000;
                    end

                    else begin
                        sample_out <= mixed_sample[15:0];
                    end
                end

                //bypass effect
                else begin
                    sample_out <= dry_sample;
                end
            end
        end
    end

endmodule
