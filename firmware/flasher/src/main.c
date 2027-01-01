/* Copyright (c) 2027 Het Bhavsar. SPDX-License-Identifier: Apache-2.0
 *
 * Turns Nordic's nRF52840 Dongle (PCA10059) into an SWD probe (CMSIS-DAP) whose pins run at 1.8 V.
 * P0.17 = SWDIO, P0.20 = SWCLK. Both stay disconnected unless VDD is measured at 1.8 V. */
#include <zephyr/kernel.h>
#include <zephyr/dap/dap_link.h>
#include <zephyr/device.h>
#include <zephyr/drivers/adc.h>
#include <zephyr/drivers/gpio.h>
#include <zephyr/sys/reboot.h>
#include <zephyr/usb/usbd.h>
#include <nrfx_nvmc.h>
#include "volts.h"

DAP_LINK_CONTEXT_DEFINE(dap, DEVICE_DT_GET_ONE(zephyr_swdp_gpio));

USBD_DEVICE_DEFINE(usb, DEVICE_DT_GET(DT_NODELABEL(zephyr_udc0)), 0x2fe3, 0x0204);
USBD_DESC_LANG_DEFINE(lang);
USBD_DESC_MANUFACTURER_DEFINE(maker, "Het Bhavsar");
USBD_DESC_PRODUCT_DEFINE(name_ok, "1.8V SWD probe CMSIS-DAP");
USBD_DESC_PRODUCT_DEFINE(name_bad, "SWD probe BLOCKED, pins not 1.8V");
USBD_DESC_CONFIG_DEFINE(cfg_name, "Probe");
USBD_CONFIGURATION_DEFINE(cfg, 0, 100, &cfg_name);

static const struct adc_dt_spec vdd = ADC_DT_SPEC_GET(DT_PATH(zephyr_user));
/* Only boards with a separate 3.3 V supply have this pin. */
static const struct gpio_dt_spec vcc_en = GPIO_DT_SPEC_GET_OR(DT_PATH(zephyr_user), vcc_en_gpios, {0});
static const struct gpio_dt_spec led = GPIO_DT_SPEC_GET(DT_ALIAS(led0), gpios);

/* VDD in mV, or -1. Any failure counts as "not 1.8 V". */
static int vdd_mv(void)
{
	int16_t raw = 0;
	int32_t mv;
	struct adc_sequence seq = {.buffer = &raw, .buffer_size = sizeof(raw)};

	if (adc_sequence_init_dt(&vdd, &seq) || adc_read_dt(&vdd, &seq)) {
		return -1;
	}
	mv = raw;
	return adc_raw_to_millivolts_dt(&vdd, &mv) ? -1 : mv;
}

static int usb_start(bool ok)
{
	static const char *const no_dap[] = {"dap_func_0", NULL};
	int r = usbd_add_descriptor(&usb, &lang);

	r = r ? r : usbd_add_descriptor(&usb, &maker);
	r = r ? r : usbd_add_descriptor(&usb, ok ? &name_ok : &name_bad);
	r = r ? r : usbd_add_configuration(&usb, USBD_SPEED_FS, &cfg);
	r = r ? r : usbd_register_all_classes(&usb, USBD_SPEED_FS, 1, ok ? NULL : no_dap);
	r = r ? r : usbd_device_set_code_triple(&usb, USBD_SPEED_FS, USB_BCC_MISCELLANEOUS, 2, 1);
	r = r ? r : usbd_init(&usb);
	return r ? r : usbd_enable(&usb);
}

int main(void)
{
	bool hv = NRF_POWER->MAINREGSTATUS == POWER_MAINREGSTATUS_MAINREGSTATUS_High;
	int mv, r = 0;
	bool ok;

	/* Switch the board's separate 3.3 V supply (VCC pin) off: nothing at 3.3 V near a pod. */
	if (vcc_en.port) {
		gpio_pin_configure_dt(&vcc_en, GPIO_OUTPUT_LOW);
	}
	gpio_pin_configure_dt(&led, GPIO_OUTPUT_INACTIVE);
	mv = adc_is_ready_dt(&vdd) && !adc_channel_setup_dt(&vdd) ? vdd_mv() : -1;

	if (decide(hv, NRF_UICR->REGOUT0, mv) == SET_1V8) {
		nrfx_nvmc_word_write((uint32_t)&NRF_UICR->REGOUT0, regout0_1v8(NRF_UICR->REGOUT0));
		while (!nrfx_nvmc_write_done_check()) {
		}
		if ((NRF_UICR->REGOUT0 & VOUT_MASK) == 0) {
			sys_reboot(SYS_REBOOT_COLD);    /* the new voltage starts at a reset */
		}
		ok = false;                             /* could not be written: never loop */
	} else {
		ok = decide(hv, NRF_UICR->REGOUT0, mv) == RUN;
	}

	if (ok) {
		r = dap_link_init(&dap);
		r = r ? r : dap_link_backend_usb_init(&dap);
		ok = r == 0;
	}
	r = usb_start(ok);

	while (1) {
		mv = vdd_mv();
		printk("VDD %d mV, high-voltage mode %d, REGOUT0 %08x, usb %d: %s\n", mv, hv,
		       NRF_UICR->REGOUT0, r, ok ? "READY at 1.8 V" : "BLOCKED");
		if (ok && decide(hv, NRF_UICR->REGOUT0, mv) != RUN) {
			sys_reboot(SYS_REBOOT_COLD);    /* releases the pins at once */
		}
		gpio_pin_toggle_dt(&led);
		k_msleep(ok ? 1000 : 150);
	}
}
