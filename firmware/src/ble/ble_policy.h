/*
 * Copyright (c) 2026 Het Bhavsar
 * SPDX-License-Identifier: Apache-2.0
 *
 * Link security rules for ble.c (docs/ble_gatt.md, Conventions: Security). Plain C, no
 * Zephyr, so the host tests cover them.
 *  - A link is accepted only when it is encrypted (level 2 or more, Zephyr's BT_SECURITY_L2)
 *    with an LE Secure Connections key of 16 bytes. Legacy pairing is off in the build
 *    (CONFIG_BT_SMP_SC_PAIR_ONLY); this also refuses a legacy bond made by an older build.
 *  - A link that is still not encrypted BLE_UNENC_TIMEOUT_S after it connects is dropped, so a
 *    stranger cannot hold the pod's one connection.
 *  - New pairings only up to the end of the window after a lift from the Plinth (or boot). That
 *    includes a phone pairing again over its own old bond (CONFIG_BT_SMP_ALLOW_UNAUTH_OVERWRITE).
 *  - Advertising every 2 s on the Plinth and off the body, where no phone is waiting on a pulse
 *    and the docked-idle and off-body budgets (modes.c) count it at 2 s; every 1 s otherwise
 *    [ASSUMED], so a bonded phone reconnects quickly while the pod is worn. While the pairing
 *    window is open, every 100 ms, so a new phone finds the pod at once: a phone listens only
 *    part of the time, and at 2 s it can miss the pod for half a minute (first pod, 2027-01-02).
 *    That minute costs about 3 uAh [ASSUMED 15 uC per event], once per lift.
 */
#ifndef ATRIUM_BLE_POLICY_H_
#define ATRIUM_BLE_POLICY_H_

#include <stdbool.h>
#include <stdint.h>

#include "modes.h"

#define BLE_UNENC_TIMEOUT_S 30
#define BLE_MIN_KEY_SIZE    16
#define BLE_ADV_MS          1000
#define BLE_ADV_IDLE_MS     2000
#define BLE_ADV_PAIR_MS     100
#define BLE_ADV_RETRY_MS    1000

static inline bool ble_link_secure(uint8_t level, bool sc, uint8_t key_size)
{
	return level >= 2 && sc && key_size >= BLE_MIN_KEY_SIZE;
}

static inline bool ble_pairing_open(int64_t now_ms, int64_t until_ms)
{
	return now_ms <= until_ms;
}

/* Advertising interval while no phone is connected */
static inline uint16_t ble_adv_interval_ms(enum pod_mode m, bool pairing_open)
{
	if (pairing_open) {
		return BLE_ADV_PAIR_MS;
	}
	return (m == MODE_DOCKED_IDLE || m == MODE_OFFBODY) ? BLE_ADV_IDLE_MS : BLE_ADV_MS;
}

/* Should advertising be started (again)? running_ms is the interval it runs at now, 0 when it is
 * off. False when it already runs as wanted: stopping it frees the connection slot, and the stack
 * then calls the recycled callback, so a restart that always restarts would never come to rest. */
static inline bool ble_adv_restart(bool connected, uint16_t running_ms, uint16_t want_ms)
{
	return !connected && running_ms != want_ms;
}

#endif /* ATRIUM_BLE_POLICY_H_ */
