/*
 * Copyright (c) 2026 Het Bhavsar
 * SPDX-License-Identifier: Apache-2.0
 */
#include "tap.h"

void tap_hit(struct tap_count *t, uint32_t now_ms)
{
	uint32_t gap = now_ms - t->last_ms;

	if (t->n && gap < TAP_GAP_MIN_MS) {
		return; /* the same tap, still ringing */
	}
	if (t->n && gap <= TAP_GAP_MAX_MS) {
		t->n = t->n < UINT8_MAX ? t->n + 1 : t->n;
	} else {
		t->n = 1;
	}
	t->last_ms = now_ms;
}

uint8_t tap_close(struct tap_count *t, uint32_t now_ms)
{
	if (!t->n || now_ms - t->last_ms <= TAP_GAP_MAX_MS) {
		return 0;
	}
	uint8_t n = t->n;

	t->n = 0;
	return n == 2 || n == 3 ? n : 0;
}

int tap_threshold(uint8_t setting)
{
	if (setting == 0) {
		return 0;
	}
	if (setting == 1) {
		return TAP_THS_DEFAULT;
	}
	return setting >= 4 && setting <= 31 ? setting : -1;
}

bool tap_wanted(uint8_t setting, bool worn, bool night, bool connected, bool everyday_mode)
{
	return tap_threshold(setting) > 0 && worn && !night && connected && everyday_mode;
}
