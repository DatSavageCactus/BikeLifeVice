// BikeWheelieSound 1.2.0 by DatSavageCactus, part of BikeLifeVice (GTA VI 1.0.2.1, ViceHook 0.28.1 or newer)
// Copyright (c) 2026 DatSavageCactus. All rights reserved. No edits or re-uploads without permission: see LICENSE.
//
// Held up past the game's own limit, the back tyre counts as sliding and screeches the whole time. While bike_sound says
// you are in a wheelie, this turns the game's channel for tyre skids down. The moment it ends the channel is as it was.
//
// With the clutch in, bike_sound says how high the engine revs. The sound of an engine is made from a copy of its revs and
// throttle that the game takes for each vehicle; your bike's copy gets those revs.
//
// The game throws a rider off once his bike has tipped past about straight up, protected or not, sooner when it is slow. A
// wheelie on its tail is there: during one that check says no for your bike. bike_tricks sees crashes and loop outs itself.
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <stdio.h>
#include <stdint.h>
#include <string.h>
#include <stdlib.h>
typedef void (*Handler)(const char *, const char *, void *);
static HMODULE self; static uint8_t *game; static void (*say)(const char *);
static int (*subscribe)(HMODULE, const char *, Handler, void *); static BOOL (*unsubscribe)(int); static int ids[5], hook, hook_up, hook_off, hook_tip, hook_hit;
static int (*hook_install)(HMODULE, void *, void *, void **, const void *, int); static BOOL (*hook_remove)(int);
static void (*n_init)(uint64_t), (*n_push)(uint64_t); static uint64_t *(*n_call)(void);
static float *(*find)(uint32_t); // a sound channel by the hash of its name; its volume in dB comes first
static const uint32_t SKIDS = 0x3c43e428, OTHERS[2] = { 0xbb43cb11, 0xbe023989 }; // vehicles_wheels_skids; vehicles_wheels, vehicles_wheels_loud
#define SILENT -100.0f
static float *turned; static float was; static int listed, times;
static inline int ok(const void *p) { uint64_t a = (uint64_t)p; return a > 0x10000 && a < 0x7fffffffffffull; }

static void list(void) { // once: which channels this game has
  if (listed) return; listed = 1;
  uint32_t n = *(uint32_t *)(game + 0xaa282ec); uint8_t *a = *(uint8_t **)(game + 0xaa282f8); char l[400]; float *s = find(SKIDS), *w = find(OTHERS[0]), *x = find(OTHERS[1]);
  snprintf(l, sizeof l, "BikeWheelieSound: %u sound channels; tyre skids %s %.1f dB, wheels %s, loud wheels %s", n, ok(s) ? "found," : "NOT found", ok(s) ? *s : 0.f, ok(w) ? "found" : "not found", ok(x) ? "found" : "not found"); say(l);
  if (ok(s) || !ok(a) || n > 4096) return;
  int k = snprintf(l, sizeof l, "BikeWheelieSound: channels"); // the names' hashes, to look the right one up
  for (uint32_t i = 0; i < n; i++) { k += snprintf(l + k, sizeof l - k, " %08x", *(uint32_t *)(a + 16 * i + 8)); if (k > 380 || i + 1 == n) { say(l); k = snprintf(l, sizeof l, "BikeWheelieSound: channels"); } }
}
static void back(void) { __try { if (turned && *turned == SILENT) *turned = was; } __except (EXCEPTION_EXECUTE_HANDLER) {} turned = NULL; }
static LONG my_bike(void);
static volatile LONG riding; static volatile LONG kept, kept_hit; static int kept_told;
static void on_wheelie(const char *name, const char *json, void *ctx) {
  __try {
    if (!json || strcmp(json, "true")) {
      riding = 0; back();
      if ((kept || kept_hit) && kept_told < 8) { kept_told++; char l[120]; snprintf(l, sizeof l, "BikeWheelieSound: the game wanted you off the bike in that wheelie: tipped over %ld times, hit the road %ld times", kept, kept_hit); say(l); } kept = kept_hit = 0;
      return;
    }
    if (hook_up || hook_off || hook_tip || hook_hit) riding = my_bike();
    list(); float *c = find(SKIDS); if (!ok(c)) return;
    if (turned != c) { back(); if (*c == SILENT) return; was = *c; turned = c; if (times++ < 3) say("BikeWheelieSound: tyre screech off for this wheelie"); }
    *c = SILENT;
  } __except (EXCEPTION_EXECUTE_HANDLER) { turned = NULL; }
}

