/*
 * Copyright (c) 2026 Het Bhavsar
 * SPDX-License-Identifier: Apache-2.0
 *
 * LSM6DSV16BX motion sensor (pod U11) as a Zephyr sensor: the output rate, data-ready on INT1,
 * and x, y, z in m/s^2 at +-2 g, the gyroscope on request, and single taps (lsm6dsv16bx.h).
 * Only what the pod uses. TDM, Qvar and the embedded functions stay off. The vibration capture
 * (src/vibcap.h) writes the FIFO and gyroscope registers itself between modes; this driver
 * rewrites CTRL1 whole at each rate change, so it starts clean after one.
 */
#define DT_DRV_COMPAT st_lsm6dsv16bx

#include <string.h>
#include <zephyr/device.h>
#include <zephyr/drivers/gpio.h>
#include <zephyr/drivers/i2c.h>
#include <zephyr/drivers/sensor.h>
#include <zephyr/kernel.h>
#include <zephyr/logging/log.h>

#include "lsm6dsv16bx.h"
#include "lsm6dsv16bx_regs.h"

LOG_MODULE_REGISTER(lsm6dsv16bx, CONFIG_SENSOR_LOG_LEVEL);

/* Power-up to the first I2C access. [VERIFY DS13771 turn-on time]; the IMU rail (U13) is up
 * long before the application starts, so this only matters on a cold boot. */
#define BOOT_MS 10
#define RESET_POLL_US 100
#define RESET_TRIES 100
#define TAP_CHECK_READS 15

struct lsm6dsv16bx_cfg {
	struct i2c_dt_spec i2c;
	struct gpio_dt_spec int1;
	uint32_t lp_max_mhz;
};

struct lsm6dsv16bx_data {
	const struct device *dev;
	struct gpio_callback cb;
	struct k_work work;
	sensor_trigger_handler_t handler;
	const struct sensor_trigger *trig;
	int16_t xyz[3];
	int16_t gyro[3];
	bool gyro_on;       /* asked for */
	uint8_t ctrl2;      /* as last written; 0 = the gyroscope is off */
	int64_t gyro_ready; /* uptime ms from which its data counts */
	uint32_t odr_mhz;
	bool ready;
	lsm6dsv16bx_tap_cb tap_cb;
	uint8_t tap_axis;
	uint8_t tap_ths;
	bool tapping; /* the chip is set up for taps now */
	uint8_t unchecked; /* reads since STATUS last showed the chip sampling (tapping only) */
	uint32_t tap_ms;
	struct k_work tap_work;
	struct k_timer tap_read;
};

static int wr(const struct device *dev, uint8_t reg, uint8_t val)
{
	const struct lsm6dsv16bx_cfg *cfg = dev->config;

	return i2c_reg_write_byte_dt(&cfg->i2c, reg, val);
}

static int lsm6dsv16bx_sample_fetch(const struct device *dev, enum sensor_channel chan)
{
	const struct lsm6dsv16bx_cfg *cfg = dev->config;
	struct lsm6dsv16bx_data *data = dev->data;
	uint8_t raw[12];

	if (chan != SENSOR_CHAN_ALL && chan != SENSOR_CHAN_ACCEL_XYZ) {
		return -ENOTSUP;
	}
	/* with no data-ready, a chip that lost its settings would look alive: once a second make
	 * sure it has a new sample (at 240 Hz it always has), and keep asking until it does */
	if (data->tapping && ++data->unchecked >= TAP_CHECK_READS) {
		uint8_t st = 0;

		data->unchecked = TAP_CHECK_READS - 1;
		if (i2c_reg_read_byte_dt(&cfg->i2c, LSM6DSV16BX_REG_STATUS, &st) ||
		    !(st & LSM6DSV16BX_STATUS_XLDA)) {
			return -EIO;
		}
		data->unchecked = 0;
	}
	/* the gyroscope's registers end where the accelerometer's begin: one burst holds both */
	bool gyro = data->ctrl2 != 0;
	int ret = gyro ? i2c_burst_read_dt(&cfg->i2c, LSM6DSV16BX_REG_OUTX_L_G, raw, 12)
		       : i2c_burst_read_dt(&cfg->i2c, LSM6DSV16BX_REG_OUTZ_L_A, raw, 6);

	if (ret == 0) {
		lsm6dsv16bx_xyz(gyro ? &raw[6] : raw, data->xyz);
		if (gyro) {
			lsm6dsv16bx_gyro_xyz(raw, data->gyro);
		}
	}
	return ret;
}

static void to_value(int16_t lsb, struct sensor_value *v)
{
	int32_t u = lsm6dsv16bx_lsb_to_ums2(lsb);

	v->val1 = u / 1000000;
	v->val2 = u % 1000000;
}

