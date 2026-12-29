// vkey: press keys in Hyprland as the Nakaniwa window does, to test shortcuts without the window.
//
// The window's keys reach Hyprland through naka-stream's virtual keyboard (Linux key codes, keymap
// = Windows' layout, see $XDG_RUNTIME_DIR/naka-keyboard); vkey makes its own with xkb "fr" (set
// NAKA_VKEY_LAYOUT / NAKA_VKEY_VARIANT for another), so Hyprland's binds see the same presses. wtype does not do for this: its keys do not reach the binds (docs/DEVELOPING.md).
//
// Build, inside the instance, after box/linux/build.sh (it makes the protocol files):
//   C=~/.cache/naka-stream
//   gcc -O1 -I$C -o /tmp/vkey box/linux/vkey.c $C/virtual-keyboard-unstable-v1-protocol.c -lwayland-client -lxkbcommon
// Use (WAYLAND_DISPLAY of Nakaniwa's Hyprland): Linux key code:1 pressed, :0 released, wMS waits.
//   /tmp/vkey 56:1 15:1 15:0 w1500 56:0     # Alt held, Tab, 1.5 s, Alt let go (Alt+Tab)
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <time.h>
#include <unistd.h>
#include <wayland-client.h>
#include <xkbcommon/xkbcommon.h>
#include "virtual-keyboard-unstable-v1-client-protocol.h"

static struct wl_seat *seat;
static struct zwp_virtual_keyboard_manager_v1 *vkm;

static void global(void *data, struct wl_registry *r, uint32_t name, const char *iface, uint32_t v) {
    (void)data; (void)v;
    if (!strcmp(iface, wl_seat_interface.name)) seat = wl_registry_bind(r, name, &wl_seat_interface, 1);
    else if (!strcmp(iface, zwp_virtual_keyboard_manager_v1_interface.name))
        vkm = wl_registry_bind(r, name, &zwp_virtual_keyboard_manager_v1_interface, 1);
}
static void global_remove(void *data, struct wl_registry *r, uint32_t name) { (void)data; (void)r; (void)name; }
static const struct wl_registry_listener listener = { global, global_remove };

static uint32_t now_ms(void) {
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return (uint32_t)(t.tv_sec * 1000 + t.tv_nsec / 1000000);
}

int main(int argc, char **argv) {
    struct wl_display *d = wl_display_connect(NULL);
    if (!d) { fprintf(stderr, "vkey: cannot connect to Wayland (WAYLAND_DISPLAY)\n"); return 1; }
    struct wl_registry *r = wl_display_get_registry(d);
    wl_registry_add_listener(r, &listener, NULL);
    wl_display_roundtrip(d);
    if (!seat || !vkm) { fprintf(stderr, "vkey: no seat or virtual keyboard manager\n"); return 1; }

    struct xkb_context *ctx = xkb_context_new(XKB_CONTEXT_NO_FLAGS);
    const char *lay = getenv("NAKA_VKEY_LAYOUT"), *var = getenv("NAKA_VKEY_VARIANT");
    struct xkb_rule_names names = { .rules = "evdev", .model = "pc105", .layout = lay ? lay : "fr", .variant = var ? var : "" };
    struct xkb_keymap *km = xkb_keymap_new_from_names(ctx, &names, XKB_KEYMAP_COMPILE_NO_FLAGS);
    if (!km) { fprintf(stderr, "vkey: xkb keymap\n"); return 1; }
    struct xkb_state *st = xkb_state_new(km);
    char *text = xkb_keymap_get_as_string(km, XKB_KEYMAP_FORMAT_TEXT_V1);
    size_t len = strlen(text) + 1;
    int fd = memfd_create("vkey-keymap", MFD_CLOEXEC);
    if (fd < 0 || write(fd, text, len) != (ssize_t)len) { fprintf(stderr, "vkey: keymap\n"); return 1; }
    struct zwp_virtual_keyboard_v1 *kbd = zwp_virtual_keyboard_manager_v1_create_virtual_keyboard(vkm, seat);
    zwp_virtual_keyboard_v1_keymap(kbd, WL_KEYBOARD_KEYMAP_FORMAT_XKB_V1, fd, (uint32_t)len);
    wl_display_roundtrip(d);

    for (int i = 1; i < argc; i++) {
        if (argv[i][0] == 'w') { wl_display_flush(d); usleep((useconds_t)atoi(argv[i] + 1) * 1000); continue; }
        int code, down;
        if (sscanf(argv[i], "%d:%d", &code, &down) != 2) { fprintf(stderr, "vkey: %s?\n", argv[i]); return 2; }
        zwp_virtual_keyboard_v1_key(kbd, now_ms(), (uint32_t)code,
                                    down ? WL_KEYBOARD_KEY_STATE_PRESSED : WL_KEYBOARD_KEY_STATE_RELEASED);
        if (xkb_state_update_key(st, (xkb_keycode_t)code + 8, down ? XKB_KEY_DOWN : XKB_KEY_UP))
            zwp_virtual_keyboard_v1_modifiers(kbd, xkb_state_serialize_mods(st, XKB_STATE_MODS_DEPRESSED),
                                              xkb_state_serialize_mods(st, XKB_STATE_MODS_LATCHED),
                                              xkb_state_serialize_mods(st, XKB_STATE_MODS_LOCKED),
                                              xkb_state_serialize_layout(st, XKB_STATE_LAYOUT_EFFECTIVE));
        wl_display_roundtrip(d);
        usleep(30000);
    }
    wl_display_roundtrip(d);
    return 0;
}
