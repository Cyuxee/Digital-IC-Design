`timescale 1ns / 10ps

module FourBankFIFO(
    input           clk,
    input           rst,
    input           wr_en_M0,
    input  [7:0]    data_in_M0,
    input           rd_en_M0,
    input  [1:0]    rd_id_M0,
    input           wr_en_M1,
    input  [7:0]    data_in_M1,
    input           rd_en_M1,
    input  [1:0]    rd_id_M1,
    output [7:0]    data_out_M0,
    output [7:0]    data_out_M1,
    output          valid_M0,
    output          valid_M1
);

    parameter BANK_NUM = 4;

    // Internal connections for FIFO banks
    wire [3:0] fifo_wr_en;
    wire [3:0] fifo_rd_en;
    wire [7:0] fifo_data_in [3:0];
    wire [7:0] fifo_data_out [3:0];
    wire [3:0] fifo_full;
    wire [3:0] fifo_empty;

    // Loop variable
    genvar i;
    generate
        for(i = 0; i < BANK_NUM; i = i + 1) begin : fifo_gen
            FIFO_sync fifo_inst (
                .clk        (clk), 
                .rst        (rst),
                .wr_en      (fifo_wr_en[i]),
                .rd_en      (fifo_rd_en[i]),
                .data_in    (fifo_data_in[i]),
                .data_out   (fifo_data_out[i]),
                .full       (fifo_full[i]),
                .empty      (fifo_empty[i])
            );
        end
    endgenerate

    /*================ Arbiter (Round-Robin) =================*/
    // Arbitration Policy: Round-Robin
    
    wire req0, req1;
    reg last_grant; // 0 for M0, 1 for M1
    reg gnt0, gnt1; // Combinational grant signals

    assign req0 = wr_en_M0 | rd_en_M0;
    assign req1 = wr_en_M1 | rd_en_M1;

    // Combinational Logic for Grant
    always @(*) begin
        gnt0 = 0;
        gnt1 = 0;
        case ({req1, req0})
            2'b01: gnt0 = 1;      // Only M0 requests
            2'b10: gnt1 = 1;      // Only M1 requests
            2'b11: begin          // Both request, check priority
                if (last_grant == 0) gnt1 = 1; // M0 was last, give to M1
                else                 gnt0 = 1; // M1 was last, give to M0
            end
            default: begin
                gnt0 = 0;
                gnt1 = 0;
            end
        endcase
    end

    // Update Priority (Sequential)
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            last_grant <= 1; // Reset priority (start with M0 having priority if desired)
        end else begin
            if (gnt0) last_grant <= 0;
            if (gnt1) last_grant <= 1;
        end
    end

    /*================ LRU Logic =================*/
    // Write Policy (LRU-Based Bank Selection)

    reg [1:0] lru_cnt [0:3]; // 2-bit counters for 4 banks
    reg [1:0] lru_bank;      // The selected bank index (Combinational)
    integer k;

    // Find the LRU Bank (Logic: The one with the HIGHEST counter value is LRU)
    // Assuming policy: Used bank -> 0, Others -> +1. Max value means "Not used for longest time".
    always @(*) begin
        lru_bank = 0; // default
        
        if (lru_cnt[0] >= lru_cnt[1] && lru_cnt[0] >= lru_cnt[2] && lru_cnt[0] >= lru_cnt[3]) 
            lru_bank = 0;
        else if (lru_cnt[1] >= lru_cnt[2] && lru_cnt[1] >= lru_cnt[3]) 
            lru_bank = 1;
        else if (lru_cnt[2] >= lru_cnt[3]) 
            lru_bank = 2;
        else 
            lru_bank = 3;
    end

    // Update LRU Counters (Sequential)
    // Update Rule: Only after successful write
    wire write_success;
    assign write_success = (gnt0 && wr_en_M0 && !fifo_full[lru_bank]) || 
                           (gnt1 && wr_en_M1 && !fifo_full[lru_bank]);

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            // Initialize with distinct values to avoid conflict at start
            lru_cnt[0] <= 3; 
            lru_cnt[1] <= 2; 
            lru_cnt[2] <= 1; 
            lru_cnt[3] <= 0;
        end else if (write_success) begin
            for (k = 0; k < 4; k = k + 1) begin
                if (k == lru_bank) begin
                    lru_cnt[k] <= 0; // Reset used bank
                end else begin
                    // Saturate counter at 3 to prevent overflow wrap-around
                    if (lru_cnt[k] != 2'b11) 
                        lru_cnt[k] <= lru_cnt[k] + 1;
                end
            end
        end
    end

    /*================ Control Signals & Data Path =================*/
    
    // --- Write Logic (Combinational) ---
    // Route wr_en to the specific LRU bank if granted and not full
    assign fifo_wr_en[0] = (lru_bank == 0) && write_success;
    assign fifo_wr_en[1] = (lru_bank == 1) && write_success;
    assign fifo_wr_en[2] = (lru_bank == 2) && write_success;
    assign fifo_wr_en[3] = (lru_bank == 3) && write_success;

    // Mux data input to FIFO
    wire [7:0] data_to_write;
    assign data_to_write = (gnt0) ? data_in_M0 : data_in_M1;

    assign fifo_data_in[0] = data_to_write;
    assign fifo_data_in[1] = data_to_write;
    assign fifo_data_in[2] = data_to_write;
    assign fifo_data_in[3] = data_to_write;

    // --- Read Logic (Combinational) ---
    // Read Policy (Bank-ID Directed)
    
    wire m0_read_valid, m1_read_valid;
    assign m0_read_valid = gnt0 && rd_en_M0 && !fifo_empty[rd_id_M0];
    assign m1_read_valid = gnt1 && rd_en_M1 && !fifo_empty[rd_id_M1];

    assign fifo_rd_en[0] = (m0_read_valid && rd_id_M0 == 0) || (m1_read_valid && rd_id_M1 == 0);
    assign fifo_rd_en[1] = (m0_read_valid && rd_id_M0 == 1) || (m1_read_valid && rd_id_M1 == 1);
    assign fifo_rd_en[2] = (m0_read_valid && rd_id_M0 == 2) || (m1_read_valid && rd_id_M1 == 2);
    assign fifo_rd_en[3] = (m0_read_valid && rd_id_M0 == 3) || (m1_read_valid && rd_id_M1 == 3);

    /*================ Output Response Logic =================*/
    // Because Synchronous FIFO has 1 cycle read latency, 
    // we must remember valid signal and read ID for the next cycle.

    reg        m0_valid_reg;
    reg [1:0]  m0_rd_id_reg;
    reg        m1_valid_reg;
    reg [1:0]  m1_rd_id_reg;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            m0_valid_reg <= 0;
            m1_valid_reg <= 0;
            m0_rd_id_reg <= 0;
            m1_rd_id_reg <= 0;
        end else begin
            // M0 Response
            if (m0_read_valid) begin
                m0_valid_reg <= 1;
                m0_rd_id_reg <= rd_id_M0;
            end else begin
                m0_valid_reg <= 0;
            end

            // M1 Response
            if (m1_read_valid) begin
                m1_valid_reg <= 1;
                m1_rd_id_reg <= rd_id_M1;
            end else begin
                m1_valid_reg <= 0;
            end
        end
    end

    // Route the data from the bank stored in the register (from previous cycle)
    assign valid_M0 = m0_valid_reg;
    assign data_out_M0 = fifo_data_out[m0_rd_id_reg];

    assign valid_M1 = m1_valid_reg;
    assign data_out_M1 = fifo_data_out[m1_rd_id_reg];

endmodule