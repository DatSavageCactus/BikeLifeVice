// BikeRiderCloth.asi, part of BikeLifeVice 1.1.0 by DatSavageCactus
// Copyright (c) 2026 DatSavageCactus. All rights reserved. No edits or re-uploads without permission: see LICENSE.
//
// Makes the rider's clothes follow him when the mod stands him up.
//
// The game works out loose clothes before ViceHook moves his bones, from the pose the game had
// him in. So when he stands on the seat his shirt still hangs on a man who is sitting. Here the
// clothes step is shown the pose he really has, and the game's own pose is put back right after,
// so nothing is applied twice. It does nothing at all unless the mod is lifting him.
//
// Where the game keeps these things in build 1.0.2.1 was worked out by the VI-Emotes project
// (github.com/skicarver522/VI-Emotes, MIT License). Thank you to them.
#include <windows.h>
#include <stdio.h>
#include <string.h>
#include <math.h>

typedef unsigned char U8;
typedef unsigned short U16;
typedef unsigned int U32;
typedef unsigned long long U64;

// ---- the game, build 1.0.2.1
#define RVA_CLOTH_JOB 0x048B0590u
#define RVA_SKEL_KIND 0x0AB7F600u
#define RVA_ENTITY    0x0526E340u // script handle -> entity
#define RVA_SKELETON  0x04E258A0u // ped -> skeleton
#define RVA_BONE      0x04BEA240u // ped, bone tag -> bone number
static const U8 B_CLOTH[12] = {0x41, 0x57, 0x41, 0x56, 0x41, 0x55, 0x41, 0x54, 0x56, 0x57, 0x55, 0x53};
static const U8 B_ENTITY[10] = {0x56, 0x48, 0x83, 0xEC, 0x20, 0xE8, 0x86, 0x8F, 0x1C, 0xFB};
static const U8 B_SKELETON[10] = {0x56, 0x48, 0x83, 0xEC, 0x20, 0x48, 0x89, 0xCE, 0xE8, 0x43};
static const U8 B_BONE[10] = {0x56, 0x57, 0x48, 0x83, 0xEC, 0x28, 0x48, 0x85, 0xC9, 0x74};
#define TAG_ROOT 0xF936
#define TAG_PELVIS 0xDB88
#define TAG_SPINE 0x2D31

typedef void (*LogFn)(const char*);
typedef int (*HookFn)(HMODULE, void*, void*, void**, const void*, int);
typedef BOOL (*UnhookFn)(int);
typedef void* (*BaseFn)(void);
typedef U8 (*JobFn)(void*);
typedef void* (*EntityFn)(const void*);
typedef void* (*SkeletonFn)(void*);
typedef int (*BoneFn)(void*, U32);
// A ped is 16 bytes, so Windows passes the address of a copy.
typedef BOOL (*TurnFn)(const U64*, int, float, float, float);
typedef void (*ClearFn)(const U64*, int);
typedef BOOL (*MoveFn)(const U64*, int, float, float, float, float, float, float);

static LogFn g_log;
static HookFn g_hook;
static UnhookFn g_unhook;
static U8* g_base;
static EntityFn g_entity;
static SkeletonFn g_skeleton;
static BoneFn g_bone;
static JobFn g_job;
static TurnFn g_turn;
static ClearFn g_turn_clear, g_move_clear;
static MoveFn g_move;
static int g_ids[5];
static HMODULE g_me;

// ---- what the mod has set on the ped
typedef struct { int tag, bone; float q[4], t[3]; U8 turned, moved; } Piece;
#define PIECES 64
static SRWLOCK g_lock = SRWLOCK_INIT;
static U64 g_ped[2];
static void* g_state;       // his skeleton
static int g_root = -1;
static ULONGLONG g_looked;
static Piece g_piece[PIECES];
static int g_pieces;
static volatile LONG g_lifted; // is he lifted at all?
static unsigned g_ran, g_set, g_missed, g_strange;
static ULONGLONG g_said;
static int g_says;

static int looks_ok(const void* p) { return (U64)p >= 0x10000u && (U64)p < 0x7FFFFFFFFFFFull; }

// Faults are only caught in a function that is called from the guarded one.
#define GUARD(call, fail) __try { return call; } __except (EXCEPTION_EXECUTE_HANDLER) { return fail; }

