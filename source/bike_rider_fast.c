// BikeRiderFast 1.1-test, part of BikeLifeVice by DatSavageCactus
// Copyright (c) 2026 DatSavageCactus. All rights reserved. No edits or re-uploads without permission: see LICENSE.
//
// Makes moving a ped's bones cheap in this game.
// ViceHook checks with VirtualQuery that a ped's skeleton is readable, twice per bone, twice a frame.
// ViceHook 0.33 and newer ask QueryWorkingSetEx instead, for the skeleton and each of its parts, again for every bone.
// Under VODKA that call is very slow. This keeps each answer for a moment and gives it again.
// It changes one or two entries in ViceHook.dll's import table, puts them back when unloaded, and nothing in the game.
#include <windows.h>
#include <psapi.h>
#include <stdio.h>

typedef SIZE_T(WINAPI* QueryFn)(LPCVOID, PMEMORY_BASIC_INFORMATION, SIZE_T);
typedef void (*LogFn)(const char*);
static QueryFn g_real;
static QueryFn* g_slot;
static BOOL(WINAPI** g_set_slot)(HANDLE, PVOID, DWORD); // the newer check, when this ViceHook has it
static LogFn g_log;
static SRWLOCK g_lock = SRWLOCK_INIT;
static LONGLONG g_freq;

#define SLOTS 32
#define KEEP_MS 400
static struct { LPCVOID at; ULONGLONG when; MEMORY_BASIC_INFORMATION info; } g_kept[SLOTS];
static LONGLONG g_spent;      // time in the real call since the last report
static unsigned g_asked, g_given;
static ULONGLONG g_report;
static int g_reports;

static SIZE_T WINAPI query(LPCVOID at, PMEMORY_BASIC_INFORMATION out, SIZE_T size) {
    // Only small, exact repeats are answered from memory. Anything odd goes straight through.
    if (!at || !out || size != sizeof(*out) || !TryAcquireSRWLockExclusive(&g_lock)) return g_real(at, out, size);
    const ULONGLONG now = GetTickCount64();
    int use = 0;
    SIZE_T got = 0;
    for (int i = 0; i < SLOTS; i++) {
        if (g_kept[i].at == at && now - g_kept[i].when < KEEP_MS) {
            *out = g_kept[i].info;
            got = sizeof(*out);
            g_given++;
            break;
        }
        if (g_kept[i].when < g_kept[use].when) use = i;
    }
    if (!got) {
        LARGE_INTEGER a, b;
        QueryPerformanceCounter(&a);
        got = g_real(at, out, size);
        QueryPerformanceCounter(&b);
        g_spent += b.QuadPart - a.QuadPart;
        g_asked++;
        if (got == sizeof(*out) && out->State == MEM_COMMIT) g_kept[use].at = at, g_kept[use].when = now, g_kept[use].info = *out;
    }
    char line[200];
    line[0] = 0;
    if (!g_report) g_report = now;
    if (!g_set_slot && g_reports < 12 && now - g_report > 10000 && g_given > 200) {
        const double each = g_asked ? (double)g_spent * 1000.0 / (double)g_freq / g_asked : 0;
        snprintf(line, sizeof(line), "BikeRiderFast: a memory check takes %.2f ms; %u done, %u answered from memory, about %.0f ms saved a second",
                 each, g_asked, g_given, each * g_given * 1000.0 / (double)(now - g_report));
        g_spent = 0, g_asked = g_given = 0, g_report = now, g_reports++;
    }
    ReleaseSRWLockExclusive(&g_lock);
    if (line[0] && g_log) g_log(line);
    return got;
}

// ViceHook 0.33 and newer ask QueryWorkingSetEx about the page instead, once for the skeleton and once for each of its parts, per bone.
// Only "yes" answers about one page are kept. No log line in here: a reload stops the game's threads for a moment.
typedef BOOL(WINAPI* SetFn)(HANDLE, PVOID, DWORD);
static SetFn g_real_set;
static SRWLOCK g_set_lock = SRWLOCK_INIT;
#define PAGES 256
static struct { ULONG_PTR page; ULONGLONG when; PSAPI_WORKING_SET_EX_BLOCK info; } g_pages[PAGES];
static BOOL WINAPI in_set(HANDLE who, PVOID list, DWORD size) {
    PSAPI_WORKING_SET_EX_INFORMATION* one = (PSAPI_WORKING_SET_EX_INFORMATION*)list;
    if (!one || size != sizeof(*one) || who != GetCurrentProcess()) return g_real_set(who, list, size);
    const ULONG_PTR page = (ULONG_PTR)one->VirtualAddress >> 12;
    const ULONGLONG now = GetTickCount64();
    const unsigned i = (unsigned)((page ^ (page >> 8) ^ (page >> 16)) % PAGES);
    if (!page || !TryAcquireSRWLockExclusive(&g_set_lock)) return g_real_set(who, list, size);
    BOOL ok = 1;
    if (g_pages[i].page == page && now - g_pages[i].when < KEEP_MS) one->VirtualAttributes = g_pages[i].info;
    else {
        ok = g_real_set(who, list, size);
        if (ok && one->VirtualAttributes.Valid) g_pages[i].page = page, g_pages[i].when = now, g_pages[i].info = one->VirtualAttributes;
    }
    ReleaseSRWLockExclusive(&g_set_lock);
    return ok;
}

