// naka-stream: the Linux half of the Nakaniwa WSL viewer prototype.
//
// Streams one Hyprland output to the Windows viewer (NakaniwaView.exe) over vsock, and feeds the
// viewer's keyboard and mouse back into Hyprland.
//
//   capture   wlr-screencopy (v3) into wl_shm buffers, with the cursor drawn in; a new capture is
//             asked for once per refresh period of the viewer's screen, and the compositor answers
//             when something changed (copy_with_damage)
//   damage    the compositor's damage box, narrowed by comparing with the last frame sent
//   transport the changed box, cut into horizontal stripes, LZ4-compressed by one thread per stripe,
//             each stripe on its own vsock connection (one vsock stream tops out around 300 MB/s)
//   input     zwp_virtual_keyboard_v1 with an xkb keymap and zwlr_virtual_pointer_v1 (absolute
//             motion). The viewer sends key positions, not characters: the layout is applied here.
//             It is the one Windows uses (IN_LAYOUT, at start and when it changes), unless the
//             Settings app chose one (kb_layout in settings.env, read again on SIGUSR1). Hyprland's
//             own kb_layout does not apply to a virtual keyboard: this keymap is the only one.
//
// The viewer listens (a Hyper-V socket on the WSL VM); this program connects to the host, CID 2.
// Wire format: see the structs below; NakaniwaView.cs has the same ones. Little-endian everywhere.
//
// Usage: naka-stream [--port N] [--output NAME] [--layout fr] [--variant ""]
//   --layout/--variant: the layout until the viewer tells Windows' (an older viewer never does)
// Environment: WAYLAND_DISPLAY and HYPRLAND_INSTANCE_SIGNATURE of the Hyprland to stream
// (session.sh sets them). Statistics go to stderr once per second.

#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <linux/input-event-codes.h>
#include <linux/vm_sockets.h>
#include <poll.h>
#include <pthread.h>
#include <semaphore.h>
#include <signal.h>
#include <stdatomic.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/eventfd.h>
#include <sys/mman.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/timerfd.h>
#include <time.h>
#include <unistd.h>

#include <gbm.h>
#include <lz4.h>
#include <wayland-client.h>
#include <xkbcommon/xkbcommon.h>

#include "linux-dmabuf-unstable-v1-client-protocol.h"
#include "virtual-keyboard-unstable-v1-client-protocol.h"
#include "wlr-screencopy-unstable-v1-client-protocol.h"
#include "wlr-virtual-pointer-unstable-v1-client-protocol.h"

#define MAX_STREAMS 8

// ---- wire format -------------------------------------------------------------------------------

#define MAGIC_CTRL 0x3143564Cu   // "LVC1": first 8 bytes on the control connection
#define MAGIC_DATA 0x3144564Cu   // "LVD1": first 8 bytes on a data connection (+ its index)
#define MAGIC_VIEW 0x3157564Cu   // "LVW1": the viewer's hello
#define MAGIC_FRAME 0x3146564Cu  // "LVF1": a stripe header
#define MAGIC_NOTE 0x314E564Cu   // "LVN1": here -> viewer on the control connection, + length + text
#define MAGIC_CLIP 0x3150564Cu   // "LVP1": here -> viewer, + length + the clipboard's text in base64

struct viewer_hello {  // viewer -> here, once, on the control connection
    uint32_t magic, width, height, refresh_mhz, streams, flags;  // flags: low 16 bits = Windows DPI
};

enum { IN_KEY = 1, IN_MOTION = 2, IN_BUTTON = 3, IN_WHEEL = 4, IN_RESIZE = 5, IN_RUN = 6,
       IN_RELEASE_ALL = 7, IN_PAUSE = 8, IN_LOCKS = 9, IN_CLIP = 10, IN_LAYOUT = 11 };
// IN_LAYOUT: a..d hold 16 bytes of text, NUL-padded: Windows' layout as xkb "layout\tvariant"
// (NakaniwaView maps the Windows layout id; layouts in several groups, "us,ru", type in the last one).
// IN_CLIP: a = length of the Windows clipboard's text (UTF-8) that follows; 0: no text.
// IN_RESIZE: a = width, b = height, c = refresh (mHz), d = Windows DPI (0: unchanged).
// IN_LOCKS: a = Caps Lock on, b = Num Lock on (Windows' state, which the lock keys keep).

struct input_msg {  // viewer -> here, on the control connection; IN_RUN is followed by a bytes
    uint32_t type;
    int32_t a, b, c, d;
};

struct stripe_header {  // here -> viewer, on data connection k, before each stripe
    uint32_t magic;
    uint32_t frame;      // frame number; stripes of one frame go to connections 0..parts-1
    uint32_t parts;      // how many stripes this frame has
    uint32_t fw, fh;     // full output size
    uint32_t x, y, w, h; // this stripe, in output pixels
    uint32_t raw_len;    // w*h*4
    uint32_t comp_len;   // 0: raw BGRA follows; otherwise that many bytes of LZ4 block
    uint32_t pad;
    uint64_t capture_ns; // CLOCK_MONOTONIC (Linux side) when the frame was ready
};

// ---- small helpers -----------------------------------------------------------------------------

static uint64_t now_ns(void) {
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return (uint64_t)t.tv_sec * 1000000000ull + (uint64_t)t.tv_nsec;
}

static uint32_t now_ms(void) { return (uint32_t)(now_ns() / 1000000ull); }

static void die(const char *m) {
    fprintf(stderr, "naka-stream: %s (%s)\n", m, strerror(errno));
    exit(1);
}

static int send_all(int fd, const void *p, size_t n) {
    const char *c = p;
    while (n) {
        ssize_t r = send(fd, c, n, MSG_NOSIGNAL);
        if (r < 0) {
            if (errno == EINTR) continue;
            return -1;
        }
        c += r;
        n -= (size_t)r;
    }
    return 0;
}

static int recv_all(int fd, void *p, size_t n) {
    char *c = p;
    while (n) {
        ssize_t r = recv(fd, c, n, 0);
        if (r <= 0) {
            if (r < 0 && errno == EINTR) continue;
            return -1;
        }
        c += r;
        n -= (size_t)r;
    }
    return 0;
}

static int vsock_connect(unsigned port) {
    for (int tries = 0; tries < 100; tries++) {
        int fd = socket(AF_VSOCK, SOCK_STREAM | SOCK_CLOEXEC, 0);
        if (fd < 0) die("socket(AF_VSOCK)");
        struct sockaddr_vm a = {.svm_family = AF_VSOCK, .svm_cid = VMADDR_CID_HOST, .svm_port = port};
        if (connect(fd, (struct sockaddr *)&a, sizeof a) == 0) return fd;
        close(fd);
        usleep(100000);
    }
    die("cannot reach the viewer on vsock (is NakaniwaView.exe listening?)");
    return -1;
}

// ---- state -------------------------------------------------------------------------------------

struct shmbuf {
    struct wl_buffer *buf;
    void *data;                    // CPU view: the shm mapping, or the GBM mapping while mapped
    size_t size;
    int w, h, stride;
    uint32_t format;
    struct gbm_bo *bo;             // dmabuf buffers (GPU memory, read back by gbm_bo_map)
    void *map_data;
    void *shm_data;
};

static struct {
    // Wayland
    struct wl_display *dpy;
    struct wl_registry *reg;
    struct wl_shm *shm;
    struct wl_seat *seat;
    struct wl_output *output;
    char output_name[64];
    const char *want_output;
    struct zwlr_screencopy_manager_v1 *scm;
    uint32_t scm_version;
    struct zwp_linux_dmabuf_v1 *dmabuf;
    struct gbm_device *gbm;
    int use_dmabuf, offer_dmabuf;  // dmabuf wanted / offered for the capture in flight
    uint32_t dmabuf_format;
    struct zwp_virtual_keyboard_manager_v1 *vkm;
    struct zwlr_virtual_pointer_manager_v1 *vpm;
    uint32_t vpm_version;
    struct zwp_virtual_keyboard_v1 *kbd;
    struct zwlr_virtual_pointer_v1 *ptr;
    struct xkb_context *xkb;
    struct xkb_keymap *keymap;
    struct xkb_state *xstate;
    char kb_win[2][64];            // Windows' layout and variant (IN_LAYOUT), "" until told
    char kb_cli[2][64];            // --layout / --variant
    char kb_now[2][64];            // the keymap in use
    int caps, num;                 // Windows' lock keys (IN_LOCKS)
    uint8_t keys_down[256];
    int buttons_down[8];

    // capture
    struct shmbuf bufs[3];         // one captured into, one waiting, one being sent
    int cur;                       // buffer of the capture in flight
    struct zwlr_screencopy_frame_v1 *frame;
    int frame_w, frame_h, frame_stride;
    uint32_t frame_format;
    int damage_x0, damage_y0, damage_x1, damage_y1;
    int y_invert;
    uint64_t requested_ns, last_request_ns;
    int pending_buf;               // a captured frame not handed to the senders yet (-1: none)
    int pending_yinv;
    uint64_t pending_ns;
    int pending_box[4];
    uint8_t *prev;                 // last frame sent, w*h*4
    int prev_w, prev_h;
    uint64_t period_ns;
    int sending_buf;               // buffer the senders read (-1: none)

