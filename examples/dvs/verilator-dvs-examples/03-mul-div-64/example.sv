// 03-mul-div-64: a 64-bit product and its quotient.
//
// p must be the product of a (up to 32 bits) and b (up to 16 bits), and
// dividing p by b must give back a. Multiply and divide at 64 bits are
// hard for a bit-level solver: this shows the cost of each call and how
// widely each back-end spreads a and b.

class mul_div;
  rand bit [63:0] a, b, p;

  constraint c_ranges { a inside {[1:64'hFFFF_FFFF]}; b inside {[1:64'hFFFF]}; }
  constraint c_mul    { p == a * b; }
  constraint c_div    { p / b == a; }
endclass

class bench extends ex_pkg::ex_bench;
  mul_div it = new();

  function new();
    super.new("03-mul-div-64");
  endfunction

  virtual function int do_randomize();
    return it.randomize();
  endfunction

  virtual function int check();
    int e = 0;
    if (it.a < 1 || it.a > 64'hFFFF_FFFF) e++;
    if (it.b < 1 || it.b > 64'hFFFF) e++;
    if (it.p != it.a * it.b) e++;
    if (it.p / it.b != it.a) e++;
    return e;
  endfunction

  virtual function string header();
    return "a,b,p";
  endfunction

  virtual function string row();
    return $sformatf("%0d,%0d,%0d", it.a, it.b, it.p);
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