static __declspec(noinline) void* find_state_(const U64* ped, int* root) {
    void* e = g_entity(ped);
    if (!looks_ok(e)) return 0;
    *root = g_bone(e, TAG_ROOT);
    return g_skeleton(e);
}
static void* find_state(const U64* ped, int* root) { GUARD(find_state_(ped, root), 0) }
static __declspec(noinline) int find_bone_(const U64* ped, int tag) {
    void* e = g_entity(ped);
    return looks_ok(e) ? g_bone(e, (U32)tag) : -1;
}
static int find_bone(const U64* ped, int tag) { GUARD(find_bone_(ped, tag), -1) }

static void count_lifted(void) {
    int up = 0;
    for (int i = 0; i < g_pieces; i++)
        if (g_piece[i].moved && fabsf(g_piece[i].t[0]) + fabsf(g_piece[i].t[1]) + fabsf(g_piece[i].t[2]) > 0.02f) up = 1;
    g_lifted = up;
}
// Only the script thread changes these, so it may read them freely. The game is asked before
// the lock is taken: it might wait for the very step that wants the lock.
typedef struct { void* state; int root, bone, fresh; } Asked;
static Asked ask(const U64* ped, int tag) {
    Asked a = {g_state, g_root, -2, 0};
    const ULONGLONG now = GetTickCount64();
    const int new_ped = ped[0] != g_ped[0] || ped[1] != g_ped[1];
    if (new_ped || !g_state || now - g_looked > 250) a.state = find_state(ped, &a.root), a.fresh = 1;
    if (!new_ped) for (int i = 0; i < g_pieces; i++) if (g_piece[i].tag == tag) a.bone = g_piece[i].bone;
    if (a.bone == -2) a.bone = find_bone(ped, tag);
    return a;
}
// Called with the lock held.
static Piece* piece(const U64* ped, int tag, const Asked* a) {
    if (ped[0] != g_ped[0] || ped[1] != g_ped[1]) g_ped[0] = ped[0], g_ped[1] = ped[1], g_pieces = 0;
    if (a->fresh) g_state = a->state, g_root = a->root, g_looked = GetTickCount64();
    for (int i = 0; i < g_pieces; i++) if (g_piece[i].tag == tag) return &g_piece[i];
    if (g_pieces == PIECES || a->bone < 0) return 0;
    Piece* p = &g_piece[g_pieces];
    memset(p, 0, sizeof(*p));
    p->tag = tag, p->q[3] = 1;
    p->bone = a->bone;
    g_pieces++;
    return p;
}
static void mul(const float* a, const float* b, float* o) {
    const float r[4] = {
        a[3] * b[0] + a[0] * b[3] + a[1] * b[2] - a[2] * b[1],
        a[3] * b[1] - a[0] * b[2] + a[1] * b[3] + a[2] * b[0],
        a[3] * b[2] + a[0] * b[1] - a[1] * b[0] + a[2] * b[3],
        a[3] * b[3] - a[0] * b[0] - a[1] * b[1] - a[2] * b[2]};
    memcpy(o, r, sizeof(r));
}
static void turn_vec(const float* q, const float* v, float* o) {
    const float c[3] = {2 * (q[1] * v[2] - q[2] * v[1]), 2 * (q[2] * v[0] - q[0] * v[2]), 2 * (q[0] * v[1] - q[1] * v[0])};
    const float r[3] = {v[0] + q[3] * c[0] + q[1] * c[2] - q[2] * c[1], v[1] + q[3] * c[1] + q[2] * c[0] - q[0] * c[2],
                        v[2] + q[3] * c[2] + q[0] * c[1] - q[1] * c[0]};
    memcpy(o, r, sizeof(r));
}