    // network
    unsigned port;
    int ctrl;
    int nstreams;
    int data[MAX_STREAMS];

    // senders
    pthread_t th[MAX_STREAMS];
    sem_t go[MAX_STREAMS];
    atomic_int busy;
    int donefd;
    struct {
        const struct shmbuf *src;
        int fw, fh, x, y, w, h, parts, yinv;
        uint32_t frame, format;
        uint64_t capture_ns;
        uint8_t *raw, *comp;
        size_t raw_cap, comp_cap;
    } job[MAX_STREAMS];
    uint32_t frame_no;

    // statistics (per second)
    uint64_t stat_t0;
    unsigned st_frames, st_idle;
    uint64_t st_raw, st_sent, st_cap_ns, st_diff_ns, st_map_ns;
    uint64_t st_comp_ns, st_send_ns, st_stripes;  // senders, per stripe: copy + LZ4, then send
    uint64_t key_ns, st_key_ns;    // key pressed -> first changed frame ready (Linux side only)
    uint64_t active_ns;            // last input or changed frame
    int frame_waits;               // the capture in flight waits for damage
    int paused;                    // no captures (IN_PAUSE)
    unsigned st_keys;

    // Nakaniwa (--lua): the monitor is set in Lua and kept for config reloads; notices from
    // naka-bridge (title bar colors, full screen) come through a FIFO and go to the window
    int lua;
    const char *scale;             // --scale: a number, or "auto" (the window's Windows DPI / 96)
    uint32_t dpi;                  // the window's DPI, from the viewer (0: not sent)
    uint32_t render_mhz;           // --render-hz: Hyprland's refresh rate, if not the viewer's
    int notefd;
    int clipfd;                    // wl-paste --watch: each new Linux clipboard text, base64, one line
    char *clip;
    size_t clip_len, clip_cap;
    char note[1024];
    size_t note_len;
} S = {.scale = "1", .notefd = -1, .clipfd = -1, .pending_buf = -1, .sending_buf = -1, .use_dmabuf = 1, .ctrl = -1, .port = 50600, .want_output = "NAKA-1"};

// Capture mode: 0 = hybrid (plain copies while active, wait for damage when idle: --hybrid), 1 =
// always plain copies (--poll), 2 = always wait for damage (default, --damage).
// Damage is the default since Hyprland 0.57: there a plain copy damages the whole monitor, so each
// one costs a full repaint (blur included) on the GPU that the applications share. Measured on the
// Nakaniwa desktop (docs/wsl-gpu/smoothness.md): key -> screen in Ghostty 44 -> 34 ms, glmark2 110 ->
// 117 images/s with stutters 10 % -> 2 %. The hybrid mode was the prototype's (Hyprland 0.53).
static int capture_mode = 2;
#define ACTIVE_NS 500000000ull  // "active": input or a changed frame in the last 500 ms

// ---- Wayland: registry, output, shm ------------------------------------------------------------

static void out_geometry(void *d, struct wl_output *o, int32_t x, int32_t y, int32_t pw, int32_t ph,
                         int32_t sp, const char *mk, const char *md, int32_t tr) {}
static void out_mode(void *d, struct wl_output *o, uint32_t f, int32_t w, int32_t h, int32_t r) {}
static void out_done(void *d, struct wl_output *o) {}
static void out_scale(void *d, struct wl_output *o, int32_t f) {}
static void out_name(void *d, struct wl_output *o, const char *name) {
    // The wanted output; failing that, the first one that is not Hyprland's FALLBACK.
    static int exact;
    if (exact) return;
    if (!strcmp(name, S.want_output)) exact = 1;
    else if (S.output || !strcmp(name, "FALLBACK")) return;
    S.output = o;
    snprintf(S.output_name, sizeof S.output_name, "%s", name);
}
static void out_desc(void *d, struct wl_output *o, const char *desc) {}
static const struct wl_output_listener out_listener = {out_geometry, out_mode, out_done, out_scale,
                                                       out_name, out_desc};

static void reg_global(void *d, struct wl_registry *r, uint32_t name, const char *iface, uint32_t ver) {
    if (!strcmp(iface, wl_shm_interface.name))
        S.shm = wl_registry_bind(r, name, &wl_shm_interface, 1);
    else if (!strcmp(iface, wl_seat_interface.name) && !S.seat)
        S.seat = wl_registry_bind(r, name, &wl_seat_interface, 1);
    else if (!strcmp(iface, wl_output_interface.name) && ver >= 4) {
        struct wl_output *o = wl_registry_bind(r, name, &wl_output_interface, 4);
        wl_output_add_listener(o, &out_listener, NULL);
    } else if (!strcmp(iface, zwlr_screencopy_manager_v1_interface.name)) {
        S.scm_version = ver < 3 ? ver : 3;
        S.scm = wl_registry_bind(r, name, &zwlr_screencopy_manager_v1_interface, S.scm_version);
    } else if (!strcmp(iface, zwp_linux_dmabuf_v1_interface.name) && ver >= 2)
        S.dmabuf = wl_registry_bind(r, name, &zwp_linux_dmabuf_v1_interface, 2);
    else if (!strcmp(iface, zwp_virtual_keyboard_manager_v1_interface.name))
        S.vkm = wl_registry_bind(r, name, &zwp_virtual_keyboard_manager_v1_interface, 1);
    else if (!strcmp(iface, zwlr_virtual_pointer_manager_v1_interface.name)) {
        S.vpm_version = ver < 2 ? ver : 2;
        S.vpm = wl_registry_bind(r, name, &zwlr_virtual_pointer_manager_v1_interface, S.vpm_version);
    }
}
static void reg_remove(void *d, struct wl_registry *r, uint32_t name) {}
static const struct wl_registry_listener reg_listener = {reg_global, reg_remove};

static void buf_free(struct shmbuf *b) {
    if (!b->buf) return;
    wl_buffer_destroy(b->buf);
    if (b->bo) gbm_bo_destroy(b->bo);
    else munmap(b->shm_data, b->size);
    b->buf = NULL;
    b->bo = NULL;
}

// A GPU buffer Hyprland copies into on the GPU (Mesa d3d12: implicit modifier, RENDERING only).
static int dmabuf_alloc(struct shmbuf *b, int w, int h, uint32_t format) {
    if (b->buf && b->bo && b->w == w && b->h == h && b->format == format) return 0;
    buf_free(b);
    b->bo = gbm_bo_create(S.gbm, (uint32_t)w, (uint32_t)h, format, GBM_BO_USE_RENDERING);
    if (!b->bo) return -1;
    int fd = gbm_bo_get_fd(b->bo);
    struct zwp_linux_buffer_params_v1 *params = zwp_linux_dmabuf_v1_create_params(S.dmabuf);
    const uint64_t mod = 0x00ffffffffffffffull;  // DRM_FORMAT_MOD_INVALID: implicit
    zwp_linux_buffer_params_v1_add(params, fd, 0, 0, gbm_bo_get_stride(b->bo), (uint32_t)(mod >> 32),
                                   (uint32_t)mod);
    b->buf = zwp_linux_buffer_params_v1_create_immed(params, w, h, format, 0);
    zwp_linux_buffer_params_v1_destroy(params);
    close(fd);
    b->w = w;
    b->h = h;
    b->format = format;
    b->data = NULL;
    return 0;
}

static void buf_map(struct shmbuf *b) {
    if (!b->bo) return;
    uint32_t stride = 0;
    uint64_t t = now_ns();
    b->map_data = NULL;
    b->data = gbm_bo_map(b->bo, 0, 0, (uint32_t)b->w, (uint32_t)b->h, GBM_BO_TRANSFER_READ, &stride, &b->map_data);
    if (!b->data || b->data == MAP_FAILED) die("gbm_bo_map");
    b->stride = (int)stride;
    S.st_map_ns += now_ns() - t;
}

static void buf_unmap(struct shmbuf *b) {
    if (!b->bo || !b->map_data) return;
    gbm_bo_unmap(b->bo, b->map_data);
    b->map_data = NULL;
    b->data = NULL;
}

