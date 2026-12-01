/*
 * Copyright (c) 2026 Het Bhavsar
 * SPDX-License-Identifier: Apache-2.0
 *
 * LED headroom policy. The optical module's LEDs run straight from VBAT, and green has
 * the highest forward voltage. The MAXM86161 (EFD, fitted on the EVT boards) is up to
 * 3.8 V at 150 mA (data sheet 19-100523 Rev 1); the MAXM86161A is up to 3.4 V at 175 mA
 * (19-102034 Rev 1). Add the driver's compliance and scale to the 31 mA range: about
 * 3.5 V for the MAXM86161 and 3.1 V for the A part [VERIFY Vf against current]. The board
 * file carries the value for the part fitted (green-min-mv). The cell sags by I x R
 * during each LED pulse, so the
 * limit applied to the VSYS reading is green-min-mv plus that sag. Below it,
 * green becomes IR at the same current in the same slot; a mode that already
 * has IR (full) drops its green slot (mode_green_to_ir). Plain C, no Zephyr.
 */
#ifndef ATRIUM_HEADROOM_H_
#define ATRIUM_HEADROOM_H_

#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#define HEADROOM_HYST_MV 50

struct headroom {
	uint16_t limit_mv;
	bool green_ok;
};

/* VCELL limit for green: green_min_mv plus the pulse sag green_ma x cell resistance. */
uint16_t headroom_limit_mv(uint16_t green_min_mv, uint16_t green_ma, uint32_t cell_mohm);

void headroom_init(struct headroom *h, uint16_t limit_mv);

/* Feed each VCELL reading. Returns whether green may run. */
bool headroom_update(struct headroom *h, uint16_t vbat_mv);

#ifdef __cplusplus
}
#endif

#endif /* ATRIUM_HEADROOM_H_ */
