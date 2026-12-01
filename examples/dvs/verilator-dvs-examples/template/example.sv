// template: start here for your own example.
//
// Copy this directory next to the others (e.g. to 10-my-item), replace
// my_item with your class, and fill in the four functions of bench.
// Then `make`, `make SOLVER=smt`, `make compare` and `make bug-report`
// work as they do for the other examples. If your class needs more source
// files, list them in the Makefile before the include:
//   SRCS = my_pkg.sv example.sv

class my_item;
  rand bit [7:0] a, b;

  constraint c_order { a < b; }
endclass

class bench extends ex_pkg::ex_bench;
  my_item it = new();

  function new();
    super.new("my-item");
  endfunction

  // Randomize the object; return randomize()'s result.
  virtual function int do_randomize();
    return it.randomize();
  endfunction

  // Check the result in plain SystemVerilog; return the number of broken
  // constraints. This is what catches a solver returning a wrong answer.
  virtual function int check();
    int e = 0;
    if (!(it.a < it.b)) e++;
    return e;
  endfunction

  // One CSV column per value you want to see spread and plotted.
  virtual function string header();
    return "a,b";
  endfunction

  virtual function string row();
    return $sformatf("%0d,%0d", it.a, it.b);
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
