// vptr W H x y [click|right|press|release|scroll <n>] ... : absolute pointer actions on a wlroots-style compositor.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <time.h>
#include <wayland-client.h>
#include "virtual-pointer.h"
static struct zwlr_virtual_pointer_manager_v1 *mgr;
static void reg(void *d, struct wl_registry *r, uint32_t name, const char *iface, uint32_t ver) {
  if (!strcmp(iface, zwlr_virtual_pointer_manager_v1_interface.name))
    mgr = wl_registry_bind(r, name, &zwlr_virtual_pointer_manager_v1_interface, 1);
}
static void unreg(void *d, struct wl_registry *r, uint32_t name) {}
static const struct wl_registry_listener rl = { reg, unreg };
static uint32_t now(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec * 1000 + t.tv_nsec / 1000000; }
int main(int argc, char **argv) {
  if (argc < 5) return 2;
  struct wl_display *dpy = wl_display_connect(NULL);
  if (!dpy) { fprintf(stderr, "no display\n"); return 1; }
  struct wl_registry *r = wl_display_get_registry(dpy);
  wl_registry_add_listener(r, &rl, NULL);
  wl_display_roundtrip(dpy);
  if (!mgr) { fprintf(stderr, "no virtual pointer manager\n"); return 1; }
  struct zwlr_virtual_pointer_v1 *p = zwlr_virtual_pointer_manager_v1_create_virtual_pointer(mgr, NULL);
  uint32_t W = atoi(argv[1]), H = atoi(argv[2]), x = atoi(argv[3]), y = atoi(argv[4]);
  // Two motions: a single jump often never delivers enter.
  zwlr_virtual_pointer_v1_motion_absolute(p, now(), x > 2 ? x - 2 : x, y, W, H); zwlr_virtual_pointer_v1_frame(p);
  wl_display_roundtrip(dpy); usleep(30000);
  zwlr_virtual_pointer_v1_motion_absolute(p, now(), x, y, W, H); zwlr_virtual_pointer_v1_frame(p);
  wl_display_roundtrip(dpy); usleep(60000);
  for (int i = 5; i < argc; i++) {
    uint32_t b = 0x110; int press = 1, release = 1;
    if (!strcmp(argv[i], "right")) b = 0x111;
    else if (!strcmp(argv[i], "middle")) b = 0x112;
    else if (!strcmp(argv[i], "press")) release = 0;
    else if (!strcmp(argv[i], "release")) press = 0;
    else if (!strcmp(argv[i], "scroll") && i + 1 < argc) {
      int n = atoi(argv[++i]);
      zwlr_virtual_pointer_v1_axis_source(p, 0);
      zwlr_virtual_pointer_v1_axis_discrete(p, now(), 0, wl_fixed_from_int(15 * n), n);
      zwlr_virtual_pointer_v1_frame(p); wl_display_roundtrip(dpy); usleep(60000); continue;
    } else if (!strcmp(argv[i], "move") && i + 2 < argc) {
      x = atoi(argv[++i]); y = atoi(argv[++i]);
      zwlr_virtual_pointer_v1_motion_absolute(p, now(), x, y, W, H); zwlr_virtual_pointer_v1_frame(p);
      wl_display_roundtrip(dpy); usleep(40000); continue;
    }
    if (press) { zwlr_virtual_pointer_v1_button(p, now(), b, 1); zwlr_virtual_pointer_v1_frame(p); wl_display_roundtrip(dpy); usleep(50000); }
    if (release) { zwlr_virtual_pointer_v1_button(p, now(), b, 0); zwlr_virtual_pointer_v1_frame(p); wl_display_roundtrip(dpy); usleep(60000); }
  }
  zwlr_virtual_pointer_v1_destroy(p);
  wl_display_roundtrip(dpy);
  return 0;
}
