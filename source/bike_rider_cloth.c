// BikeRiderCloth.asi, part of BikeLifeVice 1.1.2 by DatSavageCactus
// Copyright (c) 2026 DatSavageCactus. MIT License, see LICENSE.
//
// Makes the rider's clothes and watch follow him when the mod moves him.
//
// The game works out loose clothes from a pose that doesn't have ViceHook's bone moves in it, so when
// he stands on the seat or puts a foot down, his clothes still hang on a man who is sitting. This hands them the same moves.
//
// 1.1.0 wrote into the game's own pose and had to skip every bone that shares a slot with another one,
// so part of his clothes stayed behind and stretched. Now each clothes update gets a private copy of the
// pose with a slot for each moved bone, and the game's own data is only read.
// It does nothing at all unless the mod is moving him.
//
// Where the game keeps these things in build 1.0.2.1 was first worked out by the VI-Emotes project
// (github.com/skicarver522/VI-Emotes, MIT License). Thank you to them.
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <stdio.h>
#include <math.h>
#include <stdint.h>
#include <string.h>
#include "bikelifevice.h"

// ---- working on a pose
typedef struct { uint32_t tag; int index; float q[4]; float move[3]; uint8_t has_q, has_move; } Bone;
typedef struct { float q[4], t[4]; } Rest; // a bone as the skeleton has it, when the pose says nothing

enum { HEAD = 0x20, ENTRY = 12, ROT = 2, MOVE = 0 }; // table: header, then six 16-bit numbers a bone

static inline uint16_t rd16(const uint8_t *p) { uint16_t v; memcpy(&v, p, 2); return v; }
static inline void wr16(uint8_t *p, uint16_t v) { memcpy(p, &v, 2); }
static inline int unset(const uint8_t *v) { static const uint8_t f[16] = {255,255,255,255,255,255,255,255,255,255,255,255,255,255,255,255}; return !memcmp(v, f, 16); }
static inline void qmul(const float a[4], const float b[4], float o[4]) {
  float x = a[3]*b[0] + a[0]*b[3] + a[1]*b[2] - a[2]*b[1];
  float y = a[3]*b[1] - a[0]*b[2] + a[1]*b[3] + a[2]*b[0];
  float z = a[3]*b[2] + a[0]*b[1] - a[1]*b[0] + a[2]*b[3];
  float w = a[3]*b[3] - a[0]*b[0] - a[1]*b[1] - a[2]*b[2];
  o[0]=x; o[1]=y; o[2]=z; o[3]=w;
}
// How many bones use the same slot as this one.
static inline int sharing(const uint8_t *table, int count, int bone, int field) {
  uint16_t s = rd16(table + HEAD + bone*ENTRY + field) & 0x7fff; int n = 0;
  for (int i = 0; i < count; i++) if ((rd16(table + HEAD + i*ENTRY + field) & 0x7fff) == s) n++;
  return n;
}
// table and values are private copies; each moved bone gets a slot of its own after the values.
// Returns the bytes of values now in use, or 0 if it can't be done.
static uint32_t apply(uint8_t *table, int count, uint8_t *values, uint32_t used, uint32_t room,
                      const Bone *b, int n, const Rest *rest, int *done, int *skipped) {
  used = (used + 15) & ~15u; *done = *skipped = 0;
  for (int i = 0; i < n; i++) {
    int k = b[i].index;
    if (!b[i].has_q && !b[i].has_move) continue;
    if (k < 0 || k >= count) { *skipped += b[i].has_q + b[i].has_move; continue; }
    for (int part = 0; part < 2; part++) {
      if (part ? !b[i].has_move : !b[i].has_q) continue;
      uint8_t *e = table + HEAD + k*ENTRY + (part ? MOVE : ROT);
      uint16_t was = rd16(e); uint32_t from = (was & 0x7fffu) * 4u;
      if (from + 16 > used || used + 16 > room || used / 4 > 0x7fff) return 0;
      float v[4];
      if (unset(values + from)) memcpy(v, part ? rest[i].t : rest[i].q, 16); else memcpy(v, values + from, 16);
      if (part) { for (int c = 0; c < 3; c++) v[c] += b[i].move[c]; }
      else {
        float o[4]; qmul(v, b[i].q, o);
        float d = v[0]*o[0] + v[1]*o[1] + v[2]*o[2] + v[3]*o[3];
        for (int c = 0; c < 4; c++) v[c] = d < 0 ? -o[c] : o[c];
      }
      memcpy(values + used, v, 16);
      wr16(e, (uint16_t)((was & 0x8000u) | (used / 4)));
      used += 16; ++*done;
    }
  }
  return used;
}

