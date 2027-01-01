/*
 * Copyright (c) 2026 Het Bhavsar
 * SPDX-License-Identifier: Apache-2.0
 *
 * Measurement modes and their current budgets, EVT pod (MAXM86161A). The
 * module runs all of a mode's LEDs at one sample rate, and each LED at most
 * once per sample. Slots, rates and duty follow the ML data contract (green at
 * 25 Hz in every worn mode; the contract's accelerometer rate is 12.5 Hz, which the
 * LSM6DSV16BX does not have, so it runs at 15 Hz), except the research modes. Budgets are uA at the
 * cell: the s4 model's non-optical currents (hardware/simulation/s4_power_energy.py),
 * plus MAXM86161 figures from its data sheet (see modes.c). Plain C, no Zephyr.
 */
#ifndef ATRIUM_MODES_H_
#define ATRIUM_MODES_H_

#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/* MAXM86161 LEDs: LED1 green, LED2 IR, LED3 red. LED_AMBIENT is the direct-ambient exposure:
 * the photodiode sampled with no LED and no ambient cancellation (research modes only). */
enum led_id {
	LED_GREEN = 0,
	LED_IR = 1,
	LED_RED = 2,
	LED_AMBIENT = 3,
};

#define MODE_MAX_SLOTS 4

struct led_slot {
	uint8_t led; /* enum led_id */
	uint8_t ma;  /* LED current, mA */
};

/* The value of each mode is what the GATT interface reports (docs/ble_gatt.md). */
enum pod_mode {
	MODE_FULL = 0,
	MODE_SMART,
	MODE_LITE,
	MODE_SLEEP,
	MODE_DOCKED_IDLE, /* on the dock: no optics, no IMU */
	MODE_OFFBODY,     /* wear detection: slow green probe only (FEATURES.md #18) */
	/* research only (depth study): green, IR, red and direct ambient, IMU at 120 Hz. Set
	 * from the Mode characteristic for one connection, never stored, never the default */
	MODE_RESEARCH_100,
	MODE_RESEARCH_200,
	/* the same slots sampled at 200 Hz and averaged on the module (SMP_AVE) to 50 or 25 Hz */
	MODE_RESEARCH_AVG50,
	MODE_RESEARCH_AVG25,
	/* research only (bone-conducted voice and jaw vibration, bench capture): accelerometer
	 * alone in high-performance mode at 3.84 or 7.68 kHz, one axis streamed on Vibration Data;
	 * no LEDs, no gyroscope (src/vibcap.h). The names keep the LSM6DSOX's 3.3 and 6.7 kHz */
	MODE_RESEARCH_VIB3K3,
	MODE_RESEARCH_VIB6K7,
	/* research only: every raw signal at once. Mode 6's light, mode 10's vibration, and the
	 * accelerometer's three axes and the gyroscope at 120 Hz, all through the one FIFO */
	MODE_RESEARCH_ALL,
	MODE_COUNT,
};

struct mode_cfg {
	const char *name;
	struct led_slot slot[MODE_MAX_SLOTS];
	uint8_t n_slots;
	uint8_t hz;            /* FIFO output rate for every slot: the stream's and filters' rate */
	uint8_t avg;           /* samples averaged on the module per output (SMP_AVE); 0 = 1 */
	uint8_t optics_on_s;   /* optics duty: on this long ... */
	uint8_t optics_period_s; /* ... in every period; 0 = always on */
	uint32_t imu_mhz;      /* accelerometer ODR in mHz, 0 = power-down */
	uint32_t aux_mhz;      /* vibration mode that also gives motion and gyroscope: their rate */
	uint16_t tmp_period_s; /* NTC reading period */
	uint16_t stream_bps;   /* raw PPG (vibration in modes 10, 11; all of it in 12), bytes/s */
	uint16_t ci_ms;        /* BLE connection interval, or advertising interval when idle */
	uint16_t budget_typ_ua;
	uint16_t budget_wc_ua;
};

/* The docked-and-full idle mode must stay at or below 0.07 mA (design target). */
#define DOCKED_IDLE_LIMIT_UA 70

/* What watching for taps adds in a worn mode: the accelerometer at 240 Hz (49 uA) in place of
 * 15 Hz (6.8 uA), low-power mode 1, ST AN5845 Rev 2 Table 10 at 1.8 V; the rail is an LDO, so the
 * cell sees the same [VERIFY on the bench, O-54]. */
#define TAP_EXTRA_UA 42

/* What the gyroscope adds to the accelerometer, ST AN5845 Rev 2 Table 10 at 1.8 V: 284 - 6.8 uA
 * at 15 Hz in low-power mode, 600 - 190 uA in high-performance mode [VERIFY on the bench]. */
#define GYRO_EXTRA_LP_UA 277
#define GYRO_EXTRA_HP_UA 410

/* Green stays on the 31 mA range, the only one green can reach from the cell (headroom.h). */
#define GREEN_MAX_MA 30

/* The on-pod pulse, HRV and fit filters run at this rate; faster modes are averaged down. */
#define MODE_ALGO_HZ      25
/* The step rhythm and motion level run at this accelerometer rate; faster modes decimate.
 * 15 Hz: the LSM6DSV16BX has no 12.5 Hz, so the windows are kept in seconds (mlc.h). */
#define MODE_ALGO_IMU_MHZ 15000

const struct mode_cfg *mode_get(enum pod_mode m);

/* A mode the user may choose with the Mode characteristic: 0 to 3, or a research mode. */
bool mode_user_selectable(enum pod_mode m);
bool mode_is_research(enum pod_mode m);

/* Research modes 10, 11 and 12: the accelerometer FIFO capture (src/vibcap.h). */
bool mode_is_vibration(enum pod_mode m);

/* Samples averaged on the module per FIFO output (1 unless SMP_AVE is used). */
uint8_t mode_avg(const struct mode_cfg *m);

/* The module's own sample rate (PPG_SR): hz x avg. */
uint16_t mode_sample_hz(const struct mode_cfg *m);

/* PPG samples averaged into one for the 25 Hz filters: hz / 25 when that is whole, else 1. */
uint8_t mode_algo_decim(const struct mode_cfg *m);

/* The rate at which three-axis motion samples arrive: the accelerometer's, or aux_mhz. */
uint32_t mode_motion_mhz(const struct mode_cfg *m);

/* Current the gyroscope adds when a phone asks for it in this mode, uA; 0 where the mode's own
 * budget has it, or the motion sensor is off or captures vibration alone. */
uint16_t mode_gyro_ua(const struct mode_cfg *m);

/* Motion samples per step-rhythm sample: about mode_motion_mhz / 15 Hz, 1 to 255. */
uint8_t mode_imu_decim(const struct mode_cfg *m);

/* FIFO tag of a LED's slot in the stream (slot index + 1, MAXM86161 Table 3); 0 if absent. */
uint8_t mode_stream_tag(const struct mode_cfg *m, uint8_t led);

/* The lower-power mode used at night or on a low battery (research modes included). */
enum pod_mode mode_sleep_of(enum pod_mode m);
enum pod_mode mode_lite_of(enum pod_mode m);

/*
 * Copy m with green swapped for IR at the same current, for a cell below the green
 * headroom limit (headroom.h). If the mode already has IR, green is dropped. Returns the slots.
 */
uint8_t mode_green_to_ir(const struct mode_cfg *m, struct mode_cfg *out);

/* Whether a duty-cycled mode's optics run at second `t` of uptime. */
bool mode_optics_on(const struct mode_cfg *m, uint32_t t);

#ifdef __cplusplus
}
#endif

#endif /* ATRIUM_MODES_H_ */