static int lsm6dsv16bx_channel_get(const struct device *dev, enum sensor_channel chan,
				   struct sensor_value *val)
{
	struct lsm6dsv16bx_data *data = dev->data;

	switch (chan) {
	case SENSOR_CHAN_ACCEL_XYZ:
		for (int i = 0; i < 3; i++) {
			to_value(data->xyz[i], &val[i]);
		}
		return 0;
	case SENSOR_CHAN_ACCEL_X:
	case SENSOR_CHAN_ACCEL_Y:
	case SENSOR_CHAN_ACCEL_Z:
		to_value(data->xyz[chan - SENSOR_CHAN_ACCEL_X], val);
		return 0;
	default:
		return -ENOTSUP;
	}
}

static bool tap_rate(const struct device *dev, uint32_t mhz)
{
	const struct lsm6dsv16bx_cfg *cfg = dev->config;

	return mhz > 0 && mhz <= cfg->lp_max_mhz;
}

/* CTRL1 for the asked rate, or for watching taps */
static int ctrl1(const struct device *dev, uint32_t mhz, bool tap)
{
	const struct lsm6dsv16bx_cfg *cfg = dev->config;

	return tap ? lsm6dsv16bx_ctrl1(LSM6DSV16BX_TAP_ODR_MHZ, LSM6DSV16BX_TAP_ODR_MHZ)
		   : lsm6dsv16bx_ctrl1(mhz, cfg->lp_max_mhz);
}

/* INT1 and the reads: data-ready, or taps with the timer reading */
static int route(const struct device *dev)
{
	const struct lsm6dsv16bx_cfg *cfg = dev->config;
	struct lsm6dsv16bx_data *data = dev->data;
	bool tap = data->tap_cb && data->tap_ths && data->handler && tap_rate(dev, data->odr_mhz);
	int ret = 0;

	(void)gpio_pin_interrupt_configure_dt(&cfg->int1, GPIO_INT_DISABLE);
	k_timer_stop(&data->tap_read);
	if (tap || data->tapping) {
		struct lsm6dsv16bx_reg w[LSM6DSV16BX_TAP_WRITES];

		lsm6dsv16bx_tap_regs(data->tap_axis, tap ? data->tap_ths : 0, w);
		for (size_t i = 0; i < ARRAY_SIZE(w) && ret == 0; i++) {
			ret = wr(dev, w[i].reg, w[i].val);
		}
		if (ret == 0) {
			ret = wr(dev, LSM6DSV16BX_REG_CTRL1, (uint8_t)ctrl1(dev, data->odr_mhz, tap));
		}
		data->tapping = tap;
		data->unchecked = 0;
	}
	if (ret == 0) {
		ret = wr(dev, LSM6DSV16BX_REG_INT1_CTRL,
			 data->handler && !tap ? LSM6DSV16BX_INT1_DRDY_XL : 0);
	}
	if (ret == 0 && data->handler) {
		ret = gpio_pin_interrupt_configure_dt(&cfg->int1, GPIO_INT_EDGE_TO_ACTIVE);
	}
	if (tap) {
		/* also after a failed write: the reads then fail or go stale, and the stall watch
		 * sets the chip up again */
		k_timeout_t every = K_USEC(1000000000ULL / data->odr_mhz);

		k_timer_start(&data->tap_read, every, every);
	}
	return ret;
}

/* CTRL2 for what is asked at the present rate; written only when it changes, as each start
 * costs the settling time */
static int gyro_apply(const struct device *dev)
{
	const struct lsm6dsv16bx_cfg *cfg = dev->config;
	struct lsm6dsv16bx_data *data = dev->data;
	int c2 = data->gyro_on ? lsm6dsv16bx_ctrl2(data->odr_mhz, cfg->lp_max_mhz) : 0;
	int ret = 0;

	if (c2 < 0) {
		return -EINVAL;
	}
	if (c2 == data->ctrl2) {
		return 0;
	}
	if (data->ctrl2 == 0) {
		ret = wr(dev, LSM6DSV16BX_REG_CTRL6, LSM6DSV16BX_FS_G_1000DPS);
	}
	ret = ret ? ret : wr(dev, LSM6DSV16BX_REG_CTRL2, (uint8_t)c2);
	if (ret == 0) {
		data->ctrl2 = (uint8_t)c2;
		data->gyro_ready = k_uptime_get() + LSM6DSV16BX_GYRO_SETTLE_MS;
	}
	return ret;
}

int lsm6dsv16bx_gyro_set(const struct device *dev, bool on)
{
	struct lsm6dsv16bx_data *data = dev->data;

	data->gyro_on = on;
	return lsm6dsv16bx_ready(dev) ? gyro_apply(dev) : -ENODEV;
}

