/*
 * Copyright (c) 2026 Het Bhavsar
 * SPDX-License-Identifier: Apache-2.0
 */
#include <zephyr/ztest.h>

#include "tap.h"

ZTEST_SUITE(tap, NULL, NULL, NULL, NULL, NULL);

/* hits at the given times, then the count when the gesture closes */
static uint8_t gesture(uint32_t t0, const uint32_t *at, int n)
{
	struct tap_count c = {0};
	uint32_t t = t0;

	for (int i = 0; i < n; i++) {
		t = t0 + at[i];
		zassert_equal(tap_close(&c, t), 0, "closed early, hit %d", i);
		tap_hit(&c, t);
	}
	zassert_equal(tap_close(&c, t + TAP_GAP_MAX_MS), 0, "a further tap could still come");
	return tap_close(&c, t + TAP_GAP_MAX_MS + 1);
}

ZTEST(tap, test_double_and_triple)
{
	zassert_equal(gesture(1000, (uint32_t[]){0, 250}, 2), 2);
	zassert_equal(gesture(1000, (uint32_t[]){0, 200, 420}, 3), 3);
	zassert_equal(gesture(1000, (uint32_t[]){0, 400}, 2), 2, "slowest pair");
}

ZTEST(tap, test_one_tap_and_a_run_of_taps_mean_nothing)
{
	zassert_equal(gesture(1000, (uint32_t[]){0}, 1), 0);
	zassert_equal(gesture(1000, (uint32_t[]){0, 200, 400, 600}, 4), 0);

	struct tap_count c = {0};

	/* running, 170 steps a minute, for ten minutes: never a gesture, whatever the count does */
	for (uint32_t i = 0; i < 1700; i++) {
		zassert_equal(tap_close(&c, i * 353), 0);
		tap_hit(&c, i * 353);
	}
	zassert_equal(tap_close(&c, 1700 * 353 + 1000), 0);
}

ZTEST(tap, test_walking_steps_stay_single)
{
	struct tap_count c = {0};

	for (uint32_t i = 0; i < 1000; i++) {
		zassert_equal(tap_close(&c, i * 550), 0, "step %u", i);
		tap_hit(&c, i * 550);
	}
}

ZTEST(tap, test_ringing_counts_once)
{
	const uint32_t at[] = {0, 20, 60, 250, 280};
	struct tap_count c = {0};

	for (size_t i = 0; i < ARRAY_SIZE(at); i++) {
		tap_hit(&c, at[i]);
	}
	/* the pause runs from the second tap itself, not from its ringing */
	zassert_equal(tap_close(&c, 250 + TAP_GAP_MAX_MS), 0);
	zassert_equal(tap_close(&c, 250 + TAP_GAP_MAX_MS + 1), 2);
}

ZTEST(tap, test_across_the_clock_wrap)
{
	zassert_equal(gesture(UINT32_MAX - 100, (uint32_t[]){0, 250}, 2), 2);
}

ZTEST(tap, test_threshold_setting)
{
	zassert_equal(tap_threshold(0), 0);
	zassert_equal(tap_threshold(1), TAP_THS_DEFAULT);
	zassert_equal(tap_threshold(2), -1);
	zassert_equal(tap_threshold(3), -1);
	zassert_equal(tap_threshold(4), 4);
	zassert_equal(tap_threshold(31), 31);
	zassert_equal(tap_threshold(32), -1);
}

ZTEST(tap, test_runs_only_when_it_can_do_something)
{
	zassert_true(tap_wanted(1, true, false, true, true));
	zassert_false(tap_wanted(0, true, false, true, true), "off by default");
	zassert_false(tap_wanted(1, false, false, true, true), "not worn");
	zassert_false(tap_wanted(1, true, true, true, true), "asleep");
	zassert_false(tap_wanted(1, true, false, false, true), "no phone");
	zassert_false(tap_wanted(1, true, false, true, false), "research mode");
}
