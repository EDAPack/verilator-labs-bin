# Triage: randomization tests failing with dv-solve as the default solver

Run: worktree `build/dvs-fix` (branch `dvs-integ`), built `--with-default-solver=dvs`.
282 tests (t_constraint*, t_randomize*, t_rand*, t_std_randomize*, t_dvs*), 95 failures
(`build/dvs-default-t4.log`). Source refs are to `build/dvs-fix/src`; dv-solve headers are
`build/dvs-main/prefix/include/dv_solve/`.

## Summary

| Class    | Tests | Fix |
|----------|------:|-----|
| SMT      | 28 | add `--solver-smt` to the test's `verilator_flags2` |
| GAP      | 62 | make DVS accept the construct (19 feature groups below; many tests have more than one blocker) |
| BEHAVIOR | 5  | 3 unsat-report differences (one a real bug), 1 dv-solve solve failure, 1 internal fault |

What dv-solve already provides, and what it does not (from the headers):
- Variables of 1 to `DVS_MAX_WIDTH` (2^24) bits. Over 64 bits they are bit-blasted
  (`dvs_writer.h:154`), and there are wide constants (`dvs_builder_expr_const_wide`). **But** the
  handle interface reads and writes values only through `dvs_ref_t`, which is 1 to 64 bits,
  `DVS_REF_SCALAR` only (`dv_solve.h:418-431`). Array elements are 1 to 64 bits
  (`dvs_builder_add_array`, `dvs_writer.h:358`).
- `dvs_builder_expr_countones` and `dvs_builder_expr_clog2` exist (`dvs_writer.h:331,335`).
  Verilator does not map them yet.
- `DVS_VAR_RANDC` exists, and `dvs_randomize()` keeps the randc history (`dvs_writer.h:200-212`,
  `dv_solve.h:488-495`).
- A `dist` guard, its values and its weights may read only STATE variables (`dvs_builder_add_dist_ex`,
  `DVS_COMPILE_DIST_RAND`).
- `dvs_builder_add_all_different` takes no guard and is not allowed in a foreach body.
- At most 64 soft constraints (a 64-bit active mask, `DVS_COMPILE_ADD_UNSUPPORTED`).
- Solve order is set per whole array (`dvs_builder_set_array_order`), not per element.
- There is no public unsat-core API. `dvs_contradiction.h` (`contra_quick_core`, MUS) is internal
  only.

## SMT: add `--solver-smt` (28)

