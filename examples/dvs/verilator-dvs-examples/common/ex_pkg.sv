// ex_pkg: the loop every example runs.
//
// An example extends ex_bench with its own class under test and implements
// four functions. run() calls randomize() +n=<N> times (default 1000),
// checks every result, writes the values to +csv=<file> if given, and
// prints one summary line that scripts/compare.py reads:
//   EXAMPLE <name> calls=<N> unsat=<failed randomize()> bad=<results that broke a constraint>
package ex_pkg;

  virtual class ex_bench;
    string name;

    function new(string name);
      this.name = name;
    endfunction

    // Randomize the object under test; return randomize()'s result (1 = success).
    pure virtual function int do_randomize();
    // Check the result against the constraints, in plain SystemVerilog.
    // Return the number of constraints it breaks (0 = good).
    pure virtual function int check();
    // CSV column names, and the values of the current result.
    pure virtual function string header();
    pure virtual function string row();

    function void run();
      int n = 1000;
      string csv;
      int fd = 0;
      int unsat = 0;
      int bad = 0;
      void'($value$plusargs("n=%d", n));
      if ($value$plusargs("csv=%s", csv)) begin
        fd = $fopen(csv, "w");
        if (fd == 0) $fatal(1, "cannot open %s", csv);
        $fdisplay(fd, "%s", header());
      end
      for (int i = 0; i < n; i++) begin
        if (do_randomize() == 0) begin
          unsat++;
          continue;
        end
        if (check() != 0) begin
          bad++;
          if (bad <= 5) $display("BAD result %0d: %s", i, row());
        end
        if (fd != 0) $fdisplay(fd, "%s", row());
      end
      if (fd != 0) $fclose(fd);
      $display("EXAMPLE %s calls=%0d unsat=%0d bad=%0d", name, n, unsat, bad);
    endfunction
  endclass

endpackage
