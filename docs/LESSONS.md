# Lessons learned
- Without --map-by slot:PE=T --bind-to core, all MPI tasks share 2 cores: 11x slower.
- nsCouette uses FFTW_PATIENT (mod_fftw.f90:66): different task/thread layouts can differ in the last digit.