static BOOL on_turn(const U64* ped, int tag, float x, float y, float z) {
    U64 who[2] = {ped[0], ped[1]};
    const BOOL ok = g_turn(ped, tag, x, y, z);
    if (!ok) return ok;
    const float h = 0.00872664626f;
    const float qx[4] = {sinf(x * h), 0, 0, cosf(x * h)}, qy[4] = {0, sinf(y * h), 0, cosf(y * h)}, qz[4] = {0, 0, sinf(z * h), cosf(z * h)};
    const Asked a = ask(who, tag);
    AcquireSRWLockExclusive(&g_lock);
    Piece* p = piece(who, tag, &a);
    if (p) { mul(qx, qy, p->q); mul(p->q, qz, p->q); p->turned = 1; }
    ReleaseSRWLockExclusive(&g_lock);
    return ok;
}
static BOOL on_move(const U64* ped, int tag, float x, float y, float z, float sx, float sy, float sz) {
    U64 who[2] = {ped[0], ped[1]};
    const BOOL ok = g_move(ped, tag, x, y, z, sx, sy, sz);
    if (!ok) return ok;
    const Asked a = ask(who, tag);
    AcquireSRWLockExclusive(&g_lock);
    Piece* p = piece(who, tag, &a);
    if (p) { p->t[0] = x, p->t[1] = y, p->t[2] = z, p->moved = 1; count_lifted(); }
    ReleaseSRWLockExclusive(&g_lock);
    return ok;
}
static void forget(const U64* who, int tag, int turns) {
    AcquireSRWLockExclusive(&g_lock);
    if (who[0] == g_ped[0] && who[1] == g_ped[1]) {
        for (int i = 0; i < g_pieces; i++) {
            Piece* p = &g_piece[i];
            if (tag && p->tag != tag) continue;
            if (turns) p->turned = 0; else p->moved = 0;
        }
        count_lifted();
    }
    ReleaseSRWLockExclusive(&g_lock);
}
static void on_turn_clear(const U64* ped, int tag) { U64 w[2] = {ped[0], ped[1]}; g_turn_clear(ped, tag); forget(w, tag, 1); }
static void on_move_clear(const U64* ped, int tag) { U64 w[2] = {ped[0], ped[1]}; g_move_clear(ped, tag); forget(w, tag, 0); }

// ---- the clothes step
typedef struct { float* frame; int users, n; struct { int at; U32 was[4], put[4]; } ch[PIECES * 2]; } Shown;
static Shown g_shown[4];

static __declspec(noinline) U64 sign(U64 frame, U64 skel) {
    const U64 k = 0x9DDFEA08EB382D69ull;
    U64 a = ((frame + 0x651E95C4D06FBFB1ull) ^ skel) * k;
    const U64 b = skel ^ a;
    a = ((a >> 47) ^ b) * k;
    return ((a >> 47) ^ a) * k;
}
typedef struct { float* frame; const U8* rec; int count; U32 bytes; const U8* state; } Job;
static __declspec(noinline) int read_job_(const U8* j, Job* o) {
    float* frame = *(float* const*)(j + 0x28);
    const U8* desc = *(const U8* const*)(j + 0x30);
    const U8* owner = *(const U8* const*)(j + 0x38);
    if (!looks_ok(frame) || ((U64)frame & 15) || !looks_ok(desc) || !looks_ok(owner)) return 0;
    const U8* parts = *(const U8* const*)(owner + 0x98);
    if (!looks_ok(parts)) return 0;
    const U8 slot = parts[0xC0 + g_base[RVA_SKEL_KIND]];
    if (slot == 0xFF) return 0;
    const U8* comp = *(const U8* const*)(parts + 0x10 + (size_t)slot * 8);
    if (!looks_ok(comp)) return 0;
    const U8* state = *(const U8* const*)(comp + 0x60);
    if (state != (const U8*)g_state || !looks_ok(state)) return 0; // someone else
    const U8* hold = *(const U8* const*)(owner + 0x88);
    if (!looks_ok(hold)) return -1;
    if (*(const U64*)hold != sign(*(const U64*)(desc + 0x28), *(const U64*)(state + 0x1B8))) return -1;
    o->bytes = *(const U32*)(desc + 0x34);
    o->count = (int)(*(const U32*)(hold + 0x18) / 12u);
    if (o->bytes < 16 || o->bytes > 0x100000u || o->count <= 0 || o->count > 4096) return -1;
    o->frame = frame, o->rec = hold + 0x20, o->state = state;
    return 1;
}
static int read_job(const U8* j, Job* o) { GUARD(read_job_(j, o), 0) }