// ---- the game and ViceHook

typedef struct { uint64_t a, b; } Ent; // ViceHook passes an entity as 16 bytes, by address
typedef int (*RotSet)(const Ent *, uint32_t, float, float, float);
typedef void (*Clear)(const Ent *, uint32_t);
typedef int (*MoveSet)(const Ent *, uint32_t, float, float, float, float, float, float);
typedef uint64_t (*Update)(uint8_t *);
typedef void (*Fill)(void *, void *, const uint8_t *, const uint8_t **);
typedef int (*HookInstall)(HMODULE, void *, void *, void **, const void *, int);
typedef void (*HookRemove)(int);

#define MAXB 64
#define TABLE_ROOM 0x10000
#define VALUE_ROOM 0x24000
static uint8_t *game;
static void (*say)(const char *);
static HookInstall hook_install; static HookRemove hook_remove;
static int hooks[7];
static RotSet o_rot; static Clear o_rot_clear, o_move_clear; static MoveSet o_move; static Update o_update; static Fill o_fill;
static void *(*ent_ptr)(const Ent *); static uint8_t *(*ent_skel)(void *); static int (*ent_bone)(void *, uint32_t);

static SRWLOCK lock = SRWLOCK_INIT;
static Ent who; static uint8_t *skel; static ULONGLONG looked;
static Bone bones[MAXB]; static int nbones;
static volatile LONG active; // any of his bones is moved or turned
static uint32_t s_updates, s_done, s_skipped, s_failed, s_lines, s_told; static ULONGLONG s_when;
static uint64_t told[4];

typedef struct { const uint8_t *values; uint64_t key; uint32_t size; uint8_t *skel; int n; Bone b[MAXB]; uint8_t *table, *vals; const uint8_t *swap; int used, done, skipped, failed; } Job;
static __thread Job *job;

static int ok(const void *p) { uintptr_t v = (uintptr_t)p; return v >= 0x10000 && v < 0x7fffffffffffull; }
#define P(p, o) (*(uint8_t **)((uint8_t *)(p) + (o)))
#define U32(p, o) (*(uint32_t *)((uint8_t *)(p) + (o)))
#define U64(p, o) (*(uint64_t *)((uint8_t *)(p) + (o)))

static uint64_t mix(uint64_t x, uint64_t y) {
  uint64_t a = (x + 0x651e95c4d06fbfb1ull) ^ y; a *= 0x9ddfea08eb382d69ull;
  uint64_t b = (a >> 47) ^ (y ^ a); b *= 0x9ddfea08eb382d69ull;
  return ((b >> 47) ^ b) * 0x9ddfea08eb382d69ull;
}