| Test | Reason |
|------|--------|
| t_constraint_rand_sampler | greps `; sampler: default` in the SMT solver log |
| t_constraint_rand_sampler_solver | greps `; sampler: solver`, `:random-seed` in the SMT solver log |
| t_constraint_rand_sampler_default | expects `-DVM_RAND_SAMPLER_DEFAULT` in the .mk, then a sampler line in the SMT log |
| t_constraint_one_term | greps SMT-LIB2 text `(bvor #b0`, `(bvadd #x00` |
| t_constraint_nosolver_bad | `VERILATOR_SOLVER=someimaginarysolver` must fail; DVS never spawns a solver |
| t_constraint_solver_cmake | CMake build with a bogus `VERILATOR_SOLVER` must fail; greps the sampler line |
| t_randomize_solver_reply | solver-reply parser fault injection (NPASS counts are off by one) |
| t_randomize_solver_core | tamper solver `unsat_recheck` protocol |
| t_randomize_solver_pipe | dying, mute or garbage solver subprocess |
| t_constraint_array_limit | expects the SMT-only CONSTRAINTIGN for `--constraint-array-limit`; DVS solves the reduction natively and the test then passes (verified by a scratch build and run) |
| t_constraint_arr_with_arrsize_unsup | golden is an SMT Unsupported plus an internal error (`V3SolverSmt.cpp: Should be MemberRef`). DVS accepts it: only the test's own IGNOREDRETURN lint fires, and the binary hits the test's intended null `s[0]` |
| t_randomize_with_dyn_arr_unsup | lint expects the SMT "Randomization of an index to a non-random variable". DVS accepts, and the full build and run passes |
| t_randomize_with_dyn_arr_multi_dyn_unsup | lint expects the SMT "Complex expression captured...". DVS accepts, and the run passes |
| t_constraint_assoc_arr_bad | golden: SMT CONSTRAINTIGN "keys of 144bits" plus 3x "Illegal non-integral expression" (emitted only in `V3SolverSmt.cpp:1842`, not in the front end). DVS reports "Unsupported: associative array with keys of type ..." for the same lines. *Note:* an IEEE 18.3 legality check lives only in the SMT back-end. Consider moving it to V3Randomize so both back-ends give it |
| t_constraint_countbits_unsup | SMT "non-constant control in $countbits"; DVS: COUNTBITS op |
| t_constraint_dist_randmode_unsup | SMT "'rand_mode' on a variable used inside this form of 'dist'"; DVS: dist of expression / dyn element |
| t_constraint_func_call_unsup | SMT CONSTRAINTIGN "complex function, treating as state"; DVS: FUNCREF error |
| t_constraint_global_arr_unsup | SMT "Nested array element access in global constraint" etc.; DVS: different set of Unsupported |
| t_constraint_global_cls_arr_2d_unsup | SMT "Nested array element access"; DVS: `class Foo$[]` var and 2-dim foreach |
| t_constraint_non_const_exp_pow_unsup | SMT CONSTRAINTIGN `x ** y`; DVS errors POWSS (keep it unsupported even after the POW lowering below) |
| t_constraint_non_base2_pow_unsup | SMT CONSTRAINTIGN `3 ** n`; DVS errors POWSU (same) |
| t_constraint_real_array_eq_unsup | SMT "real value in this constraint expression"; DVS: unpacked array whole, `real` var |
| t_constraint_real_struct_eq_unsup | same, whole struct with a real member |
| t_constraint_red_arr_unsup | SMT CONSTRAINTIGN reduction on a dynamic array inside an array or struct; DVS: `int$[]` element type |
| t_constraint_unique_unsup | SMT CONSTRAINTIGN (unique on a dynamic array in a conditional; scalar vs array); DVS errors on the first one only |
| t_constraint_unsup | SMT "Unsupported expression inside constraint" (real `>`); DVS: operator GTD |
| t_constraint_unsup_unq_arr | SMT CONSTRAINTIGN unique on >100 / multi-dim arrays; DVS: arrays-of-arrays var types |
| t_randomize_method_types_unsup | SMT CONSTRAINTIGN "randomizing this expression"; DVS: `int$[]` in inline with on handles |

In every `_unsup`/`_bad` above, both back-ends reject the construct, or DVS accepts it. The .out
differs only in wording and in which errors are reported. In none of them does DVS add an error on
top of a matching front-end diagnostic. That case happens only in t_randomize_soft_foreach_bad (GAP-15).

## GAP: DVS rejects a legitimately exercised construct (62)

The groups are ordered by tests unblocked per effort. "Sole" counts the tests whose only blocker
is this group. "+n" counts the tests that also need other groups. Check = `V3SolverDvsCheck.cpp`,
Build = `V3SolverDvsBuild.cpp`.

### GAP-1 `$isunbounded` (sole 2; trivial; Verilator only)
- Tests: t_constraint_isunbounded, t_constraint_isunbounded_unsup
- Source: Check:549 (ISUNBOUNDED is not in `dvsIsMappable`, Build:1868)
- Fix: do what the SMT path does (`V3SolverSmt.cpp:1528`): fold to constant 0 and emit the same
  CONSTRAINTIGN "Unsupported: $isunbounded() in a constraint, treating as constant". Then the
  `_unsup` golden matches too. Best done in a shared pre-pass.

