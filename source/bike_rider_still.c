// BikeRiderStill 0.8-test by DatSavageCactus, part of BikeLifeVice (GTA VI 1.0.2.1, ViceHook 0.28.1 or newer, also 0.33 and 0.34)
// Copyright (c) 2026 DatSavageCactus. All rights reserved. No edits or re-uploads without permission.
//
// The game keeps moving the rider about on the bike, and near vertical it does so fast. bike_rider can only see that a
// frame late, so a trick pose shook. This holds the game's own part of his pose still while a trick is on, in the same
// frame, before ViceHook adds what bike_rider set. bike_rider says so each frame: bikelifevice.still, 1 = held, 0 = not.
// A frame or two without the message and he is the game's again.
//
// His hips and the lowest bone of his back hang from the first bone of all, and that is the one the game rocks him about
// with. So those two are held where they are on him as a whole (he goes with the bike), whatever that first bone does, and
// what bike_rider moves them by (bikelifevice.still_push) is put on here, in the same frame. bike_rider first checks
// bikelifevice.still_hips against what it sees, and only sends that if it is right.
//
// On a bicycle his feet have to stay with the pedals, so where the game itself has his feet is told too (bikelifevice.still_feet:
// place and turn of the left one, then of the right one, on him as a whole). bike_rider puts them there.
//
// BikeRiderCloth learns where his watch sits on his wrist while he rides normally, and starts over whenever he changes. When a
// trick came before it had seen enough, his watch was left behind. So what it learned is remembered here, per outfit, also
// for the next time the game starts, and given back to it when it has nothing (bikelifevice.watch).
//
// Around his shoulders sit small bones that shape his skin and his shirt. The game sets them for the way it holds his arms
// itself, so with his arms put elsewhere the skin came through the shirt. While he is left alone (bikelifevice.arms) this
// notes how they sit for each way he holds his arms. In a trick they get what goes with where his arms really are.
//
// How: ViceHook's code that turns bones asks the game for each bone's own place through a pointer. This stands in that
// pointer. Whose skeleton is being worked out is read from the game's own pose function, which is always the caller, so
// nothing of how ViceHook keeps its list matters (0.33 changed that). Nothing of the game's code is changed. BikeRiderCloth gives his loose clothes a copy of the pose; the same
// is done to that copy. If anything doesn't look as expected it stays off, and bike_rider does without.
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <stdio.h>
#include <stdint.h>
#include <string.h>
#include <stdlib.h>
#include <math.h>
#ifndef MS
#define MS
#endif
typedef struct { uint64_t a, b; } Ent;
typedef void (*Handler)(const char *, const char *, void *);
typedef uint64_t (MS *Local)(float *, const uint8_t *, const uint8_t *, const uint8_t *);
typedef void (MS *Fill)(void *, void *, const uint8_t *, const uint8_t **);
static HMODULE self; static uint8_t *game; static void (*say)(const char *);
static int (*subscribe)(HMODULE, const char *, Handler, void *); static BOOL (*unsubscribe)(int); static BOOL (*emit)(const char *, const char *); static int ids[7];
static void (*n_init)(uint64_t); static uint64_t *(*n_call)(void); static void *(*pattern)(const char *, int *);
static void *(*ent_ptr)(const Ent *); static uint8_t *(*ent_skel)(void *); static int (*ent_bone)(void *, uint32_t);
#define P(p, o) (*(uint8_t **)((uint8_t *)(p) + (o)))
#define U32(p, o) (*(uint32_t *)((uint8_t *)(p) + (o)))
static inline int ok(const void *p) { uintptr_t v = (uintptr_t)p; return v >= 0x10000 && v < 0x7fffffffffffull; }

enum { MAXB = 64, HEAD = 0x20, ENTRY = 12, ROT = 2, MOVE = 0, TABLE_ROOM = 0x10000 };
typedef struct {
  uint32_t tag; int index; const uint8_t *key; // which bone: its number, and its line in the skeleton
  volatile int n; double at; float q[4], p[3]; // held like this
  float lq[4], lp[3];                          // as the game had it, last time
  float oq[4], op[3];                          // as it was handed on, last time
  float rq[4], rp[3]; volatile int rooted;     // held on him as a whole like this (hips and low back only)
} Bone;
static Bone bones[MAXB]; static int nbones; static const uint8_t *key_low, *key_high;
static uint8_t *volatile skel; static volatile LONG active; static volatile float weight; static volatile double heard;
static double looked; static float far_, turned_; static double since; static int told, said_ok; static volatile LONG used;
static Local volatile *place_at; static Local o_local; static volatile int back_at; static volatile LONG lost; static const uint8_t *came_from; static const char *off_why;
static uint32_t foot_tag[2]; static int can_root; static float first_q[4], first_p[3], first_turn, first_far; static int first_n; static const uint8_t *keys; static int nkeys, up_at; // up_at: where a bone's line has its parent, 0 = not known
static volatile int pushing; static volatile float push[2][3]; static float hips_at[3]; static volatile int hips_n; static int most;
static float feet_at[2][7]; static volatile int feet_n; // where the game itself has his feet, on him as a whole
static Fill volatile *fill_at; static Fill o_fill; static volatile LONG clothes;

static double now_s(void) { static double f; LARGE_INTEGER c; if (!f) { QueryPerformanceFrequency(&c); f = 1.0 / (double)c.QuadPart; } QueryPerformanceCounter(&c); return (double)c.QuadPart * f; }
static void qmul(const float *a, const float *b, float *o) {
  float x = a[3]*b[0] + a[0]*b[3] + a[1]*b[2] - a[2]*b[1], y = a[3]*b[1] - a[0]*b[2] + a[1]*b[3] + a[2]*b[0];
  float z = a[3]*b[2] + a[0]*b[1] - a[1]*b[0] + a[2]*b[3], w = a[3]*b[3] - a[0]*b[0] - a[1]*b[1] - a[2]*b[2];
  o[0] = x; o[1] = y; o[2] = z; o[3] = w;
}
static void toward(const float *a, const float *b, float k, float *o) { // from a to b, short way round
  float d = a[0]*b[0] + a[1]*b[1] + a[2]*b[2] + a[3]*b[3], s = d < 0 ? -k : k, l = 0, v[4];
  for (int i = 0; i < 4; i++) { v[i] = a[i] * (1 - k) + b[i] * s; l += v[i] * v[i]; }
  l = l > 1e-12f ? 1 / sqrtf(l) : 0; for (int i = 0; i < 4; i++) o[i] = l ? v[i] * l : a[i];
}
static void turn(const float *q, const float *v, float *o) {
  float t[3] = { 2 * (q[1]*v[2] - q[2]*v[1]), 2 * (q[2]*v[0] - q[0]*v[2]), 2 * (q[0]*v[1] - q[1]*v[0]) }, a[3] = { v[0], v[1], v[2] };
  o[0] = a[0] + q[3]*t[0] + q[1]*t[2] - q[2]*t[1]; o[1] = a[1] + q[3]*t[1] + q[2]*t[0] - q[0]*t[2]; o[2] = a[2] + q[3]*t[2] + q[0]*t[1] - q[1]*t[0];
}
static void back_of(const float *q, float *o) { o[0] = -q[0]; o[1] = -q[1]; o[2] = -q[2]; o[3] = q[3]; }
static int fine(const float *q, const float *p) {
  float l = q[0]*q[0] + q[1]*q[1] + q[2]*q[2] + q[3]*q[3]; return l > 0.9f && l < 1.1f && fabsf(p[0]) < 5 && fabsf(p[1]) < 5 && fabsf(p[2]) < 5;
}
// How much he is held right now. It runs out by itself when the messages stop.
static float hold_now(double t) { float w = weight; double late = t - heard - 0.25; if (late > 0) w *= late < 0.3 ? (float)(1 - late / 0.3) : 0; return w; }

