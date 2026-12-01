// 06-soft: soft constraints, their priorities, and inline overrides.
//
// A soft constraint holds unless it conflicts with a hard constraint or
// with a soft one of higher priority; then it is dropped. Per the LRM
// (18.5.13.1), a soft declared later in the class wins over an earlier
// one, and a soft in randomize() with {...} wins over all of the class's.
// Every other call here uses randomize() with {...}.

class pkt;
  rand bit [7:0]  len;
  rand bit [4:0]  burst;
  rand bit [15:0] addr;

  // Hard: always hold.
  constraint c_len_min   { len >= 8'd4; }
  constraint c_burst_max { burst <= 5'd8; }

  // len: two softs that conflict. The later one wins: len >= 200.
  constraint c_len_short { soft len < 8'd32; }
  constraint c_len_long  { soft len >= 8'd200; }

  // burst: a soft that conflicts with a hard constraint is dropped;
  // the other soft does not conflict, so it holds: burst in [3:8].
  constraint c_burst_any { soft burst > 5'd2; }
  constraint c_burst_big { soft burst == 5'd16; }

  // addr: word-aligned by default.
  constraint c_addr_align { soft addr[1:0] == 2'b00; }
endclass

class bench extends ex_pkg::ex_bench;
  pkt it = new();
  bit with_call;   // was the last call randomize() with {...}?
  int ncalls;

  function new();
    super.new("06-soft");
  endfunction

  virtual function int do_randomize();
    with_call = (ncalls % 2 == 1);
    ncalls++;
    if (!with_call) return it.randomize();
    // An inline soft beats the class's softs: len lands in [16:31], which
    // also satisfies c_len_short. An inline hard constraint overrides the
    // soft alignment: addr ends in 2'b10.
    return it.randomize() with { soft len inside {[16:31]}; addr[1:0] == 2'b10; };
  endfunction

  virtual function int check();
    int e = 0;
    // Hard constraints.
    if (it.len < 4) e++;
    if (it.burst > 8) e++;
    // Soft outcomes the LRM defines.
    if (it.burst < 3) e++;
    if (!with_call) begin
      if (it.len < 200) e++;
      if (it.addr[1:0] != 2'b00) e++;
    end else begin
      if (!(it.len inside {[16:31]})) e++;
      if (it.addr[1:0] != 2'b10) e++;
    end
    return e;
  endfunction

  virtual function string header();
    return "call,len,burst,addr";
  endfunction

  virtual function string row();
    string call = "plain";
    if (with_call) call = "with";
    return $sformatf("%s,%0d,%0d,%0d", call, it.len, it.burst, it.addr);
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
