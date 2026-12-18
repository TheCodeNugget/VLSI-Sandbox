/* verilator lint_off WIDTH */
/* verilator lint_off PINMISSING */
/* verilator lint_off CASEOVERLAP */
/* verilator lint_off CASEINCOMPLETE */

module rv32i (
	clk,
	reset_n,
	instr_fetch_rd_data_i,
	instr_fetch_req_o,
	instr_fetch_addr_o,
	data_mem_rd_data_i,
	data_mem_wr_o,
	data_mem_req_o,
	data_mem_byte_en_o,
	data_mem_addr_o,
	data_mem_wr_data_o
);
	reg _sv2v_0;
	parameter RESET_PC = 32'h00001000;
	input wire clk;
	input wire reset_n;
	input wire [31:0] instr_fetch_rd_data_i;
	output wire instr_fetch_req_o;
	output wire [31:0] instr_fetch_addr_o;
	input wire [31:0] data_mem_rd_data_i;
	output wire data_mem_wr_o;
	output wire data_mem_req_o;
	output wire [1:0] data_mem_byte_en_o;
	output wire [31:0] data_mem_addr_o;
	output wire [31:0] data_mem_wr_data_o;
	reg reset_seen;
	reg [31:0] pc_q;
	wire [31:0] pc_next;
	wire [31:0] pc_next_seq;
	wire [31:0] fetch_instr;
	wire r_type;
	wire i_type;
	wire s_type;
	wire b_type;
	wire u_type;
	wire j_type;
	wire [4:0] dec_rs1_addr;
	wire [4:0] dec_rs2_addr;
	wire [4:0] dec_rd_addr;
	wire [6:0] dec_opcode;
	wire [2:0] dec_funct3;
	wire [6:0] dec_funct7;
	wire [31:0] dec_imm;
	reg [31:0] rf_wr_data_mux;
	wire [31:0] rf_rs1_data;
	wire [31:0] rf_rs2_data;
	wire ctrl_pc_sel;
	wire ctrl_op1_sel;
	wire ctrl_op2_sel;
	wire ctrl_data_req;
	wire ctrl_data_wr;
	wire ctrl_zero_extnd;
	wire ctrl_rf_wr_en;
	wire [1:0] ctrl_data_byte;
	wire [1:0] ctrl_rf_wr_src;
	wire [3:0] ctrl_alu_func;
	wire branch_taken;
	wire [31:0] alu_opa_mux;
	wire [31:0] alu_opb_mux;
	wire [31:0] alu_result;
	wire [31:0] dmem_rd_data;
	always @(posedge clk or negedge reset_n)
		if (~reset_n)
			reset_seen <= 1'b0;
		else
			reset_seen <= 1'b1;
	assign pc_next_seq = pc_q + 32'h00000004;
	assign pc_next = (branch_taken | ctrl_pc_sel ? {alu_result[31:1], 1'b0} : pc_next_seq);
	always @(posedge clk or negedge reset_n)
		if (~reset_n)
			pc_q <= RESET_PC;
		else if (reset_seen)
			pc_q <= pc_next;
	instr_fetch u_instr_fetch(
		.clk(clk),
		.reset_n(reset_n),
		.instr_pc_i(pc_q),
		.mem_rd_data_i(instr_fetch_rd_data_i),
		.instr_req_o(instr_fetch_req_o),
		.instr_addr_o(instr_fetch_addr_o),
		.instr_o(fetch_instr)
	);
	instr_decode u_instr_decoder(
		.instr_i(fetch_instr),
		.rs1_o(dec_rs1_addr),
		.rs2_o(dec_rs2_addr),
		.rd_o(dec_rd_addr),
		.op_o(dec_opcode),
		.funct3_o(dec_funct3),
		.funct7_o(dec_funct7),
		.r_type_o(r_type),
		.i_type_o(i_type),
		.s_type_o(s_type),
		.b_type_o(b_type),
		.u_type_o(u_type),
		.j_type_o(j_type),
		.instr_imm_o(dec_imm)
	);
	always @(*) begin
		if (_sv2v_0)
			;
		case (ctrl_rf_wr_src)
			2'd0: rf_wr_data_mux = alu_result;
			2'd1: rf_wr_data_mux = dmem_rd_data;
			2'd2: rf_wr_data_mux = dec_imm;
			2'd3: rf_wr_data_mux = pc_next_seq;
		endcase
	end
	register_file u_register_file(
		.clk(clk),
		.reset_n(reset_n),
		.rs1_addr_i(dec_rs1_addr),
		.rs2_addr_i(dec_rs2_addr),
		.wr_en_i(ctrl_rf_wr_en),
		.rd_addr_i(dec_rd_addr),
		.wr_data_i(rf_wr_data_mux),
		.rs1_data_o(rf_rs1_data),
		.rs2_data_o(rf_rs2_data)
	);
	controller u_controller(
		.funct7_bit5_i(dec_funct7[5]),
		.funct3_i(dec_funct3),
		.opcode_i(dec_opcode),
		.r_type_i(r_type),
		.i_type_i(i_type),
		.s_type_i(s_type),
		.b_type_i(b_type),
		.u_type_i(u_type),
		.j_type_i(j_type),
		.pc_sel_o(ctrl_pc_sel),
		.op1_sel_o(ctrl_op1_sel),
		.op2_sel_o(ctrl_op2_sel),
		.data_req_o(ctrl_data_req),
		.data_wr_o(ctrl_data_wr),
		.zero_extnd_o(ctrl_zero_extnd),
		.rf_wr_en_o(ctrl_rf_wr_en),
		.data_byte_o(ctrl_data_byte),
		.rf_wr_src_o(ctrl_rf_wr_src),
		.alu_func_o(ctrl_alu_func)
	);
	branch_controller u_branch_controller(
		.opr_a_i(rf_rs1_data),
		.opr_b_i(rf_rs2_data),
		.b_type_i(b_type),
		.funct3_i(dec_funct3),
		.branch_taken_o(branch_taken)
	);
	assign alu_opa_mux = (ctrl_op1_sel ? pc_q : rf_rs1_data);
	assign alu_opb_mux = (ctrl_op2_sel ? dec_imm : rf_rs2_data);
	alu u_alu(
		.opr_a_i(alu_opa_mux),
		.opr_b_i(alu_opb_mux),
		.op_sel_i(ctrl_alu_func),
		.alu_res_o(alu_result)
	);
	data_memory u_data_memory(
		.clk(clk),
		.reset_n(reset_n),
		.data_req_i(ctrl_data_req),
		.data_zero_extnd_i(ctrl_zero_extnd),
		.data_wr_i(ctrl_data_wr),
		.data_byte_en_i(ctrl_data_byte),
		.data_addr_i(alu_result),
		.data_wr_data_i(rf_rs2_data),
		.data_mem_req_o(data_mem_req_o),
		.data_mem_wr_o(data_mem_wr_o),
		.data_mem_byte_en_o(data_mem_byte_en_o),
		.data_mem_addr_o(data_mem_addr_o),
		.data_mem_wr_data_o(data_mem_wr_data_o),
		.mem_rd_data_i(data_mem_rd_data_i),
		.data_mem_rd_data_o(dmem_rd_data)
	);
	initial _sv2v_0 = 0;
endmodule
module instr_fetch (
	clk,
	reset_n,
	instr_pc_i,
	mem_rd_data_i,
	instr_req_o,
	instr_addr_o,
	instr_o
);
	input wire clk;
	input wire reset_n;
	input wire [31:0] instr_pc_i;
	input wire [31:0] mem_rd_data_i;
	output wire instr_req_o;
	output wire [31:0] instr_addr_o;
	output wire [31:0] instr_o;
	reg instr_req_q;
	always @(posedge clk or negedge reset_n)
		if (~reset_n)
			instr_req_q <= 1'b0;
		else
			instr_req_q <= 1'b1;
	assign instr_req_o = instr_req_q;
	assign instr_addr_o = instr_pc_i;
	assign instr_o = mem_rd_data_i;
endmodule
module instr_decode (
	instr_i,
	rs1_o,
	rs2_o,
	rd_o,
	op_o,
	funct3_o,
	funct7_o,
	r_type_o,
	i_type_o,
	s_type_o,
	b_type_o,
	u_type_o,
	j_type_o,
	instr_imm_o
);
	reg _sv2v_0;
	input wire [31:0] instr_i;
	output wire [4:0] rs1_o;
	output wire [4:0] rs2_o;
	output wire [4:0] rd_o;
	output wire [6:0] op_o;
	output wire [2:0] funct3_o;
	output wire [6:0] funct7_o;
	output wire r_type_o;
	output wire i_type_o;
	output wire s_type_o;
	output wire b_type_o;
	output wire u_type_o;
	output wire j_type_o;
	output wire [31:0] instr_imm_o;
	wire [4:0] rs1;
	wire [4:0] rs2;
	wire [4:0] rd;
	wire [6:0] op;
	wire [2:0] funct3;
	wire [6:0] funct7;
	wire [31:0] i_type_imm;
	wire [31:0] s_type_imm;
	wire [31:0] b_type_imm;
	wire [31:0] u_type_imm;
	wire [31:0] j_type_imm;
	reg [31:0] instr_imm;
	reg r_type;
	reg i_type;
	reg s_type;
	reg b_type;
	reg u_type;
	reg j_type;
	assign rs1 = instr_i[19:15];
	assign rs2 = instr_i[24:20];
	assign rd = instr_i[11:7];
	assign op = instr_i[6:0];
	assign funct3 = instr_i[14:12];
	assign funct7 = instr_i[31:25];
	assign i_type_imm = {{20 {instr_i[31]}}, instr_i[31:20]};
	assign s_type_imm = {{21 {instr_i[31]}}, instr_i[30:25], instr_i[11:7]};
	assign b_type_imm = {{20 {instr_i[31]}}, instr_i[7], instr_i[30:25], instr_i[11:8], 1'b0};
	assign u_type_imm = {instr_i[31:12], 12'h000};
	assign j_type_imm = {{12 {instr_i[31]}}, instr_i[19:12], instr_i[20], instr_i[30:21], 1'b0};
	always @(*) begin
		if (_sv2v_0)
			;
		case (op)
			7'h33: instr_imm = 32'h00000000;
			7'h03, 7'h13, 7'h67: instr_imm = i_type_imm;
			7'h23: instr_imm = s_type_imm;
			7'h63: instr_imm = b_type_imm;
			7'h37, 7'h17: instr_imm = u_type_imm;
			7'h6f: instr_imm = j_type_imm;
			default: instr_imm = 32'h00000000;
		endcase
	end
	always @(*) begin
		if (_sv2v_0)
			;
		r_type = 1'b0;
		i_type = 1'b0;
		s_type = 1'b0;
		b_type = 1'b0;
		u_type = 1'b0;
		j_type = 1'b0;
		case (op)
			7'h33: r_type = 1'b1;
			7'h03, 7'h13, 7'h67: i_type = 1'b1;
			7'h23: s_type = 1'b1;
			7'h63: b_type = 1'b1;
			7'h37, 7'h17: u_type = 1'b1;
			7'h6f: j_type = 1'b1;
			default:
				;
		endcase
	end
	assign rs1_o = rs1;
	assign rs2_o = rs2;
	assign rd_o = rd;
	assign op_o = op;
	assign funct3_o = funct3;
	assign funct7_o = funct7;
	assign instr_imm_o = instr_imm;
	assign r_type_o = r_type;
	assign i_type_o = i_type;
	assign s_type_o = s_type;
	assign b_type_o = b_type;
	assign u_type_o = u_type;
	assign j_type_o = j_type;
	initial _sv2v_0 = 0;
endmodule
module register_file (
	clk,
	reset_n,
	rs1_addr_i,
	rs2_addr_i,
	rs1_data_o,
	rs2_data_o,
	wr_en_i,
	rd_addr_i,
	wr_data_i
);
	input wire clk;
	input wire reset_n;
	input wire [4:0] rs1_addr_i;
	input wire [4:0] rs2_addr_i;
	output wire [31:0] rs1_data_o;
	output wire [31:0] rs2_data_o;
	input wire wr_en_i;
	input wire [4:0] rd_addr_i;
	input wire [31:0] wr_data_i;
	reg [1023:0] regfile;
	always @(posedge clk) regfile[0+:32] <= 32'h00000000;
	genvar _gv_i_1;
	generate
		for (_gv_i_1 = 1; _gv_i_1 < 32; _gv_i_1 = _gv_i_1 + 1) begin : genblk1
			localparam i = _gv_i_1;
			wire wr_en;
			assign wr_en = wr_en_i & (rd_addr_i == i[4:0]);
			always @(posedge clk)
				if (wr_en)
					regfile[i * 32+:32] <= wr_data_i;
		end
	endgenerate
	assign rs1_data_o = regfile[rs1_addr_i * 32+:32];
	assign rs2_data_o = regfile[rs2_addr_i * 32+:32];
endmodule
module alu (
	opr_a_i,
	opr_b_i,
	op_sel_i,
	alu_res_o
);
	reg _sv2v_0;
	input wire [31:0] opr_a_i;
	input wire [31:0] opr_b_i;
	input wire [3:0] op_sel_i;
	output wire [31:0] alu_res_o;
	wire [31:0] twos_comp_a;
	wire [31:0] twos_comp_b;
	reg [31:0] alu_result;
	assign twos_comp_a = (opr_a_i[31] ? ~opr_a_i + 32'h00000001 : opr_a_i);
	assign twos_comp_b = (opr_b_i[31] ? ~opr_b_i + 32'h00000001 : opr_b_i);
	always @(*) begin
		if (_sv2v_0)
			;
		alu_result = 32'h00000000;
		case (op_sel_i)
			4'd0: alu_result = opr_a_i + opr_b_i;
			4'd1: alu_result = opr_a_i - opr_b_i;
			4'd2: alu_result = opr_a_i << opr_b_i[4:0];
			4'd3: alu_result = opr_a_i >> opr_b_i[4:0];
			4'd4: alu_result = $signed(opr_a_i) >>> opr_b_i[4:0];
			4'd5: alu_result = opr_a_i | opr_b_i;
			4'd6: alu_result = opr_a_i & opr_b_i;
			4'd7: alu_result = opr_a_i ^ opr_b_i;
			4'd8: alu_result = {31'h00000000, opr_a_i < opr_b_i};
			4'd9:
				if (opr_a_i[31] == opr_b_i[31])
					alu_result = {31'h00000000, twos_comp_a < twos_comp_b};
				else
					alu_result = {31'h00000000, opr_a_i[31]};
			default: alu_result = 32'h00000000;
		endcase
	end
	assign alu_res_o = alu_result;
	initial _sv2v_0 = 0;
endmodule
module data_memory (
	clk,
	reset_n,
	data_req_i,
	data_zero_extnd_i,
	data_wr_i,
	data_byte_en_i,
	data_addr_i,
	data_wr_data_i,
	data_mem_req_o,
	data_mem_wr_o,
	data_mem_byte_en_o,
	data_mem_addr_o,
	data_mem_wr_data_o,
	mem_rd_data_i,
	data_mem_rd_data_o
);
	reg _sv2v_0;
	input wire clk;
	input wire reset_n;
	input wire data_req_i;
	input wire data_zero_extnd_i;
	input wire data_wr_i;
	input wire [1:0] data_byte_en_i;
	input wire [31:0] data_addr_i;
	input wire [31:0] data_wr_data_i;
	output wire data_mem_req_o;
	output wire data_mem_wr_o;
	output wire [1:0] data_mem_byte_en_o;
	output wire [31:0] data_mem_addr_o;
	output wire [31:0] data_mem_wr_data_o;
	input wire [31:0] mem_rd_data_i;
	output wire [31:0] data_mem_rd_data_o;
	reg [31:0] mem_rd_data_z_extend;
	reg [31:0] mem_rd_data_s_extend;
	wire [31:0] mem_rd_data_processed;
	always @(*) begin
		if (_sv2v_0)
			;
		case (data_byte_en_i)
			2'd0: mem_rd_data_z_extend = {24'h000000, mem_rd_data_i[7:0]};
			2'd1: mem_rd_data_z_extend = {16'h0000, mem_rd_data_i[15:0]};
			2'd3: mem_rd_data_z_extend = mem_rd_data_i;
			default: mem_rd_data_z_extend = 32'h00000000;
		endcase
		case (data_byte_en_i)
			2'd0: mem_rd_data_s_extend = {{24 {mem_rd_data_i[7]}}, mem_rd_data_i[7:0]};
			2'd1: mem_rd_data_s_extend = {{16 {mem_rd_data_i[15]}}, mem_rd_data_i[15:0]};
			2'd3: mem_rd_data_s_extend = mem_rd_data_i;
			default: mem_rd_data_s_extend = 32'h00000000;
		endcase
	end
	assign mem_rd_data_processed = (data_zero_extnd_i ? mem_rd_data_z_extend : mem_rd_data_s_extend);
	assign data_mem_wr_o = data_wr_i;
	assign data_mem_req_o = data_req_i;
	assign data_mem_addr_o = data_addr_i;
	assign data_mem_byte_en_o = data_byte_en_i;
	assign data_mem_wr_data_o = data_wr_data_i;
	assign data_mem_rd_data_o = mem_rd_data_processed;
	initial _sv2v_0 = 0;
endmodule
module controller (
	r_type_i,
	i_type_i,
	s_type_i,
	b_type_i,
	u_type_i,
	j_type_i,
	funct7_bit5_i,
	funct3_i,
	opcode_i,
	pc_sel_o,
	op1_sel_o,
	op2_sel_o,
	data_req_o,
	data_wr_o,
	zero_extnd_o,
	rf_wr_en_o,
	data_byte_o,
	rf_wr_src_o,
	alu_func_o
);
	reg _sv2v_0;
	input wire r_type_i;
	input wire i_type_i;
	input wire s_type_i;
	input wire b_type_i;
	input wire u_type_i;
	input wire j_type_i;
	input wire funct7_bit5_i;
	input wire [2:0] funct3_i;
	input wire [6:0] opcode_i;
	output wire pc_sel_o;
	output wire op1_sel_o;
	output wire op2_sel_o;
	output wire data_req_o;
	output wire data_wr_o;
	output wire zero_extnd_o;
	output wire rf_wr_en_o;
	output wire [1:0] data_byte_o;
	output wire [1:0] rf_wr_src_o;
	output wire [3:0] alu_func_o;
	wire [3:0] r_instr_code;
	wire [3:0] i_instr_code;
	reg [14:0] r_instr_ctrl;
	reg [14:0] i_instr_ctrl;
	reg [14:0] s_instr_ctrl;
	reg [14:0] b_instr_ctrl;
	reg [14:0] u_instr_ctrl;
	reg [14:0] j_instr_ctrl;
	wire [14:0] mux_instr_ctrl;
	assign r_instr_code = {funct7_bit5_i, funct3_i};
	always @(*) begin
		if (_sv2v_0)
			;
		r_instr_ctrl = 1'sb0;
		r_instr_ctrl[8] = 1'b1;
		case (r_instr_code)
			4'b0000: r_instr_ctrl[3-:4] = 4'd0;
			4'b1000: r_instr_ctrl[3-:4] = 4'd1;
			4'b0001: r_instr_ctrl[3-:4] = 4'd2;
			4'b0010: r_instr_ctrl[3-:4] = 4'd9;
			4'b0011: r_instr_ctrl[3-:4] = 4'd8;
			4'b0100: r_instr_ctrl[3-:4] = 4'd7;
			4'b0101: r_instr_ctrl[3-:4] = 4'd3;
			4'b1101: r_instr_ctrl[3-:4] = 4'd4;
			4'b0110: r_instr_ctrl[3-:4] = 4'd5;
			4'b0111: r_instr_ctrl[3-:4] = 4'd6;
			default: r_instr_ctrl[3-:4] = 4'd0;
		endcase
	end
	assign i_instr_code = {opcode_i[4], funct3_i};
	always @(*) begin
		if (_sv2v_0)
			;
		i_instr_ctrl = 1'sb0;
		i_instr_ctrl[8] = 1'b1;
		case (i_instr_code)
			4'b0000: begin
				i_instr_ctrl[11] = 1'b1;
				i_instr_ctrl[7-:2] = 2'd0;
				i_instr_ctrl[5-:2] = 2'd1;
			end
			4'b0001: begin
				i_instr_ctrl[11] = 1'b1;
				i_instr_ctrl[7-:2] = 2'd1;
				i_instr_ctrl[5-:2] = 2'd1;
			end
			4'b0010: begin
				i_instr_ctrl[11] = 1'b1;
				i_instr_ctrl[7-:2] = 2'd3;
				i_instr_ctrl[5-:2] = 2'd1;
			end
			4'b0100: begin
				i_instr_ctrl[11] = 1'b1;
				i_instr_ctrl[7-:2] = 2'd0;
				i_instr_ctrl[5-:2] = 2'd1;
				i_instr_ctrl[9] = 1'b1;
			end
			4'b0101: begin
				i_instr_ctrl[11] = 1'b1;
				i_instr_ctrl[7-:2] = 2'd1;
				i_instr_ctrl[5-:2] = 2'd1;
				i_instr_ctrl[9] = 1'b1;
			end
			4'b1000: i_instr_ctrl[3-:4] = 4'd0;
			4'b1010: i_instr_ctrl[3-:4] = 4'd9;
			4'b1011: i_instr_ctrl[3-:4] = 4'd8;
			4'b1100: i_instr_ctrl[3-:4] = 4'd7;
			4'b1110: i_instr_ctrl[3-:4] = 4'd5;
			4'b1111: i_instr_ctrl[3-:4] = 4'd6;
			4'b1001: i_instr_ctrl[3-:4] = 4'd2;
			4'b1101: i_instr_ctrl[3-:4] = (funct7_bit5_i ? 4'd4 : 4'd3);
			default: i_instr_ctrl = 1'sb0;
		endcase
		if (opcode_i == 7'h67) begin
			i_instr_ctrl[5-:2] = 2'd3;
			i_instr_ctrl[14] = 1'b1;
			i_instr_ctrl[3-:4] = 4'd0;
		end
	end
	always @(*) begin
		if (_sv2v_0)
			;
		s_instr_ctrl = 1'sb0;
		s_instr_ctrl[11] = 1'b1;
		s_instr_ctrl[10] = 1'b1;
		s_instr_ctrl[12] = 1'b1;
		case (funct3_i)
			3'b000: s_instr_ctrl[7-:2] = 2'd0;
			3'b001: s_instr_ctrl[7-:2] = 2'd1;
			3'b010: s_instr_ctrl[7-:2] = 2'd3;
			default: s_instr_ctrl = 1'sb0;
		endcase
	end
	always @(*) begin
		if (_sv2v_0)
			;
		b_instr_ctrl = 1'sb0;
		b_instr_ctrl[3-:4] = 4'd0;
		b_instr_ctrl[13] = 1'b1;
		b_instr_ctrl[12] = 1'b1;
	end
	always @(*) begin
		if (_sv2v_0)
			;
		u_instr_ctrl = 1'sb0;
		u_instr_ctrl[8] = 1'b1;
		case (opcode_i)
			7'b0010111: {u_instr_ctrl[12], u_instr_ctrl[13]} = 2'b11;
			7'b0110111: u_instr_ctrl[5-:2] = 2'd2;
			default: u_instr_ctrl = 1'sb0;
		endcase
	end
	always @(*) begin
		if (_sv2v_0)
			;
		j_instr_ctrl = 1'sb0;
		j_instr_ctrl[8] = 1'b1;
		j_instr_ctrl[5-:2] = 2'd3;
		j_instr_ctrl[12] = 1'b1;
		j_instr_ctrl[13] = 1'b1;
		j_instr_ctrl[14] = 1'b1;
	end
	assign mux_instr_ctrl = (r_type_i ? r_instr_ctrl : (i_type_i ? i_instr_ctrl : (s_type_i ? s_instr_ctrl : (b_type_i ? b_instr_ctrl : (u_type_i ? u_instr_ctrl : (j_type_i ? j_instr_ctrl : {15 {1'sb0}}))))));
	assign pc_sel_o = mux_instr_ctrl[14];
	assign op1_sel_o = mux_instr_ctrl[13];
	assign op2_sel_o = mux_instr_ctrl[12];
	assign alu_func_o = mux_instr_ctrl[3-:4];
	assign rf_wr_en_o = mux_instr_ctrl[8];
	assign data_req_o = mux_instr_ctrl[11];
	assign data_byte_o = mux_instr_ctrl[7-:2];
	assign data_wr_o = mux_instr_ctrl[10];
	assign zero_extnd_o = mux_instr_ctrl[9];
	assign rf_wr_src_o = mux_instr_ctrl[5-:2];
	initial _sv2v_0 = 0;
endmodule
module branch_controller (
	opr_a_i,
	opr_b_i,
	b_type_i,
	funct3_i,
	branch_taken_o
);
	reg _sv2v_0;
	input wire [31:0] opr_a_i;
	input wire [31:0] opr_b_i;
	input wire b_type_i;
	input wire [2:0] funct3_i;
	output wire branch_taken_o;
	reg branch_taken;
	wire [31:0] twos_comp_a;
	wire [31:0] twos_comp_b;
	assign twos_comp_a = (opr_a_i[31] ? ~opr_a_i + 32'h00000001 : opr_a_i);
	assign twos_comp_b = (opr_b_i[31] ? ~opr_b_i + 32'h00000001 : opr_b_i);
	always @(*) begin
		if (_sv2v_0)
			;
		branch_taken = 1'b0;
		case (funct3_i)
			3'b000: branch_taken = opr_a_i == opr_b_i;
			3'b001: branch_taken = opr_a_i != opr_b_i;
			3'b100:
				if (opr_a_i[31] == opr_b_i[31])
					branch_taken = twos_comp_a > twos_comp_b;
				else
					branch_taken = opr_a_i[31];
			3'b101:
				if (opr_a_i[31] == opr_b_i[31])
					branch_taken = twos_comp_a <= twos_comp_b;
				else
					branch_taken = opr_b_i[31];
			3'b110: branch_taken = opr_a_i < opr_b_i;
			3'b111: branch_taken = opr_a_i >= opr_b_i;
			default: branch_taken = 1'b0;
		endcase
	end
	assign branch_taken_o = branch_taken & b_type_i;
	initial _sv2v_0 = 0;
endmodule