static int parent_of(int i) { if (!up_at) return -1; int16_t v; memcpy(&v, keys + i * 0x50 + up_at, 2); return v >= 0 && v < nkeys && v != i ? v : -1; }
// Where bone i is, seen from the bone at the very top, with the game's own pose. At i itself: below it, not with it.
static int whole(int i, int from, const uint8_t *vals, const uint8_t *entry, float *q, float *p) {
  q[0] = q[1] = q[2] = 0; q[3] = 1; p[0] = p[1] = p[2] = 0;
  for (int n = 0; i >= 0; i = parent_of(i)) {
    if (++n > 12) return 0;
    float o[12] = { 0 }, t[4]; o_local(o, vals, entry + (i - from) * ENTRY, keys + i * 0x50);
    if (!fine(o, o + 4)) return 0;
    turn(o, p, p); for (int c = 0; c < 3; c++) p[c] += o[4 + c];
    qmul(o, q, t); memcpy(q, t, 16);
  }
  return 1;
}
// Hips and low back: out is as held so far. Held on him as a whole from the moment bike_rider pushes him from here.
static void to_root(Bone *b, int which, float *out, float w, float still_there, const uint8_t *vals, const uint8_t *entry) {
  float uq[4], up[3], v[3], q[4], p[3];
  if (!whole(up_at ? parent_of(b->index) : 0, b->index, vals, entry, uq, up)) { b->rooted = 0; return; }
  if (!which) { // how much the game rocks him, for the log
    if (!first_n++) { memcpy(first_q, uq, 16); memcpy(first_p, up, 12); }
    float c = fabsf(first_q[0]*uq[0] + first_q[1]*uq[1] + first_q[2]*uq[2] + first_q[3]*uq[3]), d = 0; c = 2 * acosf(c < 1 ? c : 1);
    for (int j = 0; j < 3; j++) d += (up[j] - first_p[j]) * (up[j] - first_p[j]);
    if (c > first_turn) first_turn = c; if (d > first_far) first_far = d;
  }
  if (!b->rooted) { // where it is on him
    qmul(uq, out, q); turn(uq, out + 4, p); for (int c = 0; c < 3; c++) p[c] += up[c];
    if (!which) { memcpy(hips_at, p, 12); hips_n++; }
    if (!pushing) return;
    memcpy(b->rq, q, 16); memcpy(b->rp, p, 12); b->rooted = 1;
  } else if (!pushing) { b->rooted = 0; return; }
  float iu[4]; back_of(uq, iu);
  qmul(iu, b->rq, q); for (int c = 0; c < 3; c++) v[c] = b->rp[c] - up[c]; turn(iu, v, p);
  float g[4]; memcpy(g, b->lq, 16); toward(g, q, w, out);
  for (int c = 0; c < 3; c++) { out[4 + c] = b->lp[c] + (p[c] - b->lp[c]) * w; v[c] = push[which][c] * still_there; }
  turn(iu, v, v); for (int c = 0; c < 3; c++) out[4 + c] += v[c];
}

// ---- the small bones around his shoulders
enum { SMALL = 160, NOTES = 80, ALL = 4096 };
typedef struct { float up[4], collar[4], fore[4]; } Arm; // how an arm is held: each bone as seen from the one it hangs from
typedef struct { Arm arm; float v[SMALL][7]; } Note;     // and how the small bones sit then: turn, place
typedef struct {
  int up, collar, fore, n; int16_t bone[SMALL]; int notes; Note note[NOTES]; // what was noted
  float to[2][SMALL][7]; float much[2]; volatile int now; float near_, least; // where they go in this trick, and how much of it
} Side;
static Side sides[2]; static uint8_t *arm_skel; static int arm_all; static uint32_t arm_kind; static volatile int arm_on; static int arm_broken;
static struct { const uint8_t *from, *to; int first; } arm_part[48]; static int arm_parts;
static uint8_t small_of[ALL], small_side[ALL]; // for each bone: 0, or 1 + its place in the list of that side
static double heard_last;

