# All examples at once. See README.md.
#
#   make               build and run every example on the default back-end (dvs)
#   make SOLVER=smt    the same on the SMT back-end (bundled Z3)
#   make compare       both back-ends, SEEDS seeds each; writes compare.md
#   make plot          plots from the comparison (needs matplotlib)
#   make clean
#
# EXAMPLES="01-bus-transaction 03-mul-div-64" picks a subset.

EXAMPLES  ?= $(sort $(wildcard [0-9][0-9]-*))
VERILATOR ?= verilator
SOLVER    ?= dvs
N         ?= 1000
SEEDS     ?= 5
JOBS      ?= 4
PYTHON    ?= python3

.PHONY: all run compare plot clean $(EXAMPLES)

all: run

run: $(EXAMPLES)

$(EXAMPLES):
	@echo "== $@"
	@$(MAKE) --no-print-directory -C $@ run SOLVER=$(SOLVER) VERILATOR=$(VERILATOR) JOBS=$(JOBS) | grep -E '^(EXAMPLE|BAD)'

compare:
	$(PYTHON) scripts/compare.py --n $(N) --seeds $(SEEDS) --verilator $(VERILATOR) \
	  --jobs $(JOBS) $(EXAMPLES)

plot:
	$(PYTHON) scripts/plot.py $(EXAMPLES)

clean:
	for d in $(EXAMPLES) template; do $(MAKE) --no-print-directory -C $$d clean; done
	rm -f compare.md time-per-call.png
