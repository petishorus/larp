/* WSL viewer prototype: let Hyprland accept "dmabufs" made by Mesa d3d12 in WSL.
 *
 * Hyprland (LinuxDMABUF.cpp, CLinuxDMABUFParamsResource::commence) checks each dmabuf a client
 * sends by importing it with drmPrimeFDToHandle() on its render node, then closing the handle with
 * drmCloseBufferHandle(). In WSL the GBM buffers of Mesa d3d12 are not kernel dma-bufs but
 * dxgkrnl shared resources (anon_inode:dxgresource), so the vgem render node refuses them and
 * Hyprland fails the buffer, although its renderer (EGL on d3d12) imports them fine
 * (docs/wsl-gpu/feasibility.md, step 2). larp-stream needs that: it asks Hyprland to copy the
 * screen into such a buffer on the GPU, instead of a slow glReadPixels into shared memory.
 *
 * This preload library lets the check pass for dxgresource fds only, with a fake handle that
 * drmCloseBufferHandle() then accepts. Every other fd goes to libdrm unchanged.
 *
 * Build and use (build.sh and session.sh do it):
 *   gcc -shared -fPIC -O2 -I/usr/include/libdrm -o dxg-dmabuf-shim.so dxg-dmabuf-shim.c -ldl
 *   LD_PRELOAD=/path/dxg-dmabuf-shim.so Hyprland
 */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

#define FAKE_BASE 0x7ff00000u

static int is_dxgresource(int fd) {
    char path[64], target[64];
    snprintf(path, sizeof path, "/proc/self/fd/%d", fd);
    ssize_t n = readlink(path, target, sizeof target - 1);
    if (n <= 0) return 0;
    target[n] = 0;
    return strcmp(target, "anon_inode:dxgresource") == 0;
}

int drmPrimeFDToHandle(int fd, int prime_fd, uint32_t *handle) {
    static int (*real)(int, int, uint32_t *);
    static uint32_t next;
    if (!real) real = (int (*)(int, int, uint32_t *))dlsym(RTLD_NEXT, "drmPrimeFDToHandle");
    int r = real ? real(fd, prime_fd, handle) : -1;
    if (r != 0 && is_dxgresource(prime_fd)) {
        *handle = FAKE_BASE + (next++ & 0xfffff);
        return 0;
    }
    return r;
}

int drmCloseBufferHandle(int fd, uint32_t handle) {
    static int (*real)(int, uint32_t);
    if (handle >= FAKE_BASE) return 0;
    if (!real) real = (int (*)(int, uint32_t))dlsym(RTLD_NEXT, "drmCloseBufferHandle");
    return real ? real(fd, handle) : -1;
}
