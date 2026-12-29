/*
 * Copyright (c) 2026 Het Bhavsar
 * SPDX-License-Identifier: Apache-2.0
 *
 * What the LSM6DSV16BX driver offers beyond Zephyr's sensor API.
 */
#ifndef ATRIUM_DRIVERS_LSM6DSV16BX_H_
#define ATRIUM_DRIVERS_LSM6DSV16BX_H_

#include <stdbool.h>
#include <zephyr/device.h>

/* The chip answered with its WHO_AM_I and took its settings. device_is_ready() only says that
 * the bus and the pin are there: a chip that misses its first call can still be set up later. */
bool lsm6dsv16bx_ready(const struct device *dev);

/* Reset the chip and set it up from the start: sensor off, no interrupts. The caller then sets
 * the rate and the trigger again. */
int lsm6dsv16bx_restart(const struct device *dev);

#endif /* ATRIUM_DRIVERS_LSM6DSV16BX_H_ */
