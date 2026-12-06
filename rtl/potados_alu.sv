`ifndef POTADOS_ALU_SV
`define POTADOS_ALU_SV

`timescale 1ns / 1ns
`include "potados_common.sv"


typedef struct packed {
    logic        cin;
    logic [15:0] operard_a;
    logic [15:0] operard_b;
    alu_op_t     alu_op;
    cmp_op_t     cmp_op; 
} alu_request_t;


module potados_alu  (
    input alu_request_t alu_request,

    output logic [15:0] alu_output,
    output cmp_result_t cmp_output
);
    logic [15:0] alu_output_next;
    cmp_result_t cmp_output_next;
    
    alu_op_t alu_op;
    cmp_op_t cmp_op;
    logic cin; 
    logic [15:0] operard_a;
    logic [15:0] operard_b;
        

    function automatic cmp_result_t compare(
        input logic [15:0] operand_a,
        input logic [15:0] operand_b,
        input cmp_op_t     op
    );
        case(op)
            CMP_NONE: compare = CMP_RESULT_NONE;
            CMP_GE:   compare = ($signed(operand_a) >= $signed(operand_b)) ? CMP_RESULT_TRUE : CMP_RESULT_FALSE;
            CMP_L:    compare = ($signed(operand_a) <  $signed(operand_b)) ? CMP_RESULT_TRUE : CMP_RESULT_FALSE;
            CMP_E:    compare = (operand_a == operand_b) ? CMP_RESULT_TRUE : CMP_RESULT_FALSE;
            CMP_NE:   compare = (operand_a != operand_b) ? CMP_RESULT_TRUE : CMP_RESULT_FALSE;
            CMP_AE:   compare = (operand_a >= operand_b) ? CMP_RESULT_TRUE : CMP_RESULT_FALSE;
            CMP_B:    compare = (operand_a <  operand_b) ? CMP_RESULT_TRUE : CMP_RESULT_FALSE;
            default:  compare = CMP_RESULT_NONE;
        endcase
    endfunction

    function automatic logic[15:0] logic_shift(
        input logic [15:0] value,
        input logic [4:0] shift
    );
        if (shift[4]) begin
            logic_shift = value >> (-shift[4:0]);
        end else begin
            logic_shift = value << shift[3:0];
        end
    endfunction

    function automatic logic[15:0] arithmetic_shift(
        input logic [15:0] value,
        input logic [4:0] shift
    );
        if (shift[4]) begin
            arithmetic_shift = $unsigned($signed(value) >>> (-shift[4:0]));
        end else begin
            arithmetic_shift = value << shift[3:0];
        end
    endfunction

    assign alu_output = alu_output_next;
    assign cmp_output = cmp_output_next;

    always_comb begin
        alu_output_next = 0;
        cmp_output_next = CMP_RESULT_NONE;

        alu_op    = alu_request.alu_op;
        cmp_op    = alu_request.cmp_op;
        cin       = alu_request.cin;
        operard_a = alu_request.operard_a;
        operard_b = alu_request.operard_b;
    
        case(alu_op)
            ALU_NONE: begin
                alu_output_next = '0;
                cmp_output_next = CMP_RESULT_NONE;
            end
            ALU_ADD: begin
                alu_output_next = operard_a + operard_b + 16'(cin);
                cmp_output_next = CMP_RESULT_NONE;
            end
            ALU_SUB: begin
                alu_output_next = operard_a - operard_b - 16'(cin);
                cmp_output_next = compare(operard_a, operard_b, cmp_op);
            end
            ALU_AND: begin
                alu_output_next = operard_a & operard_b;
                cmp_output_next = CMP_RESULT_NONE;
            end
            ALU_OR: begin
                alu_output_next = operard_a | operard_b;
                cmp_output_next = CMP_RESULT_NONE;
            end
            ALU_XOR: begin
                alu_output_next = operard_a ^ operard_b;
                cmp_output_next = CMP_RESULT_NONE;
            end
            ALU_NOT: begin
                alu_output_next = ~operard_b;
                cmp_output_next = CMP_RESULT_NONE;
            end
            ALU_MUL: begin
                alu_output_next = {8'b0, operard_a[7:0]} * {8'b0, operard_b[7:0]};
                cmp_output_next = CMP_RESULT_NONE;
            end
            ALU_SH: begin
                alu_output_next = logic_shift(operard_a, operard_b[4:0]);
                cmp_output_next = CMP_RESULT_NONE;
            end
            ALU_ASH: begin
                alu_output_next = arithmetic_shift(operard_a, operard_b[4:0]);
                cmp_output_next = CMP_RESULT_NONE;
            end
            ALU_SET: begin
                alu_output_next = (compare(operard_a, operard_b, cmp_op) == CMP_RESULT_TRUE) ? 16'd1 : 16'd0;
                cmp_output_next = compare(operard_a, operard_b, cmp_op);
            end
            ALU_CMP: begin
                alu_output_next = operard_a - operard_b - 16'(cin);
                cmp_output_next = compare(operard_a, operard_b, cmp_op);
            end
            default: begin
                alu_output_next = '0;
                cmp_output_next = CMP_RESULT_NONE;
            end
        endcase
    end
endmodule

`endif