### GAP-2 Bit-count and reduction functions: `$countones/$onehot/$onehot0/$countbits/$clog2`, `^x` (sole 3, +1; low; Verilator only)
- Tests: t_constraint_countones, t_constraint_sysfunc, t_randomize_uniform_bitcount; +redops (also GAP-11)
- Source: Check:549 (COUNTONES, ONEHOT, ONEHOT0, COUNTBITS, CLOG2, REDXOR are not mappable)
- dv-solve already has `EXPR_COUNTONES`/`EXPR_CLOG2`. Lowering: onehot is `countones==1`, onehot0 is
  `<=1`, `$countbits(x, const ctrl)` is countones of `x` / `~x` / their sum, and REDXOR is
  `countones(x)&1` (or an extract-XOR chain). Map them in Build and add them to `dvsIsMappable`.
  About 1 day.

### GAP-3 `**` with a constant exponent or base 2 (sole 2; low; Verilator only)
- Tests: t_constraint_operators (9x POW/POWSS/POWUS/POWSU, all constant exponents incl. negative and 0),
  t_randomize_pow2 (`2 ** n`)
- Source: Check:549
- Lowering: `2**n` becomes `n < W ? 1<<n : 0` (signed n: `n<0 ? 0 : ...`), `x**k` becomes a multiply
  chain, `x**0` becomes 1, and a negative k follows the IEEE 11.4.3 table (`x==1 ? 1 : x==-1 ? ±1 : 0`).
  Keep non-constant exponents unsupported (the two `_pow_unsup` tests stay SMT). About 1 day.

### GAP-4 Function calls in constraints (sole 3; low-medium; Verilator only)
- Tests: t_constraint_func_call, t_constraint_func_call_root_varref, t_constraint_rand_member
  (FUNCREF and METHODCALL from a cloned nested constraint)
- Source: Check:549 (`operator FUNCREF '...'`)
- The SMT path inlines single-return functions (`V3SolverSmt.cpp:2823`, `extractReturnExpr` plus
  `V3Task::taskConnects`). Hoist that into a shared pre-pass, or reuse it from DVS. Complex bodies
  stay CONSTRAINTIGN as state (this keeps func_call_unsup consistent). 1-2 days.

### GAP-5 Constraints that read only state values (sole 1; low; Verilator only)
- Test: t_randomize_method_with_scoping (`f.randomize() with { e.c1_f == local::e.c2_f; }` etc.)
- Source: Build:1624 "constraints without variables"
- Fix: evaluate the items as a pre-call check (randomize returns 0 if false), or add a STATE
  placeholder as Build:1629 already does for imports. Under 1 day.

### GAP-6 `disable soft` (sole 2, +1; low-medium; Verilator only)
- Tests: t_constraint_json_only, t_randomize; +t_constraint_implication_set (also GAP-7)
- Source: Check:339
- Lowering: for `[cond ->] disable soft v`, rewrite each earlier/lower-priority soft constraint that
  reads `v` as soft `!(cond) -> expr`. This is valid even for a random cond. An unconditional one
  just drops those softs. The SMT path already hoists conditional disable-softs. 1-2 days.

### GAP-7 `unique` under a condition or in a `constraint_mode()` block (sole 2, +1; low-medium)
- Tests: t_constraint_unique_cond, t_constraint_unique_mode; +t_constraint_implication_set
- Source: Check:361
- `dvs_builder_add_all_different` takes no guard. Verilator side: expand to guarded pairwise `!=`
  (fixed arrays and scalars: O(n²) terms; a dynamic array needs a 2-level foreach with `i<j`).
  The cleaner route is a guard argument on all_different in dv-solve (small library change).
  1-3 days.

### GAP-8 randc in constraints (sole 4, +2; medium; Verilator side, library has it)
- Tests: t_randc_constraint, t_randc_enum_constraint, t_randc_wide_constraint (16-bit; 60-bit enum),
  t_constraint_randc_solve_before; +t_randomize_null, t_constraint_global_arr_nested
- Source: Build:1838 (`dvsRandVarUnsupported`), reported via Check:104
- dv-solve has `DVS_VAR_RANDC` with history kept by `dvs_randomize()` (an UNSAT call ends every
  cycle). Fix: declare the variable with that kind and stop using Verilator's own randc
  permutation for constrained randc. Risks: the cost of a 16-bit randc history, the 60-bit enum
  domain, and randc interacting with solve-before stages (that test exists). 2-4 days.

