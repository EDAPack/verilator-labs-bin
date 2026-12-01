// 02-mem-map: eight memory regions that must not overlap.
//
// Each region has a 256-byte aligned base and a size of 256 B to 16 KB, and
// must fit below 1 MB. Every pair of regions must be disjoint, in any order.
// The pairwise constraint couples all sixteen fields, so this is a good test
// of how widely each back-end spreads the bases across the address space.

class mem_map;
  rand bit [31:0] base[8];
  rand bit [31:0] size[8];

  // Each region on its own: aligned, sized, inside the 1 MB space.
  constraint c_region {
    foreach (base[i]) {
      base[i][7:0] == 0;
      size[i] inside {[256:16384]};
      base[i] + size[i] <= 32'h10_0000;
    }
  }

  // Each pair: one region ends before the other starts.
  constraint c_disjoint {
    foreach (base[i])
      foreach (base[j])
        if (i < j) {
          base[i] + size[i] <= base[j] || base[j] + size[j] <= base[i];
        }
  }
endclass

class bench extends ex_pkg::ex_bench;
  mem_map it = new();

  function new();
    super.new("02-mem-map");
  endfunction

  virtual function int do_randomize();
    return it.randomize();
  endfunction

  virtual function int check();
    int e = 0;
    foreach (it.base[i]) begin
      if (it.base[i][7:0] != 0) e++;
      if (it.size[i] < 256 || it.size[i] > 16384) e++;
      if (it.base[i] + it.size[i] > 32'h10_0000) e++;
      for (int j = 0; j < i; j++)
        if (!(it.base[i] + it.size[i] <= it.base[j] || it.base[j] + it.size[j] <= it.base[i])) e++;
    end
    return e;
  endfunction

  virtual function string header();
    string s = "";
    foreach (it.base[i]) s = {s, $sformatf("base%0d,", i)};
    foreach (it.size[i]) s = {s, $sformatf("size%0d", i), (i < 7) ? "," : ""};
    return s;
  endfunction

  virtual function string row();
    string s = "";
    foreach (it.base[i]) s = {s, $sformatf("%0d,", it.base[i])};
    foreach (it.size[i]) s = {s, $sformatf("%0d", it.size[i]), (i < 7) ? "," : ""};
    return s;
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
