/*
 * Copyright (c) 2026 Het Bhavsar
 * SPDX-License-Identifier: Apache-2.0
 *
 * The LSM6DSV16BX driver's register logic (drivers/lsm6dsv16bx/lsm6dsv16bx_regs.c) against ST's
 * register driver: ODR codes, power mode, axis order and scale. And every rate a mode asks
 * for is one the chip has, so no mode change fails at run time.
 */
#include <zephyr/ztest.h>

#include "lsm6dsv16bx_regs.h"
#include "modes.h"

ZTEST_SUITE(lsm6dsv16bx, NULL, NULL, NULL, NULL, NULL);

ZTEST(lsm6dsv16bx, test_odr_codes)
{
	/* lsm6dsv16bx_xl_data_rate_t */
	zassert_equal(lsm6dsv16bx_odr_code(0), 0);
	zassert_equal(lsm6dsv16bx_odr_code(1875), 0x1);
	zassert_equal(lsm6dsv16bx_odr_code(15000), 0x3);
	zassert_equal(lsm6dsv16bx_odr_code(120000), 0x6);
	zassert_equal(lsm6dsv16bx_odr_code(3840000), 0xB);
	zassert_equal(lsm6dsv16bx_odr_code(7680000), 0xC);
	/* the LSM6DSOX's rates are not this chip's */
	zassert_equal(lsm6dsv16bx_odr_code(12500), -1);
	zassert_equal(lsm6dsv16bx_odr_code(104000), -1);
	zassert_equal(lsm6dsv16bx_odr_code(3333333), -1);
	for (uint8_t c = 0; c <= 0xC; c++) {
		zassert_equal(lsm6dsv16bx_odr_code(lsm6dsv16bx_odr_mhz(c)), c, "code %u", c);
	}
	zassert_equal(lsm6dsv16bx_odr_mhz(0xD), 0);
}

ZTEST(lsm6dsv16bx, test_ctrl1_power_mode)
{
	/* OP_MODE_XL [6:4]: 100 low-power 2 averages up to the limit, 000 high-performance */
	zassert_equal(lsm6dsv16bx_ctrl1(0, 15000), 0x00, "power-down");
	zassert_equal(lsm6dsv16bx_ctrl1(15000, 15000), 0x43);
	zassert_equal(lsm6dsv16bx_ctrl1(120000, 15000), 0x06);
	zassert_equal(lsm6dsv16bx_ctrl1(7680000, 15000), 0x0C);
	/* low-power stops at 240 Hz whatever the limit */
	zassert_equal(lsm6dsv16bx_ctrl1(240000, 10000000), 0x47);
	zassert_equal(lsm6dsv16bx_ctrl1(480000, 10000000), 0x08);
	zassert_equal(lsm6dsv16bx_ctrl1(12500, 15000), -1);
}

ZTEST(lsm6dsv16bx, test_axes_z_first)
{
	/* OUTZ_L_A at 0x28: z, y, x */
	const uint8_t raw[6] = {0x03, 0x00, 0xFE, 0xFF, 0x00, 0x40};
	int16_t xyz[3];

	lsm6dsv16bx_xyz(raw, xyz);
	zassert_equal(xyz[0], 0x4000, "x last");
	zassert_equal(xyz[1], -2);
	zassert_equal(xyz[2], 3, "z first");
}

ZTEST(lsm6dsv16bx, test_gyro_x_first)
{
	/* OUTX_L_G at 0x22: x, y, z, the other way round from the accelerometer */
	const uint8_t raw[6] = {0x03, 0x00, 0xFE, 0xFF, 0x00, 0x80};
	int16_t xyz[3];

	lsm6dsv16bx_gyro_xyz(raw, xyz);
	zassert_equal(xyz[0], 3, "x first");
	zassert_equal(xyz[1], -2);
	zassert_equal(xyz[2], INT16_MIN, "z last");
	/* one burst holds both: the gyroscope's six bytes, then the accelerometer's */
	zassert_equal(LSM6DSV16BX_REG_OUTX_L_G + 6, LSM6DSV16BX_REG_OUTZ_L_A);
}

