// BikeLifeVice 1.4.0-test63 by DatSavageCactus: the plugin (GTA VI 1.0.2.1, ViceHook 0.28.1 or newer)
// Copyright (c) 2026 DatSavageCactus. MIT License, see LICENSE.
//
// One plugin with everything of the mod that needs one. Each part is in its own file and still writes to ViceHook.log
// under its own name: the clothes, quick bones, the still pose, the plates, the wheelie sound and the wheel spin.
// The scripts in scripts\BikeLifeVice ask whether it is there (bikelifevice.hello), and do nothing without it.
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <stdio.h>
#include <string.h>
#include "bikelifevice.h"
HMODULE self;
static void (*say)(const char *);
static int (*subscribe)(HMODULE, const char *, void (*)(const char *, const char *, void *), void *); static BOOL (*unsubscribe)(int); static BOOL (*emit)(const char *, const char *);
static int hello, on;
static void on_hello(const char *name, const char *json, void *ctx) { emit("bikelifevice.here", "1"); }
// Up to 1.3.0 these were six plugins and three scripts. Next to those everything would happen twice, so then this stays off.
static const char *const OLD[] = { "BikeRiderCloth.asi", "BikeRiderFast.asi", "BikeRiderStill.asi", "BikeTailTidy.asi", "BikeWheelieSound.asi", "BikeWheelSpin.asi",
  "scripts\\bike_rider\\main.lua", "scripts\\bike_sound\\main.lua" };
static const char *old_one(void) {
  char f[MAX_PATH + 40]; DWORD n = GetModuleFileNameA(self, f, MAX_PATH); char *d = n && n < MAX_PATH ? strrchr(f, '\\') : NULL; if (!d) return NULL;
  for (int i = 0; i < (int)(sizeof OLD / sizeof *OLD); i++) { strcpy(d + 1, OLD[i]); if (GetFileAttributesA(f) != INVALID_FILE_ATTRIBUTES) return OLD[i]; }
  return NULL;
}
__declspec(dllexport) void ViceHookOnLoad(void) {
  if (on) return; HMODULE v = GetModuleHandleA("ViceHook.dll"); if (!v) return;
  say = (void *)GetProcAddress(v, "logLine"); if (!say) return;
  subscribe = (void *)GetProcAddress(v, "eventSubscribe"); unsubscribe = (void *)GetProcAddress(v, "eventUnsubscribe"); emit = (void *)GetProcAddress(v, "eventEmit");
  if (!subscribe || !unsubscribe || !emit) { say("BikeLifeVice: needs ViceHook 0.28.1 or newer, off"); return; }
  const char *old = old_one();
  if (old) { char l[160]; snprintf(l, sizeof l, "BikeLifeVice: %s from an older version is still there, delete it. Off until then", old); say(l); return; }
  on = 1; // the same order as when they were plugins of their own
  cloth_load(); fast_load(); still_load(); tidy_load(); sound_load(); spin_load();
  hello = subscribe(self, "bikelifevice.hello", on_hello, NULL);
  say("BikeLifeVice 1.4.0-test63: all parts loaded");
}
BOOL WINAPI DllMain(HINSTANCE m, DWORD why, LPVOID r) {
  if (why == DLL_PROCESS_ATTACH) { self = m; DisableThreadLibraryCalls(m); }
  else if (why == DLL_PROCESS_DETACH && !r && on) { // the still pose before the clothes: it stands in their way in
    if (hello) unsubscribe(hello);
    spin_unload(); sound_unload(); tidy_unload(); still_unload(); fast_unload(); cloth_unload();
  }
  return TRUE;
}
