// convolve.sv
// AI-GENERATED SKELETON (Claude, 2026-12-11): module structure, state
// machine transitions and memory hookup. TODO sections are for the team.
module convolve #(
    parameter int N          = 512,
    parameter int ADDR_WIDTH = 9,                // buffer = 512 entries
    parameter     COEF_FILE  = "../mif/cab.hex"
) (
	input  logic clk,
	input  logic rst,
	input  logic enable,
	
	input  logic signed [15:0] sample_in,
	input  logic               sample_valid,
	
	output logic signed [15:0] sample_out,
	output logic               out_valid
);
    localparam int ACC_WIDTH = 32 + $clog2(N);      // 41 bits for N = 512

    // states
    typedef enum logic [2:0] {IDLE, WRITE, RUN, DRAIN, OUTPUT} state_t;
    state_t state;

    // ---------------- counters / pointers ----------------
    logic [ADDR_WIDTH-1:0] wp;      // write pointer: where x[n] goes
    logic [ADDR_WIDTH-1:0] k;       // tap index during RUN

    // RAM and ROM
    logic                  ram_we;  // RAM write enable
    logic [ADDR_WIDTH-1:0] ram_addr;
    logic signed [15:0]    x_rd;    // x[n-k], valid 1 cycle after ram_addr
    logic [ADDR_WIDTH-1:0] rom_addr;
    logic signed [15:0]    h_rd;    // h[k],   valid 1 cycle after rom_addr

    sync_ram #(.ADDR_WIDTH(ADDR_WIDTH)) ram0 (
        .clk(clk), .write_en(ram_we), .addr(ram_addr),
        .wdata(sample_in), .rdata(x_rd)
    );

    sync_rom #(.ADDR_WIDTH(ADDR_WIDTH), .INIT_FILE(COEF_FILE)) rom0 (
        .clk(clk), .addr(rom_addr), .rdata(h_rd)
    );

    // memory control, decided by state
    always_comb begin
        ram_we   = (state == WRITE);
        ram_addr = (state == WRITE) ? wp : (wp - k);
        rom_addr = k;
    end

    // ---------------- MAC datapath ----------------
    logic signed [ACC_WIDTH-1:0] acc;
    logic                        mac_en;   // TODO: 1 the cycle AFTER each RUN cycle
                                           //       (data arrives 1 cycle late)

    // TODO: product of x_rd and h_rd (signed, 32 bits)
    // TODO: saturation of (acc >>> 15) to 16 bits, for OUTPUT

    // ---------------- FSM + datapath registers ----------------
    always_ff @(posedge clk) begin
        if (reset || !enable) begin
            state      <= IDLE;
            wp         <= '0;
            k          <= '0;
            acc        <= '0;
            mac_en     <= 1'b0;
            out_valid  <= 1'b0;
            sample_out <= '0;
        end else begin
            out_valid <= 1'b0;             // default: one-cycle pulse

            // TODO: mac_en pipeline register
            // TODO: if (mac_en) acc <= acc + product;

            case (state)
                IDLE: begin
                    if (sample_valid) state <= WRITE;
                end

                WRITE: begin               // x[n] written to RAM at wp this cycle
                    k     <= '0;
                    acc   <= ACC_WIDTH'b0
                    state <= RUN;
                end

                RUN: begin                 // addresses for tap k issued this cycle
                    if (k == N - 1) state <= DRAIN;
                    else            k     <= k + 1'b1;
                end

                DRAIN: begin               // last product reaches acc
                    // TODO: how many cycles? (1 if product is not registered)
                    state <= OUTPUT;
                end

                OUTPUT: begin
                    // TODO: sample_out <= saturated (acc >>> 15)
                    out_valid <= 1'b1;
                    wp        <= wp + 1'b1;
                    state     <= IDLE;
                end

                default: state <= IDLE;
            endcase
        end
    end

endmodule