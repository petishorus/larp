/* LARP Full prototype: work around Hyprland rejecting every GPU client buffer on VMware.
 *
 * Hyprland (LinuxDMABUF.cpp, CLinuxDMABUFParamsResource::commence) checks each client dmabuf by
 * importing it with drmPrimeFDToHandle() and closing the handle at once with
 * drmCloseBufferHandle(). On VMware's vmwgfx driver the close fails, so Hyprland treats valid
 * buffers as invalid: GPU clients (kitty, glmark2, browsers) die with
 * "invalid arguments for wl_surface.attach". niri does not do this check and works.
 *
 * This preload library does the real close and reports success. Build and use:
 *   gcc -shared -fPIC -O2 -o drmclose-shim.so drmclose-shim.c -ldl
 *   LD_PRELOAD=/path/drmclose-shim.so start-hyprland
 * Decision record: docs/decisions/0009-larp-full-vm.md. To be fixed upstream.
 */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdint.h>

int drmCloseBufferHandle(int fd, uint32_t handle) {
    static int (*real)(int, uint32_t);
    if (!real) real = (int (*)(int, uint32_t))dlsym(RTLD_NEXT, "drmCloseBufferHandle");
    if (real) real(fd, handle);
    return 0;
}
