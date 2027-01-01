/*
 * Copyright (c) 2026 Het Bhavsar
 * SPDX-License-Identifier: Apache-2.0
 */
#include "sensors.h"

#include <math.h>
#include <string.h>
#include <zephyr/device.h>
#include <zephyr/drivers/i2c.h>
#include <zephyr/drivers/sensor.h>
#include <zephyr/kernel.h>
#include <zephyr/logging/log.h>

#include "lsm6dsv16bx.h"
#include "lsm6dsv16bx_regs.h"
#include "mlc.h"
#include "ppg.h"
#include "pulse.h"
#include "spo2.h"
#include "stall.h"
#include "tap.h"
#include "vibcap.h"

LOG_MODULE_REGISTER(sensors, CONFIG_ATRIUM_LOG_LEVEL);

static const struct device *const imu = DEVICE_DT_GET(DT_ALIAS(imu0));

/* chip-to-pod axes from the board (atrium_pod.dts imu-to-pod); cells are u32, so -1 arrives
 * as 0xFFFFFFFF and the cast brings it back */
#define ROT(i, _) (int8_t)(int32_t)DT_PROP_BY_IDX(DT_PATH(zephyr_user), imu_to_pod, i)
static const int8_t imu_rot[9] = {LISTIFY(9, ROT, (,))};
BUILD_ASSERT(DT_PROP_LEN(DT_PATH(zephyr_user), imu_to_pod) == 9, "imu-to-pod: 9 entries");
static const struct i2c_dt_spec imu_i2c = I2C_DT_SPEC_GET(DT_ALIAS(imu0));

static K_MUTEX_DEFINE(lock);
/* the vibration drain's status-then-FIFO reads and the register writes between modes must not
 * interleave with the driver's rate and trigger calls, so all of them take this */
static K_MUTEX_DEFINE(imu_bus);
static struct pulse_est pulse;
static struct sigq sq; /* fit-guide signal quality (sigq.h) */
static struct hrv hrv;
static struct activity act;
static struct activity act_epoch; /* the same index over one log epoch */
static int green_slot = -1;       /* the pulse-source slot: green, else IR, else red */
static uint8_t pulse_led;
static int64_t green_sum;
static uint32_t green_n;
static int32_t green_dc;
static int64_t g_sum[3];
static uint32_t g_n;
/* latest accelerometer sample, held for each PPG sample (15 Hz against 25 Hz).
 * The hold matches interpolation on the 44 walk and run records (ML_PLAN.md 4). */
static int16_t acc_now[3];
static bool acc_valid;
/* three-axis samples on their way to BLE */
struct batch {
	sensors_motion_sink_t sink;
	int16_t buf[SENSORS_MOTION_BATCH][3];
	uint8_t n;
	uint32_t t0;
};
static struct batch motion_batch, gyro_batch;
static uint32_t imu_rate_mhz; /* of the motion samples (mode_motion_mhz) */
/* research modes: PPG samples averaged per 25 Hz filter sample, accelerometer samples per
 * step-rhythm sample (modes.h); 1 in every other mode */
static uint8_t algo_k = 1;
static uint8_t algo_i;
static int64_t algo_acc;
static uint8_t imu_k = 1;
static uint8_t imu_i;

/* motion level (mlc.h), worked out here from |a| at the step-rhythm rate, one level per
 * 3.12 s window (the LSM6DSOX's machine-learning core did this on the IMU) */
static struct mlc_win mlc_w;
static uint8_t mlc_latest;
static bool mlc_new;
static struct mlc_record mlc_rec;
static float norm_ring[MLC_RHYTHM_MAX];
static uint8_t norm_len = 1; /* samples in 8 s at the rhythm rate (mlc_rhythm_len) */
static uint8_t norm_head;
static uint8_t norm_n;

/* vibration capture (vibcap.h), research modes 10 to 12: the drain thread reads the FIFO
 * under imu_bus; sensors_set_mode stops it (vib_on 0) and then takes both locks, so a burst is
 * never cut and none reaches the next capture */
static enum pod_mode imu_mode = MODE_DOCKED_IDLE; /* the mode the IMU last took; into and out of
						   * a vibration mode it changes under imu_bus */