static void refresh(void) {
  int act = 0;
  for (int i = 0; i < nbones; i++)
    // Half a degree is too little to see, so switching over there doesn't show.
    if (bones[i].has_q && fabsf(bones[i].q[0]) + fabsf(bones[i].q[1]) + fabsf(bones[i].q[2]) > 0.004f) act = 1;
    else if (bones[i].has_move && fabsf(bones[i].move[0]) + fabsf(bones[i].move[1]) + fabsf(bones[i].move[2]) > 0.02f) act = 1;
  active = act;
}
// His watch doesn't hang on his arm. It hangs on a helper bone that is fixed to his body, and the game's own
// animation puts that helper where it expects his wrist. So when his arm is moved, the watch stays behind.
// While the game has him to itself this learns how the helper sits on the wrist. While he is moved it puts the
// helper back there, with everything that hangs on it, as soon as the game has worked out his bones.
typedef uint8_t (*PoseJob)(uint8_t *);
static PoseJob o_pose;
static const uint32_t WRIST[2] = { 0x9D9C3D20, 0x0C818530 }; // the last bone of each forearm
// Watch: see bikelifevice.h. q, p: the helper as the wrist sees it
static Watch watch[2] = { { -1, -1 }, { -1, -1 } };
static uint8_t *w_skel; static ULONGLONG w_moved; static SRWLOCK w_lock = SRWLOCK_INIT;
static uint32_t w_n, w_lines; static float w_off, w_worst, w_left, w_turn; static ULONGLONG w_when;
static void qconj(const float *a, float *o) { o[0] = -a[0]; o[1] = -a[1]; o[2] = -a[2]; o[3] = a[3]; }
static void qspin(const float *q, const float *v, float *o) {
  float t[3] = { 2*(q[1]*v[2]-q[2]*v[1]), 2*(q[2]*v[0]-q[0]*v[2]), 2*(q[0]*v[1]-q[1]*v[0]) };
  float r[3] = { v[0]+q[3]*t[0]+q[1]*t[2]-q[2]*t[1], v[1]+q[3]*t[1]+q[2]*t[0]-q[0]*t[2], v[2]+q[3]*t[2]+q[0]*t[1]-q[1]*t[0] };
  memcpy(o, r, 12);
}
static float gap(const float *a, const float *b) { float x = a[0]-b[0], y = a[1]-b[1], z = a[2]-b[2]; return sqrtf(x*x + y*y + z*z); }
// Where the helper should be: on the wrist, the way it was learned.
static void on_wrist(const Watch *w, const float *wrist, float *q, float *p) {
  qmul(wrist, w->q, q); qspin(wrist, w->p, p); for (int i = 0; i < 3; i++) p[i] += wrist[4 + i];
}
typedef struct { uint8_t *own, *all; const int16_t *slot, *parent; int n; } Pose;
static int pose_of(uint8_t *sk, Pose *o) {
  uint8_t *m = P(sk, 0); int n = (int)U32(sk, 0x1d4), k = (int)U32(sk, 0x1d8);
  if (!ok(m) || n < 2 || n > 4000 || k < 2 || k > 4000) return 0;
  o->own = m; o->all = m + k * 0x30 + 0x30; o->slot = (int16_t *)(m + k * 0x60 + 0x30); o->parent = o->slot + n; o->n = n;
  return 1;
}
static float *at(const Pose *o, int i) { return i >= 0 && i < o->n && o->slot[i] >= 0 && o->slot[i] < o->n ? (float *)(o->all + o->slot[i] * 0x30) : NULL; }
static void learn(const Pose *o, Watch *w) {
  float *a = at(o, w->wrist), *root = at(o, 0); if (!a || !root) return;
  if (w->helper < 0 || w->seen < 30) { // the bone right on his body, not on his arm, that stays at the wrist
    int best = -1; float d = 0.06f;
    for (int i = 1; i < o->n; i++) if (o->parent[i] == 0 && i != w->wrist) { float *b = at(o, i); if (b && gap(a + 4, b + 4) < d) { d = gap(a + 4, b + 4); best = i; } }
    if (best < 0 || best != w->helper) { w->helper = best; w->seen = 0; w->known = 0; return; }
    if (++w->seen < 30) return;
  }
  float *b = at(o, w->helper); if (!b || gap(a + 4, b + 4) > 0.08f) return;
  float back[4], v[3] = { b[4]-a[4], b[5]-a[5], b[6]-a[6] }; qconj(a, back); qmul(back, b, w->q); qspin(back, v, w->p); w->known = 1;
}
static void put_on(const Pose *o, const Watch *w) {
  float *a = at(o, w->wrist), *b = at(o, w->helper), *root = at(o, 0); if (!w->known || !a || !b || !root || o->parent[w->helper] != 0) return;
  float q[4], p[3], back[4], turn[4], was[3]; on_wrist(w, a, q, p); memcpy(was, b + 4, 12);
  if (!(gap(p, was) < 3)) return; // that far in the two hand drag
  qconj(b, back); qmul(q, back, turn);
  float off = gap(p, was), deg = 2 * acosf(fminf(1, fabsf(turn[3]))) * 57.29578f; w_n++; w_off += off; if (off > w_worst) w_worst = off; if (deg > w_turn) w_turn = deg;
  static uint8_t mark[4000]; memset(mark, 0, o->n); mark[w->helper] = 1;
  for (int i = w->helper; i < o->n; i++) {
    if (i != w->helper) { int up = o->parent[i]; if (up < 0 || up >= i || !mark[up]) continue; mark[i] = 1; }
    float *x = at(o, i); if (!x) continue;
    float t[4], v[3] = { x[4]-was[0], x[5]-was[1], x[6]-was[2] }; qmul(turn, x, t); memcpy(x, t, 16); qspin(turn, v, v);
    for (int k = 0; k < 3; k++) x[4 + k] = v[k] + p[k];
  }
  // the same again as his body sees it, for whatever reads that
  float *l = (float *)(o->own + o->slot[w->helper] * 0x30), v[3] = { p[0]-root[4], p[1]-root[5], p[2]-root[6] }, t[4];
  qconj(root, back); qmul(back, q, t); memcpy(l, t, 16); qspin(back, v, v); memcpy(l + 4, v, 12);
}
static uint8_t h_pose(uint8_t *c) {
  uint8_t *sk = ok(c) ? P(c, 0x30) : NULL; uint8_t r = o_pose(c);
  if (!ok(sk) || sk != skel) return r;
  AcquireSRWLockExclusive(&w_lock);
  __try {
    Pose o; ULONGLONG now = GetTickCount64();
    if (active) w_moved = now;
    if (sk == w_skel && pose_of(sk, &o)) for (int i = 0; i < 2; i++) if (watch[i].wrist > 0) {
      if (active) put_on(&o, &watch[i]); else if (now - w_moved > 300) learn(&o, &watch[i]);
    }
  } __except (EXCEPTION_EXECUTE_HANDLER) { }
  ReleaseSRWLockExclusive(&w_lock);
  return r;
}
// The clothes are worked out after his bones, so this sees whether anything moved the watch again. For the log.
static void look_watch(uint8_t *sk) {
  char l[260]; int tell = 0;
  AcquireSRWLockExclusive(&w_lock);
  __try {
    Pose o; if (sk == w_skel && pose_of(sk, &o)) for (int i = 0; i < 2; i++) if (watch[i].known) {
      float *a = at(&o, watch[i].wrist), *b = at(&o, watch[i].helper), q[4], p[3]; if (a && b) { on_wrist(&watch[i], a, q, p); float d = gap(p, b + 4); if (d > w_left) w_left = d; }
    }
    ULONGLONG now = GetTickCount64();
    if (w_lines < 4 && now - w_when > 5000) {
      snprintf(l, sizeof l, "BikeRiderCloth: watch bones L %d (known %d, %.1f %.1f %.1f cm from the wrist) R %d; put back %u times, was off by %.1f cm on average, %.1f at worst, turned %.0f; still off afterwards by up to %.2f cm",
        watch[0].helper, watch[0].known, watch[0].p[0]*100, watch[0].p[1]*100, watch[0].p[2]*100, watch[1].helper, w_n, w_n ? w_off / w_n * 100 : 0, w_worst * 100, w_turn, w_left * 100);
      w_when = now; w_lines++; w_n = 0; w_off = w_worst = w_left = w_turn = 0; tell = 1;
    }
  } __except (EXCEPTION_EXECUTE_HANDLER) { }
  ReleaseSRWLockExclusive(&w_lock);
  if (tell) say(l);
}
static void meet(void *ent, uint8_t *sk) { // script thread, no locks held
  if (!ent || !ok(sk) || sk == w_skel) return;
  int a = ent_bone(ent, WRIST[0]), b = ent_bone(ent, WRIST[1]);
  AcquireSRWLockExclusive(&w_lock);
  memset(watch, 0, sizeof watch); watch[0].wrist = a; watch[1].wrist = b; watch[0].helper = watch[1].helper = -1; w_moved = GetTickCount64(); w_skel = sk;
  ReleaseSRWLockExclusive(&w_lock);
}
// Called with the lock held, from the script thread.
static Bone *slot(const Ent *e, uint32_t tag, void *ent, uint8_t *sk) {
  if (e->a != who.a || e->b != who.b || (sk && sk != skel)) { who = *e; nbones = 0; skel = sk; }
  for (int i = 0; i < nbones; i++) if (bones[i].tag == tag) return &bones[i];
  if (nbones == MAXB || !ent) return NULL;
  Bone *b = &bones[nbones]; memset(b, 0, sizeof *b);
  b->tag = tag; b->index = ent_bone(ent, tag); b->q[3] = 1; nbones++;
  return b;
}
// Looking him up again four times a second is enough while the same bones keep moving.
static int fresh(const Ent *e, uint32_t tag) {
  int f = 0; AcquireSRWLockShared(&lock);
  if (e->a == who.a && e->b == who.b && skel && GetTickCount64() - looked < 250) for (int i = 0; i < nbones; i++) if (bones[i].tag == tag) f = 1;
  ReleaseSRWLockShared(&lock); return f;
}
static void find(const Ent *e, uint32_t tag, void **ent, uint8_t **sk) {
  *ent = NULL; *sk = NULL; if (fresh(e, tag)) return;
  looked = GetTickCount64(); *ent = ent_ptr(e); *sk = ok(*ent) ? ent_skel(*ent) : NULL; if (!ok(*ent)) *ent = NULL;
}

