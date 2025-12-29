`timescale 1ns/10ps
module LBP ( 
    input         clk       , 
    input         reset     , 
    output reg [13:0] RGB_addr  , 
    output reg        RGB_req   , 
    input          RGB_ready , 
    input  reg [23:0] RGB_data  ,
    output reg [13:0] lbp_addr  , 
    output reg        lbp_valid , 
    output reg  [7:0]  lbp_data  , 
    output reg [13:0] gray_addr , //
    output reg        gray_valid, // 
    output reg [7:0]  gray_data , // 
    output reg     finish
);
parameter WIDTH = 128, 
	  HEIGHT = 128;
parameter TOTAL_PIXEL = WIDTH * HEIGHT;
parameter IDLE = 3'b000, 
	  GRAY_READY = 3'b001, 
          GRAY_PROCESS = 3'b010, 
   	  GRAY_FINISH = 3'b011,
	  LBP_READY = 3'b100,
	  LBP_PROCESS = 3'b101,
	  LBP_FINISH = 3'b110;
reg [2:0] state, next_state; 
reg [9:0] gray_sum;
reg [7:0] gray_mem [0:TOTAL_PIXEL-1];
always @(posedge clk or posedge reset) begin
	if (gray_valid)
		gray_mem[gray_addr] <= gray_data;
	if (reset) begin
		state = IDLE;
		finish = 0;
		RGB_addr = 0;
		lbp_addr = 0;
		lbp_valid = 0;
		gray_addr = 0;
		gray_valid = 0;
	end 
	else
		state = next_state;
end
always @(RGB_ready or state) begin
	case (state)
		IDLE: begin
			if (RGB_ready == 1)
				next_state = GRAY_READY;
			else
				next_state = IDLE;
		end
		GRAY_READY: begin
			if (gray_addr == TOTAL_PIXEL-1)
				next_state = GRAY_FINISH;
			else
				next_state = GRAY_PROCESS;
		end
		GRAY_PROCESS: next_state = GRAY_READY;
		GRAY_FINISH: next_state = LBP_READY;
		LBP_READY: begin
			if (lbp_addr == TOTAL_PIXEL-129)
				next_state = LBP_FINISH;
			else
				next_state = LBP_PROCESS;
		end
		LBP_PROCESS: next_state = LBP_READY;
		LBP_FINISH: next_state = LBP_FINISH;
	endcase
end
always @(state) begin
	case (state) 
		GRAY_READY: begin
			RGB_req = 1;
			if (gray_valid) begin
				gray_valid = 0;
				gray_addr = gray_addr + 1;
			end
		end
		GRAY_PROCESS: begin
			gray_sum = RGB_data[23:16] + RGB_data[15:8] + RGB_data[7:0];
			gray_data = gray_sum / 3; 
			gray_valid = 1;
			RGB_addr = RGB_addr + 1;
		end
		GRAY_FINISH: RGB_req = 0;
		LBP_READY: begin
			if (lbp_addr < 129)
				lbp_addr = 129;
			if (lbp_valid) begin
				lbp_valid = 0;
				lbp_addr = lbp_addr + 1;
			end
		end
		LBP_PROCESS: begin
			if (lbp_addr % 128 == 0 || lbp_addr % 128 == 127) 
				lbp_data = 0;
			else begin
				lbp_data = {
    					(gray_mem[lbp_addr+129] >= gray_mem[lbp_addr]),
   					(gray_mem[lbp_addr+128] >= gray_mem[lbp_addr]),
   					(gray_mem[lbp_addr+127] >= gray_mem[lbp_addr]),
   					(gray_mem[lbp_addr+1]   >= gray_mem[lbp_addr]),
    					(gray_mem[lbp_addr-1]   >= gray_mem[lbp_addr]),
    					(gray_mem[lbp_addr-127] >= gray_mem[lbp_addr]),
    					(gray_mem[lbp_addr-128] >= gray_mem[lbp_addr]),
    					(gray_mem[lbp_addr-129] >= gray_mem[lbp_addr])
				};
 			end
			lbp_valid = 1;
		end
		LBP_FINISH: finish = 1;
	endcase
end
endmodule