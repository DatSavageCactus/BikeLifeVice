# BikeLifeVice

**Slow wheelies you have to balance yourself, for GTA VI on PC.** By DatSavageCactus.

Pull a wheelie the normal way. There's no button to hold. Then drag a hand or two, let go of the bars, climb on the tank, stand on the seat, hop, or link it into a stoppie.

This page is for version 1.4.1. If [Releases](../../releases) still shows 1.4.0 as the newest, 1.4.1 isn't out yet, so use [the 1.4.0 page](../../tree/v1.4.0) with that download.

## What it does

- **Real balance.** Let go of the stick and the front drops. Lean too far and you loop out and come off.
- **Slow or fast.** Hold one at walking pace and ride circles on the back wheel, or open the throttle and it picks up speed like it does on two wheels.
- **Hand drag.** The rider leans off and drags a hand on the road: down at the side in a low wheelie, out behind the bike in a high one.
- **Two hand drag.** Do it again and the rider lies back with both arms down. No hands on the bars means no throttle, but the brake still works.
- **Seat stand.** The rider stands up on the seat, hands on the bars.
- **No-hander.** Both hands off the bars and both arms out, sitting in a wheelie. No throttle here either.
- **High chair.** On the tank with both legs over the bars. It stays on when the front comes down.
- **Side saddle and knee knocker.** Both legs on one side, or up with one knee on the seat. Hands stay on the bars, so the throttle works.
- **Standing on flat ground.** Stand up while you just ride along. With no hands on the bars the bike only turns a little, and there's no throttle until you sit back down.
- **Bunny hops** in a wheelie or stoppie, or within a second after one. Pick the wheel you land on.
- **Stoppies you can link.** Spin up the back wheel while it's in the air and drop straight into a wheelie, or let the bike roll back freely.
- **Clutch.** Hold brake and throttle in a wheelie and the engine revs without a burnout.
- **Foot down.** At walking pace the rider puts the inside foot on the road.
- **Real crashes.** Hit something hard in a trick and the rider comes off.
- **Quads.** The Street Blazer, and the Verus, which is heavy and hard to lift.
- **Plates** for seven bikes, moved or tucked away. See [Plates](#plates).
- **Counter and score** at the top of the screen: time, distance and a combo score for linked tricks. Your bests are saved for each bike.
- **Menu** on F1 with best stats, a trick list, settings for each bike, color themes, and Christmas and New Year's looks.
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
| Hold RB, pull the right stick back | Hand drag. Again: both hands. Stick up takes one hand back |
| Hold RB, push the right stick up | No-hander |
| Hold RB, push the right stick up twice, quickly | High chair, on the bikes that have it |
| Hold RB, push the right stick left | Side saddle |
| Hold RB, push the right stick right | Knee knocker |
| Click the right stick (R3) during one of these | Ends it. The rider sits normally again |
| Click R3 in a plain wheelie | Stands on the seat. Click again to sit down |
| Click R3 three times on flat ground, a second apart at most | Stands up while riding. One click sits down |
| B | Hop. Stick back lands on the back wheel, forward on the front wheel |

**Stoppies:** brake with the stick forward, and keep it forward to hold it. The throttle spins the back wheel up in the air, ready for the wheelie.

The RB tricks start from sitting, so sit down first if the rider is standing. The front has to be a little way up for them, except for the high chair, which also starts in a stoppie or just after a trick. There are no hops during a hand drag or while standing.

## Bikes

| Bikes | Stoppies | Hops | Hand drag | Seat stand |
|---|---|---|---|---|
| **Dirt:** Sanchez, Manchez, Enduro, Cliffhanger | Yes | Yes | Yes | Yes |
| **Dirt:** Aphid | Yes | Yes | Yes | No |
| **Sport:** Double-T, Carbon RS, Alvino V1, Lectro, SFB 1000, FCR 1000 | Yes | Yes | Yes | Yes |
| **Street:** Esskey | Yes | Yes | Yes | Yes |
| **Quad:** Street Blazer | Yes | Yes | Yes | Yes |
| **Quad:** Verus | Yes | No | Yes | Yes |
| **Bicycles:** BMX, Crusher, Scorcher, Erode, Cruiser, Lombike | Yes | No | Yes | No |
| **Boomazoom** mobility scooter | No | No | No | No |

The Boomazoom only does basic wheelies: stick all the way back and throttle.

Standing on flat ground, the side saddle and the knee knocker work on every bike with a seat stand. The high chair is for the Double-T, Carbon RS, Alvino V1, Lectro, SFB 1000 and FCR 1000.

## Plates

Take the bike to the mod shop and fit this part. Without it the bike keeps its stock plate.

| Bike | Part in the mod shop | What it does |
|---|---|---|
| Double-T | Street Plate Position | Plate and blinkers tucked up under the seat |
| Carbon RS | Custom Sport Plate Position | Tail tidy |
| Lectro | Race Plate Position | Tail tidy |
| Alvino V1 | Race Plate Position | Tail tidy |
| Cliffhanger | Star Mount Plate Position | Plate lies on the rear fender |
| SFB 1000 | Race Plate Position | Tail tidy |
| FCR 1000 | Bolted Rear Mudguard | Plate on the left of the swingarm |

It's done while the game draws the bike, so no game files are changed or included. On the FCR 1000, fit the part for high wheelies: the stock plate holder hangs far behind the bike and can reach the road.

**Planned:** the Nimbe and Ragno. There's no date for these yet.

## Requirements

- GTA VI build 1.0.2.1, offline story mode
- **VISE 1.0.1:** [download](https://github.com/letilav0/VISE/releases/download/v1.0.1/VISE-Runner-Bundle-1.0.1-windows-x64.zip) or see [the project](https://github.com/letilav0/VISE). The mod needs its Luau plugin and `scripts\lib` files. Copy the files in by hand: VISE's own installer moves `ViceHook.dll` out of `mods`
- **ViceHook 0.34.0:** [download](https://github.com/0x000NULL/vicehook/releases/download/v0.34.0/ViceHook-0.34.0-windows-x64.zip) or see [the project](https://github.com/0x000NULL/vicehook). `ViceHook.dll` and `ViceLua.asi` are in the zip's `bin` folder
- A controller

The mod is played on VISE 1.0.1 and ViceHook 0.34.0. Update both along with the mod.

VISE and ViceHook can clash. This was tested with VISE's overlay switched off: `enable_overlay = false` under `[vise]` in `vise.ini`. ViceHook's own docs warn that running both can crash the game, so back up your setup first.

## Install

1. Close the game and back up your saves.
2. Install VISE and ViceHook from the links above, if you don't have them yet.
3. Get `BikeLifeVice-v1.4.1.zip` from [Releases](../../releases).
4. Extract it into the folder that holds `vodka.exe`, so its `scripts` and `mods` folders merge with yours. Updating? Do [this](#updating) first, then let it replace the old files.
5. Put `ViceHook.dll` and `ViceLua.asi` from the ViceHook zip's `bin` folder in `mods`, if they aren't there already.
6. Start the game and get on a Sanchez. The upper right shows which key opens the menu.

| File | What it's for |
|---|---|
| `scripts\BikeLifeTricks.luau` | The bike: balance, steering, hops, counter |
| `scripts\lib\bikelifevice_*.luau`, `scripts\bikelifevice\` | The menu and its pictures |
| `mods\BikeLifeVice.asi` | The plugin: clothes and watch, a steady rider, the plates, wheelie sound and wheel spin |
| `mods\scripts\BikeLifeVice\` | The rider's movement, tricks and standing, and the sound. Off when the plugin is off |

`BikeLifeTricks.luau` stays a file of its own because VISE runs it and ViceHook runs the rest.

### Updating

Coming from 1.3.0 or older, delete these from `mods` first, or the plugin stays off: `BikeRiderCloth.asi`, `BikeRiderFast.asi`, `BikeRiderStill.asi`, `BikeTailTidy.asi`, `BikeWheelieSound.asi`, `BikeWheelSpin.asi`, and the folders `scripts\bike_rider`, `scripts\bike_sound` and `scripts\bike_tidy`. Delete `scripts\bike_tricks.luau` beside `vodka.exe` too, or the tricks run twice. To keep your bests and settings, rename `scripts\.data\bike_tricks.json` to `BikeLifeTricks.json`.

### Removing it

Take out the files in the table above, along with `mods\BikeLifeVice.txt`, which it makes while you play.

## Linux

It works on Linux with VODKA 0.9.2 and GE-Proton 11-17. VISE needs its own `xinput1_4.dll` to load, so start VODKA like this:

```bash
WINEDLLOVERRIDES="xinput1_4=n,b" ./vodka-launcher
```

## Settings

Press **F1** in the game for the menu. Pick a line with up and down and change it with left and right, on the arrow keys or the D-pad. A opens a page and B goes back. You can keep riding while it's open.

| Page | What's in it |
|---|---|
| Best stats | Your best time, distance and combo |
| Trick list | Every trick and its buttons |
| Bike settings | Wheelie assist, lock point, scrape point, lean strength and hop height for the bike you're on, and a reset for that bike |
| Menu settings | Show Distance/Score Counter, themes and colors, particles, holiday animations, menu opacity |

The rest is in the files. At the top of `BikeLifeTricks.luau`:

| Setting | Default | What it changes |
|---|---|---|
| `MENU_KEY` | `"F1"` | Opens the menu |
| `HOP_BUTTON` | `"B"` | Hops |
| `HOP_AFTER` | `1.0` | How long after a trick you can still hop, in seconds |
| `HELP` | `0.25` | 0 is twitchy, 1 is lazy |
| `TURN` | `1.0` | Higher turns sharper |
| `LOOP_OUT` | `true` | `false` means you can't go over backwards |
| `CRASH_OUT` | `true` | `false` keeps you on the bike when you crash in a trick |
| `CRASH_HIT` | `4.0` | How hard a hit has to be to throw you, in m/s of speed lost |

At the top of `BikeLifeVice\rider.lua`:

| Setting | Default | What it changes |
|---|---|---|
| `MOVE` | `1.0` | How much the rider moves |
| `FOOT_DOWN` | `1.5` | Foot goes down below this speed, in m/s. 0 is never |
| `STAND` | `true` | Standing |
| `DRAG` | `true` | The hand drag |
| `PALM` | `0` | Moves the rider's hand in the drag, in meters. Raise it if it sinks into the road, lower it if it floats |
| `SEAT` | `0` | Moves the rider's feet on the seat, in meters. Lower it if they float |

## Troubleshooting

- **No message when you get on a bike:** check `vise.log` for `BikeLifeTricks`.
- **Stiff rider:** `ViceLua.asi` is missing or doesn't match your ViceHook version. Check `ViceHook.log`.
- **Lag in wheelies:** make sure `BikeLifeVice.asi` is in `mods` and none of the older plugins are. `ViceHook.log` should say `BikeRiderFast: on`.
- **Watch off the rider's wrist:** ride normally for a few seconds. The mod learns how the watch sits once for each outfit, then remembers it.
- **Plate didn't change:** check that the right part from [Plates](#plates) is fitted.
- **Shirt clips in a hand drag:** walk or ride normally for a few seconds after starting the game. The mod learns how the clothes sit each time.

## Credits

The [VI-Emotes](https://github.com/skicarver522/VI-Emotes) project (MIT License) worked out where the game handles clothes, which the clothes plugin relies on. The wheel plugin builds on the wheel research in [ViceHook](https://github.com/0x000NULL/vicehook) and [Kerosene](https://github.com/ACDevkit/Kerosene). Thank you.

## License

Copyright (c) 2026 DatSavageCactus. Open source under the [MIT License](LICENSE): use it, change it and share it, as long as you keep the copyright and license text with it.

Fan-made, with no game files included. Not affiliated with Rockstar Games or Take-Two Interactive.
