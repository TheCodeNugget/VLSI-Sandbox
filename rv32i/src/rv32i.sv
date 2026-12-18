package common_pkg;

    // Instruction Types
    typedef enum logic [6:0] {  
        R_TYPE      = 7'h33,
        I_TYPE_0    = 7'h03,
        I_TYPE_1    = 7'h13,
        I_TYPE_2    = 7'h67,
        S_TYPE      = 7'h23,
        B_TYPE      = 7'h63,
        U_TYPE_0    = 7'h37,
        U_TYPE_1    = 7'h17,
        J_TYPE      = 7'h6F
    } riscv_op_t;

    // ALU Operations
    typedef enum logic [3:0] {
        ALU_ADD,
        ALU_SUB,
        ALU_SLL,
        ALU_SRL,
        ALU_SRA,
        ALU_OR,
        ALU_AND,
        ALU_XOR,
        ALU_SLTU,
        ALU_SLT
    } alu_op_t;

    // Memory Access Types
    typedef enum logic [1:0] {
        BYTE,
        HALF,
        RSVD,
        WORD
    } mem_access_t;

    // R-Type Instructions
    // Format: {funct7[5], funct3}
    typedef enum logic [3:0] {
        ADD		= 4'b0000,
        SUB		= 4'b1000,
        SLL		= 4'b0001,
        SLT		= 4'b0010,
        SLTU 	= 4'b0011,
        XOR		= 4'b0100,
        SRL		= 4'b0101,
        SRA		= 4'b1101,
        OR		= 4'b0110,
        AND		= 4'b0111
    } r_inst_t;

    // I-Type Instruction
    // Format: {opcode[4], funct3}
    typedef enum logic [3:0] {
        LB		= 4'b0000,
        LH		= 4'b0001,
        LW		= 4'b0010,
        LBU		= 4'b0100,
        LHU		= 4'b0101,
        ADDI	= 4'b1000,
        SLTI	= 4'b1010,
        SLTIU	= 4'b1011,
        XORI	= 4'b1100,
        ORI		= 4'b1110,
        ANDI	= 4'b1111,
        SLLI	= 4'b1001,
        SRXI	= 4'b1101
    } i_inst_t;
  
    // S-Type Instruction
    typedef enum logic [2:0] {
        SB		= 3'b000,
        SH		= 3'b001,
        SW		= 3'b010
    } s_inst_t;
  
    // B-Type Instruction
    typedef enum logic [2:0] {
        BEQ		=	3'b000,
        BNE		=	3'b001,
        BLT		=	3'b100,
        BGE		=	3'b101,
        BLTU	=	3'b110,
        BGEU	=	3'b111
    } b_inst_t;
  
    // U-Type Instruction
    typedef enum logic [6:0] {
        AUIPC	= 7'b0010111,
        LUI		= 7'b0110111
    } u_inst_t;
  
    // j-Type Instruction
    typedef enum logic [5:0] {
        JAL 	= 6'h3
    } j_inst_t;
  
    // Register File Write Source
    typedef enum logic [1:0] {
        ALU,
        MEM,
        IMM,
        PC
    } rf_wr_src_t;
  
    // Instruction Control Packet
    typedef struct packed {
        logic 		pc_sel;
        logic		op1_sel;
        logic		op2_sel;
        logic		data_req;
        logic		data_wr;
        logic		zero_extnd;
        logic		rf_wr_en;
        logic [1:0]	data_byte;
        logic [1:0]	rf_wr_src;
        logic [3:0] alu_func;
    } ctrl_packet_t;

endpackage