static int h_rot(const Ent *e, uint32_t tag, float x, float y, float z) {
  Ent id = *e; int r = o_rot(e, tag, x, y, z);
  if (!r) return r;
  const float h = 3.14159265f / 360.0f;
  float a[4] = { sinf(x*h), 0, 0, cosf(x*h) }, b[4] = { 0, sinf(y*h), 0, cosf(y*h) }, c[4] = { 0, 0, sinf(z*h), cosf(z*h) }, t[4], q[4];
  qmul(a, b, t); qmul(t, c, q);
  void *ent; uint8_t *sk; find(&id, tag, &ent, &sk); meet(ent, sk);
  AcquireSRWLockExclusive(&lock);
  Bone *s = slot(&id, tag, ent, sk); if (s) { memcpy(s->q, q, 16); s->has_q = 1; }
  refresh();
  ReleaseSRWLockExclusive(&lock);
  return r;
}
static int h_move(const Ent *e, uint32_t tag, float x, float y, float z, float sx, float sy, float sz) {
  Ent id = *e; int r = o_move(e, tag, x, y, z, sx, sy, sz);
  if (!r) return r;
  void *ent; uint8_t *sk; find(&id, tag, &ent, &sk); meet(ent, sk);
  AcquireSRWLockExclusive(&lock);
  Bone *s = slot(&id, tag, ent, sk); if (s) { s->move[0] = x; s->move[1] = y; s->move[2] = z; s->has_move = 1; }
  refresh();
  ReleaseSRWLockExclusive(&lock);
  return r;
}
static void clear(const Ent id, uint32_t tag, int move) {
  AcquireSRWLockExclusive(&lock);
  if (id.a == who.a && id.b == who.b) {
    for (int i = 0; i < nbones; i++) if (!tag || bones[i].tag == tag) { if (move) bones[i].has_move = 0; else bones[i].has_q = 0; }
    refresh();
  }
  ReleaseSRWLockExclusive(&lock);
}
static void h_rot_clear(const Ent *e, uint32_t tag) { Ent id = *e; o_rot_clear(e, tag); clear(id, tag, 0); }
static void h_move_clear(const Ent *e, uint32_t tag) { Ent id = *e; o_move_clear(e, tag); clear(id, tag, 1); }