### GAP-9 Unpacked struct members (sole 4, +4; medium; Verilator only)
- Tests: t_constraint_struct, t_constraint_struct_unref, t_constraint_real_struct_field,
  t_randomize_solve_before_foreach (fixed array of structs, packed member in solve-before);
  +t_randomize_copy_constr, t_constraint_struct_complex, t_constraint_assoc_arr_basic (GAP-12),
  t_constraint_foreach (GAP-18)
- Source: Check:256 (`checkField`), Build:1844 ("random variable of type 'struct ...'"),
  Check:162 ("'solve before' of an expression" for packed member selects)
- Fix: flatten a rand unpacked struct (scalar or in a fixed array) into one variable per integral
  rand member. Build already does this per member for dynamic arrays of structs. Skip non-integral
  members such as `real` unless they are read. Map `s.m` and `a[i].m` to them, and `solve before`
  of a packed member select to its base variable. 3-5 days.

### GAP-10 `dist` beyond "variable, state guard, state weights" (sole 9, +1; medium-high)
- 10a. dist inside an implication or if, as an expression ("operator DIST"): t_constraint_dist_foreach_if
  (`foreach gate -> (a[i] dist {...})`, state gate). Check:549. Low: lift into a ConstraintIf,
  then use `add_dist_ex` with a STATE guard.
- 10b. dist of an expression (struct member, import `s.x`, `get().x`, `x[15:0]`, `(b?x:y)`,
  `q[pick].x`, part select in a dynamic foreach): t_constraint_dist_call_owner,
  t_constraint_dist_randmode_dynamic_array (Check:313), t_constraint_dist_randmode_frozen. Check:162/313.
- 10c. dist under a random condition: t_randomize_dist_conditional, t_randomize_dist_implication,
  t_constraint_dist_if_foreach, (dist_randmode_frozen). Check:298. dv-solve forbids it
  (`DVS_COMPILE_DIST_RAND`).
- 10d. values or weights that read random variables: t_constraint_dist_nonconst,
  t_constraint_inside_impl_mixwidth, t_randomize_dist_foreach (`:/ wgt_zero`, a rand). Check:327.
- Route: the SMT path's Verilator-side lowering, a weighted bucket picked at runtime plus a
  ConstraintIf chain (`V3SolverSmt.cpp:3304-3712`), can be reused as the DVS fallback for 10b/10c.
  The bucket constraint becomes soft (or `guard -> expr inside bucket`). 10d needs the weight
  variables solved first: either a library change (dist entries may read variables of an earlier
  solve-order stage) or a two-phase solve on the Verilator side. dist_randmode_frozen also needs
  GAP-13. 10a: about 1 day. 10b/10c: 3-4 days. 10d: library change, about 1 week.

### GAP-11 Scalars wider than 64 bits read whole (sole 4, +3; medium)
- Tests: t_constraint_shift_width, t_randomize_method_constraints, t_randomize_unpacked_wide,
  t_std_randomize; +t_randomize_null (GAP-8), t_constraint_redops (GAP-2), t_constraint_assoc_arr_wide (GAP-12)
- Source: Check:143 (random var), Check:521/495 (wide state operand), Check:553 (wide expression)
- dv-solve solves wide variables and expressions (bit-blast, `const_wide`), but `dvs_ref_t` caps a
  value at 64 bits. Options: (a) a small library change adding a `DVS_REF_WORDS` layout for VlWide
  storage, then declare wide variables natively; (b) Verilator only: keep the 32-bit word variables
  (`newElemVars`), build a whole read as `EXPR_CONCAT(words)`, and pass wide state operands as
  concats of word STATE variables or wide constants. (a) is cleaner, about 2-3 days with the library.
  (b) is about 3-4 days.
- t_randomize_queue_wide (sole 1) is the same feature for dynamic/queue elements:
  `dvs_builder_add_array` takes elem_width ≤64, so it needs a library change (or parallel per-word
  arrays). Source Check:521/553, Build:1848.