static struct vib_cap vib;
/* guards vib while its packets go out. A notification may wait for a BLE buffer, which the
 * Bluetooth receive thread frees, and that thread takes imu_bus to start and stop streams: so the
 * drain never holds imu_bus here. Order: vib_lock, then imu_bus. */
static K_MUTEX_DEFINE(vib_lock);
static atomic_t vib_on;
static atomic_t vib_gen;
static K_SEM_DEFINE(vib_go, 0, 1);
static sensors_vib_sink_t vib_sink;
static size_t vib_room;
static uint8_t vib_axis = 2; /* chip axis along the pod's z (normal to the skin) */
static bool vib_neg;

/* deliveries since the last sensors_watch */
static atomic_t ppg_seen, imu_seen;
static struct stall ppg_stall, imu_stall;

/* oxygen-trend burst (spo2.h) on top of the applied mode */
static struct mode_cfg applied_cfg;
static bool applied_valid;
static struct spo2 ox;
static bool ox_active, ox_ready;
static int32_t ox_ir;
static bool ox_have_ir;

/* burst slots follow the green slot: IR, then red (ppg order within a sample) */
#define OX_IR_SLOT  1
#define OX_RED_SLOT 2

static void ox_sample(uint8_t slot, int32_t v)
{
	if (slot == OX_IR_SLOT) {
		ox_ir = v;
		ox_have_ir = true;
	} else if (slot == OX_RED_SLOT && ox_have_ir) {
		spo2_push(&ox, v, ox_ir);
		ox_have_ir = false;
		if (spo2_done(&ox)) {
			ox_active = false;
			ox_ready = true;
		}
	}
}

static void ppg_sample(uint8_t slot, uint8_t channel, int32_t v)
{
	if (channel != 0) {
		return;
	}
	atomic_set(&ppg_seen, 1);
	k_mutex_lock(&lock, K_FOREVER);
	if ((int)slot == green_slot) {
		green_sum += v;
		green_n++;
		/* the filters run at 25 Hz: a 100 or 200 Hz mode feeds them the mean of 4 or 8 */
		algo_acc += v;
		if (++algo_i < algo_k) {
			k_mutex_unlock(&lock);
			return;
		}
		v = (int32_t)(algo_acc / algo_k);
		algo_acc = 0;
		algo_i = 0;
		if (pulse_push(&pulse, v, acc_valid ? acc_now : NULL) && ox_active) {
			struct pulse_out po;

			/* this second's motion and pulse gate the burst windows */
			if (pulse_get(&pulse, &po)) {
				spo2_gate(&ox, po.motion_mg, po.pulse_present);
			}
		}
		if (pulse.enabled) {
			sigq_push(&sq, v, pulse_last_bp(&pulse));
		}
		hrv_push(&hrv, v);
	} else if (ox_active) {
		ox_sample(slot, v);
	}
	k_mutex_unlock(&lock);
}

/* One producer at a time: the driver's work item, or the drain thread in mode 12. */
static void batch_push(struct batch *b, const int16_t v[3], uint32_t t_ms)
{
	k_mutex_lock(&lock, K_FOREVER);
	sensors_motion_sink_t sink = b->sink;
	uint32_t rate = imu_rate_mhz;
	bool full = false;

	if (sink) {
		if (b->n == 0) {
			b->t0 = t_ms;
		}
		memcpy(b->buf[b->n++], v, sizeof(b->buf[0]));
		full = b->n == SENSORS_MOTION_BATCH;
	}
	k_mutex_unlock(&lock);
	if (full) {
		sink((const int16_t (*)[3])b->buf, SENSORS_MOTION_BATCH, b->t0, rate);
		b->n = 0;
	}
}

/* A notification holds samples at one rate with no break inside, as it carries one time: after a
 * mode change or a gap, start new ones. */
static void batches_restart(void)
{
	k_mutex_lock(&lock, K_FOREVER);
	motion_batch.n = 0;
	gyro_batch.n = 0;
	k_mutex_unlock(&lock);
}

