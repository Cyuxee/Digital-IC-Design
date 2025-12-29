module Mul_Mod (
    input  [22:0] A,
    input  [22:0] B,
    output [23:0] Z
);

wire [28:0] stage1_1;
wire [39:0] stage1_2;
wire [46:0] stage1_out;
wire [45:0] stage1_1_shifted;
wire [45:0] stage1_2_extended;

assign stage1_1 = A * B[22:17];
assign stage1_2 = A * B[16:0];
assign stage1_1_shifted = {stage1_1, 17'b0};
assign stage1_2_extended = {6'b0, stage1_2};

RCA #(46) RCA1(
	.x(stage1_1_shifted),
	.y(stage1_2_extended),
	.c_in(1'b0),
	.s(stage1_out[45:0]),
	.c_out(stage1_out[46])
);
//-------------------------------------------
wire [24:0] stage2_1;
wire [25:0] stage2_2;
wire [25:0] stage2_2_out;
wire stage2_2_cout;
wire [35:0] stage2_out;  
wire [23:0] V;
wire [34:0] concat1;
assign V = stage1_out[45:22];
assign concat1 = {stage2_1, V[9:0]};

RCA #(24) RCA2(
	.x(V),
	.y({10'b0, V[23:10]}),
	.c_in(1'b0),
	.s(stage2_1[23:0]),
	.c_out(stage2_1[24])
); 
RCA #(25) RCA3(
	.x({V, 1'b0}),
	.y({1'b0, V}),
	.c_in(1'b0),
	.s(stage2_2[24:0]),
	.c_out(stage2_2[25])
);
RCA #(26) RCA3_2(
	.x({3'b0,V[23:1]}),
	.y(stage2_2),
	.c_in(1'b0),
	.s(stage2_2_out[25:0]),
	.c_out(stage2_2_cout)
);
RCA #(35) RCA4(
	.x(concat1),
	.y({21'b0,stage2_2_out[25:12]}),
	.c_in(1'b0),
	.s(stage2_out[34:0]),
	.c_out(stage2_out[35])
);
//-------------------------------------------------------
wire [23:0] X;
wire [23:0] Y;
wire [23:0] W;
wire [23:0] Q;
wire [10:0] diff;
wire [23:0] XY_diff;
wire [23:0] Q_XY_diff;
assign Q = 24'd8380417;
assign diff = W[23:13] - W[10:0];

assign W = stage2_out[34:11];
assign X = {diff[10]^W[0], diff[9:0], W[12:0]};
assign Y = stage1_out[23:0];

assign XY_diff = Y - X;

wire borrow;

assign {borrow, Q_XY_diff} = {1'b0, XY_diff} - {1'b0,Q};

assign Z =(borrow == 1) ? XY_diff : Q_XY_diff;
    
endmodule
