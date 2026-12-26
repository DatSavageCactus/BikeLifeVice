// The parts of BikeLifeVice.asi. Copyright (c) 2026 DatSavageCactus. MIT License, see LICENSE.
#pragma once
#include <windows.h>
#include <stdint.h>
extern HMODULE self; // BikeLifeVice.asi: ViceHook wants to know whose hooks and events they are
void cloth_load(void), fast_load(void), still_load(void), tidy_load(void), sound_load(void), spin_load(void);
void cloth_unload(void), fast_unload(void), still_unload(void), tidy_unload(void), sound_unload(void), spin_unload(void);
// What bike_rider_still.c needs from bike_rider_cloth.c
typedef struct { int wrist, helper, seen, known; float q[4], p[3]; } Watch;
void *volatile *cloth_fill(void);
Watch *cloth_watches(SRWLOCK **lock, uint8_t **skeleton);
