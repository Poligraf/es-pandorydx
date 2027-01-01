// SPDX-License-Identifier: GPL-2.0
/* padhold: lets a USB pad hold down the cabinet's own buttons. The driver of the cabinet's buttons (gpio-keys) looks at the real contacts every 10 ms and
 * reports a button as released when its contact is open, also when padkeys has just pressed it: a held button became a tap of 6 ms. This module sits between
 * that driver and the programs: while padkeys holds a button, the driver's "released" is dropped. In memory only, nothing of the console is changed.
 *   echo "<key code> <1|0>" > /sys/module/padhold/parameters/key      presses or releases          (root only)
 *   echo "0 0" > ...                                                  releases all                  Unloading the module releases all, too. */
#include <linux/module.h>
#include <linux/moduleparam.h>
#include <linux/input.h>
#include <linux/slab.h>

static unsigned long held[BITS_TO_LONGS(KEY_CNT)];
static struct input_handle *cabinet;
static DEFINE_MUTEX(lock);

/* called with the device's event lock held */
static bool keep(struct input_handle *handle, unsigned int type, unsigned int code, int value)
{
	if (type != EV_KEY || value || code >= KEY_CNT || !test_bit(code, held))
		return false;
	__set_bit(code, handle->dev->key);	/* the input core has noted it as released: it is still down */
	return true;
}

static void press(unsigned int code, int down)
{
	if (down)
		set_bit(code, held);
	else
		clear_bit(code, held);
	input_inject_event(cabinet, EV_KEY, code, down);
	input_inject_event(cabinet, EV_SYN, SYN_REPORT, 0);
}

static void release_all(void)
{
	unsigned int code;

	for_each_set_bit(code, held, KEY_CNT)
		press(code, 0);
}

static int set_key(const char *val, const struct kernel_param *kp)
{
	unsigned int code, down;
	int err = 0;

	if (sscanf(val, "%u %u", &code, &down) != 2 || code >= KEY_CNT || down > 1)
		return -EINVAL;
	mutex_lock(&lock);
	if (!cabinet)
		err = -ENODEV;
	else if (!code)
		release_all();
	else if (!test_bit(code, cabinet->dev->keybit))
		err = -EINVAL;
	else
		press(code, down);
	mutex_unlock(&lock);
	return err;
}
static const struct kernel_param_ops key_ops = { .set = set_key };
module_param_cb(key, &key_ops, NULL, 0200);
MODULE_PARM_DESC(key, "<key code> <1 = press, 0 = release>");

static int connect(struct input_handler *handler, struct input_dev *dev, const struct input_device_id *id)
{
	struct input_handle *h;
	int err;

	if (cabinet || !dev->name || strcmp(dev->name, "gpio-keys"))
		return -ENODEV;
	h = kzalloc(sizeof(*h), GFP_KERNEL);
	if (!h)
		return -ENOMEM;
	h->dev = dev;
	h->handler = handler;
	h->name = "padhold";
	err = input_register_handle(h);
	if (err)
		goto free;
	err = input_open_device(h);
	if (err)
		goto unregister;
	cabinet = h;
	return 0;
unregister:
	input_unregister_handle(h);
free:
	kfree(h);
	return err;
}

static void disconnect(struct input_handle *h)
{
	release_all();
	cabinet = NULL;
	input_close_device(h);
	input_unregister_handle(h);
	kfree(h);
}

static const struct input_device_id ids[] = {
	{ .flags = INPUT_DEVICE_ID_MATCH_EVBIT, .evbit = { BIT_MASK(EV_KEY) } },
	{ }
};
static struct input_handler handler = { .filter = keep, .connect = connect, .disconnect = disconnect, .name = "padhold", .id_table = ids };

static int __init padhold_init(void)
{
	int err = input_register_handler(&handler);

	if (!err && !cabinet) {		/* no cabinet buttons: nothing to do here */
		input_unregister_handler(&handler);
		err = -ENODEV;
	}
	return err;
}
static void __exit padhold_exit(void)
{
	mutex_lock(&lock);		/* nobody presses a key while the device goes */
	input_unregister_handler(&handler);
	mutex_unlock(&lock);
}
module_init(padhold_init);
module_exit(padhold_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("USB pads can hold the cabinet's buttons");