static int put(QueryFn* slot, QueryFn fn) {
    DWORD old;
    if (!VirtualProtect(slot, sizeof(*slot), PAGE_READWRITE, &old)) return 0;
    InterlockedExchangePointer((PVOID volatile*)slot, (PVOID)fn);
    VirtualProtect(slot, sizeof(*slot), old, &old);
    return 1;
}

static QueryFn* find(BYTE* base, const char* what) {
    IMAGE_NT_HEADERS64* nt = (IMAGE_NT_HEADERS64*)(base + ((IMAGE_DOS_HEADER*)base)->e_lfanew);
    IMAGE_DATA_DIRECTORY d = nt->OptionalHeader.DataDirectory[IMAGE_DIRECTORY_ENTRY_IMPORT];
    if (!d.VirtualAddress) return 0;
    for (IMAGE_IMPORT_DESCRIPTOR* m = (IMAGE_IMPORT_DESCRIPTOR*)(base + d.VirtualAddress); m->Name; m++) {
        if (!m->OriginalFirstThunk || lstrcmpiA((char*)base + m->Name, "KERNEL32.dll")) continue;
        IMAGE_THUNK_DATA64* name = (IMAGE_THUNK_DATA64*)(base + m->OriginalFirstThunk);
        IMAGE_THUNK_DATA64* slot = (IMAGE_THUNK_DATA64*)(base + m->FirstThunk);
        for (; name->u1.AddressOfData; name++, slot++)
            if (!IMAGE_SNAP_BY_ORDINAL64(name->u1.Ordinal) &&
                !lstrcmpA((char*)((IMAGE_IMPORT_BY_NAME*)(base + name->u1.AddressOfData))->Name, what))
                return (QueryFn*)&slot->u1.Function;
    }
    return 0;
}

static void start(void) {
    if (g_slot) return;
    HMODULE vh = GetModuleHandleA("ViceHook.dll");
    if (!vh || !GetProcAddress(vh, "pedBoneRotationSet")) return;
    g_log = (LogFn)(void*)GetProcAddress(vh, "logLine");
    LARGE_INTEGER f;
    QueryPerformanceFrequency(&f);
    g_freq = f.QuadPart;
    QueryFn* slot = find((BYTE*)vh, "VirtualQuery");
    SetFn* set = (SetFn*)find((BYTE*)vh, "K32QueryWorkingSetEx");
    if (!slot) { if (g_log) g_log("BikeRiderFast: this ViceHook has no memory check to speed up, nothing changed"); return; }
    g_real = *slot;
    if (put(slot, query)) g_slot = slot;
    if (set) { g_real_set = *set; if (put((QueryFn*)set, (QueryFn)(void*)in_set)) g_set_slot = set; }
    if (g_log && g_set_slot) g_log("BikeRiderFast: on, page checks too");
    else if (g_log) g_log(g_slot ? "BikeRiderFast: on" : "BikeRiderFast: could not switch on, nothing changed");
}

// ViceHook calls this once the plugin is loaded.
__declspec(dllexport) void ViceHookOnLoad(void) { start(); }

BOOL WINAPI DllMain(HINSTANCE me, DWORD why, LPVOID ending) {
    if (why == DLL_PROCESS_ATTACH) DisableThreadLibraryCalls(me);
    if (why == DLL_PROCESS_DETACH && !ending && g_set_slot && *g_set_slot == in_set) { put((QueryFn*)g_set_slot, (QueryFn)(void*)g_real_set); g_set_slot = 0; Sleep(30); }
    if (why == DLL_PROCESS_DETACH && !ending && g_slot && *g_slot == query) { put(g_slot, g_real); g_slot = 0; Sleep(30); }
    return TRUE;
}
