# Copyright (c) 2027 Het Bhavsar. SPDX-License-Identifier: Apache-2.0
# Programs the pod (nRF52832) over SWD with OpenOCD. Run it through flash.sh.
# Every step stops at the first wrong answer.
proc ctrl {reg} { return [[[target current] cget -dap] apreg 1 $reg] }
proc ctrl_set {reg v} { [[target current] cget -dap] apreg 1 $reg $v }
proc word {addr} { return [lindex [read_memory $addr 32 1] 0] }
proc hex8 {v} { return [format 0x%08X $v] }
proc stop {msg} { echo "STOP: $msg"; error $msg }

# Talks to the chip's control port only, so it also works on a locked chip. Changes nothing.
proc link {} {
    if {[catch {ctrl 0xfc} idr]} { stop "no answer from the chip: check the 5 V supply, GND, SWDIO and SWDCLK" }
    if {$idr != 0x02880000} { stop "unexpected control port ID [hex8 $idr]" }
    if {[ctrl 0xc] == 1} { set s open } else { set s locked }
    echo "LINK OK: nRF52 control port answers, debug port is $s"
    return $s
}

# Full erase. The chip (build code Gx0) can lock again at a reset, so look before resetting.
proc unlock {} {
    poll off
    ctrl_set 4 0
    ctrl_set 4 1
    for {set i 0} {[ctrl 8] != 0} {incr i} {
        if {$i >= 150} { stop "erase did not finish in 15 s" }
        sleep 100
    }
    ctrl_set 4 0
    if {[ctrl 0xc] != 1} {
        ctrl_set 0 1
        ctrl_set 0 0
        sleep 100
    }
    if {[ctrl 0xc] != 1} { stop "chip is erased but its debug port is still locked" }
    [target current] arp_examine
    halt
    echo "ERASED and open"
}

proc part {want} {
    set p [word 0x10000100]
    set v [word 0x10000104]
    set t ""
    foreach s {24 16 8 0} { append t [format %c [expr {($v >> $s) & 0xff}]] }
    echo "CHIP nRF[format %X $p], build code $t"
    if {$p != $want} { stop "this is not the expected chip ([format nRF%X $want])" }
}

proc put {file} {
    flash write_image $file
    verify_image $file
    set u [word 0x10001208]
    if {$u != 0xFFFFFF5A} { stop "UICR 0x10001208 is [hex8 $u], expected 0xFFFFFF5A" }
    echo "WRITTEN and verified, UICR 0x10001208 = [hex8 $u]"
}

proc job {mode file} {
    set s [link]
    switch $mode {
        check {
            if {$s eq "open"} { echo "CHIP nRF[format %X [word 0x10000100]]" }
            echo "DONE: nothing was changed"
        }
        pod {
            if {$s eq "open"} { part 0x52832 }
            unlock; part 0x52832; put $file
            reset run
            echo "DONE: pod flashed and started"
        }
        default { stop "unknown mode $mode" }
    }
}