### GAP-12 Associative arrays: string, wide or non-integral keys, `size()`, non-rand assoc (sole 2, +5; medium)
- Tests: t_constraint_solve_before_assoc, t_randomize_assoc_size (string keys, `data.size()`);
  +t_constraint_assoc_arr_wide (keys 65/129 bits plus GAP-11), t_constraint_assoc_arr_basic,
  t_constraint_struct_complex, t_randomize_copy_constr, t_randomize_scoped_arg_array_randmode
- Source: Build:1818 (key type), Check:534 (assoc that is not a rand var of this object, a state
  read), Check:549 (`'size'` on an assoc array)
- Verilator only: keys are read before the call, so a key of any type only selects an existing
  element. The integral-key element mapping can be generalized to string and wide keys. A state
  assoc read becomes a STATE value. `size()` of a rand assoc is the current size (a state value).
  2-4 days.

### GAP-13 rand_mode()/randomize(args) on static variables and dynamic arrays (sole 1, +4; medium)
- Tests: t_randomize_rand_mode_static; +t_randomize_scoped_arg_array_randmode, t_randomize_with_size,
  t_constraint_dynarray_struct, t_constraint_dist_randmode_frozen
- Source: Build:1840
- `dvs_randomize(modes)` must be NULL, and the array kind (RAND/STATE) is fixed when the problem is
  built. Verilator side: give static variables the existing hold constraint. For dynamic arrays
  either build two problem variants or add a per-element `!mode -> a[i]==old[i]` against a STATE
  copy array. A per-call array mode in dv-solve would be cleaner. 3-5 days.

### GAP-14 Inline `with {}` touching a dynamic array on a class with rand handles or extended constraints (+2; medium)
- Tests: t_randomize_with_size, t_constraint_dynarray_struct (both also need GAP-13)
- Source: Check:100 (`m_inlinePart`). Parts and imports do not carry dynamic arrays. This is likely
  a library change for slot/part arrays (`dvs_randomize_parts`). About 1 week.

### GAP-15 More than 64 soft constraints in one call (sole 2; library)
- Tests: t_randomize_soft_foreach, t_randomize_soft_foreach_bad. For `_bad`, the golden's front-end
  NONSTD/CONSTRAINTIGN warnings match line for line. DVS only appends
  "Unsupported: more than 64 soft constraints in one randomize() call" (Build:1558). The `?v=latest`
  lines differ only before normalization.
- Library change: the active-soft set is a 64-bit mask (`DVS_MAX_SOFTS`, Build:148). It needs a
  bitset. Medium, in dv-solve.

### GAP-16 Whole unpacked array in a constraint / random index into a fixed array (sole 1; low-medium)
- Test: t_randomize_std_array_index (`probe == cube[i]`, rand `i`)
- Source: Check:137. Lowering: elementwise conjunction, with a random index as an ITE chain or
  `EXPR_ARRAY_SELECT`. 1-2 days.

### GAP-17 Nested dynamic arrays / multi-dim foreach (sole 3; high; library)
- Tests: t_constraint_dyn_queue_basic (`q[$][$]`, `[][$]`), t_randomize_queue_size (`q2[$][$]`),
  t_randomize_with_dyn_arr_multi_dyn (`rand int arr[][]`)
- Source: Build:1844 ("random variable of type 'int$[]'" as element), Check:394 (foreach >1 dim)
- dv-solve arrays hold scalars only (ArraySpec `elem_width` 1..64), so it needs a library model for
  arrays of arrays (sizes per row). About 1-2 weeks.

### GAP-18 Per-element solve order in a dynamic foreach (+1; high; library)
- Test: t_constraint_foreach (`solve cfg[(i/2)*2].a before cfg[(i/2)*2+1].a`, also GAP-9)
- Source: Build:1485 "circular 'solve before' ordering". The order is per whole array, so `a before a`.
  It needs per-element stages in dv-solve.

