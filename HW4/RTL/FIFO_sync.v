module FIFO_sync(
    input             clk,
    input             rst,
    input             wr_en,
    input             rd_en,
    input      [7:0]  data_in,
    output            full,
    output            empty,
    output reg [7:0]  data_out
);

parameter FIFO_SIZE = 32;

reg [7:0] fifo_memory [0:FIFO_SIZE-1];
reg [4:0] front_ptr, tail_ptr;    
reg [5:0] counter;               

assign full  = (counter == FIFO_SIZE);
assign empty = (counter == 0);

always @(posedge clk or posedge rst) begin
    if (rst) begin
        front_ptr <= 0;
        tail_ptr  <= 0;
        counter   <= 0;
        data_out  <= 0;
    end
    else begin
        // ----------- Write -----------
        if (wr_en && !full) begin
            fifo_memory[tail_ptr] <= data_in;
            tail_ptr <= tail_ptr + 1;
            counter  <= counter + 1;
        end

        // ----------- Read -----------
        if (rd_en) begin
            if (!empty) begin
	    	data_out <= fifo_memory[front_ptr];
            	front_ptr <= front_ptr + 1;
            	counter   <= counter - 1;
	    end
            else begin
		data_out <= 0;
	    end        
	end
    end
end

endmodule
