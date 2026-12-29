/*
 * Copyright (c) 2026 Het Bhavsar
 * SPDX-License-Identifier: Apache-2.0
 */
#include "watchdog.h"

#include <zephyr/device.h>
#include <zephyr/drivers/watchdog.h>
#include <zephyr/fatal.h>
#include <zephyr/kernel.h>
#include <zephyr/logging/log.h>
#include <zephyr/logging/log_ctrl.h>
#include <zephyr/sys/atomic.h>
#include <zephyr/sys/reboot.h>

LOG_MODULE_REGISTER(watchdog, CONFIG_ATRIUM_LOG_LEVEL);

static const struct device *const wdt = DEVICE_DT_GET(DT_ALIAS(watchdog0));
static int channel = -1;
static atomic_t queue_ran = ATOMIC_INIT(1);

static void queue_fn(struct k_work *w)
{
	ARG_UNUSED(w);
	atomic_set(&queue_ran, 1);
}
static K_WORK_DEFINE(queue_work, queue_fn);

int watchdog_init(void)
{
	const struct wdt_timeout_cfg cfg = {
		.window = {.min = 0, .max = WATCHDOG_MS},
		.flags = WDT_FLAG_RESET_SOC,
	};

	if (!device_is_ready(wdt)) {
		return -ENODEV;
	}
	int ch = wdt_install_timeout(wdt, &cfg);

	if (ch < 0) {
		return ch;
	}
	/* it runs while the CPU sleeps, and stops only while a debugger holds the CPU. After a
	 * soft reset it is still running with these same settings; MCUboot feeds it meanwhile
	 * (CONFIG_BOOT_WATCHDOG_FEED). System OFF stops it. */
	int ret = wdt_setup(wdt, WDT_OPT_PAUSE_HALTED_BY_DBG);

	if (ret) {
		return ret;
	}
	channel = ch;
	return wdt_feed(wdt, channel);
}

void watchdog_tick(void)
{
	if (channel < 0 || !atomic_cas(&queue_ran, 1, 0)) {
		return;
	}
	(void)wdt_feed(wdt, channel);
	(void)k_work_submit(&queue_work);
}

/* Zephyr's default stops the CPU for good with interrupts masked: the LED current stays on, and
 * the case's soft reset (charger.c) no longer gets through. Restart instead. A new image that
 * crashes before it is confirmed goes back to the previous one (MCUboot). */
void k_sys_fatal_error_handler(unsigned int reason, const struct arch_esf *esf)
{
	ARG_UNUSED(esf);
	LOG_PANIC();
	LOG_ERR("fatal error %u: restart", reason);
	sys_reboot(SYS_REBOOT_COLD);
	CODE_UNREACHABLE;
}
