# Proposal: comparison tolerances for the ports

**Status: needs supervisor approval. Not in force.**

Background: on this machine (gcc + OpenBLAS + FFTW) the reference itself fails two CI checks
by round-off (see docs/tolerance-floor.md): verify TE reaches max rel. 2.26e-8 against the CI
limit of 2e-8 (verify_nscouette.sh:76), and compareMPI TE 4x2 vs 8x1 is not byte-identical
(run_compare.sh:69).

Proposal (moved here from docs/tolerance-floor.md):
- Compare the ports against our own gcc golden data at ~1e-14.
- Compare against the original CI references at ~5e-8 relative.

The 5e-8 value is looser than the CI's 2e-8. Until it is approved, the CI criteria apply.
