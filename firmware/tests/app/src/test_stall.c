/*
 * Copyright (c) 2026 Het Bhavsar
 * SPDX-License-Identifier: Apache-2.0
 */
#include <zephyr/ztest.h>

#include "stall.h"

static int restarts(struct stall *s, int seconds, bool expect, bool got, int *first)
{
	int n = 0;

	for (int i = 1; i <= seconds; i++) {
		if (stall_step(s, expect, got) && ++n == 1 && first) {
			*first = i;
		}
	}
	return n;
}

ZTEST(stall, test_a_sampling_sensor_is_left_alone)
{
	struct stall s = {0};

	zassert_equal(restarts(&s, 10000, true, true, NULL), 0);
}

ZTEST(stall, test_a_sensor_the_mode_does_not_run_is_left_alone)
{
	struct stall s = {0};

	zassert_equal(restarts(&s, 10000, false, false, NULL), 0);
}

ZTEST(stall, test_silence_restarts_it_after_the_first_wait)
{
	struct stall s = {0};
	int first = 0;

	(void)restarts(&s, 5, true, true, NULL);
	zassert_equal(restarts(&s, STALL_FIRST_S - 1, true, false, NULL), 0);
	zassert_equal(restarts(&s, 1, true, false, &first), 1);
}

/* the fault of 0.1.1: a chip that missed its first call at power-on was never tried again */
ZTEST(stall, test_a_sensor_that_never_started_is_tried)
{
	struct stall s = {0};
	int first = 0;

	zassert_true(restarts(&s, 10, true, false, &first) >= 1);
	zassert_equal(first, STALL_FIRST_S);
}

ZTEST(stall, test_the_wait_doubles_to_its_limit_and_never_ends)
{
	struct stall s = {0};
	int gap = 0, want = STALL_FIRST_S;

	for (int t = 0; t < 3600; t++) {
		gap++;
		if (stall_step(&s, true, false)) {
			zassert_equal(gap, want, "gap %d want %d", gap, want);
			want = want * 2 > STALL_MAX_S ? STALL_MAX_S : want * 2;
			gap = 0;
		}
	}
	zassert_equal(want, STALL_MAX_S);
	zassert_true(gap < STALL_MAX_S);
}

ZTEST(stall, test_a_sample_starts_the_waits_over)
{
	struct stall s = {0};
	int first = 0;

	(void)restarts(&s, 500, true, false, NULL);
	(void)stall_step(&s, true, true);
	zassert_equal(restarts(&s, STALL_FIRST_S, true, false, &first), 1);
	zassert_equal(first, STALL_FIRST_S);
}

ZTEST_SUITE(stall, NULL, NULL, NULL, NULL, NULL);
