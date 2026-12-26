// BikeTailTidy 1.3.0-test5 by DatSavageCactus: tail tidies for the Double-T, Carbon RS, Lectro, Alvino V1, Cliffhanger and
// FCR 1000 (GTA VI 1.0.2.1, ViceHook 0.28.1 or newer)
// Copyright (c) 2026 DatSavageCactus. All rights reserved. No edits or re-uploads without permission: see LICENSE.
//
// The bike's plate holder hangs on two bones that move nothing else, and the plate, its lamp and the rear blinkers hang
// on one of them. Just before the game draws a Double-T this shrinks those two to nothing and gives the plate and the
// blinkers their new places. No game file changes.
// Only a Double-T with the mod shop's "Street Plate Position" gets it, which bike_tidy renames. The game puts a fitted
// part's bones behind the bike's own, so that part is found there, and its own holder is shrunk away too.
// The other bikes work the same way from the tables in bike_tail_tidy_bikes.h: one mod shop option each, see KINDS.
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <stdio.h>
#include <math.h>
#include <stdint.h>
#include <string.h>

static HMODULE self; static uint8_t *game; static void (*say)(const char *);
static int (*hook_install)(HMODULE, void *, void *, void **, const void *, int); static BOOL (*hook_remove)(int);
static int hooks[2];
static inline int ok(const void *p) { uint64_t a = (uint64_t)p; return a > 0x10000 && a < 0x7fffffffffffull; }
static inline uint8_t *P(const uint8_t *p, uint32_t o) { return *(uint8_t **)(p + o); }
static inline uint32_t U32(const uint8_t *p, uint32_t o) { return *(uint32_t *)(p + o); }

typedef struct { float q[4], p[4], s[4]; } Mtx; // as the game keeps a bone: turn, place, size
static void qmul(const float *a, const float *b, float *o) {
  float x = a[3]*b[0] + a[0]*b[3] + a[1]*b[2] - a[2]*b[1], y = a[3]*b[1] - a[0]*b[2] + a[1]*b[3] + a[2]*b[0];
  float z = a[3]*b[2] + a[0]*b[1] - a[1]*b[0] + a[2]*b[3], w = a[3]*b[3] - a[0]*b[0] - a[1]*b[1] - a[2]*b[2];
  o[0] = x; o[1] = y; o[2] = z; o[3] = w;
}
static void spin(const float *q, const float *v, float *o) {
  float t[3] = { 2*(q[1]*v[2]-q[2]*v[1]), 2*(q[2]*v[0]-q[0]*v[2]), 2*(q[0]*v[1]-q[1]*v[0]) };
  float r[3] = { v[0]+q[3]*t[0]+q[1]*t[2]-q[2]*t[1], v[1]+q[3]*t[1]+q[2]*t[0]-q[0]*t[2], v[2]+q[3]*t[2]+q[0]*t[1]-q[1]*t[0] };
  memcpy(o, r, 12);
}
static void hang(const Mtx *up, const float *q, const float *p, Mtx *o) { // a bone hung on `up`
  float v[3] = { p[0]*up->s[0], p[1]*up->s[1], p[2]*up->s[2] }, r[3], t[4];
  spin(up->q, v, r); qmul(up->q, q, t); memcpy(o->q, t, 16); for (int i = 0; i < 3; i++) o->p[i] = up->p[i] + r[i];
}

// The Double-T, option B: tucked under the seat. Places are on the bike: right, forward, up, in metres.
enum { ENG, SKIN, PLATE, LAMP, IL, ILG, IR, IRG, FRAG, NB };
static const uint32_t NAME[NB] = { 0x8350eeb2, 0x7e8ee2c7, 0x567b0a43, 0xc2a3b491, 0xed2acc8f, 0x3dcda6a2, 0x06b84fd2, 0xa931529a, 0x689cd017 };
#define BONES 111
static const float NONE = 0.001f; // small enough to be gone. Not 0: the game may divide by it
static const float LAMP_AT[3] = { 0, -0.84f, 0.305f };
static const float PLATE_AT[3] = { 0, -0.805f, 0.267f }; // 4 mm off the exhaust at the closest
static const float TILT = 73.6f; // degrees the plate leans further in under the tail than on the stock holder
static const float BLINK[3] = { 0.018f, 0.088f, 0.092f }; // the blinkers: in to the exhaust, forward and up
typedef struct { int i[NB]; float q[4], left[3], right[3]; } Bike; // bones by number, the plate's stock turn, the blinkers' stock places

