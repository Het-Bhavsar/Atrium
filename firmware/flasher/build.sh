#!/bin/bash
# Copyright (c) 2027 Het Bhavsar. SPDX-License-Identifier: Apache-2.0
# Builds the flasher firmware. Only needed to change it: prebuilt/ has the ready file.
# WORK = a folder without spaces that holds Zephyr v4.5.1 (zephyr/), modules/hal/{nordic,cmsis_6},
# an arm-zephyr-eabi compiler (tc/) and a Python environment with Zephyr's requirements (venv/).
set -e
W=${WORK:?Set WORK, see the top of this file}; S=$(cd "$(dirname "$0")" && pwd)
export ZEPHYR_BASE=$W/zephyr ZEPHYR_TOOLCHAIN_VARIANT=cross-compile PATH="$W/venv/bin:$PATH"
export CROSS_COMPILE=$W/tc/arm-zephyr-eabi/bin/arm-zephyr-eabi-
rm -rf "$W/src-flasher"; mkdir "$W/src-flasher"
cp -R "$S/src" "$S/app.overlay" "$S/prj.conf" "$S/CMakeLists.txt" "$W/src-flasher/"
cmake -GNinja -S "$W/src-flasher" -B "$W/build-flasher" -DBOARD=nrf52840dongle/nrf52840 --fresh \
  -DZEPHYR_MODULES="$W/modules/hal/nordic;$W/modules/hal/cmsis_6" -DPython3_EXECUTABLE="$W/venv/bin/python"
ninja -C "$W/build-flasher"
echo "Built $W/build-flasher/zephyr/zephyr.hex"
