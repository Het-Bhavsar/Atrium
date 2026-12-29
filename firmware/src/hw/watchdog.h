/*
 * Copyright (c) 2026 Het Bhavsar
 * SPDX-License-Identifier: Apache-2.0
 *
 * The nRF52832's hardware watchdog, and the restart after a fatal error (watchdog.c).
 */
#ifndef ATRIUM_WATCHDOG_H_
#define ATRIUM_WATCHDOG_H_

/* Longest silence before a reset. The slowest second of the main loop is a few I2C timeouts
 * (0.5 s each) and a flash page erase, well inside this. */
#define WATCHDOG_MS 15000

int watchdog_init(void);

/* Once per main-loop tick. Feeds only if the system work queue (the sensors' interrupts and
 * the log transfer) has also run since the last call, so either one hanging resets the pod. */
void watchdog_tick(void);

#endif /* ATRIUM_WATCHDOG_H_ */
