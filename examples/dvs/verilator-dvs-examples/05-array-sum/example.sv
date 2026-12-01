// 05-array-sum: split a byte budget across a dynamic array of packets.
//
// The array holds between SIZE/2 and SIZE packet lengths of 1..100 bytes,
// and the lengths must add up to exactly 25*SIZE bytes. size(), foreach and
// sum() together tie every element to every other. SIZE comes from the
// +size=<n> plusarg (the Makefile passes SIZE, default 16; use 8 or more),
// so the same binary scales the problem: `make compare SIZE=64`.

class pkt_list;
  int unsigned max_pkts = 16;     // set from +size=<n>
  int unsigned n_pkts;            // this call's count, picked in pre_randomize()
  rand bit [7:0] len[];

  // Pick the count first, then size the array to it (see README.md).
  function void pre_randomize();
    n_pkts = $urandom_range(max_pkts, max_pkts / 2);
    len = new[n_pkts];
  endfunction

  constraint c_size { len.size() == n_pkts; }
  constraint c_len  { foreach (len[i]) len[i] inside {[1:100]}; }
  constraint c_sum  { len.sum() with (int'(item)) == 25 * max_pkts; }
endclass

class bench extends ex_pkg::ex_bench;
  pkt_list it = new();

  function new();
    super.new("05-array-sum");
    void'($value$plusargs("size=%d", it.max_pkts));
  endfunction

  virtual function int do_randomize();
    return it.randomize();
  endfunction

  function int total();
    int s = 0;
    foreach (it.len[i]) s += int'(it.len[i]);
    return s;
  endfunction

  virtual function int check();
    int e = 0;
    if (it.len.size() < it.max_pkts / 2 || it.len.size() > it.max_pkts) e++;
    foreach (it.len[i]) if (it.len[i] < 1 || it.len[i] > 100) e++;
    if (total() != 25 * it.max_pkts) e++;
    return e;
  endfunction

  // The first four elements stand in for the rest (size >= 4 when SIZE >= 8).
  virtual function string header();
    return "size,sum,e0,e1,e2,e3";
  endfunction

  virtual function string row();
    return $sformatf("%0d,%0d,%0d,%0d,%0d,%0d", it.len.size(), total(),
                     it.len[0], it.len[1], it.len[2], it.len[3]);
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