bool lsm6dsv16bx_gyro_get(const struct device *dev, int16_t xyz[3])
{
	const struct lsm6dsv16bx_data *data = dev->data;

	memcpy(xyz, data->gyro, sizeof(data->gyro));
	return data->ctrl2 != 0 && k_uptime_get() >= data->gyro_ready;
}

static int lsm6dsv16bx_attr_set(const struct device *dev, enum sensor_channel chan,
				enum sensor_attribute attr, const struct sensor_value *val)
{
	struct lsm6dsv16bx_data *data = dev->data;

	if (chan != SENSOR_CHAN_ACCEL_XYZ || attr != SENSOR_ATTR_SAMPLING_FREQUENCY ||
	    val->val1 < 0 || val->val2 < 0) {
		return -ENOTSUP;
	}
	uint32_t mhz = (uint32_t)val->val1 * 1000U + (uint32_t)val->val2 / 1000U;
	int c1 = ctrl1(dev, mhz, data->tapping && tap_rate(dev, mhz));

	if (c1 < 0) {
		LOG_ERR("no %u mHz rate", mhz);
		return -EINVAL;
	}
	int ret = wr(dev, LSM6DSV16BX_REG_CTRL1, (uint8_t)c1);

	if (ret == 0) {
		data->odr_mhz = mhz;
		ret = gyro_apply(dev);
	}
	return ret;
}

static void lsm6dsv16bx_work(struct k_work *work)
{
	struct lsm6dsv16bx_data *data = CONTAINER_OF(work, struct lsm6dsv16bx_data, work);
	sensor_trigger_handler_t h = data->handler;

	if (h) {
		h(data->dev, data->trig);
	}
}

static void lsm6dsv16bx_isr(const struct device *port, struct gpio_callback *cb, uint32_t pins)
{
	struct lsm6dsv16bx_data *data = CONTAINER_OF(cb, struct lsm6dsv16bx_data, cb);

	ARG_UNUSED(port);
	ARG_UNUSED(pins);
	if (data->tapping) {
		data->tap_ms = k_uptime_get_32();
		k_work_submit(&data->tap_work);
	} else {
		k_work_submit(&data->work);
	}
}

static void tap_work_fn(struct k_work *work)
{
	struct lsm6dsv16bx_data *data = CONTAINER_OF(work, struct lsm6dsv16bx_data, tap_work);
	lsm6dsv16bx_tap_cb cb = data->tap_cb;

	if (cb) {
		cb(data->tap_ms);
	}
}

static void tap_read_fn(struct k_timer *timer)
{
	struct lsm6dsv16bx_data *data = CONTAINER_OF(timer, struct lsm6dsv16bx_data, tap_read);

	k_work_submit(&data->work);
}

int lsm6dsv16bx_tap_set(const struct device *dev, uint8_t axis, uint8_t threshold,
			lsm6dsv16bx_tap_cb cb)
{
	struct lsm6dsv16bx_data *data = dev->data;

	if (axis > 2 || threshold > 31) {
		return -EINVAL;
	}
	data->tap_axis = axis;
	data->tap_ths = cb ? threshold : 0;
	data->tap_cb = cb;
	/* with no data-ready asked for, nothing runs: the next trigger_set takes it up */
	return data->handler ? route(dev) : 0;
}

static int lsm6dsv16bx_trigger_set(const struct device *dev, const struct sensor_trigger *trig,
				   sensor_trigger_handler_t handler)
{
	struct lsm6dsv16bx_data *data = dev->data;

	if (trig->type != SENSOR_TRIG_DATA_READY ||
	    (trig->chan != SENSOR_CHAN_ACCEL_XYZ && trig->chan != SENSOR_CHAN_ALL)) {
		return -ENOTSUP;
	}
	data->handler = handler;
	data->trig = trig;
	return route(dev);
}

static DEVICE_API(sensor, lsm6dsv16bx_api) = {
	.sample_fetch = lsm6dsv16bx_sample_fetch,
	.channel_get = lsm6dsv16bx_channel_get,
	.attr_set = lsm6dsv16bx_attr_set,
	.trigger_set = lsm6dsv16bx_trigger_set,
};

