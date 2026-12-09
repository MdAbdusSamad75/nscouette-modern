#!/usr/bin/env bash
# Reproduce the nsCouette CI tests locally (gcc + OpenMPI + OpenBLAS + FFTW, WSL2).
# Mirrors .gitlab-ci.yml on master 353b87d; adds explicit core binding.
# Usage: tests/run_reference.sh          all tests (~28 min)
#        tests/run_reference.sh short    only the two short runs (DEBUG builds)
MODE=${1:-all}
set -uo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
REF=$ROOT/reference/nscouette
CI=$REF/.gitlab-ci/test
RUNS=$ROOT/runs/$(date +%Y%m%d-%H%M%S)
mkdir -p "$RUNS"
export OPENBLAS_NUM_THREADS=1 OMP_PLACES=cores OMP_STACKSIZE=128M
ulimit -s 128000 2>/dev/null || true
command -v numdiff >/dev/null || { echo "install numdiff first"; exit 1; }

run() {  # run <tasks> <threads> <executable> <input>; returns the mpiexec exit status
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
cp -f "$ROOT/tools/make.arch.gcc-wsl" ARCH/make.arch.gcc-wsl-dbg
cp -f "$ROOT/tools/make.arch.gcc-wsl" ARCH/make.arch.gcc-wsl-dbg-te
# DEBUG=yes builds for the short runs, as in the build-*code_gcc-mkl jobs (.gitlab-ci.yml:39,73)
make ARCH=gcc-wsl-dbg CODE=STD_CODE HDF5IO=no PROFLIB=FTIM DEBUG=yes > "$RUNS/build-std-dbg.log" 2>&1 \
  || { echo "STD DEBUG build failed: $RUNS/build-std-dbg.log"; exit 1; }
make ARCH=gcc-wsl-dbg-te CODE=TE_CODE HDF5IO=no PROFLIB=FTIM DEBUG=yes > "$RUNS/build-te-dbg.log" 2>&1 \
  || { echo "TE DEBUG build failed: $RUNS/build-te-dbg.log"; exit 1; }
STD_DBG=$REF/gcc-wsl-dbg/nsCouette.x
TE_DBG=$REF/gcc-wsl-dbg-te/nsCouette.x
if [ "$MODE" != short ]; then
{ make ARCH=gcc-wsl CODE=STD_CODE HDF5IO=no PROFLIB=FTIM &&
  make ARCH=gcc-wsl CODE=STD_CODE HDF5IO=no PROFLIB=FTIM postproc; } > "$RUNS/build-std.log" 2>&1 \
  || { echo "STD build failed: $RUNS/build-std.log"; exit 1; }
make ARCH=gcc-wsl-te CODE=TE_CODE HDF5IO=no PROFLIB=FTIM > "$RUNS/build-te.log" 2>&1 \
  || { echo "TE build failed: $RUNS/build-te.log"; exit 1; }
STD=$REF/gcc-wsl/nsCouette.x
TE=$REF/gcc-wsl-te/nsCouette.x
WAVE=$REF/gcc-wsl/waveSpeed.x
fi
echo "builds OK; results in $RUNS"

# --- 1/2: short runs, DEBUG builds (build-*code_gcc-mkl jobs) -------------------
for v in STD TE; do
  mkdir -p "$RUNS/short-$v" && cd "$RUNS/short-$v"
  shrink 27 16 32 "$REF/input_nsCouette" input_nsCouette.test_short
  exe=$STD_DBG; [ $v = TE ] && exe=$TE_DBG
  ok=0
  run 3 2 "$exe" input_nsCouette.test_short || { echo "   mpiexec exit $?"; ok=1; }
  grep -q "computed timesteps: 00000200" nscouette.out || ok=1
  result "short run $v DEBUG (3x2)" $ok
done
[ "$MODE" = short ] && exit 0

# --- 3/4: verification against stored references (verify-* jobs) ---------------
for pair in "STD reference_run_1" "TE reference_run_2"; do
  set -- $pair; v=$1; case=$2
  mkdir -p "$RUNS/verify-$v" && cd "$RUNS/verify-$v"
  exe=$STD; [ $v = TE ] && exe=$TE
  ok=0
  run 4 2 "$exe" "$CI/$case/input_nsCouette" || { echo "   mpiexec exit $?"; ok=1; }
  for f in ke_mode ke_th ke_total ke_z torque Nusselt; do
    [ -e "$CI/$case/$f" ] && numdiff --quiet --statistics "$f" "$CI/$case/$f" > "numdiff-$f.txt" 2>&1
  done
  for f in torque Nusselt; do
    [ -e "$CI/$case/$f" ] && { numdiff --relative=2e-8 "$f" "$CI/$case/$f" > "check-$f.txt" 2>&1 || ok=1; }
  done
  result "verify $v vs $case (relative 2e-8 on torque/Nusselt)" $ok
done

# --- 5: identical results for 4x2 and 8x1 (compareMPI-TEcode) -------------------
mkdir -p "$RUNS/compareMPI/a" "$RUNS/compareMPI/b" && cd "$RUNS/compareMPI"
shrink 16 24 18 "$REF/input_nsCouette" input_nsCouette.test_short
ok=0
(cd a && run 4 2 "$TE" ../input_nsCouette.test_short) || { echo "   mpiexec 4x2 exit $?"; ok=1; }
(cd b && run 8 1 "$TE" ../input_nsCouette.test_short) || { echo "   mpiexec 8x1 exit $?"; ok=1; }
n=0
for f in vel_mid ke_mode temp_mid ke_th ke_z ke_total torque Temp_energy Nusselt restart $(cd a && ls coeff_* 2>/dev/null); do
  if [ -e "a/$f" ] && [ -e "b/$f" ]; then
    n=$((n+1)); cmp -s "a/$f" "b/$f" || { echo "   differs: $f"; ok=1; }
  fi
done
[ $n -ge 3 ] || { echo "   only $n files compared (need >= 3)"; ok=1; }
result "compareMPI TE: 4x2 vs 8x1 byte-identical ($n files compared)" $ok

# --- 6: wave speed validation (validate-STDcode) --------------------------------
mkdir -p "$RUNS/validate" && cd "$RUNS/validate"
ln -fs "$CI/validation_run_1/coeff_WSPEED.00000000" .
cp "$CI/validation_run_1/coeff_WSPEED.00000000.info" restart
ok=0
run 4 2 "$STD" "$CI/validation_run_1/input_nsCouette" || { echo "   mpiexec exit $?"; ok=1; }
"$WAVE" < "$CI/validation_run_1/input_waveSpeed" > wavespeed.out 2>&1 || ok=1
ws=$(grep '# non-dimensional wavespeed' wavespeed.out | awk -F'=' '{print $2}')
awk -v w="$ws" 'BEGIN{exit !(w>0.33 && w<0.35)}' || ok=1; result "wave speed = $ws (must be in [0.33, 0.35], experiment 0.34432)" $ok