static void to_pod16(const int32_t chip[3], int16_t out[3])
{
	int32_t pod[3];

	axes_to_pod(imu_rot, chip, pod);
	for (int i = 0; i < 3; i++) {
		out[i] = (int16_t)CLAMP(pod[i], INT16_MIN, INT16_MAX);
	}
}

/* One accelerometer sample in mg, chip axes. */
static void motion_sample(const int32_t chip[3], uint32_t t_ms)
{
	int32_t mg[3];
	int16_t now[3];

	atomic_set(&imu_seen, 1);
	k_mutex_lock(&lock, K_FOREVER);
	/* everything downstream (posture, motion stream, HR, activity) is in the pod frame */
	axes_to_pod(imu_rot, chip, mg);
	for (int i = 0; i < 3; i++) {
		g_sum[i] += mg[i];
		acc_now[i] = (int16_t)CLAMP(mg[i], INT16_MIN, INT16_MAX);
	}
	acc_valid = true;
	g_n++;
	activity_push(&act, mg[0], mg[1], mg[2]);
	activity_push(&act_epoch, mg[0], mg[1], mg[2]);
	/* the step rhythm and the motion level run at 15 Hz: 120 Hz keeps every 8th */
	if (++imu_i >= imu_k) {
		float norm = sqrtf((float)(mg[0] * mg[0] + mg[1] * mg[1] + mg[2] * mg[2])) / 1000.0f;
		uint8_t lv;

		imu_i = 0;
		norm_ring[norm_head] = norm;
		norm_head = (uint8_t)((norm_head + 1) % norm_len);
		norm_n = (uint8_t)MIN(norm_n + 1, norm_len);
		if (mlc_win_push(&mlc_w, norm, &lv)) {
			mlc_latest = lv;
			mlc_new = true;
			mlc_record_add(&mlc_rec, lv);
		}
	}

	memcpy(now, acc_now, sizeof(now));
	k_mutex_unlock(&lock);
	batch_push(&motion_batch, now, t_ms);
}

/* One gyroscope sample in counts, chip axes. */
static void gyro_sample(const int16_t raw[3], uint32_t t_ms)
{
	const int32_t chip[3] = {raw[0], raw[1], raw[2]};
	int16_t pod[3];

	to_pod16(chip, pod);
	batch_push(&gyro_batch, pod, t_ms);
}

static void imu_ready(const struct device *dev, const struct sensor_trigger *trig)
{
	struct sensor_value a[3];
	int32_t chip[3];
	int16_t g[3];
	uint32_t t_ms = k_uptime_get_32();

	ARG_UNUSED(trig);
	if (sensor_sample_fetch_chan(dev, SENSOR_CHAN_ACCEL_XYZ) ||
	    sensor_channel_get(dev, SENSOR_CHAN_ACCEL_XYZ, a)) {
		return;
	}
	for (int i = 0; i < 3; i++) {
		chip[i] = (int32_t)(sensor_value_to_milli(&a[i]) * 1000 / 9807);
	}
	if (lsm6dsv16bx_gyro_get(dev, g)) {
		gyro_sample(g, t_ms);
	}
	motion_sample(chip, t_ms);
}

/* Mode 12's motion and gyroscope samples, from the FIFO (vibcap.h). */
static uint64_t gyro_from_us; /* settled from here */

static void vib_aux(enum vib_aux kind, const int16_t xyz[3], uint64_t t_us)
{
	uint32_t t_ms = (uint32_t)(t_us / 1000U);

	if (kind == VIB_GYRO) {
		if (t_us >= gyro_from_us) {
			gyro_sample(xyz, t_ms);
		}
		return;
	}
	int32_t chip[3];

	for (int i = 0; i < 3; i++) {
		chip[i] = (int32_t)xyz[i] * 61 / 1000; /* 0.061 mg per count at +-2 g */
	}
	motion_sample(chip, t_ms);
}

static int find_led(const struct mode_cfg *m, uint8_t led)
{
	for (uint8_t i = 0; i < m->n_slots; i++) {
		if (m->slot[i].led == led) {
			return i;
		}
	}
	return -1;
}

