// 09-soc-mem-map: four SoC regions laid out in order in a 64 KB space.
//
// boot, sram, periph and dma each get a base and a size (4 KB to 24 KB);
// each region ends where the next may start, and the last must fit below
// 64 KB. Every field is linked to the others through sums and orderings.
// This is a case where dv-solve is behind: it finds fewer distinct values
// per field than the SMT back-end.

class soc_mem_map;
  // 17 bits, so base + size cannot wrap.
  rand bit [16:0] boot_base,   boot_size,   boot_end;
  rand bit [16:0] sram_base,   sram_size,   sram_end;
  rand bit [16:0] periph_base, periph_size, periph_end;
  rand bit [16:0] dma_base,    dma_size,    dma_end;

  // Each region: base in the lower 40 KB, size 4 KB to 24 KB, end = base + size.
  constraint c_boot {
    boot_base inside {[17'h0:17'h9fff]};
    boot_size inside {[17'h1000:17'h6000]};
    boot_end == boot_base + boot_size;
  }
  constraint c_sram {
    sram_base inside {[17'h0:17'h9fff]};
    sram_size inside {[17'h1000:17'h6000]};
    sram_end == sram_base + sram_size;
  }
  constraint c_periph {
    periph_base inside {[17'h0:17'h9fff]};
    periph_size inside {[17'h1000:17'h6000]};
    periph_end == periph_base + periph_size;
  }
  constraint c_dma {
    dma_base inside {[17'h0:17'h9fff]};
    dma_size inside {[17'h1000:17'h6000]};
    dma_end == dma_base + dma_size;
  }

  // In order, no overlap, all inside 64 KB.
  constraint c_order {
    boot_end   <= sram_base;
    sram_end   <= periph_base;
    periph_end <= dma_base;
    dma_end    <= 17'hffff;
  }
endclass

class bench extends ex_pkg::ex_bench;
  soc_mem_map it = new();

  function new();
    super.new("09-soc-mem-map");
  endfunction

  virtual function int do_randomize();
    return it.randomize();
  endfunction

  // One region's own constraints; returns the number broken.
  function int check_region(bit [16:0] base, bit [16:0] size, bit [16:0] end_);
    int e = 0;
    if (base > 17'h9fff) e++;
    if (size < 17'h1000 || size > 17'h6000) e++;
    if (end_ != base + size) e++;
    return e;
  endfunction

  virtual function int check();
    int e = 0;
    e += check_region(it.boot_base, it.boot_size, it.boot_end);
    e += check_region(it.sram_base, it.sram_size, it.sram_end);
    e += check_region(it.periph_base, it.periph_size, it.periph_end);
    e += check_region(it.dma_base, it.dma_size, it.dma_end);
    if (it.boot_end > it.sram_base) e++;
    if (it.sram_end > it.periph_base) e++;
    if (it.periph_end > it.dma_base) e++;
    if (it.dma_end > 17'hffff) e++;
    return e;
  endfunction

  virtual function string header();
    return {"boot_base,boot_size,boot_end,sram_base,sram_size,sram_end,",
            "periph_base,periph_size,periph_end,dma_base,dma_size,dma_end"};
  endfunction

  virtual function string row();
    return $sformatf("%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d",
                     it.boot_base, it.boot_size, it.boot_end,
                     it.sram_base, it.sram_size, it.sram_end,
                     it.periph_base, it.periph_size, it.periph_end,
                     it.dma_base, it.dma_size, it.dma_end);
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