static int shm_alloc(struct shmbuf *b, int w, int h, int stride, uint32_t format) {
    if (b->buf && !b->bo && b->w == w && b->h == h && b->stride == stride && b->format == format) return 0;
    buf_free(b);
    b->size = (size_t)stride * (size_t)h;
    int fd = memfd_create("naka-stream", MFD_CLOEXEC);
    if (fd < 0 || ftruncate(fd, (off_t)b->size) < 0) die("memfd");
    b->data = b->shm_data = mmap(NULL, b->size, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
    if (b->data == MAP_FAILED) die("mmap");
    struct wl_shm_pool *pool = wl_shm_create_pool(S.shm, fd, (int32_t)b->size);
    b->buf = wl_shm_pool_create_buffer(pool, 0, w, h, stride, format);
    wl_shm_pool_destroy(pool);
    close(fd);
    b->w = w;
    b->h = h;
    b->stride = stride;
    b->format = format;
    return 0;
}

// ---- input -------------------------------------------------------------------------------------

// A keymap for "layout" (several groups: "us,ru") and "variant", given to Hyprland through the
// virtual keyboard (created the first time). 0 on success.
static int keymap_load(const char *layout, const char *variant) {
    if (!S.xkb) S.xkb = xkb_context_new(XKB_CONTEXT_NO_FLAGS);
    struct xkb_rule_names names = {.rules = "evdev", .model = "pc105", .layout = layout,
                                   .variant = variant, .options = NULL};
    struct xkb_keymap *km = xkb_keymap_new_from_names(S.xkb, &names, XKB_KEYMAP_COMPILE_NO_FLAGS);
    if (!km) return -1;
    char *str = xkb_keymap_get_as_string(km, XKB_KEYMAP_FORMAT_TEXT_V1);
    size_t len = strlen(str) + 1;
    int fd = memfd_create("naka-keymap", MFD_CLOEXEC);
    if (fd < 0 || write(fd, str, len) != (ssize_t)len) die("keymap memfd");
    free(str);
    if (S.xstate) xkb_state_unref(S.xstate);
    if (S.keymap) xkb_keymap_unref(S.keymap);
    S.keymap = km;
    S.xstate = xkb_state_new(km);
    if (!S.kbd) S.kbd = zwp_virtual_keyboard_manager_v1_create_virtual_keyboard(S.vkm, S.seat);
    zwp_virtual_keyboard_v1_keymap(S.kbd, WL_KEYBOARD_KEYMAP_FORMAT_XKB_V1, fd, (uint32_t)len);
    close(fd);
    snprintf(S.kb_now[0], sizeof S.kb_now[0], "%s", layout);
    snprintf(S.kb_now[1], sizeof S.kb_now[1], "%s", variant);
    return 0;
}

static void send_mods(void) {
    zwp_virtual_keyboard_v1_modifiers(
        S.kbd, xkb_state_serialize_mods(S.xstate, XKB_STATE_MODS_DEPRESSED),
        xkb_state_serialize_mods(S.xstate, XKB_STATE_MODS_LATCHED),
        xkb_state_serialize_mods(S.xstate, XKB_STATE_MODS_LOCKED),
        xkb_state_serialize_layout(S.xstate, XKB_STATE_LAYOUT_EFFECTIVE));
}

static void key(int code, int down) {
    if (code <= 0 || code > 255) return;
    // Windows repeats a held key; drop the repeats, so clients repeat it at Hyprland's
    // repeat_rate / repeat_delay, as on a native session (a second "pressed" restarts their timer).
    if (down && S.keys_down[code]) return;
    if (!down && !S.keys_down[code]) return;
    S.keys_down[code] = (uint8_t)down;
    zwp_virtual_keyboard_v1_key(S.kbd, now_ms(), (uint32_t)code,
                                down ? WL_KEYBOARD_KEY_STATE_PRESSED : WL_KEYBOARD_KEY_STATE_RELEASED);
    if (xkb_state_update_key(S.xstate, (xkb_keycode_t)code + 8, down ? XKB_KEY_DOWN : XKB_KEY_UP))
        send_mods();
}

// Caps Lock and Num Lock follow Windows' state (the viewer lets those keys through to Windows).
static void set_locks(int caps, int num) {
    S.caps = caps, S.num = num;
    xkb_mod_index_t ci = xkb_keymap_mod_get_index(S.keymap, XKB_MOD_NAME_CAPS);
    xkb_mod_index_t ni = xkb_keymap_mod_get_index(S.keymap, XKB_MOD_NAME_NUM);
    xkb_mod_mask_t locked = xkb_state_serialize_mods(S.xstate, XKB_STATE_MODS_LOCKED);
    if (ci != XKB_MOD_INVALID) locked = caps ? locked | (1u << ci) : locked & ~(1u << ci);
    if (ni != XKB_MOD_INVALID) locked = num ? locked | (1u << ni) : locked & ~(1u << ni);
    xkb_state_update_mask(S.xstate, xkb_state_serialize_mods(S.xstate, XKB_STATE_MODS_DEPRESSED),
                          xkb_state_serialize_mods(S.xstate, XKB_STATE_MODS_LATCHED), locked, 0, 0,
                          xkb_state_serialize_layout(S.xstate, XKB_STATE_LAYOUT_LOCKED));
    send_mods();
}

// The layout chosen in the Settings app ("auto" or none: Windows'). settings.env holds
// kb_layout=fr and kb_variant=, like the rest of the app's choices.
static void kb_settings(char layout[64], char variant[64]) {
    layout[0] = variant[0] = 0;
    const char *home = getenv("HOME");
    char path[512], line[256];
    snprintf(path, sizeof path, "%s/.config/nakaniwa/full/settings.env", home ? home : "");
    FILE *f = fopen(path, "r");
    if (!f) return;
    while (fgets(line, sizeof line, f)) {
        line[strcspn(line, "\r\n")] = 0;
        if (!strncmp(line, "kb_layout=", 10)) snprintf(layout, 64, "%.63s", line + 10);
        else if (!strncmp(line, "kb_variant=", 11)) snprintf(variant, 64, "%.63s", line + 11);
    }
    fclose(f);
    if (!strcmp(layout, "auto")) layout[0] = variant[0] = 0;
}

// Only letters, digits, ',', '_', '-' in a layout name: it goes into xkb's rules and a file.
static int kb_name_ok(const char *s) {
    for (; *s; s++)
        if (!((*s >= 'a' && *s <= 'z') || (*s >= '0' && *s <= '9') || *s == ',' || *s == '_' || *s == '-'))
            return 0;
    return 1;
}

// Pick the layout (Settings > Windows > --layout), load it if it changed, and say which in
// $XDG_RUNTIME_DIR/naka-keyboard ("layout variant source pid") for the Settings app, which
// signals that pid (an older naka-stream writes no such file, and SIGUSR1 would end it).
static void kb_apply(void) {
    char sl[64], sv[64];
    kb_settings(sl, sv);
    const char *l, *v, *src;
    if (sl[0] && kb_name_ok(sl) && kb_name_ok(sv)) l = sl, v = sv, src = "settings";
    else if (S.kb_win[0][0]) l = S.kb_win[0], v = S.kb_win[1], src = "windows";
    else l = S.kb_cli[0], v = S.kb_cli[1], src = "default";
    if (!S.keymap || strcmp(l, S.kb_now[0]) || strcmp(v, S.kb_now[1])) {
        for (int c = 0; c < 256; c++)      // keys held now were pressed in the old keymap
            if (S.kb_now[0][0] && S.keys_down[c]) key(c, 0);
        if (keymap_load(l, v) < 0) {     // an unknown name: the keymap in use stays (or us)
            fprintf(stderr, "naka-stream: no xkb layout \"%s\" variant \"%s\"\n", l, v);
            if (!S.keymap && keymap_load("us", "") < 0) die("xkb keymap");
            src = "fallback";
        } else {
            fprintf(stderr, "naka-stream: keyboard layout %s%s%s (%s)\n", l, v[0] ? " " : "", v, src);
        }
        // a layout in several groups ("us,ru"): Hyprland's shortcuts read the first, typing uses the last
        xkb_layout_index_t groups = xkb_keymap_num_layouts(S.keymap);
        xkb_state_update_mask(S.xstate, 0, 0, 0, 0, 0, groups > 1 ? groups - 1 : 0);
        set_locks(S.caps, S.num);
    }
    const char *dir = getenv("XDG_RUNTIME_DIR");
    if (!dir) return;
    char path[512], tmp[520];
    snprintf(path, sizeof path, "%s/naka-keyboard", dir);
    snprintf(tmp, sizeof tmp, "%s.new", path);
    FILE *f = fopen(tmp, "w");
    if (!f) return;
    fprintf(f, "%s %s %s %d\n", S.kb_now[0], S.kb_now[1][0] ? S.kb_now[1] : "-", src, (int)getpid());
    fclose(f);
    rename(tmp, path);
}

static volatile sig_atomic_t kb_reload;   // SIGUSR1: the Settings app changed the layout
static void on_usr1(int sig) { (void)sig; kb_reload = 1; }

// The left button, told to naka-edges (drop a window on a screen edge): on WSL there is no mouse
// under /dev/input for it to read, every click comes through here. A FIFO it creates in
// $XDG_RUNTIME_DIR; nobody reading it (no naka-edges) = nothing written, nothing waits.
static void tell_buttons(int down) {
    const char *dir = getenv("XDG_RUNTIME_DIR");
    if (!dir) return;
    char path[512];
    snprintf(path, sizeof path, "%s/naka-buttons", dir);
    int fd = open(path, O_WRONLY | O_NONBLOCK | O_CLOEXEC);
    if (fd < 0) return;                      // no FIFO, or no reader (ENXIO)
    wl_display_flush(S.dpy);                 // Hyprland gets the button before naka-edges asks it
    if (write(fd, down ? "1" : "0", 1) < 0) { /* full or gone: the next click tells again */ }
    close(fd);
}

static void button(int code, int down) {
    int i = code - BTN_LEFT;
    if (i < 0 || i >= 8) return;
    if (!down && !S.buttons_down[i]) return;
    S.buttons_down[i] = down;
    zwlr_virtual_pointer_v1_button(S.ptr, now_ms(), (uint32_t)code,
                                   down ? WL_POINTER_BUTTON_STATE_PRESSED : WL_POINTER_BUTTON_STATE_RELEASED);
    zwlr_virtual_pointer_v1_frame(S.ptr);
    if (code == BTN_LEFT) tell_buttons(down);
}

static void release_all(void) {
    for (int c = 0; c < 256; c++)
        if (S.keys_down[c]) key(c, 0);
    for (int i = 0; i < 8; i++)
        if (S.buttons_down[i]) button(BTN_LEFT + i, 0);
}

// system() with SIGCHLD back to default: main() ignores it (run_cmd children), which makes
// system() lose the exit status and report every command as failed.
static int run_wait(const char *cmd) {
    signal(SIGCHLD, SIG_DFL);
    int r = system(cmd);
    signal(SIGCHLD, SIG_IGN);
    return r;
}

// The monitor's scale: --scale N, or "auto": the window's Windows scaling (DPI / 96) to the
// nearest 0.25, as a native session follows the screen; 2 when the viewer sent no DPI.
static const char *scale_now(void) {
    static char buf[32];
    if (strcmp(S.scale, "auto")) return S.scale;
    double sc = S.dpi ? (double)(int)(S.dpi / 24.0 + 0.5) / 4.0 : 2.0;
    if (sc < 1) sc = 1;
    snprintf(buf, sizeof buf, "%g", sc);
    return buf;
}

static void set_mode(int w, int h, uint32_t mhz) {
    // The rate Hyprland renders at (--render-hz): by default the viewer screen's.
    uint32_t rmhz = S.render_mhz ? S.render_mhz : mhz;
    const char *scale = scale_now();
    char cmd[512];
    if (S.lua) {
        // Hyprland 0.57 in Lua (Nakaniwa): "keyword" is gone. The rule is also written where the
        // protected base (box/desktop/hyprland.lua) loads it on every reload, as naka-autofit does
        // in the VM, so applying a rice keeps the size and the scale.
        char rule[256];
        snprintf(rule, sizeof rule, "hl.monitor({output=\"%s\",mode=\"%dx%d@%.3f\",position=\"0x0\",scale=%s})",
                 S.output_name, w, h, rmhz / 1000.0, scale);
        // Right after Hyprland starts, eval can fail while the config loads (plugins, rice): retry.
        snprintf(cmd, sizeof cmd, "hyprctl eval '%s' 2>&1 | grep -qx ok", rule);
        int tries = 0;
        while (run_wait(cmd) != 0 && ++tries < 20) usleep(150000);
        if (tries == 20) fprintf(stderr, "naka-stream: %s failed\n", cmd);
        else if (tries) fprintf(stderr, "naka-stream: monitor set after %d retries\n", tries);
        const char *home = getenv("HOME");
        char path[400];
        snprintf(path, sizeof path, "%s/.cache/nakaniwa/full", home ? home : "/tmp");
        snprintf(cmd, sizeof cmd, "mkdir -p '%s'", path);
        if (system(cmd) != 0) {}
        strncat(path, "/monitor.lua", sizeof path - strlen(path) - 1);
        FILE *f = fopen(path, "w");
        if (f) { fprintf(f, "%s\n", rule); fclose(f); }
    } else {
        snprintf(cmd, sizeof cmd, "hyprctl -q keyword monitor '%s,%dx%d@%.3f,0x0,%s' >/dev/null 2>&1",
                 S.output_name, w, h, rmhz / 1000.0, scale);
        if (run_wait(cmd) != 0) fprintf(stderr, "naka-stream: %s failed\n", cmd);
    }
    S.period_ns = mhz ? 1000000000000ull / mhz : 16666667ull;
    fprintf(stderr, "naka-stream: output %s set to %dx%d@%.3f, scale %s\n", S.output_name, w, h,
            rmhz / 1000.0, scale);
}

// A line for the window: "frame <bar> <text> <accent>" or "fullscreen".
static void send_note(const char *text) {
    uint32_t len = (uint32_t)strlen(text), h[2] = {MAGIC_NOTE, len};
    if (S.ctrl < 0 || len == 0 || len > 1000) return;
    if (send_all(S.ctrl, h, sizeof h) < 0 || send_all(S.ctrl, text, len) < 0)
        fprintf(stderr, "naka-stream: could not send a notice\n");
    else
        fprintf(stderr, "naka-stream: notice %s\n", text);
}

// The FIFO naka-bridge writes to; kept open for reading and writing so it never reports EOF.
static void notes_open(void) {
    const char *rt = getenv("XDG_RUNTIME_DIR");
    char path[256];
    snprintf(path, sizeof path, "%s/naka-stream.notify", rt ? rt : "/tmp");
    unlink(path);
    if (mkfifo(path, 0600) < 0) { fprintf(stderr, "naka-stream: mkfifo %s: %s\n", path, strerror(errno)); return; }
    S.notefd = open(path, O_RDWR | O_NONBLOCK | O_CLOEXEC);
}

static void notes_read(void) {
    ssize_t r = read(S.notefd, S.note + S.note_len, sizeof S.note - 1 - S.note_len);
    if (r <= 0) return;
    S.note_len += (size_t)r;
    char *nl;
    while ((nl = memchr(S.note, '\n', S.note_len))) {
        *nl = 0;
        send_note(S.note);
        size_t used = (size_t)(nl - S.note) + 1;
        memmove(S.note, nl + 1, S.note_len - used);
        S.note_len -= used;
    }
    if (S.note_len >= sizeof S.note - 1) S.note_len = 0;   // a line too long: dropped
}

// The rice's title bar colors, sent once when the window connects (rice apply sends them later).
static void send_frame_colors(void) {
    const char *home = getenv("HOME");
    char path[512], line[256], msg[300];
    snprintf(path, sizeof path, "%s/.config/nakaniwa/full/frame.conf", home ? home : "/tmp");
    FILE *f = fopen(path, "r");
    if (!f) return;
    if (fgets(line, sizeof line, f)) {
        line[strcspn(line, "\r\n")] = 0;
        snprintf(msg, sizeof msg, "frame %s", line);
        send_note(msg);
    }
    fclose(f);
}

// ---- clipboard (shared with Windows) -------------------------------------------------------------
// Windows -> Linux: the window sends its clipboard's text (at start and on each change), wl-copy
// takes it. Linux -> Windows: wl-paste --watch prints each new text (base64, one line), sent to the
// window. The window drops a text equal to the last one either way, so nothing loops. The watcher
// starts after the first text from Windows, so connecting never overwrites Windows' clipboard
// with an older Linux one.
static void clip_watch(void) {
    if (S.clipfd >= 0) return;
    FILE *f = popen("exec wl-paste -t text --watch sh -c 'base64 -w0; echo' 2>/dev/null", "r");
    if (!f) { fprintf(stderr, "naka-stream: wl-paste --watch failed, no clipboard to Windows\n"); return; }
    S.clipfd = fileno(f);
    fcntl(S.clipfd, F_SETFL, O_NONBLOCK);
}

static void clip_from_windows(const char *text, size_t len) {
    if (len > 0) {
        const char *rt = getenv("XDG_RUNTIME_DIR");
        char path[300], cmd[400];
        snprintf(path, sizeof path, "%s/naka-clip.txt", rt ? rt : "/tmp");
        FILE *f = fopen(path, "w");
        if (f) {
            fwrite(text, 1, len, f);
            fclose(f);
            snprintf(cmd, sizeof cmd, "wl-copy --type 'text/plain;charset=utf-8' < '%s'", path);
            if (run_wait(cmd) != 0) fprintf(stderr, "naka-stream: wl-copy failed\n");
            unlink(path);
        }
    }
    clip_watch();
}

static void clip_read(void) {
    for (;;) {
        if (S.clip_cap - S.clip_len < 65536) {
            S.clip_cap = S.clip_cap ? S.clip_cap * 2 : 131072;
            S.clip = realloc(S.clip, S.clip_cap);
        }
        ssize_t r = read(S.clipfd, S.clip + S.clip_len, S.clip_cap - S.clip_len);
        if (r == 0) { close(S.clipfd); S.clipfd = -1; return; }  // wl-paste ended
        if (r < 0) break;
        S.clip_len += (size_t)r;
    }
    char *nl;
    while ((nl = memchr(S.clip, '\n', S.clip_len))) {
        uint32_t len = (uint32_t)(nl - S.clip), h[2] = {MAGIC_CLIP, len};
        if (len > 0 && len <= (16u << 20) && S.ctrl >= 0)
            if (send_all(S.ctrl, h, sizeof h) < 0 || send_all(S.ctrl, S.clip, len) < 0)
                fprintf(stderr, "naka-stream: could not send the clipboard\n");
        size_t used = (size_t)(nl - S.clip) + 1;
        memmove(S.clip, nl + 1, S.clip_len - used);
        S.clip_len -= used;
    }
    if (S.clip_len > (24u << 20)) S.clip_len = 0;   // a text too large: dropped
}

static void run_cmd(const char *cmd) {
    pid_t p = fork();
    if (p == 0) {
        setsid();
        execl("/bin/sh", "sh", "-c", cmd, (char *)NULL);
        _exit(127);
    }
}

static int handle_input(void) {
    struct input_msg m;
    if (recv_all(S.ctrl, &m, sizeof m) < 0) return -1;
    if (m.type <= IN_WHEEL) {
        S.active_ns = now_ns();
        // Idle until now: drop the capture that waits for damage, a plain one follows at once.
        if (capture_mode == 0 && S.frame && S.frame_waits) {
            zwlr_screencopy_frame_v1_destroy(S.frame);
            S.frame = NULL;
            S.last_request_ns = 0;
        }
    }
    switch (m.type) {
    case IN_KEY:
        if (m.b && !S.key_ns) S.key_ns = now_ns();
        key(m.a, m.b);
        break;
    case IN_MOTION:
        if (m.c > 0 && m.d > 0) {
            zwlr_virtual_pointer_v1_motion_absolute(S.ptr, now_ms(), (uint32_t)m.a, (uint32_t)m.b,
                                                    (uint32_t)m.c, (uint32_t)m.d);
            zwlr_virtual_pointer_v1_frame(S.ptr);
        }
        break;
    case IN_BUTTON: button(m.a, m.b); break;
    case IN_WHEEL: {
        // Windows: +120 per notch away from the user (up); Wayland: positive is down / right.
        uint32_t axis = m.a ? WL_POINTER_AXIS_HORIZONTAL_SCROLL : WL_POINTER_AXIS_VERTICAL_SCROLL;
        int sign = m.a ? 1 : -1;
        double v = sign * m.b * 15.0 / 120.0;
        zwlr_virtual_pointer_v1_axis_source(S.ptr, WL_POINTER_AXIS_SOURCE_WHEEL);
        zwlr_virtual_pointer_v1_axis_discrete(S.ptr, now_ms(), axis, wl_fixed_from_double(v),
                                              sign * m.b / 120);
        zwlr_virtual_pointer_v1_frame(S.ptr);
        break;
    }
    case IN_RESIZE:
        if (m.d > 0) S.dpi = (uint32_t)m.d;
        set_mode(m.a, m.b, (uint32_t)m.c);
        break;
    case IN_LOCKS: set_locks(m.a, m.b); break;
    case IN_LAYOUT: {
        char t[17] = "";
        memcpy(t, &m.a, 16);   // a, b, c, d: the text, NUL-padded
        char *tab = strchr(t, '\t');
        if (tab) *tab++ = 0;
        if (t[0] && kb_name_ok(t) && (!tab || kb_name_ok(tab))) {
            snprintf(S.kb_win[0], sizeof S.kb_win[0], "%s", t);
            snprintf(S.kb_win[1], sizeof S.kb_win[1], "%s", tab ? tab : "");
            kb_apply();
        } else fprintf(stderr, "naka-stream: odd layout from the viewer, ignored\n");
        break;
    }
    case IN_CLIP: {
        if (m.a < 0 || m.a > (16 << 20)) return -1;
        char *text = malloc((size_t)m.a + 1);
        if (!text || recv_all(S.ctrl, text, (size_t)m.a) < 0) { free(text); return -1; }
        clip_from_windows(text, (size_t)m.a);
        free(text);
        break;
    }
    case IN_RUN: {
        if (m.a <= 0 || m.a > 4096) return -1;
        char *cmd = calloc(1, (size_t)m.a + 1);
        if (recv_all(S.ctrl, cmd, (size_t)m.a) < 0) return -1;
        fprintf(stderr, "naka-stream: run %s\n", cmd);
        run_cmd(cmd);
        free(cmd);
        break;
    }
    case IN_RELEASE_ALL: release_all(); break;
    case IN_PAUSE: S.paused = m.a; break;  // the bench measures another capture client meanwhile
    default: fprintf(stderr, "naka-stream: unknown input message %u, ignored\n", m.type); break;
    }
    return 0;
}

// ---- senders -----------------------------------------------------------------------------------

static void *sender(void *arg) {
    int k = (int)(intptr_t)arg;
    for (;;) {
        sem_wait(&S.go[k]);
        uint64_t t_start = now_ns();
        typeof(S.job[0]) *j = &S.job[k];
        size_t row = (size_t)j->w * 4, raw = row * (size_t)j->h;
        if (raw > j->raw_cap) {
            free(j->raw);
            j->raw = malloc(raw);
            j->raw_cap = raw;
        }
        size_t bound = (size_t)LZ4_compressBound((int)raw);
        if (bound > j->comp_cap) {
            free(j->comp);
            j->comp = malloc(bound);
            j->comp_cap = bound;
        }
        int swap = j->format == WL_SHM_FORMAT_XBGR8888 || j->format == WL_SHM_FORMAT_ABGR8888;
        // Read from S.prev, the CPU copy diff_box just brought up to date (top-down, the whole
        // box), not from the mapped capture buffer: that one is GPU memory, slow to read, and
        // diff_box read it once already. A whole-screen change (a workspace slide) spent most of
        // its "compress" time reading it again.
        for (int y = 0; y < j->h; y++) {
            const uint8_t *s = S.prev + ((size_t)(j->y + y) * (size_t)j->fw + (size_t)j->x) * 4;
            uint8_t *d = j->raw + row * (size_t)y;
            memcpy(d, s, row);
            if (swap)
                for (size_t i = 0; i < row; i += 4) {
                    uint8_t t = d[i];
                    d[i] = d[i + 2];
                    d[i + 2] = t;
                }
        }
        int comp = LZ4_compress_default((const char *)j->raw, (char *)j->comp, (int)raw, (int)bound);
        int use = comp > 0 && (size_t)comp < raw;
        uint64_t t_comp = now_ns();
        struct stripe_header hd = {MAGIC_FRAME, j->frame, (uint32_t)j->parts, (uint32_t)j->fw,
                                   (uint32_t)j->fh, (uint32_t)j->x, (uint32_t)j->y, (uint32_t)j->w,
                                   (uint32_t)j->h, (uint32_t)raw, use ? (uint32_t)comp : 0, 0,
                                   j->capture_ns};
        if (send_all(S.data[k], &hd, sizeof hd) < 0 ||
            send_all(S.data[k], use ? j->comp : j->raw, use ? (size_t)comp : raw) < 0) {
            fprintf(stderr, "naka-stream: viewer gone (data %d)\n", k);
            exit(0);
        }
        __atomic_add_fetch(&S.st_sent, sizeof hd + (use ? (size_t)comp : raw), __ATOMIC_RELAXED);
        __atomic_add_fetch(&S.st_comp_ns, t_comp - t_start, __ATOMIC_RELAXED);
        __atomic_add_fetch(&S.st_send_ns, now_ns() - t_comp, __ATOMIC_RELAXED);
        __atomic_add_fetch(&S.st_stripes, 1, __ATOMIC_RELAXED);
        if (atomic_fetch_sub(&S.busy, 1) == 1) {
            uint64_t one = 1;
            if (write(S.donefd, &one, sizeof one) < 0) die("eventfd");
        }
    }
    return NULL;
}

// Narrow [x0,x1)x[y0,y1) to what really differs from the last frame sent, and update that copy.
static int diff_box(const struct shmbuf *b, int yinv, int box[4]) {
    int w = b->w, h = b->h;
    if (!S.prev || S.prev_w != w || S.prev_h != h) {
        free(S.prev);
        S.prev = malloc((size_t)w * (size_t)h * 4);
        S.prev_w = w;
        S.prev_h = h;
        for (int y = 0; y < h; y++) {
            int sy = yinv ? h - 1 - y : y;
            memcpy(S.prev + (size_t)y * (size_t)w * 4, (uint8_t *)b->data + (size_t)sy * (size_t)b->stride,
                   (size_t)w * 4);
        }
        box[0] = 0; box[1] = 0; box[2] = w; box[3] = h;
        return 1;
    }
    int x0 = box[0] < 0 ? 0 : box[0], y0 = box[1] < 0 ? 0 : box[1];
    int x1 = box[2] > w ? w : box[2], y1 = box[3] > h ? h : box[3];
    int nx0 = w, ny0 = h, nx1 = 0, ny1 = 0;
    for (int y = y0; y < y1; y++) {
        int sy = yinv ? h - 1 - y : y;
        const uint32_t *s = (const uint32_t *)((uint8_t *)b->data + (size_t)sy * (size_t)b->stride);
        uint32_t *p = (uint32_t *)(S.prev + (size_t)y * (size_t)w * 4);
        if (!memcmp(s + x0, p + x0, (size_t)(x1 - x0) * 4)) continue;
        int a = x0, z = x1;
        while (a < z && s[a] == p[a]) a++;
        while (z > a && s[z - 1] == p[z - 1]) z--;
        memcpy(p + a, s + a, (size_t)(z - a) * 4);
        if (a < nx0) nx0 = a;
        if (z > nx1) nx1 = z;
        if (y < ny0) ny0 = y;
        ny1 = y + 1;
    }
    if (nx1 <= nx0 || ny1 <= ny0) return 0;
    box[0] = nx0; box[1] = ny0; box[2] = nx1; box[3] = ny1;
    return 1;
}

static void dispatch_frame(int bi, uint64_t ready_ns, const int dmg[4], int yinv) {
    struct shmbuf *b = &S.bufs[bi];
    int box[4] = {dmg[0], dmg[1], dmg[2], dmg[3]};
    buf_map(b);
    uint64_t t0 = now_ns();
    int changed = diff_box(b, yinv, box);
    S.st_diff_ns += now_ns() - t0;
    if (!changed) {
        buf_unmap(b);
        S.st_idle++;
        return;
    }
    S.sending_buf = bi;
    if (S.key_ns && ready_ns > S.key_ns) {
        S.st_key_ns += ready_ns - S.key_ns;
        S.st_keys++;
        S.key_ns = 0;
    }
    int w = box[2] - box[0], h = box[3] - box[1];
    // Small changes go in one stripe; big ones are spread over every connection.
    int parts = (size_t)w * (size_t)h * 4 < 256 * 1024 ? 1 : S.nstreams;
    if (parts > h) parts = h;
    S.frame_no++;
    S.st_frames++;
    S.active_ns = now_ns();
    S.st_raw += (uint64_t)w * (uint64_t)h * 4;
    atomic_store(&S.busy, parts);
    int y = box[1];
    for (int k = 0; k < parts; k++) {
        int hk = h / parts + (k < h % parts ? 1 : 0);
        S.job[k].src = b;
        S.job[k].fw = b->w;
        S.job[k].fh = b->h;
        S.job[k].x = box[0];
        S.job[k].y = y;
        S.job[k].w = w;
        S.job[k].h = hk;
        S.job[k].parts = parts;
        S.job[k].yinv = yinv;
        S.job[k].frame = S.frame_no;
        S.job[k].format = b->format;
        S.job[k].capture_ns = ready_ns;
        y += hk;
        sem_post(&S.go[k]);
    }
}

// ---- capture -----------------------------------------------------------------------------------

static void request_capture(void);

static void fr_buffer(void *d, struct zwlr_screencopy_frame_v1 *f, uint32_t format, uint32_t w,
                      uint32_t h, uint32_t stride) {
    S.frame_format = format;
    S.frame_w = (int)w;
    S.frame_h = (int)h;
    S.frame_stride = (int)stride;
}
static void fr_flags(void *d, struct zwlr_screencopy_frame_v1 *f, uint32_t flags) {
    S.y_invert = (flags & ZWLR_SCREENCOPY_FRAME_V1_FLAGS_Y_INVERT) != 0;
}
static void fr_damage(void *d, struct zwlr_screencopy_frame_v1 *f, uint32_t x, uint32_t y, uint32_t w,
                      uint32_t h) {
    if ((int)x < S.damage_x0) S.damage_x0 = (int)x;
    if ((int)y < S.damage_y0) S.damage_y0 = (int)y;
    if ((int)(x + w) > S.damage_x1) S.damage_x1 = (int)(x + w);
    if ((int)(y + h) > S.damage_y1) S.damage_y1 = (int)(y + h);
}
static void start_copy(struct zwlr_screencopy_frame_v1 *f) {
    if (!S.use_dmabuf || !S.offer_dmabuf ||
        dmabuf_alloc(&S.bufs[S.cur], S.frame_w, S.frame_h, S.dmabuf_format) < 0) {
        if (S.use_dmabuf) {
            fprintf(stderr, "naka-stream: no dmabuf capture, using wl_shm (slower)\n");
            S.use_dmabuf = 0;
        }
        shm_alloc(&S.bufs[S.cur], S.frame_w, S.frame_h, S.frame_stride, S.frame_format);
    }
    S.damage_x0 = S.frame_w; S.damage_y0 = S.frame_h; S.damage_x1 = 0; S.damage_y1 = 0;
    // A plain copy makes Hyprland render now; copy_with_damage waits for a change. While the user
    // is active, plain copies keep Hyprland rendering at the screen rate (lower latency, ~120
    // images/s); when idle, waiting for damage costs nothing.
    int plain = capture_mode == 1 || (capture_mode == 0 && now_ns() - S.active_ns < ACTIVE_NS);
    S.frame_waits = !plain;
    if (plain) zwlr_screencopy_frame_v1_copy(f, S.bufs[S.cur].buf);
    else zwlr_screencopy_frame_v1_copy_with_damage(f, S.bufs[S.cur].buf);
}
static void fr_buffer_done(void *d, struct zwlr_screencopy_frame_v1 *f) { start_copy(f); }
static void fr_linux_dmabuf(void *d, struct zwlr_screencopy_frame_v1 *f, uint32_t fmt, uint32_t w,
                            uint32_t h) {
    S.offer_dmabuf = S.dmabuf && S.gbm;
    S.dmabuf_format = fmt;
}
static void fr_ready(void *d, struct zwlr_screencopy_frame_v1 *f, uint32_t sec_hi, uint32_t sec_lo,
                     uint32_t nsec) {
    uint64_t t = now_ns();
    S.st_cap_ns += t - S.requested_ns;
    zwlr_screencopy_frame_v1_destroy(f);
    S.frame = NULL;
    int dmg[4] = {S.damage_x0, S.damage_y0, S.damage_x1, S.damage_y1};
    if (dmg[2] <= dmg[0] || dmg[3] <= dmg[1]) { dmg[0] = 0; dmg[1] = 0; dmg[2] = S.frame_w; dmg[3] = S.frame_h; }
    if (S.pending_buf >= 0) {  // the previous one never left: this one replaces it, damage merged
        if (S.pending_box[0] < dmg[0]) dmg[0] = S.pending_box[0];
        if (S.pending_box[1] < dmg[1]) dmg[1] = S.pending_box[1];
        if (S.pending_box[2] > dmg[2]) dmg[2] = S.pending_box[2];
        if (S.pending_box[3] > dmg[3]) dmg[3] = S.pending_box[3];
        S.st_idle++;
    }
    S.pending_buf = S.cur;
    S.pending_ns = t;
    S.pending_yinv = S.y_invert;
    memcpy(S.pending_box, dmg, sizeof dmg);
}

// The next buffer to capture into: neither waiting nor being sent.
static int free_buf(void) {
    for (int i = 0; i < 3; i++)
        if (i != S.pending_buf && i != S.sending_buf) return i;
    return -1;
}

static void try_dispatch(void) {
    if (S.pending_buf < 0 || atomic_load(&S.busy) > 0) return;
    if (S.sending_buf >= 0) {
        buf_unmap(&S.bufs[S.sending_buf]);
        S.sending_buf = -1;
    }
    int bi = S.pending_buf;
    S.pending_buf = -1;
    dispatch_frame(bi, S.pending_ns, S.pending_box, S.pending_yinv);
}
static void fr_failed(void *d, struct zwlr_screencopy_frame_v1 *f) {
    zwlr_screencopy_frame_v1_destroy(f);
    S.frame = NULL;
}
static const struct zwlr_screencopy_frame_v1_listener fr_listener = {
    fr_buffer, fr_flags, fr_ready, fr_failed, fr_damage, fr_linux_dmabuf, fr_buffer_done};

static void fr_buffer_v1(void *d, struct zwlr_screencopy_frame_v1 *f, uint32_t format, uint32_t w,
                         uint32_t h, uint32_t stride) {
    fr_buffer(d, f, format, w, h, stride);
    if (S.scm_version < 3) start_copy(f);
}

static void request_capture(void) {
    S.cur = free_buf();
    S.requested_ns = S.last_request_ns = now_ns();
    S.offer_dmabuf = 0;
    S.frame = zwlr_screencopy_manager_v1_capture_output(S.scm, 1, S.output);
    static struct zwlr_screencopy_frame_v1_listener l;
    l = fr_listener;
    l.buffer = fr_buffer_v1;
    zwlr_screencopy_frame_v1_add_listener(S.frame, &l, NULL);
}


// --probe: back-to-back captures without the viewer, to time the compositor side alone.
static int probe_done;
static void probe_ready(void *d, struct zwlr_screencopy_frame_v1 *f, uint32_t a, uint32_t b, uint32_t c) {
    zwlr_screencopy_frame_v1_destroy(f);
    S.frame = NULL;
    probe_done = 1;
    buf_map(&S.bufs[S.cur]);
    buf_unmap(&S.bufs[S.cur]);
}
static void probe_failed(void *d, struct zwlr_screencopy_frame_v1 *f) { probe_ready(d, f, 0, 0, 0); }
static void probe(int n, int damage) {
    static struct zwlr_screencopy_frame_v1_listener l;
    l = fr_listener;
    l.ready = probe_ready;
    l.failed = probe_failed;
    l.buffer = fr_buffer_v1;
    double sum = 0, mx = 0, mn = 1e9;
    for (int i = 0; i < n; i++) {
        uint64_t t = now_ns();
        const char *rg = getenv("NAKA_PROBE_REGION");
        int rw = 0, rh = 0;
        if (rg && sscanf(rg, "%dx%d", &rw, &rh) == 2)
            S.frame = zwlr_screencopy_manager_v1_capture_output_region(S.scm, 1, S.output, 0, 0, rw, rh);
        else
            S.frame = zwlr_screencopy_manager_v1_capture_output(S.scm, 1, S.output);
        zwlr_screencopy_frame_v1_add_listener(S.frame, &l, NULL);
        probe_done = 0;
        while (!probe_done && wl_display_dispatch(S.dpy) >= 0) {}
        double ms = (now_ns() - t) / 1e6;
        sum += ms; if (ms > mx) mx = ms; if (ms < mn) mn = ms;
    }
    fprintf(stderr, "probe: %d captures (%s, %s): mean %.2f ms (of which map %.2f), min %.2f, max %.2f -> %.0f captures/s\n",
            n, damage ? "with damage" : "plain copy", S.bufs[S.cur].bo ? "dmabuf" : "wl_shm", sum / n,
            S.st_map_ns / 1e6 / n, mn, mx, 1000.0 * n / sum);
}


// --probe-sync N: is the frame complete when Hyprland says "ready"? Each capture is read back at
// once, then again 30 ms later; a difference means the first read raced Hyprland's GPU copy.
static void sync_ready(void *d, struct zwlr_screencopy_frame_v1 *f, uint32_t a, uint32_t b, uint32_t c) {
    zwlr_screencopy_frame_v1_destroy(f);
    S.frame = NULL;
    probe_done = 1;
}
static void sync_failed(void *d, struct zwlr_screencopy_frame_v1 *f) { sync_ready(d, f, 0, 0, 0); }
static void probe_sync(int n) {
    static struct zwlr_screencopy_frame_v1_listener l;
    l = fr_listener;
    l.ready = sync_ready;
    l.failed = sync_failed;
    l.buffer = fr_buffer_v1;
    uint8_t *first = NULL;
    size_t cap = 0;
    int bad = 0, rows_bad = 0;
    for (int i = 0; i < n; i++) {
        S.cur = 0;
        S.frame = zwlr_screencopy_manager_v1_capture_output(S.scm, 1, S.output);
        zwlr_screencopy_frame_v1_add_listener(S.frame, &l, NULL);
        probe_done = 0;
        while (!probe_done && wl_display_dispatch(S.dpy) >= 0) {}
        struct shmbuf *b = &S.bufs[0];
        buf_map(b);
        size_t sz = (size_t)b->stride * (size_t)b->h;
        if (sz > cap) { free(first); first = malloc(sz); cap = sz; }
        memcpy(first, b->data, sz);
        buf_unmap(b);
        usleep(30000);
        buf_map(b);
        int rb = 0, y0 = -1, y1 = -1;
        for (int y = 0; y < b->h; y++)
            if (memcmp(first + (size_t)y * b->stride, (uint8_t *)b->data + (size_t)y * b->stride, (size_t)b->w * 4)) {
                rb++;
                if (y0 < 0) y0 = y;
                y1 = y;
            }
        buf_unmap(b);
        if (rb) {
            bad++;
            rows_bad += rb;
            fprintf(stderr, "probe-sync: capture %d incomplete at first read: %d rows differ (%d..%d)\n", i, rb, y0, y1);
        }
    }
    fprintf(stderr, "probe-sync: %d of %d captures read before Hyprland's copy was done (%s, %d rows in all)\n",
            bad, n, S.bufs[0].bo ? "dmabuf" : "wl_shm", rows_bad);
    free(first);
}

// --probe-changes S: plain captures for S seconds, without the viewer; how many images per second
// really changed (what an application on screen manages to draw).
static void probe_changes(int seconds) {
    static struct zwlr_screencopy_frame_v1_listener l;
    l = fr_listener;
    l.ready = sync_ready;
    l.failed = sync_failed;
    l.buffer = fr_buffer_v1;
    uint8_t *last = NULL;
    size_t cap = 0;
    int caps = 0, changed = 0;
    uint64_t t0 = now_ns();
    while (now_ns() - t0 < (uint64_t)seconds * 1000000000ull) {
        S.cur = 0;
        S.frame = zwlr_screencopy_manager_v1_capture_output(S.scm, 1, S.output);
        zwlr_screencopy_frame_v1_add_listener(S.frame, &l, NULL);
        probe_done = 0;
        while (!probe_done && wl_display_dispatch(S.dpy) >= 0) {}
        struct shmbuf *b = &S.bufs[0];
        buf_map(b);
        size_t sz = (size_t)b->stride * (size_t)b->h;
        if (sz > cap) { free(last); last = calloc(1, sz); cap = sz; }
        if (memcmp(last, b->data, sz)) { changed++; memcpy(last, b->data, sz); }
        buf_unmap(b);
        caps++;
    }
    double s = (now_ns() - t0) / 1e9;
    fprintf(stderr, "probe-changes: %.1f captures/s, %.1f changed images/s\n", caps / s, changed / s);
    free(last);
}

// --probe-depth D: keep D plain captures in flight (each into its own buffer); the rate shows
// whether the compositor overlaps them.
static struct shmbuf pbufs[4];
static struct zwlr_screencopy_frame_v1 *pframes[4];
static int pdone_count;
static void pd_buffer(void *d, struct zwlr_screencopy_frame_v1 *f, uint32_t fmt, uint32_t w, uint32_t h, uint32_t st) {
    struct shmbuf *b = d;
    b->w = (int)w; b->h = (int)h; b->stride = (int)st; b->format = fmt;
}
static void pd_dmabuf(void *d, struct zwlr_screencopy_frame_v1 *f, uint32_t fmt, uint32_t w, uint32_t h) {
    S.dmabuf_format = fmt;
}
static void pd_bufdone(void *d, struct zwlr_screencopy_frame_v1 *f) {
    struct shmbuf *b = d;
    if (S.gbm) dmabuf_alloc(b, b->w, b->h, S.dmabuf_format);
    else shm_alloc(b, b->w, b->h, b->stride, b->format);
    zwlr_screencopy_frame_v1_copy(f, b->buf);
}
static void pd_ready(void *d, struct zwlr_screencopy_frame_v1 *f, uint32_t a, uint32_t b2, uint32_t c) {
    zwlr_screencopy_frame_v1_destroy(f);
    for (int i = 0; i < 4; i++) if (pframes[i] == f) pframes[i] = NULL;
    pdone_count++;
}
static void pd_failed(void *d, struct zwlr_screencopy_frame_v1 *f) { pd_ready(d, f, 0, 0, 0); }
static void pd_flags(void *d, struct zwlr_screencopy_frame_v1 *f, uint32_t fl) {}
static void pd_damage(void *d, struct zwlr_screencopy_frame_v1 *f, uint32_t x, uint32_t y, uint32_t w, uint32_t h) {}
static const struct zwlr_screencopy_frame_v1_listener pd_listener = {pd_buffer, pd_flags, pd_ready, pd_failed, pd_damage, pd_dmabuf, pd_bufdone};
static void probe_depth(int depth, int n) {
    uint64_t t0 = now_ns();
    int issued = 0;
    pdone_count = 0;
    while (pdone_count < n) {
        for (int i = 0; i < depth; i++)
            if (!pframes[i] && issued < n) {
                pframes[i] = zwlr_screencopy_manager_v1_capture_output(S.scm, 1, S.output);
                zwlr_screencopy_frame_v1_add_listener(pframes[i], &pd_listener, &pbufs[i]);
                issued++;
            }
        if (wl_display_dispatch(S.dpy) < 0) break;
    }
    double s = (now_ns() - t0) / 1e9;
    fprintf(stderr, "probe-depth %d (%s): %d captures in %.2f s -> %.0f captures/s\n", depth,
            S.gbm ? "dmabuf" : "wl_shm", n, s, n / s);
}

// ---- main --------------------------------------------------------------------------------------

static void print_stats(void) {
    uint64_t t = now_ns();
    if (!S.stat_t0) S.stat_t0 = t;
    if (t - S.stat_t0 < 1000000000ull) return;
    double sec = (double)(t - S.stat_t0) / 1e9;
    unsigned caps = S.st_frames + S.st_idle;
    if (!caps && !S.st_keys) { S.stat_t0 = t; return; }     // nothing moved: nothing to say
    char keytxt[64] = "";
    if (S.st_keys)
        snprintf(keytxt, sizeof keytxt, ", key->frame ready %.1f ms (%u keys)", S.st_key_ns / 1e6 / S.st_keys, S.st_keys);
    fprintf(stderr,
            "naka-stream: %.1f frames/s sent (%u unchanged), %.1f MB/s changed, %.1f MB/s on the wire, "
            "wait+capture %.2f ms, map %.2f ms, diff %.2f ms, stripe compress %.2f ms, send %.2f ms%s\n",
            S.st_frames / sec, S.st_idle, S.st_raw / sec / 1e6, S.st_sent / sec / 1e6,
            caps ? S.st_cap_ns / 1e6 / caps : 0.0, caps ? S.st_map_ns / 1e6 / caps : 0.0,
            caps ? S.st_diff_ns / 1e6 / caps : 0.0, 
            S.st_stripes ? S.st_comp_ns / 1e6 / S.st_stripes : 0.0, S.st_stripes ? S.st_send_ns / 1e6 / S.st_stripes : 0.0, keytxt);
    S.stat_t0 = t;
    S.st_frames = S.st_idle = 0;
    S.st_raw = S.st_cap_ns = S.st_diff_ns = S.st_map_ns = S.st_key_ns = 0;
    S.st_keys = 0;
    __atomic_store_n(&S.st_sent, 0, __ATOMIC_RELAXED);
    __atomic_store_n(&S.st_comp_ns, 0, __ATOMIC_RELAXED);
    __atomic_store_n(&S.st_send_ns, 0, __ATOMIC_RELAXED);
    __atomic_store_n(&S.st_stripes, 0, __ATOMIC_RELAXED);
}

int main(int argc, char **argv) {
    const char *layout = "fr", *variant = "";
    int probe_n = 0, probe_depth_n = 0, probe_sync_n = 0, probe_changes_n = 0;
    for (int i = 1; i < argc; i++) {
        if (!strcmp(argv[i], "--port") && i + 1 < argc) S.port = (unsigned)atoi(argv[++i]);
        else if (!strcmp(argv[i], "--output") && i + 1 < argc) S.want_output = argv[++i];
        else if (!strcmp(argv[i], "--layout") && i + 1 < argc) layout = argv[++i];
        else if (!strcmp(argv[i], "--variant") && i + 1 < argc) variant = argv[++i];
        else if (!strcmp(argv[i], "--probe")) probe_n = 120;
        else if (!strcmp(argv[i], "--shm")) S.use_dmabuf = 0;
        else if (!strcmp(argv[i], "--poll")) capture_mode = 1;
        else if (!strcmp(argv[i], "--damage")) capture_mode = 2;
        else if (!strcmp(argv[i], "--hybrid")) capture_mode = 0;
        else if (!strcmp(argv[i], "--probe-depth") && i + 1 < argc) probe_depth_n = atoi(argv[++i]);
        else if (!strcmp(argv[i], "--probe-sync") && i + 1 < argc) probe_sync_n = atoi(argv[++i]);
        else if (!strcmp(argv[i], "--probe-changes") && i + 1 < argc) probe_changes_n = atoi(argv[++i]);
        else if (!strcmp(argv[i], "--lua")) S.lua = 1;
        else if (!strcmp(argv[i], "--scale") && i + 1 < argc) S.scale = argv[++i];
        else if (!strcmp(argv[i], "--render-hz") && i + 1 < argc) S.render_mhz = (uint32_t)(atof(argv[++i]) * 1000);
        else {
            fprintf(stderr, "usage: naka-stream [--port N] [--output NAME] [--layout fr] [--variant V] [--poll|--damage] [--shm] [--probe]\n");
            return 2;
        }
    }
    signal(SIGCHLD, SIG_IGN);
    signal(SIGPIPE, SIG_IGN);
    struct sigaction sa = {0};
    sa.sa_handler = on_usr1;        // no SA_RESTART: poll() wakes up at once
    sigaction(SIGUSR1, &sa, NULL);
    setvbuf(stderr, NULL, _IOLBF, 0);

    S.dpy = wl_display_connect(NULL);
    if (!S.dpy) die("cannot connect to Hyprland (WAYLAND_DISPLAY)");
    S.reg = wl_display_get_registry(S.dpy);
    wl_registry_add_listener(S.reg, &reg_listener, NULL);
    wl_display_roundtrip(S.dpy);
    wl_display_roundtrip(S.dpy);
    if (!S.shm || !S.seat || !S.output || !S.scm || !S.vkm || !S.vpm) {
        fprintf(stderr, "naka-stream: missing globals: shm=%p seat=%p output=%p screencopy=%p "
                        "virtual-keyboard=%p virtual-pointer=%p\n",
                (void *)S.shm, (void *)S.seat, (void *)S.output, (void *)S.scm, (void *)S.vkm, (void *)S.vpm);
        return 1;
    }
    if (S.use_dmabuf && S.dmabuf) {
        // Mesa must put d3d12 behind the render node (WSL): see docs/wsl-gpu/feasibility.md.
        setenv("GALLIUM_DRIVER", "d3d12", 0);
        int fd = open("/dev/dri/renderD128", O_RDWR | O_CLOEXEC);
        S.gbm = fd >= 0 ? gbm_create_device(fd) : NULL;
    }
    fprintf(stderr, "naka-stream: output %s, screencopy v%u, capture into %s\n", S.output_name,
            S.scm_version, S.use_dmabuf && S.gbm ? "dmabuf (GBM)" : "wl_shm");
    snprintf(S.kb_cli[0], sizeof S.kb_cli[0], "%s", layout);
    snprintf(S.kb_cli[1], sizeof S.kb_cli[1], "%s", variant);
    kb_apply();
    S.ptr = S.vpm_version >= 2
                ? zwlr_virtual_pointer_manager_v1_create_virtual_pointer_with_output(S.vpm, S.seat, S.output)
                : zwlr_virtual_pointer_manager_v1_create_virtual_pointer(S.vpm, S.seat);
    wl_display_roundtrip(S.dpy);
    if (probe_depth_n) {
        probe_depth(probe_depth_n, 180);
        return 0;
    }
    if (probe_changes_n) {
        probe_changes(probe_changes_n);
        return 0;
    }
    if (probe_sync_n) {
        capture_mode = 1;
        probe_sync(probe_sync_n);
        return 0;
    }
    if (probe_n) {
        capture_mode = 1;
        probe(probe_n, 0);
        return 0;
    }

    // Connect to the viewer: control first, then the data connections it asks for.
    S.ctrl = vsock_connect(S.port);
    uint32_t hello[2] = {MAGIC_CTRL, 0};
    struct viewer_hello vh;
    if (send_all(S.ctrl, hello, sizeof hello) < 0 || recv_all(S.ctrl, &vh, sizeof vh) < 0 ||
        vh.magic != MAGIC_VIEW)
        die("bad viewer hello");
    S.nstreams = vh.streams < 1 ? 1 : vh.streams > MAX_STREAMS ? MAX_STREAMS : (int)vh.streams;
    for (int k = 0; k < S.nstreams; k++) {
        S.data[k] = vsock_connect(S.port);
        uint32_t dh[2] = {MAGIC_DATA, (uint32_t)k};
        if (send_all(S.data[k], dh, sizeof dh) < 0) die("data hello");
        sem_init(&S.go[k], 0, 0);
        pthread_create(&S.th[k], NULL, sender, (void *)(intptr_t)k);
    }
    fprintf(stderr, "naka-stream: viewer %ux%u@%.3f Hz, %d streams\n", vh.width, vh.height,
            vh.refresh_mhz / 1000.0, S.nstreams);
    S.dpi = vh.flags & 0xffff;
    set_mode((int)vh.width, (int)vh.height, vh.refresh_mhz);
    send_frame_colors();
    notes_open();

    S.donefd = eventfd(0, EFD_CLOEXEC | EFD_NONBLOCK);
    int tfd = timerfd_create(CLOCK_MONOTONIC, TFD_CLOEXEC | TFD_NONBLOCK);
    int armed = 0;

    for (;;) {
        // Ask for the next frame once a refresh period has passed since the last request and no
        // capture is in flight. This comes before handing the last frame to the senders, so that
        // Hyprland's copy of the next frame overlaps our read-back, diff and compression.
        if (!S.frame && !armed && !S.paused && free_buf() >= 0) {
            uint64_t due = S.last_request_ns + S.period_ns, t = now_ns();
            if (t >= due) {
                request_capture();
            } else {
                struct itimerspec its = {{0, 0}, {(time_t)(due / 1000000000ull), (long)(due % 1000000000ull)}};
                timerfd_settime(tfd, TFD_TIMER_ABSTIME, &its, NULL);
                armed = 1;
            }
        }
        wl_display_flush(S.dpy);
        try_dispatch();
        wl_display_flush(S.dpy);
        struct pollfd p[6] = {{wl_display_get_fd(S.dpy), POLLIN, 0}, {S.ctrl, POLLIN, 0},
                              {S.donefd, POLLIN, 0}, {tfd, POLLIN, 0}, {S.notefd, POLLIN, 0},
                              {S.clipfd, POLLIN, 0}};
        while (wl_display_prepare_read(S.dpy) != 0) wl_display_dispatch_pending(S.dpy);
        if (poll(p, 6, 1000) < 0 && errno != EINTR) die("poll");
        if (p[0].revents & POLLIN) wl_display_read_events(S.dpy);
        else wl_display_cancel_read(S.dpy);
        wl_display_dispatch_pending(S.dpy);
        if (p[0].revents & (POLLERR | POLLHUP)) die("Hyprland went away");
        if (p[1].revents & (POLLIN | POLLHUP | POLLERR)) {
            if (handle_input() < 0) {
                fprintf(stderr, "naka-stream: viewer closed the connection\n");
                release_all();
                wl_display_flush(S.dpy);
                return 0;
            }
        }
        if (p[2].revents & POLLIN) {
            uint64_t v;
            if (read(S.donefd, &v, sizeof v) < 0) {}
            if (S.sending_buf >= 0 && atomic_load(&S.busy) == 0) {
                buf_unmap(&S.bufs[S.sending_buf]);
                S.sending_buf = -1;
            }
        }
        if (p[3].revents & POLLIN) {
            uint64_t v;
            if (read(tfd, &v, sizeof v) < 0) {}
            armed = 0;
        }
        if (p[4].revents & POLLIN) notes_read();
        if (kb_reload) { kb_reload = 0; kb_apply(); }
        if (S.clipfd >= 0 && (p[5].revents & (POLLIN | POLLHUP))) clip_read();
        print_stats();
    }
}