typedef struct { const uint8_t *own; const int16_t *slot, *parent; int n; } Pose;
static int pose_of(uint8_t *sk, Pose *o) {
  uint8_t *m = P(sk, 0); int n = (int)U32(sk, 0x1d4), k = (int)U32(sk, 0x1d8);
  if (!ok(m) || n < 2 || n >= ALL || k < 2 || k >= ALL) return 0;
  o->own = m; o->slot = (int16_t *)(m + k * 0x60 + 0x30); o->parent = o->slot + n; o->n = n; return 1;
}
static const float *own_of(const Pose *o, int i) { return i >= 0 && i < o->n && o->slot[i] >= 0 && o->slot[i] < o->n ? (const float *)(o->own + o->slot[i] * 0x30) : NULL; }
static float apart(const float *a, const float *b) { float c = fabsf(a[0]*b[0] + a[1]*b[1] + a[2]*b[2] + a[3]*b[3]); return 2 * acosf(c < 1 ? c : 1) * 57.29578f; }
static float differ(const Arm *a, const Arm *b) { // in degrees. The elbow matters little up here
  float u = apart(a->up, b->up), c = apart(a->collar, b->collar), f = 0.3f * apart(a->fore, b->fore); return sqrtf(u*u + c*c + f*f);
}
static int arm_of(const Pose *o, const Side *s, Arm *a) {
  const float *u = own_of(o, s->up), *c = own_of(o, s->collar), *f = own_of(o, s->fore); if (!u || !c || !f) return 0;
  memcpy(a->up, u, 16); memcpy(a->collar, c, 16); memcpy(a->fore, f, 16);
  return fine(a->up, u + 4) && fine(a->collar, c + 4) && fine(a->fore, f + 4);
}
static uint32_t tag_of(const char *n);
// Which bones they are: all that hang from his collarbone and upper arm, and what sits next to those on his chest and back.
static int arms_find(void *ent, uint8_t *sk) {
  Pose o; if (!pose_of(sk, &o)) return 0;
  int c[2] = { ent_bone(ent, tag_of("SKEL_L_CLAVICLE")), ent_bone(ent, tag_of("SKEL_R_CLAVICLE")) };
  uint32_t kind = 2166136261u; for (int i = 0; i < o.n; i++) kind = (kind ^ (uint16_t)o.parent[i]) * 16777619u;
  for (int s = 0; s < 2; s++) { // someone else, or other clothes: other small bones
    const float *u = own_of(&o, ent_bone(ent, tag_of(s ? "SKEL_R_FOREARM" : "SKEL_L_FOREARM"))); if (!u || c[s] <= 0) return 0;
    kind = (kind ^ (uint32_t)(int)lroundf(u[4] * 2000)) * 16777619u;
  }
  int parts = (int)U32(sk, 0x14), first = 0; if (parts < 1 || parts > 48) return 0;
  arm_on = 0; arm_parts = 0;
  for (int p = 0; p < parts; p++) {
    uint8_t *part = P(sk, 0x18 + p * 8); if (!ok(part)) return 0;
    int n = *(uint16_t *)(part + 0x6c); uint8_t *k = P(part, 0x28);
    if (n && ok(k)) { arm_part[arm_parts].from = k; arm_part[arm_parts].to = k + n * 0x50; arm_part[arm_parts++].first = first; }
    first += n;
  }
  if (first != o.n) return 0;
  arm_skel = sk; arm_all = o.n; if (kind == arm_kind) return 1; // the same man in the same clothes: what was noted still goes
  memset(small_of, 0, sizeof small_of);
  for (int s = 0; s < 2; s++) {
    Side *d = &sides[s]; d->n = d->notes = 0; d->collar = c[s];
    d->up = ent_bone(ent, tag_of(s ? "SKEL_R_UPPERARM" : "SKEL_L_UPPERARM")); d->fore = ent_bone(ent, tag_of(s ? "SKEL_R_FOREARM" : "SKEL_L_FOREARM"));
    int chest[3], x = c[s]; for (int i = 0; i < 3; i++) chest[i] = x = x > 0 ? o.parent[x] : -1;
    float side = own_of(&o, c[s])[6];
    for (int i = 1; i < o.n && d->n < SMALL; i++) {
      if (i == d->up || i == d->collar) continue;
      int take = 0;
      for (int u = o.parent[i], k = 0; u > 0 && k < 12; u = o.parent[u], k++) { if (u == d->fore || i == d->fore) break; if (u == d->collar) { take = 1; break; } }
      const float *v = own_of(&o, i);
      if (!take && v && (o.parent[i] == chest[0] || o.parent[i] == chest[1] || o.parent[i] == chest[2])) {
        take = v[6] * side > 0 && fabsf(v[6]) > 0.06f; // well to his side
        for (int j = i + 1; take && j < o.n; j++) if (o.parent[j] == i) take = 0; // with nothing hanging from it
      }
      if (take) { small_of[i] = (uint8_t)(d->n + 1); small_side[i] = (uint8_t)s; d->bone[d->n++] = (int16_t)i; }
    }
  }
  arm_kind = kind; char l[160]; static int n; if (n++ < 6) { snprintf(l, sizeof l, "BikeRiderStill: %d and %d small bones around his shoulders, of %d in %d parts", sides[0].n, sides[1].n, o.n, parts); say(l); }
  return 1;
}
// While he is left alone: is this a way of holding his arms that wasn't noted yet?
static void on_arms(const char *name, const char *json, void *ctx) {
  if (arm_broken || active || now_s() - heard_last < 1) return;
  __try {
    n_init(0x6471f11ff69d8a77ull); uint64_t *q = n_call(); Ent e = { q[0], q[1] }; if (!e.a && !e.b) return; // PLAYER_PED_ID
    void *ent = ent_ptr(&e); uint8_t *sk = ok(ent) ? ent_skel(ent) : NULL; if (!ok(sk)) return;
    if (sk != arm_skel || (int)U32(sk, 0x1d4) != arm_all) { if (!arms_find(ent, sk)) { arm_skel = NULL; arm_on = 0; static int n; if (n++ < 2) say("BikeRiderStill: the bones around his shoulders weren't found (yet)"); return; } }
    Pose o; if (!pose_of(sk, &o)) return;
    for (int s = 0; s < 2; s++) {
      Side *d = &sides[s]; static Note t; Arm again; if (!arm_of(&o, d, &t.arm)) continue;
      float least = 1e9f; for (int i = 0; i < d->notes; i++) { float x = differ(&d->note[i].arm, &t.arm); if (x < least) least = x; }
      if (least < 7) continue;
      int good = 1; for (int i = 0; i < d->n && good; i++) { const float *v = own_of(&o, d->bone[i]); good = v && fine(v, v + 4); if (good) memcpy(t.v[i], v, 28); }
      if (!good || !arm_of(&o, d, &again) || memcmp(&again, &t.arm, sizeof again)) continue; // he moved on meanwhile
      int at = d->notes;
      if (at == NOTES) { // full: one of the two that are most alike goes, if they are more alike than this one is to any
        float close = least; at = -1;
        for (int i = 0; i < NOTES; i++) for (int j = i + 1; j < NOTES; j++) { float x = differ(&d->note[i].arm, &d->note[j].arm); if (x < close) { close = x; at = j; } }
        if (at < 0) continue;
      } else d->notes++;
      d->note[at] = t;
    }
    arm_on = sides[0].notes > 0 && sides[1].notes > 0;
  } __except (EXCEPTION_EXECUTE_HANDLER) { arm_on = 0; arm_broken = 1; say("BikeRiderStill: a fault with the bones around his shoulders, those are left alone"); }
}
// In a trick, every frame: what goes with his arms as they are now, from all that was noted, what is most alike counting
// most. The way the game holds his arms at this moment is one of those too, so without anything better nothing changes.
static const float *game_has(int index);
static void arms_aim(void) {
  if (arm_broken || !arm_on || arm_skel != skel) return;
  __try {
    Pose o; if (!pose_of(skel, &o) || o.n != arm_all) return;
    for (int s = 0; s < 2; s++) {
      Side *d = &sides[s]; Arm a, g; int to = !d->now; const float *u = game_has(d->up), *c = game_has(d->collar), *f = game_has(d->fore);
      if (!u || !c || !f || !arm_of(&o, d, &a)) { d->much[to] = 0; d->now = to; continue; }
      memcpy(g.up, u, 16); memcpy(g.collar, c, 16); memcpy(g.fore, f, 16);
      float x[NOTES], own = differ(&a, &g), least = own, all = 0, near_ = 1e9f;
      for (int i = 0; i < d->notes; i++) { x[i] = differ(&d->note[i].arm, &a); if (x[i] < near_) near_ = x[i]; }
      if (near_ < least) least = near_;
      memset(d->to[to], 0, sizeof d->to[to]); int first = -1;
      for (int i = 0; i < d->notes; i++) {
        float w = expf((least * least - x[i] * x[i]) / 200); if (w < 0.002f) continue; // 10 degrees further counts for about half
        if (first < 0) first = i; all += w;
        for (int b = 0; b < d->n; b++) {
          const float *v = d->note[i].v[b], *r = d->note[first].v[b]; float *t = d->to[to][b], k = v[0]*r[0] + v[1]*r[1] + v[2]*r[2] + v[3]*r[3] < 0 ? -w : w;
          for (int j = 0; j < 4; j++) t[j] += v[j] * k; for (int j = 4; j < 7; j++) t[j] += v[j] * w;
        }
      }
      if (all > 0) for (int b = 0; b < d->n; b++) {
        float *t = d->to[to][b], l = sqrtf(t[0]*t[0] + t[1]*t[1] + t[2]*t[2] + t[3]*t[3]); if (l < 1e-4f) { all = 0; break; }
        for (int j = 0; j < 4; j++) t[j] /= l; for (int j = 4; j < 7; j++) t[j] /= all;
      }
      d->much[to] = all > 0 ? all / (all + expf((least * least - own * own) / 200)) : 0;
      MemoryBarrier(); d->now = to; if (own > d->least) { d->least = own; d->near_ = near_; }
    }
  } __except (EXCEPTION_EXECUTE_HANDLER) { arm_on = 0; arm_broken = 1; say("BikeRiderStill: a fault with the bones around his shoulders, those are left alone"); }
}
static int small_bone(const uint8_t *key) { // which bone this line is of, if it is one of them
  if (arm_on) for (int p = 0; p < arm_parts; p++) if (key >= arm_part[p].from && key < arm_part[p].to) {
    int i = arm_part[p].first + (int)((key - arm_part[p].from) / 0x50); return i > 0 && i < arm_all && small_of[i] ? i : 0; }
  return 0;
}
static void small_goes(int i, float *q, float *p, float w) { // turn and place as the game has them, on to where they go
  const Side *d = &sides[small_side[i]]; int now = d->now; const float *t = d->to[now][small_of[i] - 1]; w *= d->much[now];
  if (!(w > 0) || (q && !fine(q, t + 4))) return;
  if (q) toward(q, t, w, q); if (p) for (int c = 0; c < 3; c++) p[c] += (t[4 + c] - p[c]) * w;
}

