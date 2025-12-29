module FA(
	input 	   x,
	input 	   y,
	input 	c_in,
	output     s, 
	output  c_out
);
wire pre_sum;
wire pre_c;
wire post_c;
HA h1(.x(x), .y(y), .s(pre_sum), .c(pre_c));
HA h2(.x(c_in), .y(pre_sum), .s(s), .c(post_c));
assign c_out = pre_c | post_c;

endmodule

