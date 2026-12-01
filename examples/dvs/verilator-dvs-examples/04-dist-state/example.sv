// 04-dist-state: a `dist` whose weights come from the object's state.
//
// `stress` is not random: the bench sets it before each call, cycling 0..3.
// The weights of `kind` are expressions of `stress`, so the mix of
// transaction kinds changes over the run: mostly reads and writes at
// stress 0, more atomics and errors as stress rises. The CSV records stress
// and kind for every call, so the weights can be checked afterwards (see
// README.md). check() verifies only the hard constraints; `dist` is a
// distribution, not a rule any one result can break.

typedef enum bit [1:0] { READ, WRITE, ATOMIC, ERROR } kind_e;

class txn;
  int unsigned stress;        // 0..3, set by the bench
  rand kind_e     kind;
  rand bit [7:0]  len;

  // Weights per kind at stress 0..3:
  //   READ, WRITE: 8 6 4 2    ATOMIC: 1 2 3 4    ERROR: 0 1 2 3
  constraint c_kind {
    kind dist { READ   := 8 - 2 * stress,
                WRITE  := 8 - 2 * stress,
                ATOMIC := 1 + stress,
                ERROR  := stress };
  }

  // Hard constraints: lengths depend on the kind.
  constraint c_len {
    len inside {[1:64]};
    (kind == ATOMIC) -> len inside {1, 2, 4, 8};
    (kind == ERROR)  -> len == 1;
  }
endclass

class bench extends ex_pkg::ex_bench;
  txn it = new();
  int unsigned calls = 0;

  function new();
    super.new("04-dist-state");
  endfunction

  virtual function int do_randomize();
    it.stress = calls % 4;
    calls++;
    return it.randomize();
  endfunction

  virtual function int check();
    int e = 0;
    if (it.len < 1 || it.len > 64) e++;
    if (it.kind == ATOMIC && !(it.len inside {1, 2, 4, 8})) e++;
    if (it.kind == ERROR && it.len != 1) e++;
    return e;
  endfunction

  virtual function string header();
    return "stress,kind,len";
  endfunction

  virtual function string row();
    return $sformatf("%0d,%s,%0d", it.stress, it.kind.name(), it.len);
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
