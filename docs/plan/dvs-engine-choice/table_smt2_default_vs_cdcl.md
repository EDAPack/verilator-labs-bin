| bench | default engine | default us | default min-ent | cdcl engine | cdcl us | cdcl min-ent | cdcl/default |
|---|---|---:|---:|---|---:|---:|---:|
| arith.add_ovf | bb | 4.0 | 0.7208 | cdcl | 4.5 | 0.7258 | 1.12 |
| arith.alignment | bb | 9.9 | 0.2424 | cdcl | 32.2 | 0.1593 | 3.25 |
| arith.bitslice | bb | 3.8 | 0.4686 | cdcl | 3.7 | 0.4683 | 0.97 |
| arith.countones | bb | 7.8 | 0.9938 | cdcl | 30124.6 | 0.7396 | 3862.13 |
| arith.mod_align | bb | 30.5 | 0.2508 | cdcl | 5.4 | 0.2473 | 0.18 |
| arith.mul_div_64 | bb | 294.5 | 1.0000 | cdcl | 8.1 | 1.0000 | 0.03 |
| arith.pow2 | bb | 5.7 | 0.6107 | cdcl | 3.0 | 0.6124 | 0.53 |
| arith.redops | bb | 4.6 | 0.4962 | cdcl | 12.1 | 0.4992 | 2.63 |
| arith.shift_align | bb | 7.9 | 0.2616 | cdcl | 3.3 | 0.2452 | 0.42 |
| arith.shift_width | bb | 6.4 | 0.5110 | n/a | | |  |  |
| arith.sysfunc | bb | 6.2 | 0.2106 | cdcl | 10.3 | 0.2185 | 1.66 |
| arith.unsigned_ops | bb | 6.4 | 0.9914 | cdcl | 33.0 | 0.9901 | 5.16 |
| arith.verilator_operators | bb | 3.3 | 0.4006 | cdcl | 4.2 | 0.4062 | 1.27 |
| arith.wide_add_64 | bb | 13.0 | 1.0000 | cdcl | 4.1 | 1.0000 | 0.32 |
| array.array_index | bb | 25.9 | 0.3854 | mix 210/211 | 25.9 | 0.3854 | 1.00 |
| array.array_ordering | bb | 7.0 | 0.8572 | cdcl | 10.7 | 0.8632 | 1.53 |
| array.array_reduction | bb | 11.4 | 0.8901 | cdcl | 31.4 | 0.9017 | 2.75 |
| array.array_sum | bb | 169.5 | 0.7214 | cdcl | 15.4 | 0.9586 | 0.09 |
| array.assoc_basic | bb | 1.1 | - | cdcl | 2.0 | - | 1.82 |
| array.cls_arr_member | bb | 3.0 | 0.7085 | cdcl | 6.7 | 0.6991 | 2.23 |
| array.dyn_size | bb | 12.9 | 0.4095 | cdcl | 15.8 | 0.4105 | 1.22 |
| array.foreach_basic | bb | 11.6 | 0.2565 | cdcl | 18.0 | 0.2554 | 1.55 |
| array.queue_basic | bb | 12.9 | 0.3615 | cdcl | 12.9 | 0.3606 | 1.00 |
| array.sorted_increasing | bb | 34.2 | 0.8631 | cdcl | 79.4 | 0.8602 | 2.32 |
| array.sum_partition | bb | 406.8 | 0.7256 | cdcl | 39.4 | 0.8178 | 0.10 |
| array.sum_with | bb | 31.0 | 0.4927 | cdcl | 17.9 | 0.4950 | 0.58 |
| array.unique_16 | bb | 21.8 | 0.6284 | cdcl | 82.8 | 0.6248 | 3.80 |
| array.unique_32 | bb | 80.9 | 0.7380 | cdcl | 985.6 | 0.7317 | 12.18 |
| array.unique_dyn | bb | 40.3 | 0.4560 | cdcl | 33.2 | 0.4542 | 0.82 |
| array.unpacked_2d | bb | 18.1 | 0.4962 | cdcl | 59.5 | 0.4971 | 3.29 |
| construct.bool_logic | bb | 4.9 | 0.0994 | cdcl | 3.3 | 0.0813 | 0.67 |
| construct.cmp_web | bb | 7.5 | 0.9790 | cdcl | 8.6 | 0.9785 | 1.15 |
| construct.enum_basic | bb | 3.4 | 0.1296 | cdcl | 3.0 | 0.1295 | 0.88 |
| construct.enum_cond | bb | 9.9 | 0.1037 | cdcl | 9.4 | 0.2022 | 0.95 |
| construct.eq_chain | bb | 6.3 | 0.9707 | cdcl | 2.5 | 0.9926 | 0.40 |
| construct.inside_ranges | bb | 6.8 | 0.5810 | cdcl | 50.5 | 0.5820 | 7.43 |
| construct.inside_set | bb | 6.7 | 0.2580 | cdcl | 14.5 | 0.2567 | 2.16 |
| construct.ne_set | bb | 3.5 | 0.4962 | cdcl | 3.5 | 0.5005 | 1.00 |
| construct.packed_struct | bb | 3.1 | 0.9711 | cdcl | 72.0 | 0.7036 | 23.23 |
| construct.range | bb | 6.7 | 0.8095 | cdcl | 9.2 | 0.8226 | 1.37 |
| construct.signed_mix | bb | 8.2 | 0.8022 | cdcl | 91.9 | 0.8073 | 11.21 |
| construct.struct_fields | bb | 4.9 | 1.0000 | cdcl | 5.2 | 1.0000 | 1.06 |
| construct.three_unique | bb | 7.6 | 0.3748 | cdcl | 5.1 | 0.3758 | 0.67 |
| construct.width_mix | bb | 4.0 | 0.4460 | cdcl | 3.9 | 0.4446 | 0.97 |
| construct.xor_parity | bb | 9.7 | 0.8429 | cdcl | 70.9 | 0.8423 | 7.31 |
| control.cond_inside | bb | 7.2 | 0.1048 | cdcl | 11.0 | 0.1247 | 1.53 |
| control.constraint_mode | bb | 2.3 | 0.8627 | cdcl | 0.7 | 0.8629 | 0.30 |
| control.implication_chain_8 | bb | 12.0 | 0.2570 | cdcl | 13.1 | 0.2576 | 1.09 |
| control.implication_set | bb | 7.3 | 0.0387 | cdcl | 12.2 | 0.0343 | 1.67 |
| control.inheritance | bb | 2.7 | 0.6923 | cdcl | 1.8 | 0.6788 | 0.67 |
| control.inline_with | bb | 2.7 | 0.7046 | cdcl | 1.5 | 0.7098 | 0.56 |
| control.ite_cond | bb | 4.1 | 0.2031 | cdcl | 5.3 | 0.2232 | 1.29 |
| control.rand_mode | bb | 3.7 | 0.9033 | cdcl | 5.1 | 0.9108 | 1.38 |
| control.soft_override_with | mix 211/631 | 11.7 | 0.8049 | cdcl | 9.3 | 0.8192 | 0.79 |
| control.soft_relaxation | mix 421/841 | 14.1 | 0.2293 | cdcl | 13.2 | 0.2286 | 0.94 |
| control.solve_before | bb | 3.5 | 0.0050 | cdcl | 2.8 | 0.0028 | 0.80 |
| control.solve_before_array | bb | 14.1 | 0.2607 | cdcl | 12.6 | 0.2547 | 0.89 |
| dist.dist_enum | bb | 6.3 | 0.1529 | cdcl | 9.0 | 0.1529 | 1.43 |
| dist.dist_if | bb | 25.9 | 0.1291 | cdcl | 146.1 | 0.1296 | 5.64 |
| dist.dist_mixed | mix 421/691 | 51.6 | 0.1918 | cdcl | 48.0 | 0.1918 | 0.93 |
| dist.dist_range | bb | 36.1 | 0.7856 | cdcl | 35.5 | 0.7856 | 0.98 |
| dist.dist_weight_div | bb | 26.7 | 0.4225 | cdcl | 29.7 | 0.4225 | 1.11 |
| dist.randc_basic | mix 211/224 | 11.1 | 0.5185 | cdcl | 14.2 | 0.5150 | 1.28 |
| dist.randc_enum | mix 211/245 | 7.7 | 0.3351 | cdcl | 11.3 | 0.3330 | 1.47 |
| dist.weighted | bb | 28.7 | 0.1793 | cdcl | 32.1 | 0.1793 | 1.12 |
| hard.global_nested | bb | 7.0 | 0.8077 | cdcl | 10.8 | 0.8013 | 1.54 |
| hard.graph_color_8 | bb | 5.2 | 0.2040 | cdcl | 9.4 | 0.2044 | 1.81 |
| hard.knapsack_small | bb | 10.6 | 0.1102 | cdcl | 9.8 | 0.1075 | 0.92 |
| hard.magic_square_3 | bb | 28.0 | 0.2577 | cdcl | 36.5 | 0.2577 | 1.30 |
| hard.nqueens_8 | bb | 43.5 | 0.3615 | cdcl | 707.2 | 0.3575 | 16.26 |
| hard.sudoku_4x4 | bb | 21.8 | 0.2561 | cdcl | 47.1 | 0.2553 | 2.16 |
| hard.unique_64 | bb | 213.2 | 0.8888 | cdcl | 5905.7 | 0.8970 | 27.70 |
| memmap.addr_map_64 | bb | 2588.6 | 0.1291 | cdcl | 132.0 | 1.0000 | 0.05 |
| memmap.mem_partition_knapsack | bb | 138.3 | 0.2551 | cdcl | 190.4 | 0.2350 | 1.38 |
| memmap.memmap_tight_32 | bb | 14236.1 | 0.2097 | cdcl esc=1 | 2929.3 | 1.0000 | 0.21 |
| memmap.nonoverlap_regions_8 | bb | 4000.4 | 0.7139 | cdcl | 494.1 | 0.9889 | 0.12 |
| memmap.page_table_entry | bb | 14.6 | 0.0798 | cdcl | 23.3 | 0.0384 | 1.60 |
| memmap.soc_addr_map_32 | bb | 1620.9 | 0.1494 | cdcl | 135.2 | 1.0000 | 0.08 |
| memmap.soc_addr_map_40 | bb | 2227.1 | 0.1296 | cdcl | 130.9 | 1.0000 | 0.06 |
| memmap.soc_mem_map | bb | 501.6 | 0.2580 | cdcl | 50.1 | 0.9951 | 0.10 |
| scenario.ahb_burst | bb | 15.9 | 0.1173 | cdcl | 18.6 | 0.0000 | 1.17 |
| scenario.apb_xfer | bb | 6.2 | 0.0000 | cdcl | 6.9 | 0.0000 | 1.11 |
| scenario.axi4_burst | bb | 8.3 | 0.0592 | cdcl | 16.6 | 0.0745 | 2.00 |
| scenario.bus_transaction | bb | 64.0 | 0.2587 | cdcl | 4.9 | 0.2589 | 0.08 |
| scenario.ddr5_cmd_basic | bb | 7.0 | 0.0000 | cdcl | 11.1 | 0.0057 | 1.59 |
| scenario.ddr5_mode_register | bb | 6.7 | 0.0101 | cdcl | 14.4 | 0.0140 | 2.15 |
| scenario.ddr5_timing | bb | 13.6 | 0.2941 | cdcl | 39.7 | 0.2978 | 2.92 |
| scenario.ddr5_timing_full | bb | 25.6 | 0.1251 | cdcl | 90.5 | 0.1294 | 3.54 |
| scenario.dma_desc | bb | 140.1 | 0.0922 | cdcl | 19.8 | 0.0000 | 0.14 |
| scenario.ethernet_hdr | bb | 17.4 | 0.9711 | cdcl | 3.1 | 0.9736 | 0.18 |
| scenario.fifo_ctrl | bb | 3.4 | 0.7375 | cdcl | 1.8 | 0.7367 | 0.53 |
| scenario.i2c_xfer | bb | 8.1 | 0.0646 | cdcl | 10.6 | 0.0718 | 1.31 |
| scenario.mem_transaction | bb | 4.2 | 0.5123 | cdcl | 3.3 | 0.5089 | 0.79 |
| scenario.pcie_tlp | bb | 9.1 | 0.1766 | cdcl | 11.0 | 0.1294 | 1.21 |
| scenario.reset_reuse | bb | 4.3 | 0.6687 | cdcl | 1.9 | 0.6705 | 0.44 |
| scenario.riscv_instr_mem | bb | 20.7 | 0.1243 | cdcl | 30.2 | 0.1229 | 1.46 |
| scenario.riscv_instr_rtype | bb | 6.2 | 0.1812 | cdcl | 7.5 | 0.1835 | 1.21 |
| scenario.riscv_pmp_cfg | bb | 11.9 | 0.0884 | cdcl | 15.2 | 0.1142 | 1.28 |
| scenario.tl_ul_item | bb | 22.5 | 0.1303 | cdcl | 23.7 | 0.0358 | 1.05 |
| scenario.usb_pkt | bb | 22.0 | 0.0722 | cdcl | 34.7 | 0.0764 | 1.58 |
