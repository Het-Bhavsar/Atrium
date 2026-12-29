/*
 * Copyright (c) 2026 Het Bhavsar
 * SPDX-License-Identifier: Apache-2.0
 *
 * A sensor that should be sampling and has gone silent: when to set it up again. Fed once a
 * second. The first restart comes STALL_FIRST_S after the last sample, and each one that does
 * not help doubles the wait, up to STALL_MAX_S, so a dead part costs next to nothing. Plain C.
 */
#ifndef ATRIUM_STALL_H_
#define ATRIUM_STALL_H_

#include <stdbool.h>
#include <stdint.h>

/* both sensors deliver at least once a second in every mode (maxm86161.c, modes.c) */
#define STALL_FIRST_S 4
#define STALL_MAX_S   60

struct stall {
	uint8_t quiet_s;
	uint8_t wait_s; /* 0 = STALL_FIRST_S */
};

/* expect: the applied mode runs this sensor. got: it delivered since the last call.
 * True: set the sensor up again now. */
bool stall_step(struct stall *s, bool expect, bool got);

#endif /* ATRIUM_STALL_H_ */