// Which bones data belongs to a Double-T. Asked for everything the game draws, so the answer is kept.
typedef struct { uint8_t *data; int is; ULONGLONG when; } Known;
static Known known[4096]; static Bike bikes[8]; static uint8_t *bike_data[8]; static volatile LONG n_bikes; static SRWLOCK lock = SRWLOCK_INIT;
static int read_bike(uint8_t *d, Bike *b) {
  if (*(uint16_t *)(d + 0x6c) != BONES) return 0;
  uint8_t *r = P(d, 0x28); if (!ok(r)) return 0;
  for (int k = 0; k < NB; k++) {
    b->i[k] = -1; for (int i = 0; i < BONES; i++) if (U32(r + 0x50*i, 0x1c) == NAME[k]) b->i[k] = i;
    if (b->i[k] < 0) return 0;
  }
  memcpy(b->q, r + 0x50*b->i[PLATE], 16); memcpy(b->left, r + 0x50*b->i[IL] + 0x10, 12); memcpy(b->right, r + 0x50*b->i[IR] + 0x10, 12);
  // another bike can have the same bones at other places: only the one these places were measured on
  float *p = (float *)(r + 0x50*b->i[PLATE] + 0x10); return fabsf(p[1] + 0.9443f) < 0.01f && fabsf(p[2] - 0.1237f) < 0.01f;
}
static const Bike *bike_of(uint8_t *sk, ULONGLONG now) {
  uint8_t *d = P(sk, 0x18); if (!ok(d)) return NULL;
  Known *k = &known[((uint64_t)d >> 4) * 0x9E3779B97F4A7C15ull >> 52];
  if (k->data == d && now - k->when < 3000) {
    if (!k->is) return NULL;
    const Bike *b = &bikes[k->is - 1]; uint8_t *r = P(d, 0x28); // still the same bike there?
    if (*(uint16_t *)(d + 0x6c) == BONES && ok(r) && U32(r + 0x50*b->i[PLATE], 0x1c) == NAME[PLATE] && U32(r + 0x50*b->i[SKIN], 0x1c) == NAME[SKIN]) return b;
  }
  Bike b; int is = 0;
  if (read_bike(d, &b)) {
    AcquireSRWLockExclusive(&lock);
    for (int i = 0; i < 8; i++) if (bike_data[i] == d) is = i + 1;
    if (!is) is = n_bikes++ % 8 + 1; // the oldest makes room
    bikes[is - 1] = b; bike_data[is - 1] = d;
    ReleaseSRWLockExclusive(&lock);
  }
  k->data = NULL; k->is = is; k->when = now; MemoryBarrier(); k->data = d;
  return is ? &bikes[is - 1] : NULL;
}