### GAP-19 Arrays of class handles / other objects' arrays (sole 2, +1; high)
- Tests: t_constraint_assoc_class_member (non-rand dyn array of handles, `member_c[i].member_b.member_a`),
  t_constraint_dyn_size_class (`sc.subArr.size`, `sc.assocArr.size`);
  +t_constraint_global_arr_nested (fixed/assoc arrays of handles, also GAP-8)
- Source: Check:129 (`otherObject`), Check:133/409, Check:272, Check:432
- This extends slots and imports to arrays of another object and to fixed/assoc handle arrays.
  Verilator plus library (slot arrays), 1-2 weeks.

### Remaining one-offs
- t_constraint_enum_lambda_arg: array locator `items.find(item) with (...)`.size() (Check:549
  `operator 'find'`). It needs a counting reduction: `find(...).size()` is `sum(item -> cond ? 1 : 0)`,
  which maps onto the existing `EXPR_REDUCE`. Low-medium for this pattern only.
  **Done (f19f, 2026-11-28; passes).** In `src/V3SolverDvs.cpp`, before the check:
  `foldLocatorSize()` rewrites `a.find*(...) with (c).size()` into `a.sum() with (c ? 1 : 0)`.
  This covers find and find_index. For find_first/last(_index) it is `sum != 0 ? 1 : 0`.
  `unrollReductions()` unrolls a reduction over a fixed array indexed from 0 into `a[i]` terms when
  the array's elements are unpacked structs (`item.m`; the test's second class needed this), or
  when the array is not random but the `with` expression reads a rand variable.
  The second case fixes an existing silent mis-solve: such a sum was evaluated as state before the
  call. The same case over a dynamic array was also mis-solved; it is now refused.
  Still refused, with clear messages:
  - any other use of a locator result (`find_first(...)[0]`, `inside`);
  - `item.m` over a dynamic array, queue or non-0-based fixed array of structs;
  - a non-rand dynamic array whose `with` expression reads a rand variable.
  Side fix: `AstTypeTable::findQueueIndexDType()` marks its type generic. Otherwise V3Dead deleted
  it once unreferenced and left a dangling table pointer.
  Tests: `t_dvs_find_size`, `t_dvs_find_size_unsup`.
- t_constraint_struct_complex needs GAP-9, GAP-12 and struct members of array type
  (`random member of type 'int$[0:2]' of a struct`, Build:1828). It is the last of its family to pass.

## BEHAVIOR (5)

- **t_constraint_unsat_nowarn: DVS bug.** `+verilator+wno+unsatconstr+1` is ignored.
  `VlDvsHandles::report()` (`include/verilated_solver_dvs.cpp:197-229`) never checks
  `Verilated::threadContextp()->warnUnsatConstr()`, which the SMT path checks
  (`verilated_random.cpp:1581`). It is a one-line fix.
- **t_constraint_unsat, t_constraint_unsat_protect_ids: diagnostic difference.** DVS has no unsat
  core, so after an extra header line `Unsatisfied constraints in randomize() call` it lists **every**
  hard constraint of the site, including unviolated ones (data_range when only addr is out of
  range). It also lists the inline `with` constraint twice (2 items from one `with` block). The
  golden expects the minimal core. Choices: (1) add `--solver-smt`. The test's subject is the core
  report, so that is acceptable. (2) Have dv-solve export a core (`dvs_contradiction.h`
  `contra_quick_core`/MUS exists internally) and stop the duplicate `with` entry. That is a library
  API change. The duplicate `with` entry and the header line should be fixed either way if DVS
  output is meant to match.
- **t_constraint_solve_before_array: dv-solve solve failure.** Class `Mul`
  (`solve prescale before ticks; foreach (ticks[i]) ticks[i]*(prescale[i]+1) <= 5000`, 32-bit
  unsigned) returns neither OK nor UNSAT ("could not solve", runtime `report()`), for every seed tried
  (1, 2, 3). It is satisfiable (ticks=0 always works), so this is a dv-solve bug or limitation:
  a wrapping 32-bit nonlinear multiply after the solve-order stage pins `prescale`. All other classes
  in the test pass.
- **t_randomize_prepost_nested:** Verilator internal fault at compile time. Not triaged (owner is
  handling it).