module rv32i import common_pkg::*; #(
    parameter RESET_PC = 32'h1000
    ) (
    input   logic   clk,
    input   logic   reset_n,

    // Instruction Fetch Interface
    input   logic [31:0]    instr_fetch_rd_data_i,
    output  logic           instr_fetch_req_o,
    output  logic [31:0]    instr_fetch_addr_o,

    // Data Memory Interface
    input   logic [31:0]    data_mem_rd_data_i,
    output  logic           data_mem_wr_o,
    output  logic           data_mem_req_o,
    output  logic [1:0]     data_mem_byte_en_o,
    output  logic [31:0]    data_mem_addr_o,
    output  logic [31:0]    data_mem_wr_data_o
    );

    // --------------------------------------------------------
    // Internal Signal List
    // --------------------------------------------------------
    
    // Top Level Signals
    logic           reset_seen;
    logic [31:0]	pc_q, pc_next, pc_next_seq;

    // Instruction Fetch Signals
    logic [31:0]    fetch_instr;

    // Instruction Decode Signals
    logic           r_type, i_type, s_type, b_type, u_type, j_type;
    logic [4:0]     dec_rs1_addr, dec_rs2_addr, dec_rd_addr;
    logic [6:0]     dec_opcode;
    logic [2:0]     dec_funct3;
    logic [6:0]     dec_funct7;
    logic [31:0]    dec_imm;

    // Register File Signals
    logic [31:0]    rf_wr_data_mux;
    logic [31:0]    rf_rs1_data, rf_rs2_data;

    // Control Unit Signals
    logic           ctrl_pc_sel;
    logic           ctrl_op1_sel;
    logic           ctrl_op2_sel;
    logic           ctrl_data_req;
    logic           ctrl_data_wr;
    logic           ctrl_zero_extnd;
    logic           ctrl_rf_wr_en;
    logic [1:0]     ctrl_data_byte;
    logic [1:0]     ctrl_rf_wr_src;
    logic [3:0]     ctrl_alu_func;


    // Branch Controller Signals
    logic           branch_taken;

    // ALU Signals
    logic [31:0]    alu_opa_mux, alu_opb_mux;
    logic [31:0]    alu_result;

    // Data Memory Signals
    logic [31:0]    dmem_rd_data;

    // --------------------------------------------------------
    // Top Level Logic
    // --------------------------------------------------------
    always_ff @(posedge clk or negedge reset_n) begin
        if (~reset_n) reset_seen <= 1'b0;
        else reset_seen <= 1'b1;
    end

    assign pc_next_seq = pc_q + 32'h4;
    assign pc_next = (branch_taken | ctrl_pc_sel) ? {alu_result[31:1], 1'b0} : pc_next_seq;
    always_ff @(posedge clk or negedge reset_n) begin
        if (~reset_n) pc_q <= RESET_PC;
        else if (reset_seen) pc_q <= pc_next;
    end

    // --------------------------------------------------------
    // Instruction Fetch
    // --------------------------------------------------------

    instr_fetch u_instr_fetch (
        .clk                    (clk),
        .reset_n                (reset_n),
        .instr_pc_i             (pc_q),
        .mem_rd_data_i          (instr_fetch_rd_data_i),
        .instr_req_o            (instr_fetch_req_o),
        .instr_addr_o           (instr_fetch_addr_o),
        .instr_o                (fetch_instr)
    );

    // --------------------------------------------------------
    // Instruction Decode
    // --------------------------------------------------------
    
    instr_decode u_instr_decoder (
        .instr_i                (fetch_instr),
        .rs1_o                  (dec_rs1_addr),
        .rs2_o                  (dec_rs2_addr),
        .rd_o                   (dec_rd_addr),
        .op_o                   (dec_opcode),
        .funct3_o               (dec_funct3),
        .funct7_o               (dec_funct7),
        .r_type_o               (r_type),
        .i_type_o               (i_type),
        .s_type_o               (s_type),
        .b_type_o               (b_type),
        .u_type_o               (u_type),
        .j_type_o               (j_type),
        .instr_imm_o            (dec_imm)
    );

    // --------------------------------------------------------
    // Register File
    // --------------------------------------------------------

    always_comb begin
        case(ctrl_rf_wr_src)
            ALU:    rf_wr_data_mux = alu_result;
            MEM:    rf_wr_data_mux = dmem_rd_data;
            IMM:    rf_wr_data_mux = dec_imm;
            PC:     rf_wr_data_mux = pc_next_seq;
        endcase
    end

    register_file u_register_file (
        .clk                    (clk),
        .reset_n                (reset_n),
        .rs1_addr_i             (dec_rs1_addr),
        .rs2_addr_i             (dec_rs2_addr),
        .wr_en_i                (ctrl_rf_wr_en),
        .rd_addr_i              (dec_rd_addr),
        .wr_data_i              (rf_wr_data_mux),
        .rs1_data_o             (rf_rs1_data),
        .rs2_data_o             (rf_rs2_data)
    );

    // --------------------------------------------------------
    // Control Unit
    // --------------------------------------------------------

    controller u_controller (
        .funct7_bit5_i          (dec_funct7[5]),
        .funct3_i               (dec_funct3),
        .opcode_i               (dec_opcode),
        .r_type_i               (r_type),
        .i_type_i               (i_type),
        .s_type_i               (s_type),
        .b_type_i               (b_type),
        .u_type_i               (u_type),
        .j_type_i               (j_type),
        .pc_sel_o               (ctrl_pc_sel),
        .op1_sel_o              (ctrl_op1_sel),
        .op2_sel_o              (ctrl_op2_sel),
        .data_req_o             (ctrl_data_req),
        .data_wr_o              (ctrl_data_wr),
        .zero_extnd_o           (ctrl_zero_extnd),
        .rf_wr_en_o             (ctrl_rf_wr_en),
        .data_byte_o            (ctrl_data_byte),
        .rf_wr_src_o            (ctrl_rf_wr_src),
        .alu_func_o             (ctrl_alu_func)
    );

    // --------------------------------------------------------
    // Branch Control
    // --------------------------------------------------------

    branch_controller u_branch_controller (
        .opr_a_i                (rf_rs1_data),
        .opr_b_i                (rf_rs2_data),
        .b_type_i               (b_type),
        .funct3_i               (dec_funct3),
        .branch_taken_o         (branch_taken)
    );

    // --------------------------------------------------------
    // ALU
    // --------------------------------------------------------

    assign alu_opa_mux = (ctrl_op1_sel) ? pc_q : rf_rs1_data;
    assign alu_opb_mux = (ctrl_op2_sel) ? dec_imm : rf_rs2_data;

    alu u_alu (
        .opr_a_i                (alu_opa_mux),
        .opr_b_i                (alu_opb_mux),
        .op_sel_i               (ctrl_alu_func),
        .alu_res_o              (alu_result)
    );

    // --------------------------------------------------------
    // Data Memory
    // --------------------------------------------------------

    data_memory u_data_memory (
        .clk                    (clk),
        .reset_n                (reset_n),
        .data_req_i             (ctrl_data_req),
        .data_zero_extnd_i      (ctrl_zero_extnd),
        .data_wr_i              (ctrl_data_wr),
        .data_byte_en_i         (ctrl_data_byte),
        .data_addr_i            (alu_result),
        .data_wr_data_i         (rf_rs2_data),
        .data_mem_req_o         (data_mem_req_o),
        .data_mem_wr_o          (data_mem_wr_o),
        .data_mem_byte_en_o     (data_mem_byte_en_o),
        .data_mem_addr_o        (data_mem_addr_o),
        .data_mem_wr_data_o     (data_mem_wr_data_o),
        .mem_rd_data_i          (data_mem_rd_data_i),
        .data_mem_rd_data_o     (dmem_rd_data)
    );

endmodule

module instr_fetch (
    input   logic     clk,
    input   logic     reset_n,

    input   logic [31:0]    instr_pc_i,     // Program Counter Input
    input   logic [31:0]    mem_rd_data_i,  // Returned Instruction

    output  logic           instr_req_o,    // Instruction Request Flag
    output  logic [31:0]    instr_addr_o,   // Instruction Request Address
    output  logic [31:0]    instr_o         // Instruction Output
    );

    logic instr_req_q;

    always_ff @(posedge clk or negedge reset_n) begin
        if (~reset_n) instr_req_q <= 1'b0;
        else instr_req_q <= 1'b1;
    end

    assign instr_req_o  = instr_req_q;
    assign instr_addr_o = instr_pc_i;
    assign instr_o      = mem_rd_data_i;

endmodule

module instr_decode import common_pkg::*; (
    input   logic [31:0]    instr_i,
    output  logic [4:0]     rs1_o,
    output  logic [4:0]     rs2_o,
    output  logic [4:0]     rd_o,
    output  logic [6:0]     op_o,
    output  logic [2:0]     funct3_o,
    output  logic [6:0]     funct7_o,
    output  logic           r_type_o,
    output  logic           i_type_o,
    output  logic           s_type_o,
    output  logic           b_type_o,
    output  logic           u_type_o,
    output  logic           j_type_o,
    output  logic [31:0]    instr_imm_o
    );

    // --------------------------------------------------------
    // Internal Signal List
    // --------------------------------------------------------
    logic [4:0] rs1;
    logic [4:0] rs2;
    logic [4:0] rd;
    logic [6:0] op;
    logic [2:0] funct3;
    logic [6:0] funct7;

    logic [31:0] i_type_imm;
    logic [31:0] s_type_imm;
    logic [31:0] b_type_imm;
    logic [31:0] u_type_imm;
    logic [31:0] j_type_imm;
    logic [31:0] instr_imm;

    logic r_type;
    logic i_type;
    logic s_type;
    logic b_type;
    logic u_type;
    logic j_type;


    // --------------------------------------------------------
    // Field Assignments
    // --------------------------------------------------------
    assign rs1      = instr_i[19:15];
    assign rs2      = instr_i[24:20];
    assign rd       = instr_i[11:7];
    assign op       = instr_i[6:0];
    assign funct3   = instr_i[14:12];
    assign funct7   = instr_i[31:25];

    assign i_type_imm = {{20{instr_i[31]}}, instr_i[31:20]};
    assign s_type_imm = {{21{instr_i[31]}}, instr_i[30:25], instr_i[11:7]};
    assign b_type_imm = {{20{instr_i[31]}}, instr_i[7], instr_i[30:25], instr_i[11:8], 1'b0};
    assign u_type_imm = {instr_i[31:12], 12'h0};
    assign j_type_imm = {{12{instr_i[31]}}, instr_i[19:12], instr_i[20], instr_i[30:21], 1'b0};

    // --------------------------------------------------------
    // Instruction Type Multiplexing
    // --------------------------------------------------------

    always_comb begin
        case (op)
            R_TYPE:     instr_imm = 32'h0;
            I_TYPE_0,
            I_TYPE_1,
            I_TYPE_2:   instr_imm = i_type_imm;
            S_TYPE:     instr_imm = s_type_imm;
            B_TYPE:     instr_imm = b_type_imm;
            U_TYPE_0,
            U_TYPE_1:   instr_imm = u_type_imm;
            J_TYPE:     instr_imm = j_type_imm;
            default:    instr_imm = 32'h0;
        endcase
    end

    always_comb begin
        r_type = 1'b0;
        i_type = 1'b0;
        s_type = 1'b0;
        b_type = 1'b0;
        u_type = 1'b0;
        j_type = 1'b0;

        case (op)
            R_TYPE:     r_type = 1'b1;
            I_TYPE_0,
            I_TYPE_1,
            I_TYPE_2:   i_type = 1'b1;
            S_TYPE:     s_type = 1'b1;
            B_TYPE:     b_type = 1'b1;
            U_TYPE_0,
            U_TYPE_1:   u_type = 1'b1;
            J_TYPE:     j_type = 1'b1;
            default;
        endcase
    end

    // --------------------------------------------------------
    // Output Assignments
    // --------------------------------------------------------
    assign rs1_o    = rs1;
    assign rs2_o    = rs2;
    assign rd_o     = rd;
    assign op_o     = op;
    assign funct3_o = funct3;
    assign funct7_o = funct7;

    assign instr_imm_o = instr_imm;

    assign r_type_o = r_type;
    assign i_type_o = i_type;
    assign s_type_o = s_type;
    assign b_type_o = b_type;
    assign u_type_o = u_type;
    assign j_type_o = j_type;

endmodule

module register_file (
    input   logic   clk,
    input   logic   reset_n,

    // Read Interface
    input   logic [4:0]     rs1_addr_i,
    input   logic [4:0]     rs2_addr_i,

    output  logic [31:0]    rs1_data_o,
    output  logic [31:0]    rs2_data_o,

    // Write Interface
    input   logic           wr_en_i,
    input   logic [4:0]     rd_addr_i,
    input   logic [31:0]    wr_data_i
    );

    // 2D-Array Register File
    logic [31:0] [31:0] regfile;

    // Hardwire X0 to 0 As described by ISA
    always_ff @(posedge clk) begin
        regfile[0] <= 32'h0;
    end

    // Generate Block for rest of the registers
    generate
        for (genvar i = 1; i < 32; i++) begin
            logic wr_en;
            assign wr_en = wr_en_i & (rd_addr_i == i[4:0]);
            always_ff @(posedge clk) begin
                if (wr_en) regfile[i] <= wr_data_i;
            end
        end
    endgenerate

    // Read Outputs
    assign rs1_data_o = regfile[rs1_addr_i];
    assign rs2_data_o = regfile[rs2_addr_i];

endmodule

module alu import common_pkg::*; (
    // Source operands
    input   logic [31:0] opr_a_i,
    input   logic [31:0] opr_b_i,

    // ALU Operation
    input   logic [3:0]  op_sel_i,

    // ALU output
    output  logic [31:0] alu_res_o
    );

    // --------------------------------------------------------
    // Internal Signal List
    // --------------------------------------------------------

    logic [31:0] twos_comp_a;
    logic [31:0] twos_comp_b;
    logic [31:0] alu_result;

    // --------------------------------------------------------
    // ALU Logic
    // --------------------------------------------------------
    
    assign twos_comp_a = opr_a_i[31] ? ~opr_a_i + 32'h1 : opr_a_i;
    assign twos_comp_b = opr_b_i[31] ? ~opr_b_i + 32'h1 : opr_b_i;

    always_comb begin
        alu_result = 32'h0;
        case (op_sel_i)
            ALU_ADD:    alu_result = opr_a_i + opr_b_i;
            ALU_SUB: 	alu_result = opr_a_i - opr_b_i;
            ALU_SLL:	alu_result = opr_a_i << opr_b_i[4:0];
            ALU_SRL: 	alu_result = opr_a_i >> opr_b_i[4:0];
            ALU_SRA: 	alu_result = $signed(opr_a_i) >>> opr_b_i[4:0];
            ALU_OR:     alu_result = opr_a_i | opr_b_i;
            ALU_AND: 	alu_result = opr_a_i & opr_b_i;
            ALU_XOR:	alu_result = opr_a_i ^ opr_b_i;
            ALU_SLTU:   alu_result = {31'h0, (opr_a_i < opr_b_i)};
            ALU_SLT: 	begin
                if (opr_a_i[31] == opr_b_i[31]) alu_result = {31'h0, twos_comp_a < twos_comp_b};
                else alu_result = {31'h0, opr_a_i[31]};
            end
            default: alu_result = 32'h0;
        endcase
    end

    // --------------------------------------------------------
    // Output Assignments
    // --------------------------------------------------------
  
    assign alu_res_o = alu_result;
  
endmodule

module data_memory import common_pkg::*; (
    input   logic   clk,
    input   logic   reset_n,
    
    // Instruction Control Interface
    input   logic           data_req_i,
    input   logic           data_zero_extnd_i,
    input   logic           data_wr_i,
    input   logic [1:0]     data_byte_en_i,
    input   logic [31:0]    data_addr_i,
    input   logic [31:0]    data_wr_data_i,

    // Memory Unit Interface
    output  logic           data_mem_req_o,
    output  logic           data_mem_wr_o,
    output  logic [1:0]     data_mem_byte_en_o,
    output  logic [31:0]    data_mem_addr_o,
    output  logic [31:0]	data_mem_wr_data_o,
    input   logic [31:0]    mem_rd_data_i,

    // Data output
    output  logic [31:0]    data_mem_rd_data_o
    );

    // --------------------------------------------------------
    // Internal Signal List
    // --------------------------------------------------------

    logic [31:0] mem_rd_data_z_extend;
    logic [31:0] mem_rd_data_s_extend;
    logic [31:0] mem_rd_data_processed;

    // --------------------------------------------------------
    // Data Handling
    // --------------------------------------------------------
  
    always_comb begin
        case (data_byte_en_i)
            BYTE: mem_rd_data_z_extend 		= {24'h0, mem_rd_data_i[7:0]};
            HALF: mem_rd_data_z_extend 		= {16'h0, mem_rd_data_i[15:0]};
            WORD: mem_rd_data_z_extend 		= mem_rd_data_i;
            default: mem_rd_data_z_extend   = 32'h0;
        endcase
    
        case (data_byte_en_i)
            BYTE: mem_rd_data_s_extend		= {{24{mem_rd_data_i[7]}} ,mem_rd_data_i[7:0]};
            HALF: mem_rd_data_s_extend 		= {{16{mem_rd_data_i[15]}} ,mem_rd_data_i[15:0]};
            WORD: mem_rd_data_s_extend 		= mem_rd_data_i;
            default: mem_rd_data_s_extend   = 32'h0;
        endcase
    end
  
    assign mem_rd_data_processed = (data_zero_extnd_i) ? mem_rd_data_z_extend : mem_rd_data_s_extend;

    // --------------------------------------------------------
    // Output Assignments
    // --------------------------------------------------------

    assign data_mem_wr_o		= data_wr_i;
    assign data_mem_req_o		= data_req_i;
    assign data_mem_addr_o	    = data_addr_i;
    assign data_mem_byte_en_o   = data_byte_en_i;
    assign data_mem_wr_data_o   = data_wr_data_i;

    assign data_mem_rd_data_o   = mem_rd_data_processed;

endmodule

module controller import common_pkg::*; (
    // Instruction Type
    input   logic   r_type_i,
    input   logic   i_type_i,
    input   logic   s_type_i,
    input   logic   b_type_i,
    input   logic   u_type_i,
    input   logic   j_type_i,

    // Instruction Fields
    input   logic       funct7_bit5_i,
    input   logic [2:0] funct3_i,
    input   logic [6:0] opcode_i,

    // Control Interface
    output  logic       pc_sel_o,       // PC MUX Select ? JMP TGT : PC + 4
    output  logic       op1_sel_o,      // ALU OP-A MUX Select ? PC : RS1
    output  logic       op2_sel_o,      // ALU OP-B MUX Select ? IMM : RS2
    output  logic       data_req_o,     // Data Memory Request Flag
    output  logic       data_wr_o,      // Data Memory WR/RD Select
    output  logic       zero_extnd_o,   // ZERO Extend Flag for Data Memory
    output  logic       rf_wr_en_o,     // Register File WR/RD Select
    output  logic [1:0] data_byte_o,    // Data RD/WR Length Select
    output  logic [1:0] rf_wr_src_o,    // Register File Write Data Source Select
    output  logic [3:0] alu_func_o      // ALU Function Select
    );

    // --------------------------------------------------------
    // Internal Signal List
    // --------------------------------------------------------
    logic [3:0] r_instr_code;
    logic [3:0] i_instr_code;
    ctrl_packet_t r_instr_ctrl;
    ctrl_packet_t i_instr_ctrl;
    ctrl_packet_t s_instr_ctrl;
    ctrl_packet_t b_instr_ctrl;
    ctrl_packet_t u_instr_ctrl;
    ctrl_packet_t j_instr_ctrl;
    ctrl_packet_t mux_instr_ctrl;

    // --------------------------------------------------------
    // R-Type Handling
    // --------------------------------------------------------
    assign r_instr_code = {funct7_bit5_i, funct3_i};
    always_comb begin
        r_instr_ctrl = '0;
        r_instr_ctrl.rf_wr_en = 1'b1;
        case (r_instr_code)
            ADD:        r_instr_ctrl.alu_func = ALU_ADD;
            SUB:        r_instr_ctrl.alu_func = ALU_SUB;
            SLL:        r_instr_ctrl.alu_func = ALU_SLL;
            SLT:        r_instr_ctrl.alu_func = ALU_SLT;
            SLTU:       r_instr_ctrl.alu_func = ALU_SLTU;
            XOR:        r_instr_ctrl.alu_func = ALU_XOR;
            SRL:        r_instr_ctrl.alu_func = ALU_SRL;
            SRA:        r_instr_ctrl.alu_func = ALU_SRA;
            OR:         r_instr_ctrl.alu_func = ALU_OR;
            AND:        r_instr_ctrl.alu_func = ALU_AND;
            default:    r_instr_ctrl.alu_func = ALU_ADD;
        endcase
    end

    // --------------------------------------------------------
    // I-Type Handling
    // --------------------------------------------------------
    assign i_instr_code = {opcode_i[4], funct3_i};
    always_comb begin
        i_instr_ctrl = '0;
        i_instr_ctrl.rf_wr_en = 1'b1;
        case (i_instr_code)
            LB: begin
                i_instr_ctrl.data_req   = 1'b1;
                i_instr_ctrl.data_byte  = BYTE;
                i_instr_ctrl.rf_wr_src  = MEM;
            end
            LH: begin
                i_instr_ctrl.data_req   = 1'b1;
                i_instr_ctrl.data_byte  = HALF;
                i_instr_ctrl.rf_wr_src  = MEM;
            end
            LW: begin
                i_instr_ctrl.data_req   = 1'b1;
                i_instr_ctrl.data_byte  = WORD;
                i_instr_ctrl.rf_wr_src  = MEM;
            end
            LBU: begin
                i_instr_ctrl.data_req 	= 1'b1;
                i_instr_ctrl.data_byte  = BYTE;
                i_instr_ctrl.rf_wr_src  = MEM;
                i_instr_ctrl.zero_extnd = 1'b1;
            end
            LHU: begin
                i_instr_ctrl.data_req   = 1'b1;
                i_instr_ctrl.data_byte  = HALF;
                i_instr_ctrl.rf_wr_src  = MEM;
                i_instr_ctrl.zero_extnd = 1'b1;
            end
            ADDI:		i_instr_ctrl.alu_func = ALU_ADD;
            SLTI:		i_instr_ctrl.alu_func = ALU_SLT;
            SLTIU:		i_instr_ctrl.alu_func = ALU_SLTU;
            XORI:		i_instr_ctrl.alu_func = ALU_XOR;
            ORI:		i_instr_ctrl.alu_func = ALU_OR;
            ANDI:		i_instr_ctrl.alu_func = ALU_AND;
            SLLI:		i_instr_ctrl.alu_func = ALU_SLL;
            SRXI:	    i_instr_ctrl.alu_func = (funct7_bit5_i) ? ALU_SRA : ALU_SRL;
            default:    i_instr_ctrl = '0;
        endcase

        if ((opcode_i == I_TYPE_2)) begin
            i_instr_ctrl.rf_wr_src  = PC;
            i_instr_ctrl.pc_sel     = 1'b1;
            i_instr_ctrl.alu_func   = ALU_ADD;
        end  
    end

    // --------------------------------------------------------
    // S-Type Handling
    // --------------------------------------------------------
    always_comb begin
        s_instr_ctrl            = '0;
        s_instr_ctrl.data_req   = 1'b1;
        s_instr_ctrl.data_wr	= 1'b1;
        s_instr_ctrl.op2_sel	= 1'b1;
        case (funct3_i)
            SB:	        s_instr_ctrl.data_byte = BYTE;
            SH:	        s_instr_ctrl.data_byte = HALF;
            SW:	        s_instr_ctrl.data_byte = WORD;
            default:    s_instr_ctrl = '0;
        endcase
    end

    // --------------------------------------------------------
    // B-Type Handling
    // --------------------------------------------------------
    always_comb begin
        b_instr_ctrl            = '0;
        b_instr_ctrl.alu_func   = ALU_ADD;
        b_instr_ctrl.op1_sel	= 1'b1;
        b_instr_ctrl.op2_sel	= 1'b1;
    end

    // --------------------------------------------------------
    // U-Type Handling
    // --------------------------------------------------------
    always_comb begin
        u_instr_ctrl            = '0;
        u_instr_ctrl.rf_wr_en   = 1'b1;
        case (opcode_i)
            AUIPC:   	{u_instr_ctrl.op2_sel, u_instr_ctrl.op1_sel} = {1'b1, 1'b1};
            LUI:   		u_instr_ctrl.rf_wr_src = IMM;
            default:    u_instr_ctrl = '0;
        endcase
    end

    // --------------------------------------------------------
    // J-Type Handling
    // --------------------------------------------------------
    always_comb begin
        j_instr_ctrl            = '0;
        j_instr_ctrl.rf_wr_en   = 1'b1;
        j_instr_ctrl.rf_wr_src  = PC;
        j_instr_ctrl.op2_sel    = 1'b1;
        j_instr_ctrl.op1_sel    = 1'b1;
        j_instr_ctrl.pc_sel     = 1'b1;
    end

    // --------------------------------------------------------
    // Instruction Control Multiplexing
    // --------------------------------------------------------
    assign mux_instr_ctrl = r_type_i ? r_instr_ctrl :
                            i_type_i ? i_instr_ctrl :
                            s_type_i ? s_instr_ctrl :
                            b_type_i ? b_instr_ctrl :
                            u_type_i ? u_instr_ctrl :
                            j_type_i ? j_instr_ctrl :
                                        '0;

    // --------------------------------------------------------
    // Output Assignments
    // --------------------------------------------------------
    assign pc_sel_o     = mux_instr_ctrl.pc_sel;
    assign op1_sel_o    = mux_instr_ctrl.op1_sel;
    assign op2_sel_o    = mux_instr_ctrl.op2_sel;
    assign alu_func_o   = mux_instr_ctrl.alu_func;
    assign rf_wr_en_o   = mux_instr_ctrl.rf_wr_en;
    assign data_req_o   = mux_instr_ctrl.data_req;
    assign data_byte_o  = mux_instr_ctrl.data_byte;
    assign data_wr_o    = mux_instr_ctrl.data_wr;
    assign zero_extnd_o = mux_instr_ctrl.zero_extnd;
    assign rf_wr_src_o  = mux_instr_ctrl.rf_wr_src;

endmodule

module branch_controller import common_pkg::*; (
  // Source operands
  input  logic [31:0] opr_a_i,
  input  logic [31:0] opr_b_i,

  // Branch Type
  input  logic        b_type_i,
  input  logic [2:0]  funct3_i,

  // Branch outcome
  output logic        branch_taken_o
    );

    // --------------------------------------------------------
    // Internal Signal List
    // --------------------------------------------------------
    logic branch_taken;
    logic [31:0] twos_comp_a;
    logic [31:0] twos_comp_b;

    // --------------------------------------------------------
    // Branch Evaluation
    // --------------------------------------------------------

    assign twos_comp_a = opr_a_i[31] ? ~opr_a_i + 32'h1 : opr_a_i;
    assign twos_comp_b = opr_b_i[31] ? ~opr_b_i + 32'h1 : opr_b_i;

    always_comb begin
        branch_taken = 1'b0;
        case (funct3_i)
            BEQ:	branch_taken = opr_a_i == opr_b_i;
            BNE:	branch_taken = opr_a_i != opr_b_i;
            BLT: begin
                if (opr_a_i[31] == opr_b_i[31]) branch_taken = twos_comp_a > twos_comp_b;
                else branch_taken = opr_a_i[31];
            end
            BGE:	begin
                if (opr_a_i[31] == opr_b_i[31]) branch_taken = twos_comp_a <= twos_comp_b;
                else branch_taken = opr_b_i[31];
            end
            BLTU:   branch_taken = opr_a_i < opr_b_i;
            BGEU:	branch_taken = opr_a_i >= opr_b_i;
            default: branch_taken = 1'b0;
        endcase
    end
    
    assign branch_taken_o = branch_taken & b_type_i;

endmodule