// "Street Plate Position": its holder hangs on its first bone, its plate and the lenses of its blinkers have their own.
enum { S_HOLD, S_PLATE, S_IL, S_ILG, S_IR, S_IRG, NS };
static const uint32_t STREET[NS] = { 0xb441298b, 0x8e174ab3, 0xd5a3e07d, 0xb5414c22, 0xe1b1b004, 0x250c1d0d };
static const float LENS[3] = { 0.070f, -0.792f, 0.297f }; // inside the stock blinkers' housings: one pair shows, whichever the game draws
typedef struct { uint8_t *sk; int on; } Fitted;
static Fitted fitted[256];
static volatile LONG tidied, bad; static ULONGLONG told; static int lines;
static Fitted *slot_of(uint8_t *sk) { return &fitted[((uint64_t)sk >> 4) * 0x9E3779B97F4A7C15ull >> 56]; }
static int street(uint8_t *sk, int *o) { // the numbers of its bones on this bike; 0 when it isn't fitted
  int n = (int)U32(sk, 0x14), all = (int)U32(sk, 0x1d4), from = (int)U32(sk, 0x1d0); if (n < 2 || n > 48 || from != BONES) return 0;
  for (int i = 1; i < n; i++) {
    uint8_t *d = P(sk, 0x18 + 8 * i); if (!ok(d)) return 0;
    int c = *(uint16_t *)(d + 0x6c); uint8_t *r = P(d, 0x28); if (from + c > all) return 0;
    if (c && ok(r) && U32(r, 0x1c) == STREET[S_HOLD]) {
      for (int k = 0; k < NS; k++) { o[k] = -1; for (int j = 0; j < c; j++) if (U32(r + 0x50*j, 0x1c) == STREET[k]) o[k] = from + j; }
      return 1;
    }
    from += c;
  }
  return 0;
}
static inline Mtx *at(uint8_t *sk, int i, int own) {
  uint8_t *m = P(sk, 0); int k = (int)U32(sk, 0x1d8), n = (int)U32(sk, 0x1d4); if (!ok(m) || k < 1 || k > 4000 || i >= n) return NULL;
  int16_t s = ((int16_t *)(m + k * 0x60 + 0x30))[i]; if (s < 0 || s >= k) return NULL;
  return (Mtx *)(m + (own ? 0 : k * 0x30 + 0x30) + s * 0x30);
}
static void set(Mtx *m, const Mtx *v) { if (memcmp(m->q, v->q, 16) || memcmp(m->p, v->p, 12) || memcmp(m->s, v->s, 12)) { memcpy(m->q, v->q, 16); memcpy(m->p, v->p, 12); memcpy(m->s, v->s, 12); } }
static int put(uint8_t *sk, const Bike *b, const int *st) {
  Mtx *g[NB], *own[NB]; for (int k = 0; k < NB; k++) if (!(g[k] = at(sk, b->i[k], 0)) || !(own[k] = at(sk, b->i[k], 1))) return 0;
  Mtx eng, m; memcpy(&eng, g[FRAG], sizeof eng); hang(g[FRAG], own[ENG]->q, own[ENG]->p, &eng); // it shakes with the engine
  if (!(eng.s[0] > 0.5f && eng.s[0] < 2)) return 0;
  const float h = TILT * 3.14159265f / 360, t[4] = { sinf(h), 0, 0, cosf(h) }, one[4] = { 0, 0, 0, 1 }; float q[4];
  m = *g[PLATE]; memcpy(m.s, eng.s, 12); qmul(t, b->q, q); hang(&eng, q, PLATE_AT, &m); set(g[PLATE], &m);
  for (int side = 0; side < 2; side++) {
    int k = side ? IR : IL; const float *r = side ? b->right : b->left, p[3] = { r[0] + (side ? -BLINK[0] : BLINK[0]), r[1] + BLINK[1], r[2] + BLINK[2] };
    m = *g[k]; memcpy(m.s, eng.s, 12); hang(&eng, own[k]->q, p, &m); set(g[k], &m);
    Mtx c = *g[k + 1]; memcpy(c.s, eng.s, 12); hang(&m, own[k + 1]->q, own[k + 1]->p, &c); set(g[k + 1], &c);
  }
  m = *g[LAMP]; for (int i = 0; i < 3; i++) m.s[i] = NONE; hang(&eng, one, LAMP_AT, &m); set(g[LAMP], &m);
  m = *g[ENG]; memcpy(m.q, eng.q, 16); memcpy(m.p, eng.p, 12); for (int i = 0; i < 3; i++) m.s[i] = NONE; set(g[ENG], &m);
  m = *g[SKIN]; for (int i = 0; i < 3; i++) m.s[i] = NONE; set(g[SKIN], &m);
  Mtx *t2; if (st[S_PLATE] >= 0 && (t2 = at(sk, st[S_PLATE], 0))) { m = *t2; memcpy(m.s, eng.s, 12); hang(&eng, q, PLATE_AT, &m); set(t2, &m); }
  for (int k = S_IL; k <= S_IRG; k++) if (st[k] >= 0 && (t2 = at(sk, st[k], 0))) { // the lens is on its own bone, in the same place
    const float p[3] = { k >= S_IR ? LENS[0] : -LENS[0], LENS[1], LENS[2] }; m = *t2; memcpy(m.s, eng.s, 12); hang(&eng, one, p, &m); set(t2, &m);
  }
  if (st[S_HOLD] >= 0 && (t2 = at(sk, st[S_HOLD], 0))) { m = *t2; for (int i = 0; i < 3; i++) m.s[i] = NONE; hang(&eng, one, LAMP_AT, &m); set(t2, &m); }
  return 1;
}
// Back to how the game has it: a bike that stands still isn't worked out again by itself.
static void undo(uint8_t *sk, const Bike *b) {
  static const int order[8] = { ENG, SKIN, PLATE, LAMP, IL, ILG, IR, IRG }, up[8] = { FRAG, FRAG, ENG, ENG, ENG, IL, ENG, IR };
  for (int k = 0; k < 8; k++) {
    Mtx *g = at(sk, b->i[order[k]], 0), *own = at(sk, b->i[order[k]], 1), *u = at(sk, b->i[up[k]], 0); if (!g || !own || !u) return;
    Mtx m = *g; hang(u, own->q, own->p, &m); for (int i = 0; i < 3; i++) m.s[i] = u->s[i] * own->s[i]; set(g, &m);
  }
}

