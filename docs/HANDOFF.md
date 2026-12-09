# Handoff
- State: reference (master 353b87d) builds with gcc on WSL2; local CI script works (~28 min).
  Passing: short runs, verify STD, wave speed. Round-off only: verify TE, compareMPI
  (see docs/tolerance-floor.md).
- Last done: CI reproduced, tolerance floor recorded.
- Next: agent reviews tests/run_reference.sh against .gitlab-ci.yml (read-only task).
