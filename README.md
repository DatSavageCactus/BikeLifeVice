# BikeLifeVice

**Slow wheelies you have to balance yourself, for GTA VI on PC.** By DatSavageCactus.

Pull a wheelie the normal way and BikeLifeVice takes over the balance. There's no button to hold. The bike always wants to fall one way or the other, and keeping it up is on you.

## What it does

- **Real balance.** Let go of the stick and the front drops. Lean too far and you loop out and come off.
- **Slow wheelies.** Hold one at walking pace and ride circles on the back wheel.
- **Leaning turns.** The bike tips into the turn and swings round.
- **A rider who moves.** He leans, shifts his weight, looks into turns and keeps his hands on the bars.
- **Real crashes.** Hit something hard in a trick and he comes off.
- **Foot down.** At walking pace he puts the inside foot on the road.
- **Seat stand.** Tap the right stick and he stands up on the seat, hands on the bars.
- **Stoppies** on the sport bikes.
- **Bicycles.** Tap or hold A, or use the right trigger, to pedal in a wheelie. No seat stand on these.
- **Small timer** at the top of the screen, with your best time saved.
- Everything else rides like stock.

## Controls (controller)

| Input | In a wheelie |
|---|---|
| Stick back + throttle | Lifts the front, as in the normal game |
| Stick back / forward | Leans you back / forward |
| Right trigger | Tips the bike back and speeds up |
| A (bicycles) | Pedals, same as the right trigger |
| Left trigger | Rear brake: tips it forward and slows down |
| Stick left / right | Leans and steers |
| Tap right stick (R3) | Stands on the seat. Tap again to sit down |

When the tail starts to drag you're about to loop out. **Stab the rear brake to save it.**

On a sport bike, start a stoppie and keep the stick forward to hold it.

## Bikes

| Style | Bikes |
|---|---|
| Dirt: steepest wheelies, most time to react | Sanchez, Manchez, Enduro, Cliffhanger |
| Sport: also does stoppies | Double-T, Carbon RS, Lectro |
| Street: smaller wheelies, falls quickest | FCR 1000, Esskey, Aphid |
| BMX: steep, light and slow | BMX, Crusher, Scorcher, Erode |
| Cruiser: gentler bicycle wheelies | Cruiser, Lombike, Tribike |

Tuned and tested on the **Sanchez**, the seat stand included. The others are set up but haven't had proper testing yet.

The first time you hold a wheelie, the rider shivers for 2 or 3 seconds while the mod measures how the game moves him. It only does that once.

## Requirements

- GTA VI build 1.0.2.1, offline story mode, tested on VODKA 0.7.7 (Windows) and 0.9.2 (Linux)
- [VISE](https://github.com/letilav0/VISE) 0.6.0 with its Luau plugin and `scripts\lib` files
- [ViceHook](https://github.com/0x000NULL/vicehook) 0.29.2, with `ViceLua.asi` from the same release
- A controller

VISE and ViceHook can clash. This was tested with VISE's overlay switched off: `enable_overlay = false` under `[vise]` in `vise.ini`. ViceHook's own docs warn that running both can crash the game, so back up your setup first.

## Install

1. Close the game and back up your saves.
2. Get `BikeLifeVice-v1.1.2.zip` from [Releases](../../releases).
3. Extract it into the folder that holds `vodka.exe`, so its `scripts` and `mods` folders merge with yours.
4. Put `ViceLua.asi` from the ViceHook release in `mods`, if it isn't there already.
5. Start the game and get on a Sanchez. "Wheelie mod on" shows at the top of the screen.

| File | What it's for |
|---|---|
| `scripts\bike_tricks.luau` | The bike: balance, steering, timer |
| `mods\scripts\bike_rider\` | The rider's movement |
| `mods\BikeRiderFast.asi` | Keeps the rider's movement from lagging the game |
| `mods\BikeRiderCloth.asi` | Makes his clothes and watch follow him when the mod moves him |

To remove the mod, take those files out.

## Linux

It works on Linux with VODKA 0.9.2 and GE-Proton 11-17. VISE needs its own `xinput1_4.dll` to load, so start VODKA like this:

```bash
WINEDLLOVERRIDES="xinput1_4=n,b" ./vodka-launcher
```

## Settings

At the top of `bike_tricks.luau`:

| Setting | Default | What it changes |
|---|---|---|
| `HELP` | `0.25` | 0 is twitchy, 1 is lazy |
| `TURN` | `1.0` | Higher turns sharper |
| `LOOP_OUT` | `true` | `false` means you can't go over backwards |
| `SHOW_POPUP` | `true` | The timer |
| `CRASH_OUT` | `true` | `false` keeps you on the bike when you crash in a trick |
| `CRASH_HIT` | `4.0` | How hard a hit has to be to throw you, in m/s of speed lost |

At the top of `bike_rider\main.lua`:

| Setting | Default | What it changes |
|---|---|---|
| `MOVE` | `1.0` | How much the rider moves |
| `FOOT_DOWN` | `1.5` | Foot goes down below this speed, in m/s. 0 is never |
| `STAND` | `true` | The seat stand |
| `SEAT` | `0` | Moves his feet on the seat, in meters. Lower it if they float |

## Troubleshooting

- **No "Wheelie mod on":** check `vise.log` for `bike_tricks`.
- **Stiff rider:** `ViceLua.asi` is missing or doesn't match your ViceHook version. Check `ViceHook.log`.
- **Lag in wheelies:** make sure `BikeRiderFast.asi` is in `mods`. `ViceHook.log` should say `BikeRiderFast: on`.
- **Watch off his wrist:** ride normally for a few seconds first. That's when the mod learns how the watch sits.
- **Game crashes with the seat stand:** take `BikeRiderCloth.asi` out of `mods`. Everything else works without it.

## Credits

The [VI-Emotes](https://github.com/skicarver522/VI-Emotes) project (MIT License) worked out where the game handles clothes, which the clothes plugin relies on. Thank you.

## License

Copyright (c) 2026 DatSavageCactus. All rights reserved. Free to download and play. **No edits, re-uploads or reuse of the code without my written permission.** You can change the settings for yourself. The full terms are in [LICENSE](LICENSE).

Fan-made, with no game files included. Not affiliated with Rockstar Games or Take-Two Interactive.