static int ppg_mode(const struct mode_cfg *m)
{
	/* pulse source: green, else IR, else red (when headroom drops green) */
	int slot = find_led(m, LED_GREEN);

	if (slot < 0) {
		slot = find_led(m, LED_IR);
	}
	if (slot < 0) {
		slot = find_led(m, LED_RED);
	}
	uint8_t k = mode_algo_decim(m);
	uint8_t green_hz = slot >= 0 ? m->hz / k : 0;

	k_mutex_lock(&lock, K_FOREVER);
	algo_k = k;
	algo_i = 0;
	algo_acc = 0;
	green_slot = slot;
	pulse_led = slot >= 0 ? m->slot[slot].led : LED_GREEN;
	green_sum = 0;
	green_n = 0;
	pulse_init(&pulse, green_hz);
	hrv_init(&hrv, green_hz);
	sigq_reset(&sq);
	k_mutex_unlock(&lock);
	return ppg_apply(m);
}

static int imu_apply(const struct mode_cfg *m)
{
	struct sensor_value odr = {.val1 = m->imu_mhz / 1000, .val2 = (m->imu_mhz % 1000) * 1000};
	struct sensor_trigger trig = {.type = SENSOR_TRIG_DATA_READY,
				      .chan = SENSOR_CHAN_ACCEL_XYZ};

	if (!lsm6dsv16bx_ready(imu)) {
		return -ENODEV;
	}
	k_mutex_lock(&imu_bus, K_FOREVER);
	if (m->imu_mhz == 0) {
		(void)sensor_trigger_set(imu, &trig, NULL);
	}
	int ret = sensor_attr_set(imu, SENSOR_CHAN_ACCEL_XYZ, SENSOR_ATTR_SAMPLING_FREQUENCY, &odr);

	if (ret == 0) {
		ret = lsm6dsv16bx_gyro_set(imu, gyro_batch.sink != NULL);
	}
	if (ret == 0 && m->imu_mhz) {
		ret = sensor_trigger_set(imu, &trig, imu_ready);
	}
	k_mutex_unlock(&imu_bus);
	return ret;
}

static void vib_emit(const uint8_t *pkt, size_t len, void *user)
{
	sensors_vib_sink_t sink = vib_sink;

	ARG_UNUSED(user);
	if (sink) {
		sink(pkt, len);
	}
}

static int vib_write(const struct vib_reg *w, size_t n)
{
	int ret = 0;

	/* every write, even after a failure: leaving must reach the power-down and LP writes */
	for (size_t i = 0; i < n; i++) {
		int r = i2c_reg_write_byte_dt(&imu_i2c, w[i].reg, w[i].val);

		ret = ret ? ret : r;
	}
	return ret;
}

/* Drain the FIFO: a burst whenever the watermark is up, everything once it has filled (FIFO
 * mode then stops), then restart it and flag the gap. */
static void vib_drain(void *p1, void *p2, void *p3)
{
	static uint8_t raw[VIB_BURST_WORDS * VIB_WORD]; /* EasyDMA reads into RAM */

	ARG_UNUSED(p1);
	ARG_UNUSED(p2);
	ARG_UNUSED(p3);
	for (;;) {
		k_sem_take(&vib_go, K_FOREVER);
		atomic_val_t gen = atomic_get(&vib_gen);
		bool stopped = false;

		while (atomic_get(&vib_on) && atomic_get(&vib_gen) == gen) {
			uint8_t st[2];
			struct vib_status fs;
			uint64_t t_us = 0;
			size_t n_read = 0;
			bool live = false, got = false, restarted = false;

			k_mutex_lock(&imu_bus, K_FOREVER);
			if (atomic_get(&vib_on) && atomic_get(&vib_gen) == gen &&
			    i2c_burst_read_dt(&imu_i2c, VIB_REG_FIFO_STATUS1, st, 2) == 0) {
				live = true;
				t_us = k_ticks_to_us_floor64(k_uptime_ticks());
				fs = vib_parse_status(st);
				size_t n = MIN(fs.level, VIB_BURST_WORDS);

				stopped |= fs.stopped;
				n_read = fs.wtm || stopped ? n : 0;
				got = n_read && i2c_burst_read_dt(&imu_i2c, VIB_REG_FIFO_OUT, raw,
								  n * VIB_WORD) == 0;
				if (stopped && fs.level <= n) {
					struct vib_reg w[2];

					(void)vib_write(w, vib_restart(w));
					restarted = true;
				}
			}
			k_mutex_unlock(&imu_bus);
			k_mutex_lock(&vib_lock, K_FOREVER);
			if (live && atomic_get(&vib_gen) == gen) {
				/* a stopped FIFO's words date from when it filled, not from now */
				uint64_t t_new = vib_cap_clock(&vib, &fs, stopped, n_read, t_us);

				if (got) {
					vib_cap_burst(&vib, raw, n_read, fs.level, t_new, vib_emit, NULL);
				}
				if (restarted) {
					vib_cap_gap(&vib, vib_emit, NULL);
					batches_restart();
				}
			}
			k_mutex_unlock(&vib_lock);
			if (restarted) {
				stopped = false;
			}
			if (!got) {
				k_sleep(K_MSEC(3)); /* 10 or 20 samples */
			}
		}
	}
}

