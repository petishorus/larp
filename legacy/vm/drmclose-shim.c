/* LARP Full prototype: let Hyprland accept GPU client buffers on VMware, without leaking them.
 *
 * Hyprland (LinuxDMABUF.cpp, CLinuxDMABUFParamsResource::commence) checks each client dmabuf by
 * importing it with drmPrimeFDToHandle() and closing the handle at once with
 * drmCloseBufferHandle() (DRM_IOCTL_GEM_CLOSE). On VMware's vmwgfx driver the import of a buffer
 * exported by a vmwgfx client returns a TTM surface handle, not a GEM handle
 * (vmw_prime_fd_to_handle -> ttm_prime_fd_to_handle, which adds a reference for this file). GEM_CLOSE
 * rejects it, so Hyprland refused every GPU client ("invalid arguments for wl_surface.attach").
 *
 * This preload library tries the normal close; on vmwgfx, if it fails, it drops the surface
 * reference with the driver's own DRM_VMW_UNREF_SURFACE (vmw_surface_destroy_ioctl ->
 * ttm_ref_object_base_unref) and reports success. A first version only reported success: every
 * checked buffer stayed referenced and the guest ran out of memory (shmem) under glmark2.
 *
 * Build and use:
 *   gcc -shared -fPIC -O2 -I/usr/include/libdrm -o drmclose-shim.so drmclose-shim.c -ldl -ldrm
 *   LD_PRELOAD=/path/drmclose-shim.so start-hyprland
 * Decision record: docs/decisions/0009-larp-full-vm.md.
 */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdint.h>
#include <string.h>
#include <xf86drm.h>
#include <vmwgfx_drm.h>

static int is_vmwgfx(int fd) {
    static int cached_fd = -1, cached = 0;
    if (fd != cached_fd) {
        drmVersionPtr v = drmGetVersion(fd);
        cached = v && v->name && strcmp(v->name, "vmwgfx") == 0;
        if (v) drmFreeVersion(v);
        cached_fd = fd;
    }
    return cached;
}

int drmCloseBufferHandle(int fd, uint32_t handle) {
    static int (*real)(int, uint32_t);
    if (!real) real = (int (*)(int, uint32_t))dlsym(RTLD_NEXT, "drmCloseBufferHandle");
    int ret = real ? real(fd, handle) : -1;
    if (ret == 0 || !is_vmwgfx(fd)) return ret;
    struct drm_vmw_surface_arg arg;
    memset(&arg, 0, sizeof arg);
    arg.sid = (int32_t)handle;
    drmCommandWrite(fd, DRM_VMW_UNREF_SURFACE, &arg, sizeof arg);
    return 0;
}
