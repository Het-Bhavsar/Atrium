/*
 * Copyright (c) 2026 Het Bhavsar
 * SPDX-License-Identifier: Apache-2.0
 */
#include "stall.h"

bool stall_step(struct stall *s, bool expect, bool got)
{
	if (!expect || got) {
		s->quiet_s = 0;
		s->wait_s = STALL_FIRST_S;
		return false;
	}
	if (s->wait_s == 0) {
		s->wait_s = STALL_FIRST_S;
	}
	if (++s->quiet_s < s->wait_s) {
		return false;
	}
	s->quiet_s = 0;
	s->wait_s = s->wait_s >= STALL_MAX_S / 2 ? STALL_MAX_S : (uint8_t)(s->wait_s * 2);
	return true;
}
