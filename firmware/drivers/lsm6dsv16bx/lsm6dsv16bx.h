/*
 * Copyright (c) 2026 Het Bhavsar
 * SPDX-License-Identifier: Apache-2.0
 *
 * What the LSM6DSV16BX driver offers beyond Zephyr's sensor API.
 */
#ifndef ATRIUM_DRIVERS_LSM6DSV16BX_H_
#define ATRIUM_DRIVERS_LSM6DSV16BX_H_

#include <stdbool.h>
#include <stdint.h>
#include <zephyr/device.h>

/* The chip answered with its WHO_AM_I and took its settings. device_is_ready() only says that
 * the bus and the pin are there: a chip that misses its first call can still be set up later. */
bool lsm6dsv16bx_ready(const struct device *dev);

/* Reset the chip and set it up from the start: sensor off, no interrupts. The caller then sets
 * the rate and the trigger again. */
int lsm6dsv16bx_restart(const struct device *dev);

/* Watch single taps on one chip axis (0 x, 1 y, 2 z), threshold in 62.5 mg steps; cb NULL or
 * threshold 0 stops. cb runs on the system work queue with the tap's uptime in ms. INT1 is the
 * chip's only wired interrupt, so while taps are watched it carries them, the chip samples at
 * 240 Hz in low-power mode, and the driver reads it at the rate that was asked for with its own
 * timer. The caller sees the same data-ready trigger either way. Taps rest whenever the asked
 * rate is above low-power-max-mhz or the data-ready trigger is off, and come back with them. */
typedef void (*lsm6dsv16bx_tap_cb)(uint32_t uptime_ms);
int lsm6dsv16bx_tap_set(const struct device *dev, uint8_t axis, uint8_t threshold,
			lsm6dsv16bx_tap_cb cb);

/* The gyroscope on or off, +-1000 dps, at the accelerometer's asked rate and read with it. It
 * follows every later rate change and lsm6dsv16bx_restart(). */
int lsm6dsv16bx_gyro_set(const struct device *dev, bool on);

/* The angular rate fetched with the last accelerometer sample: chip axes x, y, z, 0.035 dps per
 * LSB. False while the gyroscope is off or still settling. */
bool lsm6dsv16bx_gyro_get(const struct device *dev, int16_t xyz[3]);

#endif /* ATRIUM_DRIVERS_LSM6DSV16BX_H_ */
