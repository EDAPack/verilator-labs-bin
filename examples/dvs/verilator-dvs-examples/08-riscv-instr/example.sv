// 08-riscv-instr: RV32I/M integer instructions, R-type and I-type.
//
// The kind of item an instruction generator randomizes (riscv-dv style):
// legal opcode/funct3/funct7 combinations, registers the test environment
// reserves, and the 32-bit instruction word assembled from the fields.

typedef enum bit { R_TYPE, I_TYPE } fmt_e;

class rv_instr;
  rand fmt_e       fmt;
  rand bit [6:0]   opcode;
  rand bit [2:0]   funct3;
  rand bit [6:0]   funct7;   // R-type only
  rand bit [4:0]   rd, rs1, rs2;
  rand bit [11:0]  imm;      // I-type only
  rand bit [31:0]  word;     // the encoded instruction

  // Pick the format and funct3 first, so each format, and each operation
  // within it, gets a fair share of the calls. Without this, every legal
  // encoding would be equally likely, and I-type (4096 immediates each)
  // would win almost every call.
  constraint c_order { solve fmt, funct3 before funct7, imm, rs2; }

  // Opcodes: OP (register-register) and OP-IMM (register-immediate).
  constraint c_opcode {
    (fmt == R_TYPE) -> opcode == 7'b0110011;
    (fmt == I_TYPE) -> opcode == 7'b0010011;
  }

  // R-type: funct7 0x00 (ADD, SLL, ...), 0x20 (SUB, SRA only) or
  // 0x01 (M extension: MUL, DIV, ...).
  constraint c_rtype {
    (fmt == R_TYPE) -> funct7 inside {7'h00, 7'h20, 7'h01};
    (fmt == R_TYPE && funct7 == 7'h20) -> funct3 inside {3'd0, 3'd5};
  }

  // I-type shifts: SLLI (funct3 1) needs imm[11:5] == 0; SRLI/SRAI
  // (funct3 5) need imm[11:5] == 0x00 or 0x20. Unused fields are zero.
  constraint c_itype {
    (fmt == I_TYPE && funct3 == 3'd1) -> imm[11:5] == 7'h00;
    (fmt == I_TYPE && funct3 == 3'd5) -> imm[11:5] inside {7'h00, 7'h20};
    (fmt == I_TYPE) -> (funct7 == 0 && rs2 == 0);
    (fmt == R_TYPE) -> imm == 0;
  }

  // Registers: never write x0; x2-x4 (sp, gp, tp) are reserved by the test
  // environment; M-extension results must not overwrite a source.
  constraint c_regs {
    rd != 0;
    !(rd  inside {[5'd2:5'd4]});
    !(rs1 inside {[5'd2:5'd4]});
    (fmt == R_TYPE && funct7 == 7'h01) -> (rd != rs1 && rd != rs2);
  }

  // The instruction word.
  constraint c_word {
    (fmt == R_TYPE) -> word == {funct7, rs2, rs1, funct3, rd, opcode};
    (fmt == I_TYPE) -> word == {imm, rs1, funct3, rd, opcode};
  }
endclass

class bench extends ex_pkg::ex_bench;
  rv_instr it = new();

  function new();
    super.new("08-riscv-instr");
  endfunction

  virtual function int do_randomize();
    return it.randomize();
  endfunction

  virtual function int check();
    int e = 0;
    if (it.fmt == R_TYPE) begin
      if (it.opcode != 7'b0110011) e++;
      if (!(it.funct7 inside {7'h00, 7'h20, 7'h01})) e++;
      if (it.funct7 == 7'h20 && !(it.funct3 inside {0, 5})) e++;
      if (it.funct7 == 7'h01 && (it.rd == it.rs1 || it.rd == it.rs2)) e++;
      if (it.imm != 0) e++;
      if (it.word != {it.funct7, it.rs2, it.rs1, it.funct3, it.rd, it.opcode}) e++;
    end else begin
      if (it.opcode != 7'b0010011) e++;
      if (it.funct3 == 1 && it.imm[11:5] != 0) e++;
      if (it.funct3 == 5 && !(it.imm[11:5] inside {7'h00, 7'h20})) e++;
      if (it.funct7 != 0 || it.rs2 != 0) e++;
      if (it.word != {it.imm, it.rs1, it.funct3, it.rd, it.opcode}) e++;
    end
    if (it.rd == 0) e++;
    if (it.rd inside {[2:4]} || it.rs1 inside {[2:4]}) e++;
    return e;
  endfunction

  virtual function string header();
    return "fmt,opcode,funct3,funct7,rd,rs1,rs2,imm,word";
  endfunction

  virtual function string row();
    return $sformatf("%s,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%h", it.fmt.name(), it.opcode, it.funct3,
                     it.funct7, it.rd, it.rs1, it.rs2, it.imm, it.word);
  endfunction
endclass

module top;
  bench b;
  initial begin
    b = new();
    b.run();
    $finish;
  end
endmodule
