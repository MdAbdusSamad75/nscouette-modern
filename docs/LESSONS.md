# Lessons learned
- Without --map-by slot:PE=T --bind-to core, all MPI tasks share 2 cores: 11x slower.
- nsCouette uses FFTW_PATIENT (mod_fftw.f90:66): different task/thread layouts can differ in the last digit.
- A test script without exit-status checks can PASS a crashed run: compareMPI skipped missing
  files and reported PASS with 0 files compared. Check mpiexec status and count compared files.
- Run nsCouette only inside runs/; a manual run in reference/nscouette left outputs there.
- reference/nscouette is a submodule: its .git is a file; the local exclude file is
  .git/modules/reference/nscouette/info/exclude (git rev-parse --git-path info/exclude).
- Report a measured value above a CI limit as FAIL, even if it is round-off; put any looser
  tolerance in docs/plans/ for approval instead of in the results doc.
- Count a file list before quoting its size: I announced "15" run-output files when there were 16.
- An ambiguous "ok" after "I will wait for you to ask" is not a go-ahead for a 28-min job; ask, and even after "go ahead" the user may want it later. Confirm timing for long jobs.
