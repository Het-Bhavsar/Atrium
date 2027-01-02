/*
 * Copyright (c) 2026 Het Bhavsar
 * SPDX-License-Identifier: Apache-2.0
 *
 * ble_policy.h: which links the pod keeps, and the pairing window (docs/ble_gatt.md).
 */
#include <zephyr/ztest.h>

#include "ble_policy.h"

ZTEST_SUITE(ble_policy, NULL, NULL, NULL, NULL, NULL);

ZTEST(ble_policy, test_link_secure)
{
	zassert_true(ble_link_secure(2, true, 16), "LE Secure Connections, Just Works");
	zassert_true(ble_link_secure(4, true, 16), "LESC with a passkey");
	zassert_false(ble_link_secure(2, false, 16), "a legacy bond");
	zassert_false(ble_link_secure(3, false, 16), "legacy passkey");
	zassert_false(ble_link_secure(2, true, 7), "a short key");
	zassert_false(ble_link_secure(1, true, 16), "not encrypted");
}

/* One window for a new phone and for a phone pairing again over its lost bond */
ZTEST(ble_policy, test_pairing_window)
{
	zassert_true(ble_pairing_open(60000, 60000), "the last moment of the window");
	zassert_false(ble_pairing_open(60001, 60000), "after it");
	zassert_false(ble_pairing_open(0, -1), "no window yet");
}

/* 2 s on the Plinth and off the body (the docked-idle and off-body budgets count it at 2 s),
 * 1 s in every mode worn on the head, and 100 ms in any of them while a new phone may pair */
ZTEST(ble_policy, test_adv_interval)
{
	for (int m = 0; m < MODE_COUNT; m++) {
		uint16_t want = (m == MODE_DOCKED_IDLE || m == MODE_OFFBODY) ? 2000 : 1000;

		zassert_equal(ble_adv_interval_ms(m, false), want, "%s", mode_get(m)->name);
		zassert_equal(ble_adv_interval_ms(m, true), 100, "%s, pairing", mode_get(m)->name);
	}
	zassert_equal(ble_adv_interval_ms(MODE_OFFBODY, false), 2000, "off-body, as budgeted");
	zassert_equal(ble_adv_interval_ms(MODE_SMART, false), 1000);
}

/* The stack reports a free connection slot each time advertising is stopped, also by the pod's own
 * restart. On the first pod (2027-01-02) every report restarted it, two threads met, and it ended
 * off: the pod was invisible from its first second on power. */
ZTEST(ble_policy, test_adv_settles)
{
	uint16_t running = 0;
	int starts = 0;
	bool slot_free = true;

	for (int i = 0; i < 10 && slot_free; i++) {
		slot_free = false;
		if (ble_adv_restart(false, running, BLE_ADV_MS)) {
			slot_free = running != 0; /* the stop frees the slot */
			running = BLE_ADV_MS;
			starts++;
		}
	}
	zassert_equal(starts, 1, "the first start");
	slot_free = true;
	for (int i = 0; i < 10 && slot_free; i++) { /* put on the dock: 1 s to 2 s */
		slot_free = false;
		if (ble_adv_restart(false, running, BLE_ADV_IDLE_MS)) {
			slot_free = running != 0;
			running = BLE_ADV_IDLE_MS;
			starts++;
		}
	}
	zassert_equal(starts, 2, "one restart for the new interval");
	zassert_equal(running, BLE_ADV_IDLE_MS);
}

ZTEST(ble_policy, test_adv_restart)
{
	zassert_true(ble_adv_restart(false, 0, BLE_ADV_MS), "off after a link, or a failed start");
	zassert_true(ble_adv_restart(false, BLE_ADV_MS, BLE_ADV_IDLE_MS), "the interval changes");
	zassert_false(ble_adv_restart(false, BLE_ADV_MS, BLE_ADV_MS), "already as wanted");
	zassert_false(ble_adv_restart(true, 0, BLE_ADV_MS), "a phone is connected");
}

/* A firmware upload or a log read gets a fast link in every mode, also docked, where the mode's own
 * interval is 2 s; the mode's interval is back once neither runs */
ZTEST(ble_policy, test_link_fast)
{
	for (int m = 0; m < MODE_COUNT; m++) {
		uint16_t ci = mode_get(m)->ci_ms;

		for (uint32_t f = 1; f <= (BLE_FAST_LOG | BLE_FAST_DFU); f++) {
			struct ble_link l = ble_link_want(ci, f);

			zassert_equal(l.min_ms, 15, "%s", mode_get(m)->name);
			zassert_equal(l.max_ms, 30, "%s", mode_get(m)->name);
		}
		struct ble_link s = ble_link_want(ci, 0);

		zassert_equal(s.min_ms, ci, "%s", mode_get(m)->name);
		zassert_equal(s.max_ms, ci, "%s", mode_get(m)->name);
		zassert_true(s.timeout_10ms * 10 > 2 * ci, "%s: timeout", mode_get(m)->name);
		zassert_true(s.timeout_10ms <= 3200, "%s: over 32 s", mode_get(m)->name);
	}
	zassert_equal(ble_link_want(mode_get(MODE_DOCKED_IDLE)->ci_ms, 0).max_ms, 2000);
}