K_THREAD_DEFINE(vib_tid, 2048, vib_drain, NULL, NULL, NULL, 5, 0, 0);

/* Into, out of or between the vibration modes (vibcap.h). Out of one, the Zephyr driver then
 * sets the next mode's rate (imu_apply). */
static int vib_apply(enum pod_mode from, enum pod_mode to)
{
	struct vib_reg w[VIB_MAX_WRITES];
	struct sensor_trigger trig = {.type = SENSOR_TRIG_DATA_READY,
				      .chan = SENSOR_CHAN_ACCEL_XYZ};
	size_t n = vib_transition(from, to, w);

	atomic_set(&vib_on, 0);
	atomic_inc(&vib_gen);
	k_mutex_lock(&vib_lock, K_FOREVER);
	k_mutex_lock(&imu_bus, K_FOREVER);
	imu_mode = to;
	if (mode_is_vibration(to)) {
		(void)sensor_trigger_set(imu, &trig, NULL); /* no data-ready reads at kHz rates */
		(void)lsm6dsv16bx_gyro_set(imu, false);     /* mode 12 runs it through the FIFO */
	}
	int ret = vib_write(w, n);

	if (ret == 0 && mode_is_vibration(to)) {
		vib_cap_start(&vib, to, vib_axis, vib_neg, vib_room);
		vib.aux = vib_aux;
		gyro_from_us = k_ticks_to_us_floor64(k_uptime_ticks()) +
			       LSM6DSV16BX_GYRO_SETTLE_MS * 1000U;
		atomic_set(&vib_on, 1);
		k_sem_give(&vib_go);
	}
	k_mutex_unlock(&imu_bus);
	k_mutex_unlock(&vib_lock);
	return ret;
}

/* taps: both run on the system work queue, so the count needs no lock */
static struct tap_count tap_c;
static sensors_tap_sink_t tap_sink;

static void tap_close_fn(struct k_work *w)
{
	uint8_t n = tap_close(&tap_c, k_uptime_get_32());
	sensors_tap_sink_t sink = tap_sink;

	ARG_UNUSED(w);
	if (n && sink) {
		sink(n);
	}
}
static K_WORK_DELAYABLE_DEFINE(tap_close_work, tap_close_fn);

static void tap_seen(uint32_t uptime_ms)
{
	tap_hit(&tap_c, uptime_ms);
	(void)k_work_reschedule(&tap_close_work, K_MSEC(TAP_GAP_MAX_MS + 20));
}

int sensors_set_taps(uint8_t threshold, sensors_tap_sink_t sink)
{
	tap_sink = threshold ? sink : NULL;
	k_mutex_lock(&imu_bus, K_FOREVER);
	/* the chip axis normal to the skin: a tap on the top face is strongest there */
	int ret = lsm6dsv16bx_tap_set(imu, vib_axis, threshold, threshold ? tap_seen : NULL);

	k_mutex_unlock(&imu_bus);
	return ret;
}

