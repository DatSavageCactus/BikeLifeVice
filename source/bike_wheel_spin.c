// BikeWheelSpin 1.2.0-test58 by DatSavageCactus, part of BikeLifeVice (GTA VI 1.0.2.1, ViceHook 0.28.1 or newer)
// Copyright (c) 2026 DatSavageCactus. All rights reserved. No edits or re-uploads without permission: see LICENSE.
//
// With the back wheel off the road the throttle spins it up, ready for the wheelie. No native turns a wheel, so bike_tricks
// says each frame how fast (bikelifevice.spin, radians a second) and this writes it into the back wheel of the bike you are
// on. It only ever speeds the wheel up. A frame without the message and it leaves the wheel alone.
//
// Where a wheel keeps its speed, size and drive, and how to find the wheels, is ViceHook's own research (its wheels.cpp and
// handling.cpp, github.com/0x000NULL/vicehook, and Kerosene's before it).
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <stdio.h>
#include <stdint.h>
#include <string.h>
#include <stdlib.h>
#include <math.h>
typedef void (*Handler)(const char *, const char *, void *);
static HMODULE self; static uint8_t *game; static void (*say)(const char *);
static int (*subscribe)(HMODULE, const char *, Handler, void *); static BOOL (*unsubscribe)(int); static int ids[4];
static void (*n_init)(uint64_t), (*n_push)(uint64_t); static uint64_t *(*n_call)(void);
static uint8_t *(*object_of)(const uint64_t *), *(*wheels_of)(uint32_t), *(*wheel_by)(uint8_t *, uint32_t);
enum { DRIVE = 0x8, TURNS = 0x14, RADIUS = 0xa7c, GRIP = 0xb08, FLAGS = 0x1198 }; // in a wheel
static inline int ok(const void *p) { uint64_t a = (uint64_t)p; return a > 0x10000 && a < 0x7fffffffffffull; }
static inline float F(const uint8_t *p, uint32_t o) { return *(const float *)(p + o); }

static uint8_t *back, *other; static float wrote, top, held; static int frames, seen, told, told_none; static ULONGLONG last;

static uint8_t *back_wheel(uint8_t **second) { // on the script thread; null when there is no bike or its wheels don't read like wheels
  uint64_t e[2], *q; *second = NULL;
  n_init(0x6471f11ff69d8a77ull); q = n_call(); e[0] = q[0]; e[1] = q[1]; if (!e[0] && !e[1]) return NULL; // PLAYER_PED_ID
  n_init(0xe5d157829f6b52feull); n_push(e[0]); n_push(e[1]); n_push(0); q = n_call(); e[0] = q[0]; e[1] = q[1]; if (!e[0] && !e[1]) return NULL; // GET_VEHICLE_PED_IS_USING
  uint8_t *o = object_of(e); if (!ok(o)) return NULL;
  uint8_t *all = wheels_of(*(uint32_t *)(o + 0x9c)); if (!ok(all)) return NULL;
  uint8_t *w[8], *pick = NULL; int n = 0;
  for (uint32_t tag = 0x1e; tag < 0x26; tag++) {
    uint8_t *x = wheel_by(all, tag); int dup = 0; if (!ok(x)) continue;
    for (int i = 0; i < n; i++) dup |= w[i] == x;
    if (dup) continue;
    float g = F(x, GRIP), r = F(x, RADIUS), t = F(x, TURNS);
    if (!(g > 0 && g < 10) || !(r > 0.15f && r < 0.8f) || !(fabsf(t) < 2000)) {
      if (told_none++ < 3) { char l[160]; snprintf(l, sizeof l, "BikeWheelSpin: wheel %u doesn't read like a wheel: grip %g, radius %g, turning %g", tag, g, r, t); say(l); }
      return NULL;
    }
    w[n++] = x;
  }
  uint64_t key = 0; if (n == 4) { n_init(0x6def2c9a2589560cull); n_push(e[0]); n_push(e[1]); key = n_call()[0]; } // GET_ENTITY_MODEL
  if (key == 0xf72d33977c9e3bbbull) { // blazer4, the Street Blazer, and nothing else with four wheels. Both back wheels: the two driven ones, or the last two if all or none are driven
    int d[4], many = 0; for (int i = 0; i < 4; i++) if (w[i][FLAGS] & 0x10) d[many++] = i;
    if (many != 2) { d[0] = 2; d[1] = 3; }
    if (seen++ < 3) for (int i = 0; i < 4; i++) { char l[140]; snprintf(l, sizeof l, "BikeWheelSpin: quad wheel %d: radius %.2f drive %.2f driven %d turning %.1f%s", i + 1, F(w[i], RADIUS), F(w[i], DRIVE), !!(w[i][FLAGS] & 0x10), F(w[i], TURNS), i == d[0] || i == d[1] ? ", a back one" : ""); say(l); }
    *second = w[d[1]]; return w[d[0]];
  }
  if (n != 2) { if (told_none++ < 3) { char l[100]; snprintf(l, sizeof l, "BikeWheelSpin: %d wheels, not a bike", n); say(l); } return NULL; }
  int a = (w[0][FLAGS] & 0x10) != 0, b = (w[1][FLAGS] & 0x10) != 0;
  pick = a != b ? w[a ? 0 : 1] : w[1]; // the driven one; the front one comes first otherwise
  if (seen++ < 3) {
    char l[260]; snprintf(l, sizeof l, "BikeWheelSpin: wheels: radius %.2f drive %.2f driven %d turning %.1f; radius %.2f drive %.2f driven %d turning %.1f; the back one is number %d",
      F(w[0], RADIUS), F(w[0], DRIVE), a, F(w[0], TURNS), F(w[1], RADIUS), F(w[1], DRIVE), b, F(w[1], TURNS), pick == w[0] ? 1 : 2); say(l);
  }
  return pick;
}
static void stop(void) {
  if (frames > 5 && told++ < 30) {
    char l[180]; snprintf(l, sizeof l, "BikeWheelSpin: spun the back wheel for %d frames, up to %.0f rad/s; from one frame to the next the game left %.0f%% of it", frames, top, 100 * held / (frames - 1)); say(l);
  }
  back = other = NULL; wrote = top = held = 0; frames = 0;
}
static void on_spin(const char *name, const char *json, void *ctx) {
  __try {
    static int heard; if (!heard) { heard = 1; char l[120]; snprintf(l, sizeof l, "BikeWheelSpin: first message: %.60s", json ? json : "nothing"); say(l); }
    float want = json ? (float)strtod(json, NULL) : 0;
    if (!(want > 0.5f && want <= 200)) { stop(); return; }
    ULONGLONG now = GetTickCount64(); if (now - last > 250) stop(); last = now;
    uint8_t *w2, *w = back_wheel(&w2); if (!w) { stop(); return; } // looked up each time: a bike can be gone from one frame to the next
    if (w != back || w2 != other) { stop(); back = w; other = w2; }
    float is = F(w, TURNS);
    if (frames && wrote > 1) held += is / wrote;
    frames++;
    if (is < want) *(float *)(w + TURNS) = want;
    if (w2 && F(w2, TURNS) < want) *(float *)(w2 + TURNS) = want;
    wrote = is < want ? want : is; if (wrote > top) top = wrote;
  } __except (EXCEPTION_EXECUTE_HANDLER) { back = NULL; frames = 0; }
}
static void on_end(const char *name, const char *json, void *ctx) { stop(); }

