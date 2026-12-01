// 01-bus-transaction: a bus burst whose end address must stay in range.
//
// A familiar item with a few linked fields: an easy problem for both
// back-ends, and a baseline for the others. Both give good spread here;
// the difference is the cost of each call.

class bus_item;
  rand bit [15:0] word_addr;
  rand bit [7:0]  burst_len;
  rand bit [1:0]  beat_size;
  rand bit [16:0] end_addr;

  constraint c_end_addr  { end_addr == word_addr + 17'(burst_len); }
  constraint c_in_range  { end_addr <= 17'd65535; }
  constraint c_beat_fits { 8'(beat_size) <= burst_len; }
endclass

class bench extends ex_pkg::ex_bench;
  bus_item it = new();

  function new();
    super.new("01-bus-transaction");
  endfunction

  virtual function int do_randomize();
    return it.randomize();
  endfunction

  virtual function int check();
    int e = 0;
    if (it.end_addr != it.word_addr + 17'(it.burst_len)) e++;
    if (it.end_addr > 17'd65535) e++;
    if (8'(it.beat_size) > it.burst_len) e++;
    return e;
  endfunction

  virtual function string header();
    return "word_addr,burst_len,beat_size,end_addr";
  endfunction

  virtual function string row();
    return $sformatf("%0d,%0d,%0d,%0d", it.word_addr, it.burst_len, it.beat_size, it.end_addr);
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