ZTEST(lsm6dsv16bx, test_ctrl2_power_mode)
{
	/* OP_MODE_G [6:4]: 101 low-power up to the limit, 000 high-performance */
	zassert_equal(lsm6dsv16bx_ctrl2(0, 15000), 0x00, "off");
	zassert_equal(lsm6dsv16bx_ctrl2(15000, 15000), 0x53);
	zassert_equal(lsm6dsv16bx_ctrl2(120000, 15000), 0x06);
	zassert_equal(lsm6dsv16bx_ctrl2(240000, 10000000), 0x57);
	zassert_equal(lsm6dsv16bx_ctrl2(480000, 10000000), 0x08);
	zassert_equal(lsm6dsv16bx_ctrl2(1875, 15000), -1, "the accelerometer's alone");
	zassert_equal(lsm6dsv16bx_ctrl2(12500, 15000), -1);
	/* every mode that runs the motion sensor can run the gyroscope with it */
	for (int m = 0; m < MODE_COUNT; m++) {
		uint32_t mhz = mode_motion_mhz(mode_get(m));

		zassert_true(lsm6dsv16bx_ctrl2(mhz, 15000) >= 0, "%s: %u mHz", mode_get(m)->name, mhz);
	}
}

ZTEST(lsm6dsv16bx, test_scale_2g)
{
	/* 0.061 mg per LSB: 16384 LSB = 999.4 mg = 9.8010 m/s^2 */
	zassert_within(lsm6dsv16bx_lsb_to_ums2(16384), 9801001, 2);
	zassert_within(lsm6dsv16bx_lsb_to_ums2(-32768), -19602002, 2);
	zassert_equal(lsm6dsv16bx_lsb_to_ums2(0), 0);
}

ZTEST(lsm6dsv16bx, test_every_mode_rate_exists)
{
	for (int m = 0; m < MODE_COUNT; m++) {
		uint32_t mhz = mode_get(m)->imu_mhz;

		zassert_true(lsm6dsv16bx_ctrl1(mhz, 15000) >= 0, "%s: %u mHz", mode_get(m)->name, mhz);
	}
	zassert_equal(MODE_ALGO_IMU_MHZ, 15000);
	zassert_equal(lsm6dsv16bx_odr_code(MODE_ALGO_IMU_MHZ), 0x3);
}

ZTEST(lsm6dsv16bx, test_tap_setup)
{
	struct lsm6dsv16bx_reg w[LSM6DSV16BX_TAP_WRITES];

	/* AN5845 5.5.4, on z: TAP_CFG0 08h, threshold in TAP_CFG1, FUNCTIONS_ENABLE 80h, MD1_CFG 40h */
	lsm6dsv16bx_tap_regs(2, 8, w);
	const uint8_t z[][2] = {{0x56, 0x08}, {0x57, 0x08}, {0x58, 0x00}, {0x59, 0x00},
				{0x5A, 0x09}, {0x50, 0x80}, {0x5E, 0x40}};

	for (size_t i = 0; i < ARRAY_SIZE(z); i++) {
		zassert_equal(w[i].reg, z[i][0]);
		zassert_equal(w[i].val, z[i][1], "register 0x%02x", w[i].reg);
	}
	/* the other axes carry their threshold in their own register */
	lsm6dsv16bx_tap_regs(0, 31, w);
	zassert_equal(w[0].val, 0x02);
	zassert_equal(w[1].val, 0);
	zassert_equal(w[3].val, 31);
	lsm6dsv16bx_tap_regs(1, 4, w);
	zassert_equal(w[0].val, 0x04);
	zassert_equal(w[2].val, 4);
	/* off: every register back to its reset value */
	lsm6dsv16bx_tap_regs(2, 0, w);
	for (size_t i = 0; i < ARRAY_SIZE(w); i++) {
		zassert_equal(w[i].val, 0, "register 0x%02x", w[i].reg);
	}
	/* 240 Hz, low-power 2 averages */
	zassert_equal(lsm6dsv16bx_ctrl1(LSM6DSV16BX_TAP_ODR_MHZ, LSM6DSV16BX_TAP_ODR_MHZ), 0x47);
}
