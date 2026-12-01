# template

A starting point for your own example: copy this directory, put your class
in `example.sv`, and fill in the four functions of `bench` (the comments say
what each is for). Then:

```bash
make                 # dv-solve
make SOLVER=smt      # the SMT back-end
make compare         # both, side by side
make bug-report      # a .tar.gz to attach to an issue
```

If something goes wrong on dv-solve and not on the SMT back-end (or the
other way round), a cut-down copy of this directory is the best testcase you
can send.
