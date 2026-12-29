// The pointer and the keyboard of the demo, inside Nakaniwa (built by linux.sh; wlr virtual pointer, virtual keyboard):
//   m X Y W H  move, in a W x H space | g X0 Y0 X1 Y1  glide (1776 x 1068) | c  click | s N  wheel | w MS  wait
//   t "text"  type, with the layout KL and GAP ms a key
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <time.h>
#include <unistd.h>
#include <linux/input-event-codes.h>
#include <wayland-client.h>
#include <xkbcommon/xkbcommon.h>
#include "virtual-keyboard-unstable-v1-client-protocol.h"
#include "wlr-virtual-pointer-unstable-v1-client-protocol.h"
static struct wl_seat *seat; static struct zwp_virtual_keyboard_manager_v1 *vkm; static struct zwlr_virtual_pointer_manager_v1 *vpm;
static void gl(void *d, struct wl_registry *r, uint32_t n, const char *i, uint32_t v) {
  if (!strcmp(i, "wl_seat")) seat = wl_registry_bind(r, n, &wl_seat_interface, 1);
  else if (!strcmp(i, "zwp_virtual_keyboard_manager_v1")) vkm = wl_registry_bind(r, n, &zwp_virtual_keyboard_manager_v1_interface, 1);
  else if (!strcmp(i, "zwlr_virtual_pointer_manager_v1")) vpm = wl_registry_bind(r, n, &zwlr_virtual_pointer_manager_v1_interface, 1); }
static void gr(void *d, struct wl_registry *r, uint32_t n) {}
static const struct wl_registry_listener L = { gl, gr };
static uint32_t ms(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec * 1000 + t.tv_nsec / 1000000; }
int main(int c, char **v) {
  struct wl_display *d = wl_display_connect(NULL); struct wl_registry *r = wl_display_get_registry(d);
  wl_registry_add_listener(r, &L, NULL); wl_display_roundtrip(d);
  struct zwlr_virtual_pointer_v1 *p = zwlr_virtual_pointer_manager_v1_create_virtual_pointer(vpm, seat);
  struct zwp_virtual_keyboard_v1 *k = zwp_virtual_keyboard_manager_v1_create_virtual_keyboard(vkm, seat);
  struct xkb_context *x = xkb_context_new(0); struct xkb_rule_names nm = { .rules = "evdev", .model = "pc105", .layout = getenv("KL") ? getenv("KL") : "us" };
  struct xkb_keymap *m = xkb_keymap_new_from_names(x, &nm, 0); char *s = xkb_keymap_get_as_string(m, XKB_KEYMAP_FORMAT_TEXT_V1);
  int f = memfd_create("k", 0); write(f, s, strlen(s) + 1); zwp_virtual_keyboard_v1_keymap(k, 1, f, strlen(s) + 1); wl_display_roundtrip(d);
  for (int i = 1; i < c; i++) {
    if (!strcmp(v[i], "m")) { zwlr_virtual_pointer_v1_motion_absolute(p, ms(), atoi(v[i+1]), atoi(v[i+2]), atoi(v[i+3]), atoi(v[i+4])); zwlr_virtual_pointer_v1_frame(p); i += 4; }
    else if (!strcmp(v[i], "c")) for (int q = 1; q >= 0; q--) { zwlr_virtual_pointer_v1_button(p, ms(), BTN_LEFT, q); zwlr_virtual_pointer_v1_frame(p); wl_display_roundtrip(d); usleep(60000); }
    else if (!strcmp(v[i], "s")) { int q = atoi(v[++i]); for (int z = 0; z < abs(q); z++) { zwlr_virtual_pointer_v1_axis_source(p, 0); zwlr_virtual_pointer_v1_axis_discrete(p, ms(), 0, wl_fixed_from_int(q > 0 ? 15 : -15), q > 0 ? 1 : -1); zwlr_virtual_pointer_v1_frame(p); wl_display_roundtrip(d); usleep(60000); } }
    else if (!strcmp(v[i], "g")) { double x0 = atof(v[i+1]), y0 = atof(v[i+2]), x1 = atof(v[i+3]), y1 = atof(v[i+4]); for (int z = 0; z <= 40; z++) { double u = z / 40.0; u = u * u * (3 - 2 * u); zwlr_virtual_pointer_v1_motion_absolute(p, ms(), x0 + (x1 - x0) * u, y0 + (y1 - y0) * u, 1776, 1068); zwlr_virtual_pointer_v1_frame(p); wl_display_roundtrip(d); usleep(15000); } i += 4; }
    else if (!strcmp(v[i], "w")) { wl_display_roundtrip(d); usleep(atoi(v[++i]) * 1000); }
    else if (!strcmp(v[i], "t")) { const char *u = v[++i]; int gap = getenv("GAP") ? atoi(getenv("GAP")) : 45;
      while (*u) { int len = (*u & 0x80) ? ((*u & 0xE0) == 0xC0 ? 2 : 3) : 1; char ch[4] = {0}; memcpy(ch, u, len); u += len;
        xkb_keysym_t want = xkb_utf32_to_keysym(len == 1 ? ch[0] : len == 2 ? ((ch[0] & 0x1F) << 6 | (ch[1] & 0x3F)) : ((ch[0] & 0xF) << 12 | (ch[1] & 0x3F) << 6 | (ch[2] & 0x3F)));
        for (int code = 9, ok = 0; code < 120 && !ok; code++) for (int lv = 0; lv < 2 && !ok; lv++) { const xkb_keysym_t *o; int n = xkb_keymap_key_get_syms_by_level(m, code, 0, lv, &o);
          if (n == 1 && o[0] == want) { ok = 1; if (lv) zwp_virtual_keyboard_v1_modifiers(k, 1, 0, 0, 0);
            zwp_virtual_keyboard_v1_key(k, ms(), code - 8, 1); wl_display_roundtrip(d); usleep(gap * 400); zwp_virtual_keyboard_v1_key(k, ms(), code - 8, 0);
            if (lv) zwp_virtual_keyboard_v1_modifiers(k, 0, 0, 0, 0); wl_display_roundtrip(d); usleep(gap * 600); } } } }
    wl_display_roundtrip(d); usleep(20000); }
  return 0; }