int sensors_init(void)
{
	if (!axes_valid(imu_rot)) {
		LOG_ERR("imu-to-pod is not a rotation");
	}
	/* the pod z row of imu-to-pod names the chip axis normal to the skin, and its sign */
	for (uint8_t i = 0; i < 3; i++) {
		if (imu_rot[6 + i]) {
			vib_axis = i;
			vib_neg = imu_rot[6 + i] < 0;
		}
	}
	activity_init(&act);
	activity_init(&act_epoch);
	pulse_init(&pulse, 50);
	hrv_init(&hrv, 50);
	sigq_init(&sq, &(struct sigq_cfg)SIGQ_CFG_GREEN, &(struct sigq_cfg)SIGQ_CFG_IR);
	ppg_set_callbacks(ppg_sample, NULL);
	if (!ppg_ready()) {
		LOG_ERR("PPG front end not ready");
	}
	mlc_win_init(&mlc_w, mlc_window_len(MODE_ALGO_IMU_MHZ));
	norm_len = mlc_rhythm_len(MODE_ALGO_IMU_MHZ);
	mlc_record_reset(&mlc_rec);
	if (!lsm6dsv16bx_ready(imu)) {
		LOG_ERR("LSM6DSV16BX not ready (WHO_AM_I 0x71)");
	}
	return 0;
}

int sensors_set_mode(enum pod_mode mode, bool green_ok, bool optics_on)
{
	const struct mode_cfg *m = mode_get(mode);
	struct mode_cfg low;

	if (!m) {
		return -EINVAL;
	}
	if (!green_ok) {
		(void)mode_green_to_ir(m, &low);
		m = &low;
	}
	uint32_t motion_mhz = mode_motion_mhz(m);

	if (motion_mhz != imu_rate_mhz) {
		k_mutex_lock(&lock, K_FOREVER);
		imu_k = mode_imu_decim(m);
		imu_i = 0;
		/* the rhythm window and the level window hold one rate */
		uint32_t algo_mhz = motion_mhz ? motion_mhz / imu_k : MODE_ALGO_IMU_MHZ;

		norm_n = 0;
		norm_head = 0;
		norm_len = mlc_rhythm_len(algo_mhz);
		mlc_win_init(&mlc_w, mlc_window_len(algo_mhz));
		k_mutex_unlock(&lock);
	}
	imu_rate_mhz = motion_mhz;
	if (m->imu_mhz == 0 || mode_is_vibration(mode)) {
		acc_valid = false; /* no motion samples for the pulse filter */
	}
	if (!optics_on) {
		low = *m;
		low.n_slots = 0; /* duty-cycled mode, off phase: IMU keeps running */
		m = &low;
	}
	k_mutex_lock(&lock, K_FOREVER);
	ox_active = false; /* a mode change ends any burst */
	ox_ready = false;
	applied_cfg = *m;
	applied_valid = true;
	if (m->imu_mhz == 0) {
		norm_n = 0;
		mlc_win_init(&mlc_w, mlc_w.len);
	}
	k_mutex_unlock(&lock);
	int a = ppg_mode(m);
	int b = 0;
	bool changed = mode != imu_mode;

	/* a vibration mode keeps capturing through re-applies of itself (settings, optics) */
	if (changed && (mode_is_vibration(mode) || mode_is_vibration(imu_mode))) {
		b = vib_apply(imu_mode, mode);
	}
	if (!mode_is_vibration(mode)) {
		int c = imu_apply(m);

		b = b ? b : c;
	}
	imu_mode = mode;
	if (changed) {
		batches_restart();
	}

	LOG_INF("mode %s (afe %d, imu %d)", m->name, a, b);
	return a ? a : b;
}

bool sensors_gyro_asked(void)
{
	return gyro_batch.sink != NULL;
}

bool sensors_imu_ready(void)
{
	return lsm6dsv16bx_ready(imu);
}

