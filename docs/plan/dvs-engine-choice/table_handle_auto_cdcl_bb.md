| bench | AUTO engine | AUTO us | AUTO min-ent | cdcl us | cdcl min-ent | bitblast us | bb min-ent | AUTO route reasons |
|---|---|---:|---:|---:|---:|---:|---:|---|
| arith.add_ovf | cdcl | 3.7 | 0.7258 | 3.6 | 0.7258 | 3.6 | 0.7208 | cdcl (default) |
| arith.alignment | cdcl | 17.3 | 0.2349 | 16.8 | 0.2349 | 7.4 | 0.2424 | cdcl (default) |
| arith.bitslice | cdcl | 2.4 | 0.4683 | 2.3 | 0.4683 | 2.7 | 0.4686 | cdcl (default) |
| arith.countones | mix 138/211 | 897.4 | 0.9083 | 2681.3 | 0.6678 | 7.7 | 0.9938 | take-over (cdcl work budget) |
| arith.mod_align | cdcl | 3.9 | 0.2473 | 3.7 | 0.2473 | 31.7 | 0.2508 | cdcl (default) |
| arith.mul_div_64 | cdcl | 6.3 | 1.0000 | 6.3 | 1.0000 | 298.0 | 1.0000 | cdcl (default) |
| arith.pow2 | cdcl | 2.0 | 0.6124 | 2.0 | 0.6124 | 5.2 | 0.6107 | cdcl (default) |
| arith.redops | mix 210/211 | 3.3 | 0.4962 | 9.1 | 0.4992 | 3.3 | 0.4962 | bitblast (bit-network) |
| arith.shift_align | cdcl | 2.1 | 0.2452 | 2.2 | 0.2452 | 7.7 | 0.2616 | cdcl (default) |
| arith.shift_width | mix 209/211 | 1021.8 | 0.5111 | TIMEOUT/err | | 6.1 | 0.5110 | take-over (cdcl work budget) |
| arith.sysfunc | cdcl | 7.8 | 0.2185 | 7.9 | 0.2185 | 4.6 | 0.2106 | cdcl (default) |
| arith.unsigned_ops | cdcl | 452.7 | 0.9889 | 453.1 | 0.9889 | 5.8 | 0.9914 | cdcl (default) |
| arith.verilator_operators | mix 210/211 | 3.8 | 0.4006 | 7.5 | 0.4062 | 4.1 | 0.4006 | bitblast (bit-network) |
| arith.wide_add_64 | cdcl | 3.2 | 1.0000 | 3.2 | 1.0000 | 13.2 | 1.0000 | cdcl (default) |
| array.array_index | cdcl | 41.1 | 0.3860 | 40.8 | 0.3860 | 28.9 | 0.3858 | cdcl (default) |
| array.array_ordering | cdcl | 8.3 | 0.8632 | 8.0 | 0.8632 | 5.5 | 0.8572 | cdcl (default) |
| array.array_reduction | mix 210/211 | 12.5 | 0.8901 | 23.5 | 0.8941 | 12.0 | 0.8901 | bitblast (bit-network) |
| array.array_sum | cdcl | 12.7 | 0.9586 | 12.6 | 0.9586 | 283.9 | 0.7214 | cdcl (default) |
| array.assoc_basic | cdcl | 0.9 | - | 0.8 | - | 0.5 | - | cdcl (default) |
| array.cls_arr_member | cdcl | 4.8 | 0.6991 | 4.7 | 0.6991 | 1.8 | 0.7085 | cdcl (default) |
| array.dyn_size | cdcl | 5.2 | 0.4105 | 5.2 | 0.4105 | 6.3 | 0.4095 | cdcl (default) |
| array.foreach_basic | cdcl | 9.1 | 0.2554 | 9.2 | 0.2554 | 6.8 | 0.2565 | cdcl (default) |
| array.queue_basic | cdcl | 3.8 | 0.3606 | 3.9 | 0.3606 | 5.9 | 0.3615 | cdcl (default) |
| array.sorted_increasing | cdcl | 36.3 | 0.8602 | 36.4 | 0.8602 | 16.8 | 0.8631 | cdcl (default) |
| array.sum_partition | cdcl | 35.0 | 0.8178 | 35.2 | 0.8178 | 405.2 | 0.7256 | cdcl (default) |
| array.sum_with | cdcl | 16.3 | 0.4950 | 16.2 | 0.4950 | 30.8 | 0.4927 | cdcl (default) |
| array.unique_16 | cdcl | 70.4 | 0.6262 | 70.6 | 0.6262 | 17.7 | 0.6284 | cdcl (default) |
| array.unique_32 | cdcl | 1195.6 | 0.7317 | 1203.3 | 0.7317 | 67.1 | 0.7380 | cdcl (default) |
| array.unique_dyn | cdcl | 14.9 | 0.4555 | 15.4 | 0.4555 | 22.2 | 0.4560 | cdcl (default) |
| array.unpacked_2d | cdcl | 45.8 | 0.4971 | 46.7 | 0.4971 | 9.3 | 0.4962 | cdcl (default) |
| construct.bool_logic | mix 210/211 | 4.2 | 0.0994 | 2.6 | 0.0813 | 4.1 | 0.0994 | bitblast (bit-network) |
| construct.cmp_web | cdcl | 6.8 | 0.9785 | 6.8 | 0.9785 | 6.6 | 0.9790 | cdcl (default) |
| construct.enum_basic | cdcl | 1.9 | 0.1295 | 1.9 | 0.1295 | 2.5 | 0.1296 | cdcl (default) |
| construct.enum_cond | mix 210/211 | 8.1 | 0.1037 | 9.6 | 0.1190 | 8.5 | 0.1037 | bitblast (bit-network) |
| construct.eq_chain | cdcl | 4.1 | 0.9926 | 4.6 | 0.9926 | 5.4 | 0.9707 | cdcl (default) |
| construct.inside_ranges | mix 210/211 | 5.6 | 0.5810 | 21.7 | 0.5811 | 5.7 | 0.5810 | bitblast (bit-network) |
| construct.inside_set | cdcl | 29.0 | 0.2567 | 28.9 | 0.2567 | 22.1 | 0.2580 | cdcl (default) |
| construct.ne_set | cdcl | 1.9 | 0.5005 | 1.9 | 0.5005 | 2.5 | 0.4962 | cdcl (default) |
| construct.packed_struct | cdcl | 11.0 | 0.6677 | 10.9 | 0.6677 | 21.6 | 0.9711 | cdcl (default) |
| construct.range | cdcl | 8.0 | 0.8228 | 8.0 | 0.8228 | 5.9 | 0.8095 | cdcl (default) |
| construct.signed_mix | cdcl | 19.6 | 0.8115 | 19.6 | 0.8115 | 7.8 | 0.8022 | cdcl (default) |
| construct.struct_fields | cdcl | 5.0 | 1.0000 | 5.1 | 1.0000 | 3.7 | 1.0000 | cdcl (default) |
| construct.three_unique | cdcl | 2.7 | 0.3758 | 2.6 | 0.3758 | 6.4 | 0.3748 | cdcl (default) |
| construct.width_mix | cdcl | 2.1 | 0.4446 | 2.0 | 0.4446 | 3.0 | 0.4460 | cdcl (default) |
| construct.xor_parity | mix 210/211 | 14.0 | 0.8429 | 13.5 | 0.8438 | 13.6 | 0.8429 | bitblast (bit-network) |
| control.cond_inside | mix 210/211 | 5.4 | 0.1048 | 8.8 | 0.1247 | 5.2 | 0.1048 | bitblast (bit-network) |
| control.constraint_mode | cdcl | 0.4 | 0.8629 | 0.4 | 0.8629 | 2.3 | 0.8627 | cdcl (default) |
| control.implication_chain_8 | cdcl | 26.9 | 0.2588 | 25.4 | 0.2588 | 9.3 | 0.2570 | cdcl (default) |
| control.implication_set | cdcl | 9.2 | 0.0343 | 9.3 | 0.0343 | 5.6 | 0.0387 | cdcl (default) |
| control.inheritance | cdcl | 0.9 | 0.6788 | 0.9 | 0.6788 | 2.1 | 0.6923 | cdcl (default) |
| control.inline_with | cdcl | 0.8 | 0.7098 | 0.9 | 0.7098 | 2.5 | 0.7046 | cdcl (default) |
| control.ite_cond | cdcl | 3.9 | 0.2232 | 3.8 | 0.2232 | 3.2 | 0.2031 | cdcl (default) |
| control.rand_mode | cdcl | 6.4 | 0.9108 | 6.1 | 0.9108 | 7.1 | 0.9033 | cdcl (default) |
| control.soft_override_with | cdcl | 0.5 | 0.8192 | 0.5 | 0.8192 | 2.8 | 0.8049 | cdcl (default) |
| control.soft_relaxation | cdcl err=420 | 0.0 | - | 0.0 | - | 0.0 | - | cdcl (default) |
| control.solve_before | cdcl | 0.8 | 0.0028 | 0.8 | 0.0028 | 1.4 | 0.0050 | cdcl (default) |
| control.solve_before_array | cdcl | 3.8 | 0.2547 | 3.8 | 0.2547 | 6.7 | 0.2607 | cdcl (default) |
| dist.dist_enum | cdcl err=420 | 0.0 | - | 0.0 | - | 0.0 | - | cdcl (default) |
| dist.dist_if | mix 210/211 | 39.8 | 0.1291 | 141.0 | 0.1296 | 37.6 | 0.1291 | bitblast (bit-network) |
| dist.dist_mixed | cdcl err=420 | 0.0 | - | 0.0 | - | 0.0 | - | cdcl (default) |
| dist.dist_range | cdcl err=420 | 0.0 | - | 0.0 | - | 0.0 | - | cdcl (default) |
| dist.dist_weight_div | cdcl err=420 | 0.0 | - | 0.0 | - | 0.0 | - | cdcl (default) |
| dist.randc_basic | cdcl | 14.0 | 0.5150 | 12.7 | 0.5150 | 17.5 | 0.5185 | cdcl (default) |
| dist.randc_enum | cdcl | 6.9 | 0.3330 | 7.3 | 0.3330 | 5.5 | 0.3351 | cdcl (default) |
| dist.weighted | cdcl err=420 | 0.0 | - | 0.0 | - | 0.0 | - | cdcl (default) |
| hard.global_nested | cdcl | 7.4 | 0.8168 | 7.3 | 0.8168 | 6.0 | 0.8077 | cdcl (default) |
| hard.graph_color_8 | cdcl | 5.3 | 0.2044 | 5.0 | 0.2044 | 3.2 | 0.2040 | cdcl (default) |
| hard.knapsack_small | cdcl | 7.5 | 0.1075 | 7.2 | 0.1075 | 8.8 | 0.1102 | cdcl (default) |
| hard.magic_square_3 | cdcl | 21.7 | 0.2577 | 21.8 | 0.2577 | 22.6 | 0.2577 | cdcl (default) |
| hard.nqueens_8 | cdcl | 524.0 | 0.3685 | 520.9 | 0.3685 | 53.2 | 0.3615 | cdcl (default) |
| hard.sudoku_4x4 | cdcl | 29.7 | 0.2553 | 29.8 | 0.2553 | 14.0 | 0.2561 | cdcl (default) |
| hard.unique_64 | cdcl | 11413.5 | 0.8924 | 11418.2 | 0.8924 | 175.8 | 0.8888 | cdcl (default) |
| memmap.addr_map_64 | cdcl | 119.1 | 1.0000 | 119.5 | 1.0000 | 2592.6 | 0.1291 | cdcl (default) |
| memmap.mem_partition_knapsack | cdcl | 290.1 | 0.2460 | 290.9 | 0.2460 | 137.0 | 0.2551 | cdcl (default) |
| memmap.memmap_tight_32 | mix 184/211 | 14493.4 | 0.3361 | 2878.6 | 1.0000 | 14571.4 | 0.2097 | take-over (cdcl work budget) |
| memmap.nonoverlap_regions_8 | mix 210/211 | 3939.1 | 0.7139 | 703.8 | 0.9901 | 3929.7 | 0.7139 | bitblast (bit-network) |
| memmap.page_table_entry | mix 210/211 | 12.0 | 0.0798 | 18.7 | 0.0384 | 11.7 | 0.0798 | bitblast (bit-network) |
| memmap.soc_addr_map_32 | cdcl | 122.5 | 1.0000 | 122.4 | 1.0000 | 1650.9 | 0.1494 | cdcl (default) |
| memmap.soc_addr_map_40 | cdcl | 118.2 | 1.0000 | 118.1 | 1.0000 | 2228.6 | 0.1296 | cdcl (default) |
| memmap.soc_mem_map | cdcl | 42.2 | 0.9951 | 42.8 | 0.9951 | 540.1 | 0.2580 | cdcl (default) |
| scenario.ahb_burst | mix 210/211 | 13.6 | 0.1173 | 14.4 stuck=1 | 0.0000 | 13.5 | 0.1173 | bitblast (bit-network) |
| scenario.apb_xfer | cdcl stuck=1 | 4.1 | 0.0000 | 4.2 stuck=1 | 0.0000 | 5.0 stuck=1 | 0.0000 | cdcl (default) |
| scenario.axi4_burst | mix 210/211 | 6.6 | 0.0592 | 15.8 | 0.1487 | 6.4 | 0.0592 | bitblast (bit-network) |
| scenario.bus_transaction | cdcl | 3.9 | 0.2589 | 3.9 | 0.2589 | 60.5 | 0.2587 | cdcl (default) |
| scenario.ddr5_cmd_basic | cdcl | 8.5 | 0.0057 | 8.4 | 0.0057 | 5.4 stuck=1 | 0.0000 | cdcl (default) |
| scenario.ddr5_mode_register | mix 210/211 | 6.3 | 0.0101 | 8.6 | 0.0140 | 6.3 | 0.0101 | bitblast (bit-network) |
| scenario.ddr5_timing | mix 210/211 | 8.6 | 0.2941 | 31.7 | 0.2978 | 8.6 | 0.2941 | bitblast (bit-network) |
| scenario.ddr5_timing_full | mix 210/211 | 15.9 | 0.1251 | 73.5 | 0.1294 | 15.9 | 0.1251 | bitblast (bit-network) |
| scenario.dma_desc | mix 210/211 | 142.9 | 0.0922 | 14.2 stuck=1 | 0.0000 | 141.2 | 0.0922 | bitblast (bit-network) |
| scenario.ethernet_hdr | cdcl | 1.8 | 0.9736 | 1.8 | 0.9736 | 16.9 | 0.9711 | cdcl (default) |
| scenario.fifo_ctrl | cdcl | 0.9 | 0.7367 | 0.9 | 0.7367 | 2.6 | 0.7375 | cdcl (default) |
| scenario.i2c_xfer | mix 210/211 | 6.2 | 0.0646 | 7.1 | 0.0718 | 6.2 | 0.0646 | bitblast (bit-network) |
| scenario.mem_transaction | cdcl | 7.6 | 0.5089 | 7.5 | 0.5089 | 3.4 | 0.5123 | cdcl (default) |
| scenario.pcie_tlp | cdcl | 8.1 | 0.1294 | 7.7 | 0.1294 | 7.1 | 0.1766 | cdcl (default) |
| scenario.reset_reuse | cdcl | 2.3 | 0.6705 | 2.4 | 0.6705 | 3.7 | 0.6687 | cdcl (default) |
| scenario.riscv_instr_mem | mix 210/211 | 17.9 | 0.1243 | 92.5 | 0.1196 | 17.7 | 0.1243 | bitblast (bit-network) |
| scenario.riscv_instr_rtype | mix 210/211 | 4.5 | 0.1812 | 4.5 | 0.1835 | 4.5 | 0.1812 | bitblast (bit-network) |
| scenario.riscv_pmp_cfg | cdcl | 11.5 | 0.1142 | 11.6 | 0.1142 | 10.1 | 0.0884 | cdcl (default) |
| scenario.tl_ul_item | cdcl | 18.9 | 0.0358 | 18.3 | 0.0358 | 20.8 | 0.1303 | cdcl (default) |
| scenario.usb_pkt | mix 210/211 | 18.3 | 0.0722 | 65.6 | 0.1294 | 19.0 | 0.0722 | bitblast (bit-network) |
