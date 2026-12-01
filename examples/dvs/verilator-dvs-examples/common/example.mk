# Included by each example's Makefile. Run from the example's directory:
#
#   make                  build and run on the default back-end (dvs)
#   make SOLVER=smt       the same with the SMT back-end (bundled Z3)
#   make run N=10000 SEED=7
#   make log              also write every solve to out/<solver>/solver-s<SEED>.log
#   make compare          both back-ends, several seeds, side by side
#   make bug-report       bundle versions, sources, logs and stats into a .tar.gz
#                         (BUG_N=100 calls, so the solver logs stay small)
#
# An example sets SRCS (default example.sv) and may add VFLAGS.

EX_ROOT   := $(abspath $(dir $(lastword $(MAKEFILE_LIST)))..)
VERILATOR ?= verilator
SOLVER    ?= dvs
N         ?= 1000
SEED      ?= 1
SEEDS     ?= 5
BUG_N     ?= 100
JOBS      ?= 4
SRCS      ?= example.sv
VFLAGS    ?=
PYTHON    ?= python3

OBJ := obj_$(SOLVER)
OUT := out/$(SOLVER)
SIM := $(OBJ)/Vtop
PLUSARGS = +verilator+seed+$(SEED) +n=$(N) \
  +csv=$(OUT)/values-s$(SEED).csv \
  +verilator+solver+stats+$(OUT)/stats-s$(SEED).txt

.PHONY: all build run log compare plot bug-report clean

all: run

build: $(SIM)

$(SIM): $(EX_ROOT)/common/ex_pkg.sv $(SRCS)
	@mkdir -p $(OUT)
	$(VERILATOR) --binary --solver-$(SOLVER) -Wno-fatal -j $(JOBS) \
	  --top-module top -Mdir $(OBJ) -o Vtop $(VFLAGS) \
	  $(EX_ROOT)/common/ex_pkg.sv $(SRCS) > $(OUT)/build.log 2>&1 \
	  || { tail -20 $(OUT)/build.log; echo "build failed: $(OUT)/build.log"; exit 1; }

run: $(SIM)
	@mkdir -p $(OUT)
	$(SIM) $(PLUSARGS) > $(OUT)/run-s$(SEED).log 2>&1 \
	  || { tail -20 $(OUT)/run-s$(SEED).log; exit 1; }
	@grep -E '^(EXAMPLE|BAD)' $(OUT)/run-s$(SEED).log
	@cat $(OUT)/stats-s$(SEED).txt

log: $(SIM)
	@mkdir -p $(OUT)
	$(SIM) $(PLUSARGS) +verilator+solver+file+$(OUT)/solver-s$(SEED).log \
	  > $(OUT)/run-s$(SEED).log 2>&1 || { tail -20 $(OUT)/run-s$(SEED).log; exit 1; }
	@grep -E '^(EXAMPLE|BAD)' $(OUT)/run-s$(SEED).log
	@echo "solver log: $(OUT)/solver-s$(SEED).log"

compare:
	$(PYTHON) $(EX_ROOT)/scripts/compare.py --n $(N) --seeds $(SEEDS) \
	  --verilator $(VERILATOR) --jobs $(JOBS) .

plot:
	$(PYTHON) $(EX_ROOT)/scripts/plot.py .

bug-report:
	VERILATOR=$(VERILATOR) SEED=$(SEED) N=$(BUG_N) $(EX_ROOT)/scripts/bug_report.sh .

clean:
	rm -rf obj_dvs obj_smt out bug-report-*.tar.gz
