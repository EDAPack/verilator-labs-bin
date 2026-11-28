/* dv-solve randc bug repro (GAP-8): a randc variable read only zero-extended loses its
 * cycle after the first one. Build: gcc dvs-randc-exclude-repro.c -I$P/include -L$P/lib
 * -ldv_solve; run with 0 (cycles fine) and 1 (repeats one value after the first cycle). */
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <dv_solve/dv_solve.h>
#include <dv_solve/dvs_writer.h>
int main(int argc, char** argv) {
    int ext = atoi(argv[1]);
    dvs_builder_t* b = dvs_builder_create(0, NULL);
    dvs_builder_set_explicit(b);
    dvs_builder_add_var(b, 0, 3, 0, 0, 7);
    dvs_builder_set_var_kind(b, 0, DVS_VAR_RANDC);
    dvs_expr_t v = dvs_builder_expr_var(b, 0);
    dvs_expr_t c;
    if (ext) {
        v = dvs_builder_expr_extend(b, v, 3, 32, 0);
        c = dvs_builder_expr_const_sized(b, 7, 0, 32);
    } else {
        c = dvs_builder_expr_const_sized(b, 7, 0, 3);
    }
    dvs_builder_add_constraint(b, dvs_builder_expr_binary(b, DVS_BIN_NEQ, v, c));
    size_t size;
    dvs_problem_t* p = dvs_builder_finalize(b, &size);
    dvs_handle_t* h = dvs_handle_new(p, size);
    if (!h) { printf("no handle\n"); return 1; }
    uint8_t x = 0;
    dvs_ref_t ref = {&x, 3, 0, DVS_REF_SCALAR, 0};
    for (int i = 0; i < 21; ++i) {
        int rc = dvs_randomize(h, &ref, NULL, 1234 + i * 77);
        printf("%d%s ", x, rc ? "!" : "");
    }
    printf("\n");
    return 0;
}