static int lsm6dsv16bx_setup(const struct device *dev)
{
	const struct lsm6dsv16bx_cfg *cfg = dev->config;
	struct lsm6dsv16bx_data *data = dev->data;
	uint8_t id = 0, c3 = LSM6DSV16BX_CTRL3_SW_RESET;
	int ret;

	data->ready = false;
	data->ctrl2 = 0;
	data->tapping = false; /* the reset below clears the tap registers too */
	k_timer_stop(&data->tap_read);
	k_msleep(BOOT_MS);
	ret = i2c_reg_read_byte_dt(&cfg->i2c, LSM6DSV16BX_REG_WHO_AM_I, &id);
	if (ret || id != LSM6DSV16BX_WHO_AM_I_VAL) {
		LOG_ERR("WHO_AM_I 0x%02x, want 0x%02x (%d)", id, LSM6DSV16BX_WHO_AM_I_VAL, ret);
		return -ENODEV;
	}
	/* control registers to their reset values, then wait for SW_RESET to clear */
	ret = wr(dev, LSM6DSV16BX_REG_CTRL3, LSM6DSV16BX_CTRL3_SW_RESET);
	for (int i = 0; ret == 0 && (c3 & LSM6DSV16BX_CTRL3_SW_RESET) && i < RESET_TRIES; i++) {
		k_busy_wait(RESET_POLL_US);
		ret = i2c_reg_read_byte_dt(&cfg->i2c, LSM6DSV16BX_REG_CTRL3, &c3);
	}
	if (ret || (c3 & LSM6DSV16BX_CTRL3_SW_RESET)) {
		return ret ? ret : -ETIMEDOUT;
	}
	/* block data update, address auto-increment; pulsed data-ready, so a missed read never
	 * leaves INT1 stuck high; +-2 g; everything off. IF_CFG keeps its reset value: INT1
	 * push-pull, active high, TDMout pull-up off (TDMout is tied to GND). */
	const uint8_t init[][2] = {
		{LSM6DSV16BX_REG_CTRL3, LSM6DSV16BX_CTRL3_BDU | LSM6DSV16BX_CTRL3_IF_INC},
		{LSM6DSV16BX_REG_CTRL4, LSM6DSV16BX_CTRL4_DRDY_PULSED},
		{LSM6DSV16BX_REG_CTRL8, 0x00},
		{LSM6DSV16BX_REG_CTRL7, 0x00},
		{LSM6DSV16BX_REG_CTRL2, 0x00},
		{LSM6DSV16BX_REG_CTRL1, 0x00},
		{LSM6DSV16BX_REG_INT1_CTRL, 0x00},
	};

	for (size_t i = 0; i < ARRAY_SIZE(init) && ret == 0; i++) {
		ret = wr(dev, init[i][0], init[i][1]);
	}
	data->ready = ret == 0;
	return ret;
}

bool lsm6dsv16bx_ready(const struct device *dev)
{
	const struct lsm6dsv16bx_data *data = dev->data;

	return device_is_ready(dev) && data->ready;
}

int lsm6dsv16bx_restart(const struct device *dev)
{
	const struct lsm6dsv16bx_cfg *cfg = dev->config;

	if (!device_is_ready(dev)) {
		return -ENODEV;
	}
	(void)gpio_pin_interrupt_configure_dt(&cfg->int1, GPIO_INT_DISABLE);
	return lsm6dsv16bx_setup(dev);
}

static int lsm6dsv16bx_init(const struct device *dev)
{
	const struct lsm6dsv16bx_cfg *cfg = dev->config;
	struct lsm6dsv16bx_data *data = dev->data;

	data->dev = dev;
	k_work_init(&data->work, lsm6dsv16bx_work);
	k_work_init(&data->tap_work, tap_work_fn);
	k_timer_init(&data->tap_read, tap_read_fn, NULL);
	if (!i2c_is_ready_dt(&cfg->i2c) || !gpio_is_ready_dt(&cfg->int1)) {
		return -ENODEV;
	}
	int ret = gpio_pin_configure_dt(&cfg->int1, GPIO_INPUT);

	if (ret == 0) {
		gpio_init_callback(&data->cb, lsm6dsv16bx_isr, BIT(cfg->int1.pin));
		ret = gpio_add_callback(cfg->int1.port, &data->cb);
	}
	if (ret == 0) {
		/* a chip that does not answer now is tried again later (sensors_watch) */
		(void)lsm6dsv16bx_setup(dev);
	}
	return ret;
}

#define LSM6DSV16BX_DEFINE(inst)                                                                  \
	static struct lsm6dsv16bx_data lsm6dsv16bx_data_##inst;                                   \
	static const struct lsm6dsv16bx_cfg lsm6dsv16bx_cfg_##inst = {                            \
		.i2c = I2C_DT_SPEC_INST_GET(inst),                                                \
		.int1 = GPIO_DT_SPEC_INST_GET(inst, int1_gpios),                                  \
		.lp_max_mhz = DT_INST_PROP(inst, low_power_max_mhz),                              \
	};                                                                                        \
	SENSOR_DEVICE_DT_INST_DEFINE(inst, lsm6dsv16bx_init, NULL, &lsm6dsv16bx_data_##inst,      \
				     &lsm6dsv16bx_cfg_##inst, POST_KERNEL,                        \
				     CONFIG_SENSOR_INIT_PRIORITY, &lsm6dsv16bx_api);

DT_INST_FOREACH_STATUS_OKAY(LSM6DSV16BX_DEFINE)