// The bone's own rest pose: rotation, then place.
static const float* rest_of(const U8* state, int bone) {
    const U32 groups = *(const U32*)(state + 0x14);
    for (U32 g = 0; g < groups && g < 64; g++) {
        const U8* grp = *(const U8* const*)(state + 0x18 + 8 * g);
        if (!looks_ok(grp)) return 0;
        const int n = *(const U16*)(grp + 0x6C);
        if (bone < n) {
            const U8* def = *(const U8* const*)(grp + 0x28);
            return looks_ok(def) ? (const float*)(def + 0x50 * bone) : 0;
        }
        bone -= n;
    }
    return 0;
}
// Where a bone's turn (which 1) or place (which 0) is in the pose, if it has one to itself.
static int channel(const Job* j, int bone, int which) {
    if (bone < 0 || bone >= j->count) return -1;
    const U16* r = (const U16*)j->rec;
    const int at = r[bone * 6 + which];
    if ((at & 0x8000) || (at & 3) || (U32)(at + 4) * 4 > j->bytes) return -1;
    for (int b = 0; b < j->count; b++) if (b != bone && (r[b * 6 + which] & 0x7FFF) == at) return -1;
    return at;
}
static int is_blank(const float* c) { const U32* b = (const U32*)c; return (b[0] & b[1] & b[2] & b[3]) == 0xFFFFFFFFu; }
static void put(Shown* s, int at, const float* now) {
    memcpy(s->ch[s->n].was, s->frame + at, 16);
    memcpy(s->frame + at, now, 16);
    memcpy(s->ch[s->n].put, now, 16);
    s->ch[s->n++].at = at;
}
static __declspec(noinline) int show_(const Job* j, Shown* s) {
    int root_moved = 0;
    for (int i = 0; i < g_pieces; i++) {
        const Piece* p = &g_piece[i];
        const float* rest = rest_of(j->state, p->bone);
        if (!rest) { g_missed++; continue; }
        if (p->moved) {
            const int at = channel(j, p->bone, 0);
            if (at >= 0) {
                float v[4];
                memcpy(v, is_blank(j->frame + at) ? rest + 4 : j->frame + at, 16);
                if (is_blank(j->frame + at)) v[3] = 0;
                for (int k = 0; k < 3; k++) v[k] += p->t[k];
                put(s, at, v);
                g_set++;
            } else if (!root_moved && g_root >= 0 && (p->tag == TAG_PELVIS || p->tag == TAG_SPINE)) {
                // Hips without a place of their own: move what both halves hang from.
                const int rp = channel(j, g_root, 0), rq = channel(j, g_root, 1);
                const float* r0 = rest_of(j->state, g_root);
                if (rp >= 0 && r0) {
                    float v[4], t[3];
                    const float* q = rq >= 0 && !is_blank(j->frame + rq) ? j->frame + rq : r0;
                    turn_vec(q, p->t, t);
                    memcpy(v, is_blank(j->frame + rp) ? r0 + 4 : j->frame + rp, 16);
                    if (is_blank(j->frame + rp)) v[3] = 0;
                    for (int k = 0; k < 3; k++) v[k] += t[k];
                    put(s, rp, v);
                    g_set++;
                } else g_missed++;
                root_moved = 1;
            } else if (!root_moved) g_missed++;
        }
        if (p->turned) {
            const int at = channel(j, p->bone, 1);
            if (at >= 0) {
                float was[4], q[4];
                memcpy(was, is_blank(j->frame + at) ? rest : j->frame + at, 16);
                mul(was, p->q, q);
                if (q[0] * was[0] + q[1] * was[1] + q[2] * was[2] + q[3] * was[3] < 0) for (int k = 0; k < 4; k++) q[k] = -q[k];
                put(s, at, q);
                g_set++;
            } else g_missed++;
        }
    }
    return 1;
}
static int show(const Job* j, Shown* s) { GUARD(show_(j, s), 0) }
static __declspec(noinline) int restore_(Shown* s) {
    for (int i = s->n - 1; i >= 0; i--)
        if (!memcmp(s->frame + s->ch[i].at, s->ch[i].put, 16)) memcpy(s->frame + s->ch[i].at, s->ch[i].was, 16);
    return 1;
}
static int restore(Shown* s) { GUARD(restore_(s), 0) }

static U8 on_job(void* job) {
    if (!g_lifted || !looks_ok(job)) return g_job(job);
    Shown* s = 0;
    Job j;
    char line[200];
    line[0] = 0;
    AcquireSRWLockExclusive(&g_lock);
    const int is = g_lifted ? read_job(job, &j) : 0;
    if (is < 0) g_strange++;
    if (is > 0) {
        // Several of these can run at once on one pose: the first shows it, the last puts it back.
        for (int i = 0; i < 4 && !s; i++) if (g_shown[i].users && g_shown[i].frame == j.frame) s = &g_shown[i];
        if (s) s->users++;
        else {
            for (int i = 0; i < 4 && !s; i++) if (!g_shown[i].users) s = &g_shown[i];
            if (s) { s->frame = j.frame, s->n = 0, s->users = 1; show(&j, s); }
        }
        g_ran++;
    }
    const ULONGLONG now = GetTickCount64();
    if (g_says < 8 && now - g_said > 5000 && g_ran + g_strange > 20) {
        snprintf(line, sizeof(line), "BikeRiderCloth: clothes shown his pose %u times, %u changes, %u not possible, %u unreadable", g_ran, g_set, g_missed, g_strange);
        g_said = now, g_says++, g_ran = g_set = g_missed = g_strange = 0;
    }
    ReleaseSRWLockExclusive(&g_lock);
    if (line[0] && g_log) g_log(line);
    const U8 r = g_job(job);
    if (s) {
        AcquireSRWLockExclusive(&g_lock);
        if (--s->users == 0) restore(s);
        ReleaseSRWLockExclusive(&g_lock);
    }
    return r;
}