// Is this update for clothes on him? 1 yes, 0 no.
static int his(uint8_t *c, uint8_t *sk, Job *j) {
  uint8_t *vals = P(c, 0x28), *desc = P(c, 0x30), *info = P(c, 0x38);
  if (!ok(vals) || ((uintptr_t)vals & 15) || !ok(desc) || !ok(info)) return 0;
  uint8_t *set = P(info, 0x98); if (!ok(set)) return 0;
  uint8_t k = set[0xc0 + game[0xab7f600]]; if (k == 0xff) return 0;
  uint8_t *comp = P(set, 0x10 + k * 8); if (!ok(comp) || P(comp, 0x60) != sk) return 0;
  uint8_t *table = P(info, 0x88); if (!ok(table)) return 0;
  if (U64(table, 0) != mix(U64(desc, 0x28), U64(sk, 0x1b8))) return 0;
  uint32_t size = U32(desc, 0x34); if (size < 0x10 || size > VALUE_ROOM - 0x1000) return 0;
  j->values = vals; j->key = U64(table, 0); j->size = size; j->skel = sk;
  return 1;
}
static void rest_pose(uint8_t *sk, const Bone *b, Rest *r) {
  memset(r, 0, sizeof *r); r->q[3] = 1;
  int i = b->index; uint32_t parts = U32(sk, 0x14); if (parts > 64) parts = 64;
  for (uint32_t p = 0; i >= 0 && p < parts; p++) {
    uint8_t *part = P(sk, 0x18 + p * 8); if (!ok(part)) return;
    int n = *(uint16_t *)(part + 0x6c);
    if (i < n) { uint8_t *a = P(part, 0x28); if (ok(a)) memcpy(r, a + i * 0x50, 32); return; }
    i -= n;
  }
}
static void h_fill(void *box, void *sk, const uint8_t *vals, const uint8_t **ref) {
  Job *j = job;
  if (j && j->values && vals == j->values) {
    const uint8_t *mine = NULL; const uint8_t *use = NULL;
    __try {
      const uint8_t *t = *ref; uint32_t bytes = ok(t) ? U32(t, 0x18) : 0;
      if (bytes >= ENTRY && bytes <= 0xC00B && U64(t, 0) == j->key) {
        Rest rest[MAXB]; for (int i = 0; i < j->n; i++) rest_pose(j->skel, &j->b[i], &rest[i]);
        memcpy(j->table, t, HEAD + bytes); memcpy(j->vals, vals, j->size);
        if (apply(j->table, bytes / ENTRY, j->vals, j->size, VALUE_ROOM, j->b, j->n, rest, &j->done, &j->skipped)) { mine = j->table; use = j->vals; }
      }
    } __except (EXCEPTION_EXECUTE_HANDLER) { mine = NULL; }
    if (mine) { j->used = 1; j->swap = mine; o_fill(box, sk, use, &j->swap); return; }
    j->failed = 1;
  }
  o_fill(box, sk, vals, ref);
}
static const char *name(uint32_t t) {
  static const struct { uint32_t t; const char *n; } N[] = { {0xf936,"root"},{0xdb88,"pelvis"},{0x2d31,"spine_root"},{0x384a,"spine0"},{0x384b,"spine1"},{0x384c,"spine2"},{0x384d,"spine3"},{0x5226,"head"},{0x93f1,"l_upperarm"},{0xd1ab,"l_forearm"},{0x872e,"l_hand"},{0xb3f1,"r_upperarm"},{0xd3ab,"r_forearm"},{0x590e,"r_hand"},{0xffc6,"l_thigh"},{0xd750,"l_calf"},{0xb18e,"l_foot"},{0x1ae4,"r_thigh"},{0xa930,"r_calf"},{0x836e,"r_foot"} };
  for (unsigned i = 0; i < sizeof N / sizeof *N; i++) if (N[i].t == t) return N[i].n;
  return "other";
}
// Once for each kind of pose: which of his bones 0.1 could not have moved, for the log.
static int describe(uint8_t *c, const Job *j, char *out, int room) {
  for (uint32_t i = 0; i < s_told; i++) if (told[i] == j->key) return 0;
  if (s_told == 4) return 0;
  told[s_told++] = j->key;
  uint8_t *t = P(P(c, 0x38), 0x88); int count = U32(t, 0x18) / ENTRY;
  int at = snprintf(out, room, "BikeRiderCloth: pose of %d bones, %u bytes; sharing a slot:", count, j->size), any = 0;
  for (int i = 0; i < j->n && at < room - 40; i++) {
    const Bone *b = &j->b[i]; if (b->index < 0 || b->index >= count) { at += snprintf(out + at, room - at, " %s(missing)", name(b->tag)); any = 1; continue; }
    int r = b->has_q ? sharing(t, count, b->index, ROT) : 1, m = b->has_move ? sharing(t, count, b->index, MOVE) : 1;
    if (r > 1) { at += snprintf(out + at, room - at, " %s(%d)", name(b->tag), r); any = 1; }
    if (m > 1 && at < room - 40) { at += snprintf(out + at, room - at, " %s move(%d)", name(b->tag), m); any = 1; }
  }
  if (!any) snprintf(out + at, room - at, " none");
  return 1;
}
static uint64_t h_update(uint8_t *c) {
  static __thread Job mine; static __thread int broken;
  char line[1000]; int tell = 0;
  if (!active || broken || job || !ok(c)) return o_update(c);
  Job *j = &mine;
  if (!j->table) {
    uint8_t *m = VirtualAlloc(NULL, TABLE_ROOM + VALUE_ROOM, MEM_COMMIT | MEM_RESERVE, PAGE_READWRITE);
    if (!m) { broken = 1; return o_update(c); }
    j->table = m; j->vals = m + TABLE_ROOM;
  }
  j->values = NULL; j->used = j->done = j->skipped = j->failed = 0;
  int go = 0;
  AcquireSRWLockShared(&lock);
  uint8_t *sk = skel; j->n = nbones; memcpy(j->b, bones, sizeof(Bone) * nbones);
  ReleaseSRWLockShared(&lock);
  if (ok(sk)) { __try { go = his(c, sk, j); } __except (EXCEPTION_EXECUTE_HANDLER) { go = 0; } }
  if (!go) return o_update(c);
  look_watch(sk);
  AcquireSRWLockExclusive(&lock);
  __try { tell = describe(c, j, line, sizeof line); } __except (EXCEPTION_EXECUTE_HANDLER) { tell = 0; }
  ReleaseSRWLockExclusive(&lock);
  if (tell) say(line);
  job = j; uint64_t r = o_update(c); job = NULL;
  tell = 0;
  AcquireSRWLockExclusive(&lock);
  s_updates++; s_done += j->done; s_skipped += j->skipped; s_failed += j->failed || !j->used;
  ULONGLONG now = GetTickCount64();
  if (s_lines < 12 && now - s_when > 5000 && s_updates > 20) {
    snprintf(line, sizeof line, "BikeRiderCloth: clothes given his pose %u times, %u changes, %u bones not there, %u updates left alone", s_updates, s_done, s_skipped, s_failed);
    s_when = now; s_lines++; s_updates = s_done = s_skipped = s_failed = 0; tell = 1;
  }
  ReleaseSRWLockExclusive(&lock);
  if (tell) say(line);
  return r;
}