// The other bikes. Each has one mod shop option that becomes its tidy; without that option nothing on it is touched.
typedef struct { int bone, up; uint32_t name; float q[4], p[3], size; } Put; // size 0: shrunk away
typedef struct {
  const char *title; int bones, hang; uint32_t hang_name; // everything is placed on the bone `hang`
  struct { uint32_t name; float p[3]; } mark[2];          // two bones and their places, to tell the bike by
  const Put *stock; int n_stock;
  struct { uint32_t root; const Put *put; int n; } part[2]; int n_parts, key; // the option's own pieces; `key` is only in that option
} Kind;
#include "bike_tail_tidy_bikes.h"
enum { NK = sizeof KINDS / sizeof *KINDS };
static Known kinds[4096]; // the same for these bikes: is = place in KINDS + 1
static int same_bones(uint8_t *d, const Put *t, int n) { // whether every bone in the table is where the table says
  int c = *(uint16_t *)(d + 0x6c); uint8_t *r = P(d, 0x28); if (n && !ok(r)) return 0;
  for (int i = 0; i < n; i++) if (t[i].bone >= c || U32(r + 0x50*t[i].bone, 0x1c) != t[i].name) return 0;
  return 1;
}
static int is_kind(uint8_t *d, const Kind *k) {
  uint8_t *r = P(d, 0x28);
  if (*(uint16_t *)(d + 0x6c) != k->bones || !ok(r) || U32(r + 0x50*k->hang, 0x1c) != k->hang_name || !same_bones(d, k->stock, k->n_stock)) return 0;
  for (int m = 0; m < 2; m++) {
    int i = 0; while (i < k->bones && U32(r + 0x50*i, 0x1c) != k->mark[m].name) i++; if (i == k->bones) return 0;
    const float *p = (float *)(r + 0x50*i + 0x10); for (int a = 0; a < 3; a++) if (!(fabsf(p[a] - k->mark[m].p[a]) < 0.005f)) return 0;
  }
  return 1;
}
static const Kind *kind_of(uint8_t *sk, ULONGLONG now) {
  uint8_t *d = P(sk, 0x18); if (!ok(d)) return NULL;
  Known *k = &kinds[((uint64_t)d >> 4) * 0x9E3779B97F4A7C15ull >> 52];
  if (k->data == d && now - k->when < 3000) {
    int is = k->is; if (!is) return NULL;
    const Kind *b = &KINDS[is - 1]; uint8_t *r = P(d, 0x28); // still the same bike there?
    if (*(uint16_t *)(d + 0x6c) == b->bones && ok(r) && U32(r + 0x50*b->hang, 0x1c) == b->hang_name && same_bones(d, b->stock, b->n_stock)) return b;
  }
  int is = 0; for (int i = 0; i < NK && !is; i++) if (is_kind(d, &KINDS[i])) is = i + 1;
  k->data = NULL; k->is = is; k->when = now; MemoryBarrier(); k->data = d;
  return is ? &KINDS[is - 1] : NULL;
}
static int option(uint8_t *sk, const Kind *b, int *first) { // where the bones of its option's pieces start; 0 when it isn't fitted
  int n = (int)U32(sk, 0x14), all = (int)U32(sk, 0x1d4), from = (int)U32(sk, 0x1d0); first[0] = first[1] = -1;
  if (n < 2 || n > 48 || from != b->bones) return 0;
  for (int i = 1; i < n; i++) {
    uint8_t *d = P(sk, 0x18 + 8 * i); if (!ok(d)) return 0;
    int c = *(uint16_t *)(d + 0x6c); uint8_t *r = P(d, 0x28); if (from + c > all) return 0;
    if (c && ok(r)) for (int k = 0; k < b->n_parts; k++)
      if (first[k] < 0 && c == b->part[k].n && U32(r, 0x1c) == b->part[k].root && same_bones(d, b->part[k].put, c)) first[k] = from;
    from += c;
  }
  return first[b->key] >= 0;
}
static void place(uint8_t *sk, const Mtx *up, int from, const Put *t, int n) {
  for (int i = 0; i < n; i++) {
    Mtx *g = at(sk, from + t[i].bone, 0), m; if (!g) continue;
    m = *g; hang(up, t[i].q, t[i].p, &m); for (int a = 0; a < 3; a++) m.s[a] = up->s[a] * (t[i].size ? t[i].size : NONE); set(g, &m);
  }
}
static int put_kind(uint8_t *sk, const Kind *b, const int *first) {
  Mtx *h = at(sk, b->hang, 0); if (!h || !(h->s[0] > 0.5f && h->s[0] < 2)) return 0;
  Mtx up = *h; place(sk, &up, 0, b->stock, b->n_stock);
  for (int k = 0; k < b->n_parts; k++) if (first[k] >= 0) place(sk, &up, first[k], b->part[k].put, b->part[k].n);
  return 1;
}
static void undo_kind(uint8_t *sk, const Kind *b) { // from the holder outwards, each on the one above it
  for (int k = 0; k < b->n_stock; k++) {
    Mtx *g = at(sk, b->stock[k].bone, 0), *own = at(sk, b->stock[k].bone, 1), *u = at(sk, b->stock[k].up, 0); if (!g || !own || !u) return;
    Mtx m = *g; hang(u, own->q, own->p, &m); for (int i = 0; i < 3; i++) m.s[i] = u->s[i] * own->s[i]; set(g, &m);
  }
}
static void look_kind(uint8_t *sk, ULONGLONG now) {
  const Kind *b = kind_of(sk, now); if (!b) return;
  int first[2], is = option(sk, b, first); Fitted *f = slot_of(sk); int was = f->sk == sk && f->on;
  if (f->sk != sk || was != is) {
    f->on = is; f->sk = sk;
    if (was && !is) undo_kind(sk, b);
    static int told_kinds; if (told_kinds < 60) {
      told_kinds++; char l[200]; int n = (int)U32(sk, 0x14) - 1;
      if (is) snprintf(l, sizeof l, "BikeTailTidy: a %s has the tail tidy (%d parts with bones, its own start at %d %d)", b->title, n, first[0], first[1]);
      else snprintf(l, sizeof l, "BikeTailTidy: a %s without the tail tidy (%d parts with bones), left as it is", b->title, n);
      say(l);
    }
  }
  if (is && put_kind(sk, b, first)) InterlockedIncrement(&tidied);
}

