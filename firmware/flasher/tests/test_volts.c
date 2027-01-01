/* Copyright (c) 2027 Het Bhavsar. SPDX-License-Identifier: Apache-2.0
 * From firmware/flasher: cc tests/test_volts.c -o /tmp/test_volts && /tmp/test_volts */
#include <stdio.h>
#include "../src/volts.h"
static int bad; static void is(const char *n, int got, int want){ bad += got != want; printf("%s  %s\n", got == want ? "pass" : "FAIL", n); }
int main(void){
	is("bootloader left 3.3 V: set 1.8 V first", decide(true, 0xFFFFFFFD, 3300), SET_1V8);
	is("never set (7): set it, or the bootloader makes it 3.3 V", decide(true, 0xFFFFFFFF, 1800), SET_1V8);
	is("1.8 V set and measured: run", decide(true, 0xFFFFFFF8, 1800), RUN);
	is("1.8 V set but 3.3 V measured: block", decide(true, 0xFFFFFFF8, 3300), BLOCK);
	is("1.8 V set but 2.1 V measured: block", decide(true, 0xFFFFFFF8, 2100), BLOCK);
	is("edges 1700 and 1950 run", decide(true,~7u,1700)==RUN && decide(true,~7u,1950)==RUN, 1);
	is("edges 1699 and 1951 block", decide(true,~7u,1699)==BLOCK && decide(true,~7u,1951)==BLOCK, 1);
	is("measurement failed: block", decide(true, 0xFFFFFFF8, -1), BLOCK);
	is("chip fed from outside (not VDDH): block", decide(false, 0xFFFFFFF8, 1800), BLOCK);
	int only = 1; for (uint32_t v = 0; v < 8; v++){ uint32_t o = 0xFFFFFFF8u | v, n = regout0_1v8(o); only &= (n & ~o) == 0 && (n & 7) == 0 && (n | 7) == (o | 7); }
	is("every old value reaches 1.8 V by clearing bits only", only, 1);
	printf("%d failures\n", bad); return bad != 0; }
