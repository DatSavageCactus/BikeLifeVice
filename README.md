# BikeLifeVice

**Slow wheelies you have to balance yourself, for GTA VI on PC.** By DatSavageCactus.

Pull a wheelie the normal way. There's no button to hold. Then drag a hand, stand on the seat, hop, or link it into a stoppie.

## What it does

- **Real balance.** Let go of the stick and the front drops. Lean too far and you loop out and come off.
- **Slow or fast.** Hold one at walking pace and ride circles on the back wheel, or open the throttle and it picks up speed like it does on two wheels.
- **Hand drag.** The rider leans off and drags a hand on the road: down at the side in a low wheelie, out behind the bike in a high one.
- **Seat stand.** The rider stands up on the seat, hands on the bars.
- **Bunny hops** in a wheelie or stoppie, or within a second after one. Pick the wheel you land on.
- **Stoppies you can link.** Spin up the back wheel while it's in the air and drop straight into a wheelie, or let the bike roll back freely.
- **Clutch.** Hold brake and throttle in a wheelie and the engine revs without a burnout.
- **Foot down.** At walking pace the rider puts the inside foot on the road.
- **Real crashes.** Hit something hard in a trick and the rider comes off.
- **Tail tidy for the Double-T.** Tucks the plate up under the seat. See [Plates](#plates).
- **Settings menu** on F1, saved for each bike.
- **Small timer** at the top of the screen, with your best time saved.
- Outside of tricks, the bikes ride like stock.

## Controls (controller)

| Input | What it does |
|---|---|
| Stick back + throttle | Lifts the front, as in the normal game |
| Stick back / forward | Leans you back / forward |
| Stick left / right | Leans and steers |
| Right trigger | Tips the bike back and speeds up |
| Left trigger | Rear brake: tips it forward and slows down |
| Left trigger + stick back | Slows down and keeps the wheelie up |
| Left trigger + stick forward | Drops the front fast |
| Both triggers | Clutch: the engine revs, the bike doesn't pull |
| Hold RB, pull the right stick back | Hand drag. Do it again to stop |
| Tap the right stick (R3) | Stands on the seat. Tap again to sit down |
| B | Hop. Stick back lands on the back wheel, forward on the front wheel |

**Stoppies:** brake with the stick forward, and keep it forward to hold it. The throttle spins the back wheel up in the air, ready for the wheelie.

You can't drag a hand while the rider is standing, so sit down first.

## Bikes

| Bikes | Stoppies | Hops | Hand drag | Seat stand |
|---|---|---|---|---|
| **Dirt:** Sanchez, Manchez, Enduro, Cliffhanger | Yes | Yes | Yes | Yes |
| **Dirt:** Aphid | Yes | Yes | Yes | No |
| **Sport:** Double-T, Carbon RS, Alvino V1, Lectro, SFB 1000 | Yes | Yes | Yes | Yes |
| **Street:** Esskey | Yes | Yes | Yes | Yes |
| **Bicycles:** BMX, Crusher, Scorcher, Erode, Cruiser, Lombike | Yes | No | Yes | No |
| **Boomazoom** mobility scooter | No | No | No | No |

The Boomazoom only does basic wheelies: stick all the way back and throttle.

## Plates

**Done: the Double-T.** The big plate holder under the tail is gone, and the plate and blinkers sit tucked up under the seat. To fit it, take a Double-T to the mod shop and buy **Tail Tidy**. That's the game's own "Street Plate Position" option, which the mod renames and changes. Without it the bike keeps its stock plate.

It's done while the game draws the bike, so no game files are changed or included.

**Planned:**

- Custom plates for the Carbon RS, Cliffhanger, Lectro, SFB 1000, Alvino V1 and FCR 1000
- The Nimbe and Ragno, with the plastics that hang down at the back removed.

There's no date for these yet.

## Requirements

- GTA VI build 1.0.2.1, offline story mode
- **VISE 0.6.0:** [download](https://github.com/letilav0/VISE/releases/download/v0.6.0/VISE-Runner-Bundle-0.6.0-windows-x64.zip) or see [the project](https://github.com/letilav0/VISE). The zip has its Luau plugin and the `scripts\lib` files the mod needs
- **ViceHook 0.29.2:** [download](https://github.com/0x000NULL/vicehook/releases/download/v0.29.2/ViceHook-0.29.2-windows-x64.zip) or see [the project](https://github.com/0x000NULL/vicehook). `ViceHook.dll` and `ViceLua.asi` are in the zip's `bin` folder
- A controller

VISE and ViceHook can clash. This was tested with VISE's overlay switched off: `enable_overlay = false` under `[vise]` in `vise.ini`. ViceHook's own docs warn that running both can crash the game, so back up your setup first.

## Install

1. Close the game and back up your saves.
2. Install VISE and ViceHook from the links above, if you don't have them yet.
3. Get `BikeLifeVice-v1.2.0.zip` from [Releases](../../releases).
4. Extract it into the folder that holds `vodka.exe`, so its `scripts` and `mods` folders merge with yours. Updating? Let it replace the old files.
5. Put `ViceHook.dll` and `ViceLua.asi` from the ViceHook zip's `bin` folder in `mods`, if they aren't there already.
6. Start the game and get on a Sanchez. "Wheelie mod on" shows at the top of the screen.

| File | What it's for |
|---|---|
| `scripts\bike_tricks.luau` | The bike: balance, steering, hops, menu, timer |
| `mods\scripts\bike_rider\` | The rider's movement, hand drag and seat stand |
| `mods\scripts\bike_sound\` | Tells the sound and wheel plugins what the bike is doing |
| `mods\scripts\bike_tidy\` | Names the Tail Tidy in the mod shop |
| `mods\BikeRiderFast.asi` | Keeps the rider's movement from lagging the game |
| `mods\BikeRiderCloth.asi` | Makes the rider's clothes and watch follow when the mod moves the rider |
| `mods\BikeRiderStill.asi` | Keeps the rider steady in the hand drag and seat stand, and remembers how the watch sits |
| `mods\BikeWheelieSound.asi` | No tire screech in a wheelie, and the clutch revs |
| `mods\BikeWheelSpin.asi` | Spins the back wheel up in the air |
| `mods\BikeTailTidy.asi` | The Double-T's tail tidy |

To remove the mod, take those files out, along with `mods\BikeRiderStill.txt`, which it makes while you play.

## Linux

It works on Linux with VODKA 0.9.2 and GE-Proton 11-17. VISE needs its own `xinput1_4.dll` to load, so start VODKA like this:

```bash
WINEDLLOVERRIDES="xinput1_4=n,b" ./vodka-launcher
```

## Settings

Press **F1** in the game for the menu. Pick a line with up and down and change it with left and right, on the arrow keys or the D-pad. You can keep riding while it's open. Each bike has its own settings.

| Menu | What it changes |
|---|---|
| Wheelie assist | How much the bike holds itself up. 0 is all you |
| Lock point | The height the assist holds it at |
| Scrape point | How far back it goes when you lean back |
| Lean strength | How hard the stick and brake tip it |
| Hop height | How high B hops |

The rest is in the files. At the top of `bike_tricks.luau`:

| Setting | Default | What it changes |
|---|---|---|
| `MENU_KEY` | `"F1"` | Opens the menu |
| `HOP_BUTTON` | `"B"` | Hops |
| `HOP_AFTER` | `1.0` | How long after a trick you can still hop, in seconds |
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
| `DRAG` | `true` | The hand drag |
| `PALM` | `0` | Moves the rider's hand in the drag, in meters. Raise it if it sinks into the road, lower it if it floats |
| `SEAT` | `0` | Moves the rider's feet on the seat, in meters. Lower it if they float |

## Troubleshooting

- **No "Wheelie mod on":** check `vise.log` for `bike_tricks`.
- **Stiff rider:** `ViceLua.asi` is missing or doesn't match your ViceHook version. Check `ViceHook.log`.
- **Lag in wheelies:** make sure `BikeRiderFast.asi` is in `mods`. `ViceHook.log` should say `BikeRiderFast: on`.
- **Watch off the rider's wrist:** ride normally for a few seconds. The mod learns how the watch sits once for each outfit, then remembers it.
- **No Tail Tidy in the mod shop:** look for "Street Plate Position". It's the same option. It only works on the Double-T.
- **Game crashes with the seat stand:** take `BikeRiderCloth.asi` out of `mods`. Everything else works without it.

## Credits

The [VI-Emotes](https://github.com/skicarver522/VI-Emotes) project (MIT License) worked out where the game handles clothes, which the clothes plugin relies on. The wheel plugin builds on the wheel research in [ViceHook](https://github.com/0x000NULL/vicehook) and [Kerosene](https://github.com/ACDevkit/Kerosene). Thank you.

## License

Copyright (c) 2026 DatSavageCactus. All rights reserved. Free to download and play. **No edits, re-uploads or reuse of the code without my written permission.** You can change the settings for yourself. The full terms are in [LICENSE](LICENSE).

Fan-made, with no game files included. Not affiliated with Rockstar Games or Take-Two Interactive.
