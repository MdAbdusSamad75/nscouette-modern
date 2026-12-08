# Tolerance floor of the reference on this machine
Toolchain: gcc 13.3, Open MPI 4.1.6, OpenBLAS, FFTW 3 (WSL2 Ubuntu 24.04), master 353b87d

| Test | CI criterion | Measured here | Verdict |
|---|---|---|---|
| verify STD (reference_run_1) | torque rel. 2e-8 | within 2e-8 | PASS |
| verify TE (reference_run_2) | torque/Nusselt rel. 2e-8 | max rel. 2.26e-8 | round-off from toolchain (Intel+MKL -> gcc+OpenBLAS+FFTW) |
| compareMPI TE 4x2 vs 8x1 | byte-identical | ke_th ~1.7e-15, ke_z ~2.9e-17 abs. | last-digit differences; likely FFTW_PATIENT planning (mod_fftw.f90:66) |

Consequence for the ports: compare against our own gcc golden data at ~1e-14,
against the original CI references at ~5e-8 relative.
| validate wave speed | in [0.33, 0.35] | 0.34432785 (experiment 0.34432) | PASS |
