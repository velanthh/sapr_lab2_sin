#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p results
verilator --binary --timing --coverage -DBATCH_TEST --top-module TB \
    --Mdir obj_dir apb_slave.sv tb_apb_slave.sv > results/build_verilator.log 2>&1
./obj_dir/VTB +verilator+coverage+file+results/coverage.dat \
    > results/simulation_verilator.log 2>&1
verilator_coverage --annotate results/annotated --annotate-min 1 results/coverage.dat
verilator_coverage --write-info results/coverage.info results/coverage.dat
