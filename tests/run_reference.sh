#!/usr/bin/env bash
# Reproduce the nsCouette CI tests locally (gcc + OpenMPI + OpenBLAS + FFTW, WSL2).
# Mirrors .gitlab-ci.yml on master 353b87d; adds explicit core binding.
set -uo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
REF=$ROOT/reference/nscouette
CI=$REF/.gitlab-ci/test
RUNS=$ROOT/runs/$(date +%Y%m%d-%H%M%S)
mkdir -p "$RUNS"
export OPENBLAS_NUM_THREADS=1 OMP_PLACES=cores OMP_STACKSIZE=128M
ulimit -s 128000 2>/dev/null || true
command -v numdiff >/dev/null || { echo "install numdiff first"; exit 1; }

run() {  # run <tasks> <threads> <executable> <input>
  OMP_NUM_THREADS=$2 mpiexec -n "$1" --map-by slot:PE="$2" --bind-to core "$3" < "$4" > nscouette.out 2>&1
}
shrink() {  # shrink <m_r> <m_th> <m_z0> <input> <output>   (same sed as the CI)
  sed -e "s/m_r\s*=\s*\([0-9]\+\)/m_r = $1/" -e "s/m_th\s*=\s*\([0-9]\+\)/m_th = $2/" \
      -e "s/m_z0\s*=\s*\([0-9]\+\)/m_z0 = $3/" -e 's/numsteps\s*=\s*\([0-9]\+\)/numsteps = 200/' \
      -e 's/dn_hdf5\s*=\s*\([0-9]\+\)/dn_hdf5 = 100/' "$4" > "$5"
}
result() { if [ "$2" -eq 0 ]; then echo "PASS  $1"; else echo "FAIL  $1   (see $PWD)"; fi; }

# --- build STD and TE variants into separate folders --------------------------
cd "$REF"
cp -f "$ROOT/tools/make.arch.gcc-wsl" ARCH/make.arch.gcc-wsl
cp -f "$ROOT/tools/make.arch.gcc-wsl" ARCH/make.arch.gcc-wsl-te
{ make ARCH=gcc-wsl CODE=STD_CODE HDF5IO=no PROFLIB=FTIM &&
  make ARCH=gcc-wsl CODE=STD_CODE HDF5IO=no PROFLIB=FTIM postproc; } > "$RUNS/build-std.log" 2>&1 \
  || { echo "STD build failed: $RUNS/build-std.log"; exit 1; }
make ARCH=gcc-wsl-te CODE=TE_CODE HDF5IO=no PROFLIB=FTIM > "$RUNS/build-te.log" 2>&1 \
  || { echo "TE build failed: $RUNS/build-te.log"; exit 1; }
STD=$REF/gcc-wsl/nsCouette.x
TE=$REF/gcc-wsl-te/nsCouette.x
WAVE=$REF/gcc-wsl/waveSpeed.x
echo "builds OK; results in $RUNS"

# --- 1/2: short runs (build-*code_gcc-mkl jobs) --------------------------------
for v in STD TE; do
  mkdir -p "$RUNS/short-$v" && cd "$RUNS/short-$v"
  shrink 27 16 32 "$REF/input_nsCouette" input_nsCouette.test_short
  exe=$STD; [ $v = TE ] && exe=$TE
  run 3 2 "$exe" input_nsCouette.test_short
  grep -q "computed timesteps: 00000200" nscouette.out; result "short run $v (3x2)" $?
done

# --- 3/4: verification against stored references (verify-* jobs) ---------------
for pair in "STD reference_run_1" "TE reference_run_2"; do
  set -- $pair; v=$1; case=$2
  mkdir -p "$RUNS/verify-$v" && cd "$RUNS/verify-$v"
  exe=$STD; [ $v = TE ] && exe=$TE
  run 4 2 "$exe" "$CI/$case/input_nsCouette"
  for f in ke_mode ke_th ke_total ke_z torque Nusselt; do
    [ -e "$CI/$case/$f" ] && numdiff --quiet --statistics "$f" "$CI/$case/$f" > "numdiff-$f.txt" 2>&1
  done
  ok=0
  for f in torque Nusselt; do
    [ -e "$CI/$case/$f" ] && { numdiff --relative=2e-8 "$f" "$CI/$case/$f" > "check-$f.txt" 2>&1 || ok=1; }
  done
  result "verify $v vs $case (relative 2e-8 on torque/Nusselt)" $ok
done

# --- 5: identical results for 4x2 and 8x1 (compareMPI-TEcode) -------------------
mkdir -p "$RUNS/compareMPI/a" "$RUNS/compareMPI/b" && cd "$RUNS/compareMPI"
shrink 16 24 18 "$REF/input_nsCouette" input_nsCouette.test_short
(cd a && run 4 2 "$TE" ../input_nsCouette.test_short)
(cd b && run 8 1 "$TE" ../input_nsCouette.test_short)
ok=0
for f in vel_mid ke_mode temp_mid ke_th ke_z ke_total torque Temp_energy Nusselt restart $(cd a && ls coeff_* 2>/dev/null); do
  if [ -e "a/$f" ] && [ -e "b/$f" ]; then cmp -s "a/$f" "b/$f" || { echo "   differs: $f"; ok=1; }; fi
done
result "compareMPI TE: 4x2 vs 8x1 byte-identical" $ok

# --- 6: wave speed validation (validate-STDcode) --------------------------------
mkdir -p "$RUNS/validate" && cd "$RUNS/validate"
ln -fs "$CI/validation_run_1/coeff_WSPEED.00000000" .
cp "$CI/validation_run_1/coeff_WSPEED.00000000.info" restart
run 4 2 "$STD" "$CI/validation_run_1/input_nsCouette"
"$WAVE" < "$CI/validation_run_1/input_waveSpeed" > wavespeed.out 2>&1
ws=$(grep '# non-dimensional wavespeed' wavespeed.out | awk -F'=' '{print $2}')
awk -v w="$ws" 'BEGIN{exit !(w>0.33 && w<0.35)}'; result "wave speed = $ws (must be in [0.33, 0.35], experiment 0.34432)" $?
