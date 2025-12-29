module RCA #(
	parameter N=4
)(
	input  [N-1:0]   x,
	input  [N-1:0]   y,
	input 		c_in,
	output [N-1:0]   s,
	output     c_out
);
wire [N:0] c;
assign c[0] = c_in;
assign c_out = c[N];

genvar i;
generate
	for(i = 0; i < N; i = i+1) begin: FA_LOOP
		FA f(
			.x(x[i]), 
			.y(y[i]), 
			.c_in(c[i]), 
			.s(s[i]), 
			.c_out(c[i+1])
		);
	end
endgenerate

endmodule
