/* Copyright (c) 2027 Het Bhavsar. SPDX-License-Identifier: Apache-2.0
 * The voltage rules, free of hardware so that they can be tested on a computer. */
#pragma once
#include <stdbool.h>
#include <stdint.h>

#define VOUT_MASK 0x7u          /* UICR.REGOUT0 bits 2..0: 0 = 1.8 V, 5 = 3.3 V, 7 = not set */
#define VDD_MIN_MV 1700         /* lowest supply of the chip itself */
#define VDD_MAX_MV 1950         /* the pod's pins take 1.80 V + 0.3 V at most; stay well under */

enum action { RUN, SET_1V8, BLOCK };

/* hv: the chip runs from VDDH and makes VDD itself. Without that, REGOUT0 does nothing. */
static inline enum action decide(bool hv, uint32_t regout0, int mv)
{
	if (!hv) {
		return BLOCK;
	}
	if ((regout0 & VOUT_MASK) != 0) {
		return SET_1V8;
	}
	return (mv >= VDD_MIN_MV && mv <= VDD_MAX_MV) ? RUN : BLOCK;
}

/* Flash bits can only go from 1 to 0, so 1.8 V (all three bits 0) is always reachable. */
static inline uint32_t regout0_1v8(uint32_t regout0)
{
	return regout0 & ~VOUT_MASK;
}