// ---- the revs
static volatile LONG mine; // the bike's number in the game, 0 = none
static volatile float revs; static volatile ULONGLONG heard; static volatile LONG used; static int told;
static inline uint8_t *P(const uint8_t *p, uint32_t o) { return *(uint8_t **)(p + o); }
static LONG my_bike(void) { // on the script thread
  uint64_t e[2], *q;
  n_init(0x6471f11ff69d8a77ull); q = n_call(); e[0] = q[0]; e[1] = q[1]; if (!e[0] && !e[1]) return 0; // PLAYER_PED_ID
  n_init(0xe5d157829f6b52feull); n_push(e[0]); n_push(e[1]); n_push(0); q = n_call(); e[0] = q[0]; e[1] = q[1]; if (!e[0] && !e[1]) return 0; // GET_VEHICLE_PED_IS_USING
  uint8_t *o = ((uint8_t *(*)(const uint64_t *))(game + 0xd35050))(e); return ok(o) ? *(LONG *)(o + 0x9c) : 0;
}
static void on_revs(const char *name, const char *json, void *ctx) {
  __try {
    float v = json ? (float)strtod(json, NULL) : 0; if (!(v > 0 && v <= 1)) { mine = 0; return; }
    if (!mine) mine = my_bike();
    revs = v; heard = GetTickCount64();
    if (used && !told) { told = 1; say("BikeWheelieSound: the engine sound follows the clutch"); }
  } __except (EXCEPTION_EXECUTE_HANDLER) { mine = 0; }
}
typedef void (*Copy)(uint8_t *, float *); static Copy o_copy; // revs 0 to 1, .., throttle, throttle
static void h_copy(uint8_t *sound, float *c) {
  o_copy(sound, c);
  LONG m = mine; if (!m || GetTickCount64() - heard > 250) return;
  __try {
    uint8_t *v = P(P(sound, 0x10), 0x40); if (!ok(v)) return;
    v = ((uint8_t *(*)(uint8_t *))(game + 0x4da3240))(v); if (!ok(v) || *(LONG *)(v + 0x9c) != m) return;
    float r = revs, gas = r > 0.06f ? 1.0f : 0; c[0] = r; c[2] = c[3] = gas * (0.35f + 0.65f * r); used = 1;
  } __except (EXCEPTION_EXECUTE_HANDLER) {}
}
typedef uint8_t (*Tipped)(uint8_t *); static Tipped o_tipped;
static uint8_t h_tipped(uint8_t *v) {
  uint8_t is = o_tipped(v); LONG m = riding; if (!is || !m) return is;
  __try { if (*(LONG *)(v + 0x9c) == m) { InterlockedIncrement(&kept); return 0; } } __except (EXCEPTION_EXECUTE_HANDLER) {}
  return is;
}
// One step up: whether the rider comes off this bike now. Either of the two is enough.
typedef uint64_t (*Off)(uint8_t *, uint8_t *, float *, uint64_t); static Off o_off;
static uint64_t h_off(uint8_t *v, uint8_t *ped, float *how, uint64_t x) {
  uint64_t is = o_off(v, ped, how, x); LONG m = riding; if (!(is & 0xff) || !m) return is;
  __try { if (*(LONG *)(v + 0x9c) == m) { InterlockedIncrement(&kept); return 0; } } __except (EXCEPTION_EXECUTE_HANDLER) {}
  return is;
}
// The same question asked by everything else in the game: is this bike tipped over.
static Tipped o_tip2;
static uint8_t h_tip2(uint8_t *v) {
  uint8_t is = o_tip2(v); LONG m = riding; if (!is || !m) return is;
  __try { if (*(LONG *)(v + 0x9c) == m) { InterlockedIncrement(&kept); return 0; } } __except (EXCEPTION_EXECUTE_HANDLER) {}
  return is;
}
static const uint8_t B_TIP2[12] = {0x48,0x83,0xec,0x28,0x8a,0x81,0xfa,0,0,0,0x04,0xf9};
// His bike touched something: this throws him off when it is far from upright, as it is with the tail on the road.
typedef uint64_t (*Hit)(void *, uint8_t *, uint64_t, float, uint64_t, uint64_t, uint64_t, uint64_t, uint64_t); static Hit o_hit;
static uint64_t h_hit(void *a, uint8_t *ped, uint64_t c, float d, uint64_t e, uint64_t f, uint64_t g, uint64_t h, uint64_t i) {
  LONG m = riding;
  if (m) __try { uint8_t *v = ((uint8_t *(*)(uint32_t))(game + 0x4e58980))(*(uint32_t *)(ped + 0x9c)); if (ok(v) && *(LONG *)(v + 0x9c) == m) { InterlockedIncrement(&kept_hit); return 0; } } __except (EXCEPTION_EXECUTE_HANDLER) {}
  return o_hit(a, ped, c, d, e, f, g, h, i);
}
static const uint8_t B_HIT[19] = {0x41,0x57,0x41,0x56,0x41,0x55,0x41,0x54,0x56,0x57,0x55,0x53,0x48,0x81,0xec,0x18,0x03,0,0};
static const uint8_t B_OFF[17] = {0x56,0x57,0x55,0x53,0x48,0x83,0xec,0x28,0x48,0x89,0xcf,0x8b,0x8a,0x9c,0,0,0};
static int put_in(const char *what, uint32_t at, void *mine_, void **orig, const uint8_t *want, int n) {
  uint8_t *t = game + at; int same = !memcmp(t, want, n), jump = t[0] == 0xe9 || (t[0] == 0xff && t[1] == 0x25); // another mod's hook is fine: ours goes in front of it
  int id = same || jump ? hook_install(self, t, mine_, orig, NULL, 0) : 0;
  if (!id || !same) { char l[200]; snprintf(l, sizeof l, "BikeWheelieSound: %s: %s, it starts %02x %02x %02x %02x %02x %02x %02x %02x", what, id ? "on, over another mod's hook" : same ? "refused" : "not the code it knows", t[0], t[1], t[2], t[3], t[4], t[5], t[6], t[7]); say(l); }
  return id;
}
static const uint8_t B_TIPPED[16] = {0x56,0x57,0x53,0x48,0x83,0xec,0x40,0xc5,0xf8,0x29,0x74,0x24,0x30,0x48,0x89,0xce};
static void on_end(const char *name, const char *json, void *ctx) { back(); mine = 0; riding = 0; }
static const uint8_t B_COPY[16] = {0x41,0x57,0x41,0x56,0x56,0x57,0x55,0x53,0x48,0x83,0xec,0x28,0x48,0x8b,0x41,0x10};
static const uint8_t B_OBJ[8] = {0x56,0x48,0x83,0xec,0x20,0xe8,0x76,0x22}, B_VEH[5] = {0xe9,0x0b,0,0,0};
static const uint8_t B_FIND[13] = {0x56,0x31,0xc0,0x85,0xc9,0x74,0x4b,0x8b,0x15,0xef,0xd3,0x81,0x05};
static void unload(void) { back(); mine = 0; riding = 0; if (hook) hook_remove(hook); if (hook_up) hook_remove(hook_up); if (hook_off) hook_remove(hook_off); if (hook_tip) hook_remove(hook_tip); if (hook_hit) hook_remove(hook_hit); if (hook || hook_up || hook_off || hook_tip || hook_hit) Sleep(30); hook = hook_up = hook_off = hook_tip = hook_hit = 0; for (int i = 0; i < 5; i++) if (ids[i]) { unsubscribe(ids[i]); ids[i] = 0; } }
__declspec(dllexport) void ViceHookOnLoad(void) {
  if (ids[0]) return; HMODULE v = GetModuleHandleA("ViceHook.dll"); if (!v) return;
  uint8_t *(*base)(void) = (void *)GetProcAddress(v, "getGameBase"); say = (void *)GetProcAddress(v, "logLine");
  subscribe = (void *)GetProcAddress(v, "eventSubscribe"); unsubscribe = (void *)GetProcAddress(v, "eventUnsubscribe");
  if (!say) return; if (!base || !subscribe || !unsubscribe) { say("BikeWheelieSound: needs a newer ViceHook, off"); return; }
  game = base(); if (!game) return; if (memcmp(game + 0x520aef0, B_FIND, 13)) { say("BikeWheelieSound: not the game build it knows, off"); return; }
  find = (void *)(game + 0x520aef0);
  ids[0] = subscribe(self, "bikelifevice.wheelie", on_wheelie, NULL); ids[1] = subscribe(self, "left_vehicle", on_end, NULL);
  ids[2] = subscribe(self, "player_died", on_end, NULL); ids[3] = subscribe(self, "mods_reloading", on_end, NULL);
  hook_install = (void *)GetProcAddress(v, "hookInstall"); hook_remove = (void *)GetProcAddress(v, "hookRemove");
  n_init = (void *)GetProcAddress(v, "nativeInit"); n_push = (void *)GetProcAddress(v, "nativePush64"); n_call = (void *)GetProcAddress(v, "nativeCall");
  if (hook_install && hook_remove && n_init && n_push && n_call && !memcmp(game + 0xd35050, B_OBJ, 8) && !memcmp(game + 0x4da3240, B_VEH, 5)) {
    hook = hook_install(self, game + 0x83e8e0, h_copy, (void **)&o_copy, B_COPY, 16);
    hook_up = put_in("flip check", 0x1095b50, h_tipped, (void **)&o_tipped, B_TIPPED, 16);
    hook_off = put_in("coming off", 0x560a20, h_off, (void **)&o_off, B_OFF, 17);
    hook_tip = put_in("tipped over", 0x1095b20, h_tip2, (void **)&o_tip2, B_TIP2, 12);
    hook_hit = put_in("hitting the road", 0x3bafdf0, h_hit, (void **)&o_hit, B_HIT, 19);
  }
  { char l[120]; snprintf(l, sizeof l, "BikeWheelieSound: staying on: flip %d, coming off %d, tipped %d, hitting the road %d", !!hook_up, !!hook_off, !!hook_tip, !!hook_hit); say(l); }
  if (hook) ids[4] = subscribe(self, "bikelifevice.revs", on_revs, NULL);
  say(!ids[0] ? "BikeWheelieSound: could not listen, off" : hook ? "BikeWheelieSound 1.2.0: on, with revs" : "BikeWheelieSound 1.2.0: on, but could not reach the engine sound");
}
BOOL WINAPI DllMain(HINSTANCE m, DWORD why, LPVOID r) {
  if (why == DLL_PROCESS_ATTACH) { self = m; DisableThreadLibraryCalls(m); } else if (why == DLL_PROCESS_DETACH && !r) unload();
  return TRUE;
}