static uint8_t *find(uint8_t *from, int n, const char *b, int len) { for (int i = 0; i + len <= n; i++) if (!memcmp(from + i, b, len)) return from + i; return NULL; }
#define FIND(from, n, lit) find(from, n, lit, sizeof(lit) - 1)
static uint8_t *rel(uint8_t *call) { return call + 5 + *(int32_t *)(call + 1); }
static const char *look_up(void) { // reads the game's wheel functions out of IS_VEHICLE_TYRE_BURST; what is wrong, or null
  static const uint8_t B_OBJ[8] = {0x56,0x48,0x83,0xec,0x20,0xe8,0x76,0x22};
  if (memcmp(game + 0xd35050, B_OBJ, 8)) return "not the game build it knows";
  object_of = (void *)(game + 0xd35050);
  uint8_t *p = FIND(game + 0x4a8aaf0, 0x60, "\xC5\xF8\x29\x01\xE8"); if (!p) return "the tyre native has changed";
  p = FIND(rel(p + 4), 0x60, "\x8B\x88\x9C\x00\x00\x00\xE8"); if (!p) return "the tyre function has changed";
  wheels_of = (void *)rel(p + 6);
  p = FIND(p + 11, 0x30, "\x48\x89\xC1\xE8"); if (!p) return "the tyre function has changed further on";
  wheel_by = (void *)rel(p + 3);
  return memcmp((void *)wheel_by, "\x41\x89\xD0\x41\x8D\x40\xE2", 7) ? "the wheel function has changed" : NULL;
}
static void unload(void) { for (int i = 0; i < 4; i++) if (ids[i]) { unsubscribe(ids[i]); ids[i] = 0; } }
__declspec(dllexport) void ViceHookOnLoad(void) {
  if (ids[0]) return; HMODULE v = GetModuleHandleA("ViceHook.dll"); if (!v) return;
  uint8_t *(*base)(void) = (void *)GetProcAddress(v, "getGameBase"); say = (void *)GetProcAddress(v, "logLine");
  subscribe = (void *)GetProcAddress(v, "eventSubscribe"); unsubscribe = (void *)GetProcAddress(v, "eventUnsubscribe");
  n_init = (void *)GetProcAddress(v, "nativeInit"); n_push = (void *)GetProcAddress(v, "nativePush64"); n_call = (void *)GetProcAddress(v, "nativeCall");
  if (!say) return; if (!base || !subscribe || !unsubscribe || !n_init || !n_push || !n_call) { say("BikeWheelSpin: needs a newer ViceHook, off"); return; }
  game = base(); if (!game) return;
  const char *why; __try { why = look_up(); } __except (EXCEPTION_EXECUTE_HANDLER) { why = "the game's code could not be read"; }
  if (why) { char l[120]; snprintf(l, sizeof l, "BikeWheelSpin: %s, off", why); say(l); return; }
  ids[0] = subscribe(self, "bikelifevice.spin", on_spin, NULL); ids[1] = subscribe(self, "left_vehicle", on_end, NULL);
  ids[2] = subscribe(self, "player_died", on_end, NULL); ids[3] = subscribe(self, "mods_reloading", on_end, NULL);
  say(ids[0] ? "BikeWheelSpin 1.2.0-test58: on" : "BikeWheelSpin: could not listen, off");
}
BOOL WINAPI DllMain(HINSTANCE m, DWORD why, LPVOID r) {
  if (why == DLL_PROCESS_ATTACH) { self = m; DisableThreadLibraryCalls(m); } else if (why == DLL_PROCESS_DETACH && !r) unload();
  return TRUE;
}
