# Copyright (c) 2026 Het Bhavsar
# SPDX-License-Identifier: Apache-2.0
"""Check the debug-port word (UICR.APPROTECT) in a pod image for the SWD pads.

The pod's nRF52832 is build code Gx0 (revision 3). On it the debug port is locked unless
UICR.APPROTECT (0x10001208) holds 0x5A AND the firmware copies that into APPROTECT.DISABLE at
start-up, which Zephyr does with CONFIG_NRF_APPROTECT_USE_UICR. An erased UICR (0xFFFFFFFF) means
locked. So a bench image must carry the word itself: a chip erase leaves it erased, and the pod
would lock at its first power cycle, taking the RTT log with it (found 2026-12-01).

Usage:
  python3 -I firmware/tests/check_uicr.py --open  build/atrium_pod_merged.hex   bench image
  python3 -I firmware/tests/check_uicr.py --absent build/atrium_pod_merged.hex  production image
  python3 -I firmware/tests/check_uicr.py --self-test
Exit code 1 on any mismatch.
"""
import argparse
import os
import sys

FW = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OPEN_HEX = os.path.join(FW, 'boards', 'atrium', 'atrium_pod', 'uicr_debug_open.hex')
APPROTECT = 0x10001208
HW_DISABLED = 0x5A


def read_hex(text):
    """{address: byte} of an Intel HEX text; raises ValueError on a bad record or checksum."""
    mem, base = {}, 0
    for n, line in enumerate(text.splitlines(), 1):
        line = line.strip()
        if not line:
            continue
        if line[0] != ':':
            raise ValueError(f'line {n}: no start code')
        rec = bytes.fromhex(line[1:])
        if len(rec) < 5 or len(rec) != rec[0] + 5 or sum(rec) & 0xFF:
            raise ValueError(f'line {n}: bad length or checksum')
        count, addr, kind, data = rec[0], (rec[1] << 8) | rec[2], rec[3], rec[4:-1]
        if kind == 0:
            for i in range(count):
                mem[base + addr + i] = data[i]
        elif kind == 4:
            base = ((data[0] << 8) | data[1]) << 16
        elif kind == 2:
            base = ((data[0] << 8) | data[1]) << 4
    return mem


def approtect(mem):
    """The 32-bit UICR.APPROTECT word in the image, or None if the image leaves it alone."""
    b = [mem.get(APPROTECT + i) for i in range(4)]
    if all(x is None for x in b):
        return None
    if any(x is None for x in b):
        raise ValueError('UICR.APPROTECT is only partly written')
    return b[0] | (b[1] << 8) | (b[2] << 16) | (b[3] << 24)


def is_open(mem):
    word = approtect(mem)
    return word is not None and (word & 0xFF) == HW_DISABLED


def self_test():
    cases = 0

    def check(cond, what):
        nonlocal cases
        cases += 1
        if not cond:
            print(f'FAIL {what}')
            sys.exit(1)

    rec = read_hex(open(OPEN_HEX, encoding='ascii').read())
    check(approtect(rec) == 0xFFFFFF5A, 'the shipped record writes 0xFFFFFF5A at 0x10001208')
    check(set(rec) == {APPROTECT + i for i in range(4)}, 'the shipped record touches nothing else in UICR')
    check(is_open(rec), 'the shipped record reads as open')
    app = read_hex(':020000040000FA\n:0400000001020304F2\n:00000001FF\n')
    check(approtect(app) is None and not is_open(app), 'an image with no UICR record is not open')
    erased = read_hex(':020000041000EA\n:04120800FFFFFFFFE6\n:00000001FF\n')
    check(not is_open(erased), 'an erased word (0xFFFFFFFF) is locked on revision 3')
    locked = read_hex(':020000041000EA\n:0412080000FFFFFFE5\n:00000001FF\n')
    check(not is_open(locked), '0x00 is locked')
    try:
        read_hex(':041208005AFFFFFF8C\n')
        check(False, 'a bad checksum is rejected')
    except ValueError:
        check(True, 'a bad checksum is rejected')
    print(f'check_uicr self-test: {cases} of {cases} passed')


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('image', nargs='?')
    ap.add_argument('--open', action='store_true', help='the image must open the debug port')
    ap.add_argument('--absent', action='store_true', help='the image must not write UICR.APPROTECT')
    ap.add_argument('--self-test', action='store_true')
    a = ap.parse_args()
    if a.self_test:
        self_test()
        return 0
    if not a.image or a.open == a.absent:
        ap.error('give an image and one of --open / --absent, or --self-test')
    mem = read_hex(open(a.image, encoding='ascii').read())
    word = approtect(mem)
    shown = 'no record' if word is None else f'0x{word:08X}'
    if a.open and not is_open(mem):
        print(f'{a.image}: UICR.APPROTECT {shown}: the pod would lock its SWD pads at the first power cycle')
        return 1
    if a.absent and word is not None:
        print(f'{a.image}: UICR.APPROTECT {shown}: a production image must not carry the bench record')
        return 1
    print(f'{a.image}: UICR.APPROTECT {shown} ({"debug port open" if a.open else "left to the factory step"})')
    return 0


if __name__ == '__main__':
    sys.exit(main())