#define FEWEST 90 // bones on the smallest of these bikes
static int big(uint8_t *sk) { return ok(sk) && U32(sk, 0x1d4) >= FEWEST && U32(sk, 0x1d4) <= 4000; }
static int hidden(uint8_t *sk, int i) { // whether the game itself hides this bone's pieces
  uint8_t *m = P(sk, 0); int k = (int)U32(sk, 0x1d8), n = (int)U32(sk, 0x1d4); if (!ok(m) || i >= n) return -1;
  return (((uint32_t *)(m + k * 0x60 + n * 4 + 0x30))[i >> 5] >> (i & 31)) & 1;
}
static void look(uint8_t *sk) {
  __try {
    if (!big(sk)) return;
    ULONGLONG now = GetTickCount64(); const Bike *b = bike_of(sk, now); if (!b) { look_kind(sk, now); return; }
    int st[NS], is = street(sk, st); Fitted *f = slot_of(sk); int was = f->sk == sk && f->on;
    if (f->sk != sk || was != is) {
      f->on = is; f->sk = sk;
      if (was && !is) undo(sk, b);
      if (lines < 40) {
        lines++; char l[260];
        if (is) { Mtx *i = at(sk, b->i[IL], 0), *h = at(sk, b->i[ENG], 0); snprintf(l, sizeof l, "BikeTailTidy: a Double-T has the tail tidy (%d parts with bones, bones %d %d %d %d %d %d; stock holder hidden %d size %.3f, stock blinker hidden %d size %.3f)",
          (int)U32(sk, 0x14) - 1, st[0], st[1], st[2], st[3], st[4], st[5], hidden(sk, b->i[ENG]), h ? h->s[0] : -1.f, hidden(sk, b->i[IL]), i ? i->s[0] : -1.f); }
        else snprintf(l, sizeof l, "BikeTailTidy: a Double-T without the tail tidy (%d parts with bones), left as it is", (int)U32(sk, 0x14) - 1);
        say(l);
      }
    }
    if (is && put(sk, b, st)) InterlockedIncrement(&tidied);
    if (is && now - told > 10000 && lines < 40) { told = now; lines++; char l[140]; snprintf(l, sizeof l, "BikeTailTidy: tidied %ld times, trouble %ld", tidied, bad); say(l); }
  } __except (EXCEPTION_EXECUTE_HANDLER) { if (InterlockedIncrement(&bad) == 1) say("BikeTailTidy: could not read a bike"); }
}
// Every bolt-on part gets its place here, the plate too: from the bones, before the bike itself is drawn.
typedef uint64_t (*Part)(uint8_t *, uint8_t *, uint8_t *, uint64_t, uint64_t, uint64_t, uint64_t, uint64_t, uint64_t);
static Part o_part;
static uint64_t h_part(uint8_t *part, uint8_t *c, uint8_t *owner, uint64_t d, uint64_t e, uint64_t f, uint64_t g, uint64_t h, uint64_t i) {
  uint8_t *sk = NULL;
  __try { if (ok(owner) && ok(P(owner, 0)) && P(P(owner, 0), 0xa8) == game + 0x4e258a0) sk = ((uint8_t *(*)(uint8_t *))(game + 0x4e258a0))(owner); } __except (EXCEPTION_EXECUTE_HANDLER) { sk = NULL; }
  if (sk) look(sk);
  return o_part(part, c, owner, d, e, f, g, h, i);
}
static void *(*o_draw)(uint8_t *, void *, uint32_t, void *, uint16_t, uint8_t, uint8_t);
static void *h_draw(uint8_t *sk, void *a, uint32_t b, void *c, uint16_t d, uint8_t e, uint8_t f) { look(sk); return o_draw(sk, a, b, c, d, e, f); }

