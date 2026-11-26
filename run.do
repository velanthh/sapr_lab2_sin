catch {quit -sim}
onbreak {resume}
vlib work
vlog -sv apb_slave.sv
vlog -sv tb_apb_slave.sv
vsim work.TB
view wave
add wave sim:/TB/pclk sim:/TB/presetn
add wave sim:/TB/psel sim:/TB/penable sim:/TB/pwrite
add wave sim:/TB/pready sim:/TB/pslverr
add wave -radix hexadecimal sim:/TB/paddr sim:/TB/pwdata sim:/TB/prdata
add wave -radix unsigned sim:/TB/DUT/angle_index
add wave sim:/TB/DUT/negative
add wave -radix hexadecimal sim:/TB/DUT/result_reg
run 100 us
wave zoom full
