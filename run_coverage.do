catch {quit -sim}
onerror {abort}
onbreak {resume}
vlib work
vlog -sv +cover=bcesft apb_slave.sv
vlog -sv tb_apb_slave.sv
vsim -coverage work.TB
run 100 us
if {[examine -radix decimal sim:/TB/test_done] != 1} {
    error "APB tests did not complete successfully"
}
coverage save coverage.ucdb
coverage report -summary -file coverage_modelsim_summary.txt
coverage report -codeAll -details -file coverage_modelsim.txt
