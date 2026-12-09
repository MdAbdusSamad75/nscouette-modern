# Handoff
- State: reference (master 353b87d) builds with gcc on WSL2. tests/run_reference.sh runs all
  CI tests (~28 min) or, with argument `short`, only the two short runs on DEBUG builds (~35 s).
  Last full run: PASS short runs, verify STD, wave speed; FAIL (round-off) verify TE, compareMPI
  (see docs/tolerance-floor.md). The full script has NOT been re-run since the 2026-12-09 fixes.
- Last done (2026-12-09): script now fails a test on non-zero mpiexec exit, compareMPI FAILs if
  < 3 files compared, short runs use DEBUG=yes builds (gcc-wsl-dbg, gcc-wsl-dbg-te).
  `tests/run_reference.sh short`: both PASS. Tolerance doc corrected; the 5e-8 proposal is
  in docs/plans/tolerance-proposal.md, awaiting supervisor approval.
- Cleanup done (user OK, 2026-12-09): 16 stray run outputs deleted from reference/nscouette;
  build products ignored via .git/modules/reference/nscouette/info/exclude
  (/ARCH/make.arch.gcc-wsl*, /gcc-wsl*/). `git -C reference/nscouette status` is clean.
- Known, not reproduced locally: HDF5 output (HDF5IO=no), the m_r=32 4x2 STD short run,
  Intel -check-mpi, coverage/ford/pages.
- Full run started 01:28 and stopped by the user after the short runs (runs/20261209-012801
  is incomplete: only short-STD/short-TE, both PASS). Ignore it.
- Next: the user runs the full script themselves with nohup (the agent's 02:47 job was
  cancelled). Then compare the results with docs/tolerance-floor.md and record them here.
