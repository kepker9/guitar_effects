// sync_rom module
// single-port on-chip ROM, inferred into M10K blocks by Intel Quartus Prime
// read latency = 1 clk cycle
// contents loaded from INIT_FILE at compile time.
// one 16-bit hex word per line, two's complement, 2^ADDR_WIDTH lines
module sync_rom #(
    parameter int    DATA_WIDTH = 16, // audio is 16b
    parameter int    ADDR_WIDTH = 9,  // default for convolution
    parameter string INIT_FILE  = "../mif/cab_9db.hex"
) (
    input  logic                  clk,
    input  logic [ADDR_WIDTH-1:0] addr,
    output logic [DATA_WIDTH-1:0] rdata
);
    logic [DATA_WIDTH-1:0] mem [0:2**ADDR_WIDTH-1]; // 2D memory array

    initial $readmemh("../mif/cab_9db.hex", mem); // store ROM data

    always_ff @(posedge clk) begin
        rdata <= mem[addr];
    end

endmodule 