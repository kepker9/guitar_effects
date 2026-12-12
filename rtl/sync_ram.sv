// sync_ram module
// single-port on-chip RAM, inferred into M10K blocks by Intel Quartus Prime
// read latency = 1 clk cycle
// rdata is undefined on a write cycle (write_en == 1'b1)
module sync_ram #(
    parameter int DATA_WIDTH = 16, // audio is 16b
    parameter int ADDR_WIDTH = 9   // default for convolution
) (
    input  logic                  clk,
    input  logic                  write_en,
    input  logic [ADDR_WIDTH-1:0] addr,
    input  logic [DATA_WIDTH-1:0] wdata,
    output logic [DATA_WIDTH-1:0] rdata
);
    logic [DATA_WIDTH-1:0] mem [0:2**ADDR_WIDTH-1]; // 2D memory array

    always_ff @(posedge clk) begin
        if (write_en) mem[addr] <= wdata;
        rdata <= mem[addr];
    end

endmodule 