void sensors_watch(void)
{
	struct mode_cfg m;

	k_mutex_lock(&lock, K_FOREVER);
	bool on = applied_valid;

	m = applied_cfg;
	k_mutex_unlock(&lock);

	if (stall_step(&ppg_stall, on && m.n_slots > 0, atomic_clear(&ppg_seen) != 0)) {
		k_mutex_lock(&lock, K_FOREVER);
		ox_active = false; /* the burst has lost its samples */
		ox_ready = false;
		k_mutex_unlock(&lock);
		int ret = ppg_mode(&m); /* cuts the module's supply first; the filters start clean */

		LOG_WRN("PPG silent: set up again (%d)", ret);
		ARG_UNUSED(ret);
	}
	/* the vibration capture has its own reader (vib_drain) and no data-ready */
	if (stall_step(&imu_stall, on && m.imu_mhz > 0 && !mode_is_vibration(imu_mode),
		       atomic_clear(&imu_seen) != 0)) {
		k_mutex_lock(&lock, K_FOREVER);
		acc_valid = false; /* no motion samples for the pulse filter until it is back */
		k_mutex_unlock(&lock);
		k_mutex_lock(&imu_bus, K_FOREVER);
		int ret = lsm6dsv16bx_restart(imu);

		batches_restart();

		k_mutex_unlock(&imu_bus);
		ret = ret ? ret : imu_apply(&m);
		LOG_WRN("IMU silent: set up again (%d)", ret);
		ARG_UNUSED(ret);
	}
}

void sensors_set_motion_sink(sensors_motion_sink_t sink)
{
	k_mutex_lock(&lock, K_FOREVER);
	motion_batch.sink = sink;
	motion_batch.n = 0;
	k_mutex_unlock(&lock);
}

void sensors_set_gyro_sink(sensors_motion_sink_t sink)
{
	k_mutex_lock(&imu_bus, K_FOREVER);
	k_mutex_lock(&lock, K_FOREVER);
	gyro_batch.sink = sink;
	gyro_batch.n = 0;
	k_mutex_unlock(&lock);
	/* a vibration mode sets the gyroscope itself; leaving it brings this back (imu_apply) */
	if (!mode_is_vibration(imu_mode) && lsm6dsv16bx_gyro_set(imu, sink != NULL)) {
		LOG_WRN("gyroscope not set");
	}
	k_mutex_unlock(&imu_bus);
}

void sensors_set_vib_sink(sensors_vib_sink_t sink, size_t room)
{
	k_mutex_lock(&imu_bus, K_FOREVER);
	vib_sink = sink;
	vib_room = room;
	k_mutex_unlock(&imu_bus);
}

void sensors_set_ppg_sink(sensors_ppg_sink_t sink)
{
	ppg_set_callbacks(ppg_sample, sink);
}

bool sensors_pulse_dc(int32_t *dc, uint8_t *led)
{
	bool ok;

	k_mutex_lock(&lock, K_FOREVER);
	*led = pulse_led;
	ok = green_n > 0;
	if (ok) {
		green_dc = (int32_t)(green_sum / green_n);
	}
	*dc = green_dc;
	green_sum = 0;
	green_n = 0;
	k_mutex_unlock(&lock);
	return ok;
}

bool sensors_pulse(struct pulse_out *out)
{
	k_mutex_lock(&lock, K_FOREVER);
	bool ok = pulse_get(&pulse, out);

	k_mutex_unlock(&lock);
	return ok;
}

void sensors_sigq(struct sigq_out *out)
{
	/* no LED AGC: each mode drives the pulse LED at one fixed current, its maximum (the ML
	 * data contract; a MAXM86161A green trim waits for the bench, modes.c and O-43) */
	struct sigq_in in = {.led_at_max = true};

	k_mutex_lock(&lock, K_FOREVER);
	/* the last second's motion, so "hold still" clears as soon as the pod stops */
	in.motion_mg = pulse_recent_motion_mg(&pulse, PULSE_FS);
	struct pulse_out po;

	in.pulse_present = pulse_get(&pulse, &po) && po.pulse_present;
	in.ir = pulse_led != LED_GREEN;
	sigq_eval(&sq, &in, out);
	k_mutex_unlock(&lock);
}

void sensors_posture_close(int16_t *pitch_deg, int16_t *roll_deg)
{
	k_mutex_lock(&lock, K_FOREVER);
	posture_angles(g_sum[0], g_sum[1], g_sum[2], g_n, pitch_deg, roll_deg);
	g_sum[0] = g_sum[1] = g_sum[2] = 0;
	g_n = 0;
	k_mutex_unlock(&lock);
}