// Is it his skeleton that is being worked out? The game's pose function called ViceHook, and ViceHook called this. So the
// address it goes back to is a little further up the stack, always equally far, and next to it is what it works on:
// the place of the bones it writes (0x78), which every skeleton has its own of, and the animation (0x80).
static int is_his(const uint8_t *here, const uint8_t *vals) {
  int o = back_at;
  if (!o || P(here, o) != came_from || P(here, o + 8 + 0x80) != vals) {
    for (o = 8; o < 0x600; o += 8) if (P(here, o) == came_from && P(here, o + 8 + 0x80) == vals) break;
    if (o >= 0x600) { lost++; return 0; }
    back_at = o;
  }
  int his = 0; __try { his = P(here, o + 8 + 0x78) == P(skel, 0); } __except (EXCEPTION_EXECUTE_HANDLER) { }
  return his;
}

// One bone, as the game wants it: out is a turn (4), a place (at 4) and a size (at 8).
static uint64_t MS h_local(float *out, const uint8_t *vals, const uint8_t *entry, const uint8_t *key) {
  uint64_t r = o_local(out, vals, entry, key);
  if (!active) return r;
  int small = small_bone(key);
  if (!small && (key < key_low || key > key_high)) return r;
  if (!is_his(__builtin_frame_address(0), vals)) return r;
  if (small) { float w = hold_now(now_s()); if (w > 0 && arm_skel == skel) small_goes(small, out, out + 4, w); return r; }
  for (int i = 0; i < nbones; i++) {
    Bone *b = &bones[i]; if (b->key != key) continue;
    if (!fine(out, out + 4)) return r;
    int foot = b->tag == foot_tag[0] ? 0 : b->tag == foot_tag[1] ? 1 : -1;
    if (foot >= 0 && can_root && up_at) {
      float q[4], p[3]; int got = 0;
      __try { got = whole(b->index, b->index, vals, entry, q, p); } __except (EXCEPTION_EXECUTE_HANDLER) { can_root = 0; }
      if (got) { memcpy(feet_at[foot], p, 12); memcpy(feet_at[foot] + 3, q, 16); feet_n |= 1 << foot; }
    }
    double t = now_s(); float w = hold_now(t); if (w <= 0) { b->n = 0; b->rooted = 0; return r; }
    memcpy(b->lq, out, 16); memcpy(b->lp, out + 4, 12);
    if (!b->n) { memcpy(b->q, out, 16); memcpy(b->p, out + 4, 12); }
    else { // what he is held at goes along very slowly, so it ends up in the middle of his moving about. Not once his hips are
      // held against the rocking: the rest has to go on fitting those, or his feet leave the pegs
      double dt = t - b->at; float k = dt > 0 && !pushing ? (float)(1 - exp(-(dt < 0.1 ? dt : 0.1) / 2.5)) : 0;
      toward(b->q, out, k, b->q); for (int c = 0; c < 3; c++) b->p[c] += (out[4 + c] - b->p[c]) * k;
      if (w > 0.99f) {
        float d = 0, c = fabsf(b->q[0]*out[0] + b->q[1]*out[1] + b->q[2]*out[2] + b->q[3]*out[3]);
        for (int j = 0; j < 3; j++) d += (out[4 + j] - b->p[j]) * (out[4 + j] - b->p[j]);
        if (d > far_) far_ = d;
        c = 2 * acosf(c < 1 ? c : 1); if (c > turned_) { turned_ = c; most = i; }
      }
    }
    b->at = t; b->n++; used++;
    toward(out, b->q, w, out); for (int c = 0; c < 3; c++) out[4 + c] += (b->p[c] - out[4 + c]) * w;
    if (i < 2 && can_root) {
      double late = t - heard - 0.25; float was[7]; memcpy(was, out, 28);
      __try { to_root(b, i, out, w, late > 0 ? late < 0.3 ? (float)(1 - late / 0.3) : 0 : 1, vals, entry); }
      __except (EXCEPTION_EXECUTE_HANDLER) { can_root = 0; pushing = 0; b->rooted = 0; memcpy(out, was, 28); }
    }
    memcpy(b->oq, out, 16); memcpy(b->op, out + 4, 12);
    return r;
  }
  return r;
}
// The small bones around his shoulders in the pose his clothes get. Only those that share their slot with no other bone.
static void small_clothes(const uint8_t *t, const uint8_t *vals, int count, float w) {
  static uint8_t many[2][0x8000]; static SRWLOCK one = SRWLOCK_INIT; AcquireSRWLockExclusive(&one);
  __try {
    memset(many, 0, sizeof many);
    for (int i = 0; i < count; i++) for (int f = 0; f < 2; f++) { uint16_t e; memcpy(&e, t + HEAD + i * ENTRY + (f ? MOVE : ROT), 2); uint8_t *m = &many[f][e & 0x7fff]; if (*m < 2) ++*m; }
    for (int s = 0; s < 2; s++) for (int j = 0; j < sides[s].n; j++) {
      int i = sides[s].bone[j]; uint16_t e[2]; memcpy(&e[0], t + HEAD + i * ENTRY + ROT, 2); memcpy(&e[1], t + HEAD + i * ENTRY + MOVE, 2);
      float *q = (float *)(vals + (e[0] & 0x7fffu) * 4u), *p = (float *)(vals + (e[1] & 0x7fffu) * 4u); float z[4] = { 0, 0, 0, 1 };
      if (many[0][e[0] & 0x7fff] == 1) small_goes(i, q, NULL, w);
      if (many[1][e[1] & 0x7fff] == 1 && fine(z, p)) small_goes(i, NULL, p, w);
    }
  } __finally { ReleaseSRWLockExclusive(&one); }
}
// His clothes: BikeRiderCloth's own copy of the pose, with what bike_rider set on it already. A bone that was set has a
// slot of its own there, so nothing else changes with it.
static void MS h_fill(void *box, void *sk, const uint8_t *vals, const uint8_t **ref) {
  if (active && ref && ok(*ref) && vals == *ref + TABLE_ROOM) {
    __try {
      uint8_t *t = (uint8_t *)*ref; int count = (int)(U32(t, 0x18) / ENTRY); float w = hold_now(now_s());
      if (w > 0) for (int i = 0; i < nbones; i++) {
        Bone *b = &bones[i]; if (!b->n || b->index < 0 || b->index >= count) continue;
        uint16_t e[2]; memcpy(&e[0], t + HEAD + b->index * ENTRY + ROT, 2); memcpy(&e[1], t + HEAD + b->index * ENTRY + MOVE, 2);
        int alone[2] = { 1, 1 };
        for (int j = 0; j < count && (alone[0] || alone[1]); j++) if (j != b->index) for (int f = 0; f < 2; f++) {
          uint16_t o; memcpy(&o, t + HEAD + j * ENTRY + (f ? MOVE : ROT), 2); if ((o & 0x7fff) == (e[f] & 0x7fff)) alone[f] = 0; }
        float *v = (float *)(vals + (e[0] & 0x7fffu) * 4u), h[4], back[4] = { -b->lq[0], -b->lq[1], -b->lq[2], b->lq[3] }, d[4], o[4];
        if (alone[0] && fine(v, b->p)) { memcpy(h, b->oq, 16); qmul(h, back, d); qmul(d, v, o); memcpy(v, o, 16); }
        v = (float *)(vals + (e[1] & 0x7fffu) * 4u); float z[4] = { 0, 0, 0, 1 };
        if (alone[1] && fine(z, v)) for (int c = 0; c < 3; c++) v[c] += b->op[c] - b->lp[c];
      }
      if (w > 0 && arm_on && arm_skel == skel && count == arm_all) small_clothes(t, vals, count, w);
      clothes++;
    } __except (EXCEPTION_EXECUTE_HANDLER) { }
  }
  o_fill(box, sk, vals, ref);
}

