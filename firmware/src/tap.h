/*
 * Copyright (c) 2026 Het Bhavsar
 * SPDX-License-Identifier: Apache-2.0
 *
 * Counts the motion chip's single-tap events into a double or a triple tap. A gesture is over
 * once TAP_GAP_MAX_MS pass with no further tap; one tap means nothing, and four or more in a row
 * are running, chewing on something hard or knocking, not a gesture. Plain C, no Zephyr.
 */
#ifndef ATRIUM_TAP_H_
#define ATRIUM_TAP_H_

#include <stdbool.h>
#include <stdint.h>

#define TAP_GAP_MIN_MS 80  /* closer than this is the same tap ringing [ASSUMED, bench] */
#define TAP_GAP_MAX_MS 400 /* the longest pause inside a gesture [ASSUMED, bench] */

struct tap_count {
	uint32_t last_ms;
	uint8_t n; /* taps in the open gesture, saturated */
};

/* One tap event at now_ms (uptime; wraps safely). */
void tap_hit(struct tap_count *t, uint32_t now_ms);

/* Closes the gesture once it is over: 2 or 3, else 0 (still open, or not a gesture). */
uint8_t tap_close(struct tap_count *t, uint32_t now_ms);

/* The Taps setting (0x0606): 0 off, 1 on at the default threshold, 4 to 31 on at that threshold
 * (62.5 mg steps, for the bench). Returns the chip's threshold, 0 for off, -1 if not allowed. */
#define TAP_THS_DEFAULT 8 /* 500 mg [ASSUMED, bench] */
int tap_threshold(uint8_t setting);

/* Taps run only when they can do something: switched on, worn, awake, a phone connected, and an
 * everyday mode (research modes own the accelerometer). */
bool tap_wanted(uint8_t setting, bool worn, bool night, bool connected, bool everyday_mode);

#endif /* ATRIUM_TAP_H_ */