static const uint8_t B_UPDATE[12] = {0x41,0x57,0x41,0x56,0x41,0x55,0x41,0x54,0x56,0x57,0x55,0x53};
static const uint8_t B_FILL[12] = {0x41,0x56,0x56,0x57,0x53,0x48,0x83,0xec,0x28,0x48,0x89,0xd7};
static const uint8_t B_PTR[10] = {0x56,0x48,0x83,0xec,0x20,0xe8,0x86,0x8f,0x1c,0xfb};
static const uint8_t B_SKEL[10] = {0x56,0x48,0x83,0xec,0x20,0x48,0x89,0xce,0xe8,0x43};
static const uint8_t B_BONE[10] = {0x56,0x57,0x48,0x83,0xec,0x28,0x48,0x85,0xc9,0x74};
static const uint8_t B_POSE[15] = {0x41,0x57,0x41,0x56,0x56,0x57,0x53,0x48,0x83,0xec,0x30,0x48,0x8b,0x41,0x40};
static void unhook(void) { active = 0; for (int i = 6; i >= 0; i--) if (hooks[i]) { hook_remove(hooks[i]); hooks[i] = 0; } }

void cloth_load(void) {
  if (hooks[0]) return;
  HMODULE v = GetModuleHandleA("ViceHook.dll"); if (!v) return;
  uint8_t *(*base)(void) = (void *)GetProcAddress(v, "getGameBase");
  say = (void *)GetProcAddress(v, "logLine");
  hook_install = (void *)GetProcAddress(v, "hookInstall"); hook_remove = (void *)GetProcAddress(v, "hookRemove");
  void *rs = (void *)GetProcAddress(v, "pedBoneRotationSet"), *rc = (void *)GetProcAddress(v, "pedBoneRotationClear");
  void *ms = (void *)GetProcAddress(v, "pedBoneTransformSet"), *mc = (void *)GetProcAddress(v, "pedBoneTransformClear");
  if (!say) return;
  if (!base || !hook_install || !hook_remove || !rs || !rc || !ms || !mc) { say("BikeRiderCloth: needs ViceHook 0.28.1 or newer, off"); return; }
  game = base();
  if (!game || memcmp(game + 0x48b0590, B_UPDATE, 12) || memcmp(game + 0x50894c0, B_FILL, 12) || memcmp(game + 0x526e340, B_PTR, 10)
      || memcmp(game + 0x4e258a0, B_SKEL, 10) || memcmp(game + 0x4bea240, B_BONE, 10)) { say("BikeRiderCloth: not the game build it knows, off"); return; }
  ent_ptr = (void *)(game + 0x526e340); ent_skel = (void *)(game + 0x4e258a0); ent_bone = (void *)(game + 0x4bea240);
  hooks[0] = hook_install(self, rs, h_rot, (void **)&o_rot, NULL, 0);
  hooks[1] = hook_install(self, rc, h_rot_clear, (void **)&o_rot_clear, NULL, 0);
  hooks[2] = hook_install(self, ms, h_move, (void **)&o_move, NULL, 0);
  hooks[3] = hook_install(self, mc, h_move_clear, (void **)&o_move_clear, NULL, 0);
  hooks[4] = hook_install(self, game + 0x50894c0, h_fill, (void **)&o_fill, B_FILL, 12);
  hooks[5] = hook_install(self, game + 0x48b0590, h_update, (void **)&o_update, B_UPDATE, 12);
  for (int i = 0; i < 6; i++) if (!hooks[i]) {
    char l[120]; snprintf(l, sizeof l, "BikeRiderCloth: could not hook (%d %d %d %d %d %d), off", hooks[0], hooks[1], hooks[2], hooks[3], hooks[4], hooks[5]);
    unhook(); say(l); return;
  }
  if (!memcmp(game + 0x48ab3f0, B_POSE, 15)) hooks[6] = hook_install(self, game + 0x48ab3f0, h_pose, (void **)&o_pose, B_POSE, 15);
  if (!hooks[6]) say("BikeRiderCloth: could not hook his bones, his watch will come off his wrist");
  say("BikeRiderCloth: on, his clothes and watch follow him");
}
void cloth_unload(void) { unhook(); Sleep(30); }
// For bike_rider_still.c, which holds his clothes with him and remembers where his watch goes. Nothing when this is off.
void *volatile *cloth_fill(void) { return hooks[4] ? (void *volatile *)&o_fill : NULL; }
Watch *cloth_watches(SRWLOCK **l, uint8_t **sk) { if (!hooks[6]) return NULL; *l = &w_lock; *sk = w_skel; return watch; }
