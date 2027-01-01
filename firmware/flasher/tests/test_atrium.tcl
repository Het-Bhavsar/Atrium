# Copyright (c) 2027 Het Bhavsar. SPDX-License-Identifier: Apache-2.0
# Runs atrium.tcl against a pretend chip. From firmware/flasher: tclsh tests/test_atrium.tcl
proc echo {m} { lappend ::log $m }; proc sleep {n} {}; proc poll {x} {}; proc halt {} {}; proc reset {x} { set ::ran 1 }
proc target {x} { return T }; proc dapcmd {a n reg args} { upvar #0 C C
  if {$C(dead)} { error "no ack" }
  if {[llength $args]} { set v [lindex $args 0]
    if {$reg==4 && $v==1} { set C(mem) {}; set C(busy) $C(erasetime); if {$C(opens) eq "erase"} {set C(open) 1} }
    if {$reg==0 && $v==1} { if {$C(opens) eq "reset"} {set C(open) 1}; if {$C(relock)} {set C(open) 0} }
    return }
  switch -- $reg { 0xfc {return $C(idr)} 0xc {return $C(open)} 8 { if {$C(busy)>0} {incr C(busy) -1; return 1}; return 0 } } }
proc T {op args} { if {$op eq "cget"} {return dapcmd} }
proc read_memory {a w n} { global C; if {!$C(open)} {error locked}
  switch -- $a { 0x10000100 {return $C(part)} 0x10000104 {return 0x41414730} 0x10001208 { return [expr {$C(mem) ne {} ? $C(uicr) : 0xFFFFFFFF}] } } }
proc flash {op f} { global C; if {!$C(open)} {error locked}; set C(mem) $f }; proc verify_image {f} { if {$::C(badverify)} {error "verify failed"} }
source [file join [file dirname [info script]] .. atrium.tcl]
set fails 0
proc try {name mode want wantran over} { array unset ::C; array set ::C {dead 0 idr 0x02880000 open 0 opens erase relock 1 erasetime 3 busy 0 part 0x52832 uicr 0xFFFFFF5A mem {} badverify 0}; array set ::C $over
  set ::log {}; set ::ran 0; set r [expr {[catch {job $mode x.hex} e] ? "stop:$e" : "ok"}]
  set good [expr {[string match $want $r] && $::ran==$wantran}]; if {!$good} {incr ::fails}; puts "[expr {$good?{pass}:{FAIL}}]  $name -> $r" }
try "pod, normal"                     pod      ok 1 {}
try "pod, opens only after reset"     pod      ok 1 {opens reset relock 0}
try "pod, stays locked"               pod      "stop:*still locked*" 0 {opens never}
try "pod, nothing connected"          pod      "stop:*no answer*" 0 {dead 1}
try "pod, wrong control port"         pod      "stop:*unexpected*" 0 {idr 0x12345678}
try "pod, erase hangs"                pod      "stop:*did not finish*" 0 {erasetime 9999}
try "pod mode on the 52840 module"    pod      "stop:*not the expected*" 0 {part 0x52840}
try "pod, verify fails"               pod      "stop:*verify failed*" 0 {badverify 1}
try "pod, UICR word wrong"            pod      "stop:*UICR*" 0 {uicr 0xFFFFFFFF}
try "pod mode on an open 52840"       pod      "stop:*not the expected*" 0 {part 0x52840 open 1 mem keep}
if {$C(mem) ne "keep"} {incr fails; puts "FAIL  wrong open chip was erased"} else {puts "pass  wrong open chip was not erased"}
try "check, locked chip"              check    ok 0 {}
if {$C(busy)!=0} {incr fails}
try "check, open chip"                check    ok 0 {open 1 mem keep}
if {$C(mem) ne "keep"} {incr fails; puts "FAIL  check changed the chip"} else {puts "pass  check changed nothing"}
puts "$fails failures"; exit [expr {$fails>0}]