struct hrv_window sensors_hrv_close(void)
{
	k_mutex_lock(&lock, K_FOREVER);
	/* beats up to half a second ago are final */
	struct hrv_window w = hrv_close(&hrv, hrv_time_s(&hrv) - 0.5);

	k_mutex_unlock(&lock);
	return w;
}

struct activity_minute sensors_activity_minute(void)
{
	k_mutex_lock(&lock, K_FOREVER);
	struct activity_minute m = activity_close(&act);

	k_mutex_unlock(&lock);
	return m;
}

uint16_t sensors_activity_epoch(void)
{
	k_mutex_lock(&lock, K_FOREVER);
	struct activity_minute m = activity_close(&act_epoch);

	k_mutex_unlock(&lock);
	return m.index_mg;
}

bool sensors_mlc_poll(uint8_t *level)
{
	k_mutex_lock(&lock, K_FOREVER);
	bool n = mlc_new;

	*level = mlc_latest;
	mlc_new = false;
	k_mutex_unlock(&lock);
	return n;
}

struct sensors_motion sensors_motion_close(void)
{
	float norm[MLC_RHYTHM_MAX];
	struct mlc_record r;
	struct sensors_motion out = {0};
	uint8_t n;

	k_mutex_lock(&lock, K_FOREVER);
	/* 15 Hz, and 120 / 8 = 15 Hz in the research modes */
	uint32_t rhythm_mhz = imu_rate_mhz ? imu_rate_mhz / imu_k : MODE_ALGO_IMU_MHZ;
	uint8_t len = norm_len;

	r = mlc_rec;
	mlc_record_reset(&mlc_rec);
	n = norm_n;
	for (uint8_t i = 0; i < n; i++) {
		norm[i] = norm_ring[(norm_head + len - n + i) % len];
	}
	k_mutex_unlock(&lock);

	float spm = 0.0f, share = 0.0f;
	bool ok = n == len &&
		  mlc_step_rhythm(norm, n, (float)rhythm_mhz / 1000.0f, &spm, &share);

	out.max = mlc_record_max(&r);
	out.median = mlc_record_median(&r);
	out.cls = (uint8_t)mlc_activity_class(&r, ok, spm, share);
	out.steps_pm = ok && out.max > 0 ? (uint8_t)CLAMP(lroundf(spm), 0, 255) : 0;
	return out;
}

int sensors_spo2_start(void)
{
	struct spo2_cfg cfg = SPO2_CFG_DEFAULT;
	struct mode_cfg b;
	int ret;

	k_mutex_lock(&lock, K_FOREVER);
	b = applied_cfg;
	/* one green slot at 25 Hz in front; IR and red join it, green stays slot 0 so the
	 * pulse and HRV estimates run on undisturbed */
	if (!applied_valid || ox_active || b.n_slots != 1 || b.slot[0].led != LED_GREEN ||
	    b.hz != SPO2_FS || green_slot != 0) {
		k_mutex_unlock(&lock);
		return -ENOTSUP;
	}
	b.slot[OX_IR_SLOT] = (struct led_slot){.led = LED_IR, .ma = SPO2_IR_MA};
	b.slot[OX_RED_SLOT] = (struct led_slot){.led = LED_RED, .ma = SPO2_RED_MA};
	b.n_slots = 3;
	spo2_init(&ox, &cfg);
	ox_have_ir = false;
	ox_ready = false;
	ox_active = true;
	k_mutex_unlock(&lock);
	ret = ppg_apply(&b);
	if (ret) {
		k_mutex_lock(&lock, K_FOREVER);
		ox_active = false;
		k_mutex_unlock(&lock);
	}
	return ret;
}

bool sensors_spo2_poll(struct spo2_out *out)
{
	struct mode_cfg m;

	k_mutex_lock(&lock, K_FOREVER);
	bool done = ox_ready;

	if (done) {
		spo2_result(&ox, out);
		ox_ready = false;
	}
	m = applied_cfg;
	k_mutex_unlock(&lock);
	if (done) {
		/* back to the mode's own slots; green stays slot 0, so no estimate restarts */
		(void)ppg_apply(&m);
	}
	return done;
}

bool sensors_spo2_active(void)
{
	return ox_active;
}
