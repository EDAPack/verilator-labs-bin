/* dv-solve randc bug repro 2 (GAP-8): randc c with c < x, x solved first (solve x before c).
 * Run with 0 (no order: cycles fine) and 1 (order: repeats one value after the first cycle). */
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <dv_solve/dv_solve.h>
#include <dv_solve/dvs_writer.h>
int main(int argc, char** argv) {
    int order = atoi(argv[1]);
    dvs_builder_t* b = dvs_builder_create(0, NULL);
    dvs_builder_set_explicit(b);
    dvs_builder_add_var(b, 0, 2, 0, 0, 3);  /* c */
    dvs_builder_add_var(b, 1, 2, 0, 0, 3);  /* x */
    dvs_builder_set_var_kind(b, 0, DVS_VAR_RANDC);
    dvs_builder_add_constraint(b, dvs_builder_expr_binary(b, DVS_BIN_LT, dvs_builder_expr_var(b, 0), dvs_builder_expr_var(b, 1)));
    if (order) { dvs_builder_set_var_order(b, 1, 0); dvs_builder_set_var_order(b, 0, 1); }
    size_t size;
    dvs_problem_t* p = dvs_builder_finalize(b, &size);
    dvs_handle_t* h = dvs_handle_new(p, size);
    if (!h) { printf("no handle\n"); return 1; }
    uint8_t c = 0, x = 0;
    dvs_ref_t refs[2] = {{&c, 2, 0, DVS_REF_SCALAR, 0}, {&x, 2, 0, DVS_REF_SCALAR, 0}};
    for (int i = 0; i < 12; ++i) {
        int rc = dvs_randomize(h, refs, NULL, 1234 + i * 77);
        printf("%d%s ", c, rc ? "!" : "");
    }
    printf("\n");
    return 0;
}