static uint32_t tag_of(const char *n) { uint32_t h = 0, g; for (; *n; n++) { h = (h << 4) + (uint8_t)*n; g = h & 0xf0000000u; if (g) h ^= g >> 24; h &= ~g; } return h % 0xfe8f + 0x170; }
static void add(const char *n) { if (nbones < MAXB) { memset(&bones[nbones], 0, sizeof(Bone)); bones[nbones].tag = tag_of(n); bones[nbones++].index = -1; } }
static void list(void) {
  static const char *mid[] = { "SKEL_PELVIS", "SKEL_SPINE_ROOT", "SKEL_SPINE0", "SKEL_SPINE1", "SKEL_SPINE2", "SKEL_SPINE3", "SKEL_NECK_1", "SKEL_HEAD", "SKEL_NECK_0", "SKEL_NECK_2", "SKEL_NECK0", "SKEL_NECK1", "SKEL_NECK" };
  static const char *two[] = { "CLAVICLE", "UPPERARM", "FOREARM", "HAND", "THIGH", "CALF", "FOOT", "TOE0" }; char n[32];
  foot_tag[0] = tag_of("SKEL_L_FOOT"); foot_tag[1] = tag_of("SKEL_R_FOOT");
  nbones = 0; for (int i = 0; i < 13; i++) add(mid[i]);
  for (int s = 0; s < 2; s++) {
    for (int i = 0; i < 8; i++) { snprintf(n, sizeof n, "SKEL_%c_%s", s ? 'R' : 'L', two[i]); add(n); }
    for (int f = 0; f < 5; f++) for (int j = 0; j < 3; j++) { snprintf(n, sizeof n, "SKEL_%c_FINGER%d%d", s ? 'R' : 'L', f, j); add(n); }
  }
}
static const float *game_has(int index) { for (int i = 0; i < nbones; i++) if (bones[i].index == index && bones[i].key) return bones[i].n ? bones[i].lq : NULL; return NULL; }
// Who he is, and where his bones are. On the script thread. Null, or what is wrong.
static const char *find_him(void) {
  n_init(0x6471f11ff69d8a77ull); uint64_t *q = n_call(); Ent e = { q[0], q[1] }; if (!e.a && !e.b) return "no rider"; // PLAYER_PED_ID
  void *ent = ent_ptr(&e); uint8_t *sk = ok(ent) ? ent_skel(ent) : NULL; if (!ok(sk)) return "no skeleton";
  if (sk == skel && bones[0].key) { // still the same one?
    uint8_t *part = P(sk, 0x18); if (ok(part) && P(part, 0x28) + bones[0].index * 0x50 == bones[0].key) return NULL;
  }
  active = 0; key_low = (void *)-1; key_high = NULL;
  int parts = (int)U32(sk, 0x14), got = 0;
  for (int i = 0; i < nbones; i++) {
    Bone *b = &bones[i]; b->n = 0; b->key = NULL; b->index = ent_bone(ent, b->tag); int k = b->index;
    for (int p = 0; k >= 0 && p < parts && p < 48; p++) {
      uint8_t *part = P(sk, 0x18 + p * 8); if (!ok(part)) break;
      int n = *(uint16_t *)(part + 0x6c); if (k >= n) { k -= n; continue; }
      if (p == 0 && ok(P(part, 0x28))) { b->key = P(part, 0x28) + k * 0x50; got++; if (b->key < key_low) key_low = b->key; if (b->key > key_high) key_high = b->key; }
      break;
    }
  }
  // A bone's line should say which one it hangs from: the place where that is right for all of these.
  keys = P(P(sk, 0x18), 0x28); nkeys = *(uint16_t *)(P(sk, 0x18) + 0x6c); up_at = 0;
  static const char *pairs[][2] = { { "FOOT", "CALF" }, { "CALF", "THIGH" }, { "HAND", "FOREARM" }, { "FOREARM", "UPPERARM" } };
  for (int o = 2; o < 0x50 && !up_at; o += 2) {
    int all = 1;
    for (int j = 0; j < 8 && all; j++) {
      char a[32], c[32]; snprintf(a, sizeof a, "SKEL_%c_%s", j & 1 ? 'R' : 'L', pairs[j / 2][0]); snprintf(c, sizeof c, "SKEL_%c_%s", j & 1 ? 'R' : 'L', pairs[j / 2][1]);
      int x = ent_bone(ent, tag_of(a)), y = ent_bone(ent, tag_of(c)); int16_t v; if (x < 0 || y < 0 || x >= nkeys || y >= nkeys) { all = 0; break; }
      memcpy(&v, keys + x * 0x50 + o, 2); all = v == y;
    }
    if (all) up_at = o;
  }
  can_root = bones[0].index > 0 && bones[1].index > 0;
  static int once; if (bones[0].key && !once++) { char l[200];
    snprintf(l, sizeof l, "BikeRiderStill: hips %d hang from %d, low back %d from %d (found at %d)", bones[0].index, parent_of(bones[0].index), bones[1].index, bones[1].index < 0 ? -1 : parent_of(bones[1].index), up_at); say(l); }
  skel = sk;
  return bones[0].key && got > 15 ? NULL : "his bones aren't where they were expected";
}

