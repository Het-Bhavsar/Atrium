#!/bin/bash
# Copyright (c) 2027 Het Bhavsar. SPDX-License-Identifier: Apache-2.0
#
# Programs an Atrium pod with the nRF52840 Dongle as a 1.8 V flasher.
#   ./flash.sh status      the flasher's own voltage. No pod needed.
#   ./flash.sh check       does the pod's chip answer? Reads only, changes nothing.
#   ./flash.sh pod [file]  erase the chip, write, verify, start.
#                          file: atrium-pod-0.3.0-merged.hex from the release, or your own build
#                          (default: firmware/build/atrium_pod_merged.hex).
# Every run ends with DONE or STOP. Guide: docs/getting-started-nordic.md
HERE=$(cd "$(dirname "$0")" && pwd)
RELEASED=de9e3192123363fb46aed34661acd4e4544d460fc32c10ce5f8f2e7f2eae21be
stop() { echo "STOP: $*"; exit 1; }
case "$1" in status|check|pod) ;; *) sed -n '4,11s/^# \{0,1\}//p' "$0"; exit 2;; esac

if command -v ioreg >/dev/null; then USB=$(ioreg -p IOUSB -w0); else USB=$(cat /sys/bus/usb/devices/*/product 2>/dev/null); fi
echo "$USB" | grep -q "SWD probe BLOCKED" && stop "the flasher's pins are not at 1.8 V. Don't connect it to a pod."
echo "$USB" | grep -q "1.8V SWD probe" || stop "the flasher is not on USB. Nothing was done."

if [ "$1" = status ]; then
  for p in /dev/cu.usbmodem* /dev/ttyACM*; do
    [ -e "$p" ] || continue
    V=$(perl -e 'alarm 4; exec @ARGV' cat "$p" 2>/dev/null | grep -a -o -E 'VDD -?[0-9]+ mV[^V]*(READY|BLOCKED)' | tail -1)
    [ -n "$V" ] && { echo "$V"; echo "DONE: now measure VDD OUT with a meter: 1.71 to 1.89 V"; exit 0; }
  done
  stop "the flasher is on USB but did not report its voltage"
fi

HEX=-
if [ "$1" = pod ]; then
  HEX=${2:-$HERE/../build/atrium_pod_merged.hex}
  [ -f "$HEX" ] || stop "no such file: $HEX"
  HEX=$(cd "$(dirname "$HEX")" && pwd)/$(basename "$HEX")
  SUM=$( (shasum -a 256 "$HEX" || sha256sum "$HEX") 2>/dev/null | cut -c1-64)
  if [ "$SUM" = "$RELEASED" ]; then echo "File: released pod firmware 0.3.0"; else echo "File: your own build, not the released 0.3.0"; fi
  read -r -p "This erases the pod's chip. Type pod to go on: " a
  [ "$a" = pod ] || stop "cancelled, nothing was done"
fi
command -v openocd >/dev/null || stop "OpenOCD is not installed"
LOG=$(mktemp)
openocd -f interface/cmsis-dap.cfg -c "cmsis_dap_vid_pid 0x2fe3 0x0204" -c "transport select swd" -f target/nrf52.cfg \
  -c "adapter speed 400; gdb_port disabled; tcl_port disabled; telnet_port disabled" -f "$HERE/atrium.tcl" -c "catch {init}" \
  -c "if {[catch {job $1 {$HEX}} e]} { echo \"FAILED: \$e\"; shutdown error } else { shutdown }" 2>&1 |
  tee "$LOG" | grep -E "^(LINK|CHIP|ERASED|WRITTEN|STOP|DONE|FAILED)|unable to find a matching CMSIS-DAP"
echo "Full log: $LOG"
grep -q "^DONE" "$LOG" || stop "not finished"
