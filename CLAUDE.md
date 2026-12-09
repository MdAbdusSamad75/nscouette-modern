# nsCouette modernization: Fortran -> C++/Kokkos and/or JAX

## Goal
Port the Fortran DNS code nsCouette (reference/nscouette, pinned at master 353b87d)
to modern C++/Kokkos and/or JAX, verified against the original. How well AI agents
do this is itself a research result: log every session in docs/agent-log.md.

## Ground truth
- The Fortran in reference/nscouette is the specification. Never edit it.
  Only exception: switchable dump instrumentation, when a plan in docs/plans/ says so.
- Any statement about a constant or default must cite file:line and the literal value
  read there. Never trust comments or memory.
- Active configuration = input_nsCouette (namelist, read from stdin) + build flag
  CODE=STD_CODE or TE_CODE. Check which branch is active before porting it.

## Translation rules
- Translate literally, routine by routine. Do not simplify, approximate, reorder
  arithmetic or "improve" anything without written approval in docs/plans/.
- Allowed mechanical changes only: 1-based -> 0-based indexing; column-major ->
  row-major via index macros/views; module globals -> explicit structs/arguments.
- If the Fortran looks wrong, report it. Do not fix it.

## Build and test
- Reference build settings: tools/make.arch.gcc-wsl (copied into ARCH/ by the test script).
- tests/run_reference.sh builds STD + TE and runs all CI tests (~28 min). Ask before running it.
- MPI runs always: OMP_PLACES=cores OPENBLAS_NUM_THREADS=1
  mpiexec -n N --map-by slot:PE=T --bind-to core  (N must divide m_r).
- Tolerances: docs/tolerance-floor.md. Never loosen a tolerance to make a test pass; report.
- Run outputs go to runs/ (git-ignored), never into reference/.

## Machine
Lenovo Legion 5, WSL2 Ubuntu 24.04, gcc 13.3, Open MPI 4.1.6, OpenBLAS, FFTW3.
8 cores / 16 threads, 23 GB RAM for WSL (the full CI uses most of it).
RTX 5060 Laptop, 8 GB (~6 GB free), sm_120, needs CUDA 12.8+.

## Never without asking
git push; deleting files outside runs/; sudo or installing packages; jobs longer than ~5 min.

## Session routine
Start: read CLAUDE.md, docs/HANDOFF.md, docs/LESSONS.md and the current plan in docs/plans/.
End: update docs/HANDOFF.md; append mistakes and fixes to docs/LESSONS.md; append one row
to docs/agent-log.md.