static uint8_t *follow(uint8_t *p) { // through a jump or two
  for (int i = 0; i < 4 && ok(p); i++) {
    if (p[0] == 0xe9) p += 5 + *(int32_t *)(p + 1);
    else if (p[0] == 0xff && p[1] == 0x25) p = *(uint8_t **)(p + 6 + *(int32_t *)(p + 2));
    else break;
  }
  return p;
}
static uint8_t *cloth_plugin(void) { // BikeRiderCloth 1.1.2, or null
  uint8_t *f = follow(game + 0x50894c0); HMODULE m = NULL; if (f == game + 0x50894c0) return NULL;
  if (!GetModuleHandleExA(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT, (LPCSTR)f, &m) || !m || m == self) return NULL;
  uint8_t *b = (uint8_t *)m; uint8_t *pe = b + U32(b, 0x3c);
  if (f - b != 0x1db0 || U32(pe, 8) != 0xb3817e07 || U32(pe, 0x50) != 0x1d000) return NULL;
  return b;
}
// It leaves his watch where it is when that is more than 1.5 m from his wrist. In the two hand drag his hand is that far from
// the bars, so the watch hung over them. Further is fine here: the number is only used for that.
static void watch_reach(uint8_t *b) {
  float *far_most = (float *)(b + 0x120f0); DWORD was; if (*far_most != 1.5f) return;
  if (VirtualProtect(far_most, 4, PAGE_READWRITE, &was)) { *far_most = 3.0f; VirtualProtect(far_most, 4, was, &was); }
}
static Fill volatile *cloth_pointer(void) { uint8_t *b = cloth_plugin(); return b ? (Fill volatile *)(b + 0x180f0) : NULL; } // where it keeps the game's own function
// Where a watch goes, as BikeRiderCloth has it: the bone of his arm, the watch's own bone, how often seen, known or not, then
// its turn and place on that arm. All = how many bones he has with all he wears: another outfit, another number.
typedef struct { int arm, bone, seen, known; float q[4], p[3]; } Watch;
typedef struct { int all; Watch w; } Kept;
static Kept kept[8]; static int nkept, kept_read;
static void kept_name(char *f, int n) { f[0] = 0; DWORD l = GetModuleFileNameA(self, f, n - 8); char *d = l ? strrchr(f, '.') : NULL; if (d) strcpy(d, ".txt"); else f[0] = 0; }
static int watch_fine(const Watch *w, int all) { return w->arm > 0 && w->arm < all && w->bone > 0 && w->bone < all && all <= 4000 && fine(w->q, w->p) && fabsf(w->p[0]) < 0.1f && fabsf(w->p[1]) < 0.1f && fabsf(w->p[2]) < 0.1f; }
static void kept_load(void) {
  char f[300]; kept_name(f, sizeof f); FILE *h = f[0] ? fopen(f, "r") : NULL; if (!h) return; Kept k; memset(&k, 0, sizeof k);
  while (nkept < 8 && fscanf(h, "%d %d %d %f %f %f %f %f %f %f", &k.all, &k.w.arm, &k.w.bone, &k.w.q[0], &k.w.q[1], &k.w.q[2], &k.w.q[3], &k.w.p[0], &k.w.p[1], &k.w.p[2]) == 10) if (watch_fine(&k.w, k.all)) kept[nkept++] = k;
  fclose(h);
}
static void kept_save(void) {
  char f[300]; kept_name(f, sizeof f); FILE *h = f[0] ? fopen(f, "w") : NULL; if (!h) return;
  for (int i = 0; i < nkept; i++) { Watch *w = &kept[i].w; fprintf(h, "%d %d %d %.6f %.6f %.6f %.6f %.6f %.6f %.6f\n", kept[i].all, w->arm, w->bone, w->q[0], w->q[1], w->q[2], w->q[3], w->p[0], w->p[1], w->p[2]); }
  fclose(h);
}
// One look: 1 = noted something new, 2 = given back, 0 = nothing to do. With BikeRiderCloth's lock held.
static int watch_look(uint8_t *b) {
  uint8_t *sk = P(b, 0x18b40); if (!ok(sk)) return 0;
  int all = *(int *)(sk + 0x1d4), r = 0; if (all < 1 || all > 4000) return 0;
  for (int i = 0; i < 2; i++) {
    Watch *w = (Watch *)(b + 0x18000) + i; Kept *k = NULL; if (w->arm <= 0) continue;
    for (int j = 0; j < nkept; j++) if (kept[j].all == all && kept[j].w.arm == w->arm) k = &kept[j];
    if (w->known) {
      if (!watch_fine(w, all)) continue; float d = 0; if (k) for (int c = 0; c < 3; c++) d += fabsf(k->w.p[c] - w->p[c]); if (k) for (int c = 0; c < 4; c++) d += fabsf(k->w.q[c] - w->q[c]);
      if (k && k->w.bone == w->bone && d < 0.02f) continue;
      if (!k) { if (nkept == 8) { memmove(kept, kept + 1, sizeof(Kept) * 7); nkept--; } k = &kept[nkept++]; }
      k->all = all; k->w = *w; r = 1;
    } else if (k) { *w = k->w; w->seen = 29; w->known = 1; r = 2; } // 29: one short of sure, so it looks for itself as soon as he rides normally
  }
  return r;
}
static void on_watch(const char *name, const char *json, void *ctx) {
  static int broken, told_[3]; if (broken) return;
  __try {
    uint8_t *b = cloth_plugin(); if (!b) return;
    watch_reach(b);
    if (!kept_read) { kept_read = 1; kept_load(); }
    PSRWLOCK l = (PSRWLOCK)(b + 0x18b48); int r = 0; AcquireSRWLockExclusive(l);
    __try { r = watch_look(b); } __except (EXCEPTION_EXECUTE_HANDLER) { broken = 1; }
    ReleaseSRWLockExclusive(l);
    if (r == 1) kept_save();
    if (r && told_[r]++ < 6) say(r == 1 ? "BikeRiderStill: where his watch goes is noted" : "BikeRiderStill: his watch wasn't known yet, given what was noted before");
  } __except (EXCEPTION_EXECUTE_HANDLER) { broken = 1; }
}
static void dress(void) { // again now and then: that plugin can be loaded again on its own
  __try {
    Fill volatile *at = cloth_pointer(); if (!at || *at == h_fill || !ok((void *)*at)) return;
    o_fill = *at; MemoryBarrier(); *at = h_fill; fill_at = at;
    static int once; if (!once++) say("BikeRiderStill: his clothes are held with him");
  } __except (EXCEPTION_EXECUTE_HANDLER) { }
}
static uint8_t *local, *pass;
static const char *search(void) { // once, while loading: it goes through all of the game's code
  int n = 0;
  if (!local) {
    local = pattern("41 0F B7 40 02 C5 E1 76 DB 25 FF 7F 00 00 C5 F9 6F 04 82 41 0F B7 00 25 FF 7F 00 00 C5 F9 6F 0C 82 41 0F B7 40 04 C5 F9 76 E3 25 FF 7F 00 00", &n);
    if (!local || n != 1) { local = NULL; return "the game's bone function wasn't found"; }
    pass = pattern("C5 78 29 9C 24 10 01 00 00 C5 78 29 94 24 00 01 00 00 C5 78 29 8C 24 F0 00 00 00 C5 78 29 84 24 E0 00 00 00 C5 F8 29 BC 24 D0 00 00 00 C5 F8 29 B4 24 C0 00 00 00 8B 41 14 4C 89 44 24 68 48 89 94 24 80 00 00 00 48 89 44 24 60 48 85 C0 0F 84 ? ? ? ? 8B 81 D8 01 00 00", &n);
    if (!pass || n != 1) { local = pass = NULL; return "the game's pose function wasn't found"; }
    pass -= 19;
  }
  return NULL;
}
// Finds ViceHook's pointer to the game's function that gives a bone's place, and stands in it.
static const char *stand_in(void) {
  uint8_t *c = pass + 0x251; if (*c != 0xe8) return "the pose function has changed";
  uint8_t *s = c + 5 + *(int32_t *)(c + 1); if (s == local) return "wait"; // ViceHook isn't in there yet
  if (s[0] != 0x48 || s[1] != 0xb8 || s[10] != 0xff || s[11] != 0xe0) return "ViceHook's way in has changed";
  uint8_t *d = *(uint8_t **)(s + 2);
  uint8_t *v = (uint8_t *)GetModuleHandleA("ViceHook.dll"), *end = v ? v + U32(v + U32(v, 0x3c), 0x50) : NULL;
  if (!v || d < v || d + 0x80 > end) return "someone else is in ViceHook's place";
  Local volatile *at = NULL; // the first thing it does is call the game's own function, through its pointer
  for (int i = 0; i < 0x40 && !at; i++) {
    int n = d[i] == 0xff && d[i + 1] == 0x15 ? 6 : d[i] == 0x48 && d[i + 1] == 0x8b && d[i + 2] == 0x05 ? 7 : 0; if (!n) continue;
    uint8_t *to = d + i + n + *(int32_t *)(d + i + n - 4); if (to < v || to + 8 > end || ((uintptr_t)to & 7)) continue;
    if (*(uint8_t **)to == local || *(uint8_t **)to == (uint8_t *)h_local) at = (Local volatile *)to;
  }
  if (!at) return "ViceHook has changed";
  came_from = pass + 0x256;
  if (*at != (Local)local) return *at == h_local ? NULL : "someone else stands there";
  o_local = *at; MemoryBarrier(); *at = h_local; place_at = at;
  return NULL;
}
static void stop(void) {
  if (since && told < 40) {
    double t = now_s() - since; char l[360];
    if (t > 0.5) { told++; snprintf(l, sizeof l, "BikeRiderStill: held him still for %.1f s, %ld times a bone, clothes %ld times; meanwhile the game moved a bone up to %.0f cm and %.0f degrees (bone %d of the list) and rocked all of him %.0f cm and %.0f degrees; hips %s", t, (long)used, (long)clothes, sqrtf(far_) * 100, turned_ * 57.29578f, most, sqrtf(first_far) * 100, first_turn * 57.29578f, pushing ? "held against that" : "NOT held against that"); say(l); }
  }
  if (since && lost && !used) { static int n; if (n++ < 3) say("BikeRiderStill: couldn't tell whose bones were worked out, so he wasn't held"); }
  if (since && sides[0].least > 0 && told < 40) {
    char l[200]; snprintf(l, sizeof l, "BikeRiderStill: around his shoulders: %d and %d bones, %d and %d ways noted; furthest from the game's own %.0f and %.0f degrees, from the nearest noted then %.0f and %.0f",
      sides[0].n, sides[1].n, sides[0].notes, sides[1].notes, sides[0].least, sides[1].least, sides[0].near_, sides[1].near_); say(l); }
  sides[0].least = sides[1].least = 0; sides[0].much[0] = sides[0].much[1] = sides[1].much[0] = sides[1].much[1] = 0; if (active) heard_last = now_s();
  active = 0; weight = 0; since = 0; lost = 0; pushing = 0; hips_n = 0; feet_n = 0; first_n = 0; first_turn = first_far = 0; far_ = turned_ = 0; used = clothes = 0; for (int i = 0; i < nbones; i++) bones[i].n = bones[i].rooted = 0;
}
static void on_still(const char *name, const char *json, void *ctx) {
  __try {
    float w = json ? (float)strtod(json, NULL) : 0; double t = now_s();
    if (!(w > 0.001f)) { stop(); return; }
    if (off_why) return;
    if (w > 1) w = 1;
    if (active && t - heard > 0.6) stop();
    if (!active || t - looked > 0.25) {
      looked = t; const char *why = place_at && *place_at == h_local ? NULL : stand_in();
      if (why && !strcmp(why, "wait")) return;
      if (!why) why = find_him();
      if (why) { stop(); static int n; char l[160]; if (n++ < 4) { snprintf(l, sizeof l, "BikeRiderStill: %s", why); say(l); } if (n >= 4) off_why = why; return; }
      dress();
    }
    if (!active) { since = t; for (int i = 0; i < nbones; i++) bones[i].n = 0; }
    arms_aim();
    weight = w; heard = t; MemoryBarrier(); active = 1;
    if (hips_n > 1 && !pushing) { char l[80]; snprintf(l, sizeof l, "\"%.4f %.4f %.4f\"", hips_at[0], hips_at[1], hips_at[2]); emit("bikelifevice.still_hips", l); }
    if (feet_n == 3) { // his feet stay with a bicycle's pedals: bike_rider puts them there
      char l[220]; const float *a = feet_at[0], *c = feet_at[1];
      snprintf(l, sizeof l, "\"%.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f\"", a[0], a[1], a[2], a[3], a[4], a[5], a[6], c[0], c[1], c[2], c[3], c[4], c[5], c[6]);
      emit("bikelifevice.still_feet", l);
    }
    if (bones[0].n > 1) emit("bikelifevice.still_on", "1"); // for bike_rider: it works
  } __except (EXCEPTION_EXECUTE_HANDLER) { active = 0; off_why = "a fault"; say("BikeRiderStill: a fault, off"); }
}
// "x y z x y z": how far his hips and his low back go, on him as a whole
static void on_push(const char *name, const char *json, void *ctx) {
  __try {
    if (!active || !json) return;
    while (*json == '"' || *json == '[') json++;
    float v[6]; for (int i = 0; i < 6; i++) { char *e; v[i] = (float)strtod(json, &e); if (e == json || !(fabsf(v[i]) < 2)) return; json = e; while (*json == ',') json++; }
    for (int i = 0; i < 6; i++) push[i / 3][i % 3] = v[i];
    MemoryBarrier(); pushing = 1;
  } __except (EXCEPTION_EXECUTE_HANDLER) { }
}
static void on_end(const char *name, const char *json, void *ctx) { stop(); }
static void unload(void) {
  active = 0;
  if (place_at && *place_at == h_local) *place_at = o_local;
  __try { Fill volatile *at = fill_at ? cloth_pointer() : NULL; if (at && *at == h_fill) *at = o_fill; } __except (EXCEPTION_EXECUTE_HANDLER) { }
  place_at = NULL; fill_at = NULL;
  for (int i = 0; i < 7; i++) if (ids[i]) { unsubscribe(ids[i]); ids[i] = 0; }
}
static const uint8_t B_PTR[10] = {0x56,0x48,0x83,0xec,0x20,0xe8,0x86,0x8f,0x1c,0xfb}, B_SKEL[10] = {0x56,0x48,0x83,0xec,0x20,0x48,0x89,0xce,0xe8,0x43}, B_BONE[10] = {0x56,0x57,0x48,0x83,0xec,0x28,0x48,0x85,0xc9,0x74};
static const char *look_up(void) {
  if (memcmp(game + 0x526e340, B_PTR, 10) || memcmp(game + 0x4e258a0, B_SKEL, 10) || memcmp(game + 0x4bea240, B_BONE, 10)) return "not the game build it knows";
  ent_ptr = (void *)(game + 0x526e340); ent_skel = (void *)(game + 0x4e258a0); ent_bone = (void *)(game + 0x4bea240); return NULL;
}
__declspec(dllexport) void ViceHookOnLoad(void) {
  if (ids[0]) return; HMODULE v = GetModuleHandleA("ViceHook.dll"); if (!v) return;
  uint8_t *(*base)(void) = (void *)GetProcAddress(v, "getGameBase"); say = (void *)GetProcAddress(v, "logLine");
  subscribe = (void *)GetProcAddress(v, "eventSubscribe"); unsubscribe = (void *)GetProcAddress(v, "eventUnsubscribe"); emit = (void *)GetProcAddress(v, "eventEmit");
  n_init = (void *)GetProcAddress(v, "nativeInit"); n_call = (void *)GetProcAddress(v, "nativeCall"); pattern = (void *)GetProcAddress(v, "patternFind");
  if (!say) return; if (!base || !subscribe || !unsubscribe || !emit || !n_init || !n_call || !pattern) { say("BikeRiderStill: needs a newer ViceHook, off"); return; }
  game = base(); if (!game) return;
  const char *why; __try { why = look_up(); if (!why) why = search(); } __except (EXCEPTION_EXECUTE_HANDLER) { why = "the game's code could not be read"; }
  if (why) { char l[120]; snprintf(l, sizeof l, "BikeRiderStill: %s, off", why); say(l); return; }
  list();
  ids[0] = subscribe(self, "bikelifevice.still", on_still, NULL); ids[1] = subscribe(self, "left_vehicle", on_end, NULL);
  ids[2] = subscribe(self, "player_died", on_end, NULL); ids[3] = subscribe(self, "mods_reloading", on_end, NULL);
  ids[4] = subscribe(self, "bikelifevice.still_push", on_push, NULL);
  ids[5] = subscribe(self, "bikelifevice.watch", on_watch, NULL);
  ids[6] = subscribe(self, "bikelifevice.arms", on_arms, NULL);
  say(ids[0] ? "BikeRiderStill 0.8-test: on" : "BikeRiderStill: could not listen, off");
}
#ifndef TESTING
BOOL WINAPI DllMain(HINSTANCE m, DWORD why, LPVOID r) {
  if (why == DLL_PROCESS_ATTACH) { self = m; DisableThreadLibraryCalls(m); }
  else if (why == DLL_PROCESS_DETACH && !r) { unload(); Sleep(30); }
  return TRUE;
}
#endif