static const uint8_t B_PART[17] = {0x41,0x57,0x41,0x56,0x41,0x55,0x41,0x54,0x56,0x57,0x55,0x53,0x48,0x81,0xec,0x08,0x01};
static const uint8_t B_SKEL[10] = {0x56,0x48,0x83,0xec,0x20,0x48,0x89,0xce,0xe8,0x43};
static const uint8_t B_DRAW[16] = {0x41,0x57,0x41,0x56,0x41,0x55,0x41,0x54,0x56,0x57,0x55,0x53,0x48,0x83,0xec,0x58};
static void unhook(void) { for (int i = 1; i >= 0; i--) if (hooks[i]) { hook_remove(hooks[i]); hooks[i] = 0; } }
__declspec(dllexport) void ViceHookOnLoad(void) {
  if (hooks[0]) return;
  HMODULE v = GetModuleHandleA("ViceHook.dll"); if (!v) return;
  uint8_t *(*base)(void) = (void *)GetProcAddress(v, "getGameBase");
  say = (void *)GetProcAddress(v, "logLine"); hook_install = (void *)GetProcAddress(v, "hookInstall"); hook_remove = (void *)GetProcAddress(v, "hookRemove");
  if (!say) return; if (!base || !hook_install || !hook_remove) { say("BikeTailTidy: needs ViceHook 0.28.1 or newer, off"); return; }
  game = base(); if (!game) return;
  if (memcmp(game + 0x4e258a0, B_SKEL, 10)) { say("BikeTailTidy: not the game build it knows, off"); return; }
  hooks[0] = hook_install(self, game + 0x4f47bd0, h_part, (void **)&o_part, B_PART, 17);
  hooks[1] = hook_install(self, game + 0x4e332b0, h_draw, (void **)&o_draw, B_DRAW, 16);
  char l[160]; snprintf(l, sizeof l, "BikeTailTidy 1.3.0-test5: %s (%d %d)", hooks[0] && hooks[1] ? "on" : "could not hook, off", hooks[0], hooks[1]);
  if (!hooks[0] || !hooks[1]) unhook(); say(l);
}
BOOL WINAPI DllMain(HINSTANCE m, DWORD why, LPVOID r) {
  if (why == DLL_PROCESS_ATTACH) { self = m; DisableThreadLibraryCalls(m); }
  else if (why == DLL_PROCESS_DETACH && !r) { unhook(); Sleep(30); }
  return TRUE;
}
