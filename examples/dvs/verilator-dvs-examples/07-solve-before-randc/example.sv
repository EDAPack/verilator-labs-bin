// 07-solve-before-randc: `solve ... before` and `randc`.
//
// mode picks the size of the window addr lands in. Without an ordering, every
// (mode, addr) solution is equally likely, so LARGE (65536 addrs) would win
// almost every call and SMALL (16 addrs) almost never. `solve mode before addr`
// picks mode first, uniformly over its 3 values, then addr within its window.
//
// tag is randc: it steps through all 16 values in a random order before any
// value repeats. The bench checks that across calls.

typedef enum bit [1:0] { SMALL, MEDIUM, LARGE } mode_e;

class access;
  rand  mode_e     mode;
  rand  bit [15:0] addr;
  randc bit [3:0]  tag;

  constraint c_window {
    (mode == SMALL)  -> addr < 16'd16;
    (mode == MEDIUM) -> addr < 16'd4096;
  }
  constraint c_order { solve mode before addr; }
endclass

class bench extends ex_pkg::ex_bench;
  access it = new();
  bit tag_seen[16];   // tags seen in the current cycle of 16 calls
  int ncalls;
  int mode_count[3];

  function new();
    super.new("07-solve-before-randc");
  endfunction

  virtual function int do_randomize();
    return it.randomize();
  endfunction

  virtual function int check();
    int e = 0;
    if (it.mode == SMALL  && it.addr >= 16)   e++;
    if (it.mode == MEDIUM && it.addr >= 4096) e++;
    // randc: no tag twice within one cycle of 16 calls.
    if (ncalls % 16 == 0) tag_seen = '{default: 0};
    if (tag_seen[it.tag]) e++;
    tag_seen[it.tag] = 1;
    ncalls++;
    mode_count[it.mode]++;
    return e;
  endfunction

  virtual function string header();
    return "mode,addr,tag";
  endfunction

  virtual function string row();
    return $sformatf("%s,%0d,%0d", it.mode.name(), it.addr, it.tag);
  endfunction
endclass

module top;
  bench b;
  initial begin
    b = new();
    b.run();
    // With solve-before, each mode should get about a third of the calls.
    $display("MODES SMALL=%0d MEDIUM=%0d LARGE=%0d",
             b.mode_count[SMALL], b.mode_count[MEDIUM], b.mode_count[LARGE]);
    $finish;
  end
endmodule