static int same(U32 rva, const U8* want, int n) { return !memcmp(g_base + rva, want, n); }
static __declspec(noinline) int known_build_(void) {
    return same(RVA_CLOTH_JOB, B_CLOTH, 12) && same(RVA_ENTITY, B_ENTITY, 10) && same(RVA_SKELETON, B_SKELETON, 10) && same(RVA_BONE, B_BONE, 10);
}
static int known_build(void) { GUARD(known_build_(), 0) }

static void say(const char* s) { if (g_log) g_log(s); }
static void stop(void) {
    g_lifted = 0;
    for (int i = 4; i >= 0; i--) if (g_ids[i]) { g_unhook(g_ids[i]); g_ids[i] = 0; }
}
static void start(void) {
    if (g_ids[0]) return;
    HMODULE vh = GetModuleHandleA("ViceHook.dll");
    if (!vh) return;
#define GET(var, type, name) var = (type)(void*)GetProcAddress(vh, name)
    BaseFn GET(base, BaseFn, "getGameBase");
    GET(g_log, LogFn, "logLine");
    GET(g_hook, HookFn, "hookInstall");
    GET(g_unhook, UnhookFn, "hookRemove");
    void* turn = (void*)GetProcAddress(vh, "pedBoneRotationSet");
    void* turn_off = (void*)GetProcAddress(vh, "pedBoneRotationClear");
    void* move = (void*)GetProcAddress(vh, "pedBoneTransformSet");
    void* move_off = (void*)GetProcAddress(vh, "pedBoneTransformClear");
    if (!base || !g_hook || !g_unhook || !turn || !turn_off || !move || !move_off) { say("BikeRiderCloth: needs ViceHook 0.28.1 or newer, off"); return; }
    g_base = (U8*)base();
    if (!g_base || !known_build()) { say("BikeRiderCloth: not the game build it knows, off"); return; }
    g_entity = (EntityFn)(void*)(g_base + RVA_ENTITY);
    g_skeleton = (SkeletonFn)(void*)(g_base + RVA_SKELETON);
    g_bone = (BoneFn)(void*)(g_base + RVA_BONE);
    g_ids[0] = g_hook(g_me, turn, (void*)on_turn, (void**)&g_turn, 0, 0);
    g_ids[1] = g_hook(g_me, turn_off, (void*)on_turn_clear, (void**)&g_turn_clear, 0, 0);
    g_ids[2] = g_hook(g_me, move, (void*)on_move, (void**)&g_move, 0, 0);
    g_ids[3] = g_hook(g_me, move_off, (void*)on_move_clear, (void**)&g_move_clear, 0, 0);
    if (g_ids[0] && g_ids[1] && g_ids[2] && g_ids[3])
        g_ids[4] = g_hook(g_me, g_base + RVA_CLOTH_JOB, (void*)on_job, (void**)&g_job, B_CLOTH, 12);
    if (!g_ids[4]) {
        char t[120];
        snprintf(t, sizeof(t), "BikeRiderCloth: could not hook (%d %d %d %d %d), off", g_ids[0], g_ids[1], g_ids[2], g_ids[3], g_ids[4]);
        stop();
        say(t);
        return;
    }
    say("BikeRiderCloth: on, his clothes follow him");
}

__declspec(dllexport) void ViceHookOnLoad(void) { start(); }
BOOL WINAPI DllMain(HINSTANCE me, DWORD why, LPVOID ending) {
    if (why == DLL_PROCESS_ATTACH) { g_me = me; DisableThreadLibraryCalls(me); }
    if (why == DLL_PROCESS_DETACH && !ending) { stop(); Sleep(30); }
    return TRUE;
}
