# Changelog

## 1.4.1

- FCR 1000: does all the tricks now, the high chair included. Fit the Bolted Rear Mudguard in the mod shop: the stock plate holder hangs far behind the bike and can reach the road in a high wheelie.

Not checked in the game yet: the FCR 1000's balance and how the rider sits and stands on it. From 1.4.0, still not checked: how the rider sits in the knee knocker, how heavy the Verus feels once its front is up, the lighter trick code, and the SFB 1000's tail tidy.

## 1.4.0

New tricks, all in a sitting wheelie. The F1 menu now has a trick list with the buttons of each one.

- No-hander: hold RB and push the right stick up. Both hands come off the bars, so there's no throttle meanwhile.
- High chair: RB and the right stick up twice, quickly. The rider sits on the tank with both legs over the bars. It also starts in a stoppie and for a second after a wheelie or stoppie, and stays on when the front comes down. Double-T, Carbon RS, Alvino V1, Lectro and SFB 1000 only.
- Side saddle: RB and the right stick left. Both legs on the left side.
- Knee knocker: RB and the right stick right. The rider is up over the bike with one knee on the seat and the other foot on its peg.
- The side saddle and knee knocker aren't on bicycles or the Aphid.

Changes:

- One plugin: `BikeLifeVice.asi` replaces the six older ones, and the rider and sound scripts share one folder. `bike_tricks.luau` is now `BikeLifeTricks.luau`. **Delete the old files first**, the README lists them.
- Click R3 to end any RB trick. Pulling the stick a third time no longer ends the two hand drag, and RB with the right stick up takes one hand back.
- An RB trick needs the front at least 12 degrees up. The high chair is the exception.
- Wheelies slow down more off the gas and on the brake. Bicycles are as before.
- Standing on flat ground: the rider stands looser, balances a little and leans into turns. The bike turns much less while nobody holds the bars. One click of R3 sits down, it was two.
- New bike: the Dinka Verus quad. It's heavy. It needs nearly full gas to lift, tips slowly and is too heavy to hop.
- SFB 1000: a tail tidy. Fit the Race Plate Position in the mod shop.
- FCR 1000: the plate has a bracket now.
- Getting on a bike shows which key opens the menu, in the upper right, instead of "Wheelie mod on".
- Tricks ask less of the game each frame. `ViceHook.log` names the trick if the mod ever takes over 5 ms.

New and not checked in the game yet: how the rider sits in the knee knocker, how heavy the Verus feels once its front is up, the lighter trick code, and the SFB 1000's tail tidy.

## 1.3.0

- Two hand drag: do the hand drag again and the rider lies back with both arms down. There's no throttle with no hands on the bars.
- Standing on flat ground: click R3 three times while riding, twice to sit down.
- The Street Blazer quad does the tricks too.
- New counter: time, distance and a combo score for linked tricks, with bests saved for each bike.
- New F1 menu with best stats, a reset for each bike, color themes, and Christmas and New Year's looks.
- Plates for the Carbon RS, Lectro, Alvino V1 and Cliffhanger. The README says which mod shop part each one needs.
- FCR 1000: the plate now sits on the left of the swingarm. Brand new, so tell me if it looks off. The bike still doesn't do tricks.
- B no longer changes the headlights when you hop.
- Clothes sit better around the shoulders in the hand drags.
- Needs VISE 1.0.1 and ViceHook 0.34.0. Update both along with the mod.

New and not played much yet: a smoother hop on the Street Blazer, and no hops during a hand drag or while standing. The pose for standing on flat ground is still going to change.

## 1.2.0

- Hand drag: hold RB and pull the right stick back in a wheelie. Works on the bicycles too.
- Bunny hops on B in a wheelie or stoppie, or within a second after one.
- Tail tidy for the Double-T, from the mod shop. More plates are planned.
- Settings menu on F1, saved for each bike.
- Stoppies on every bike and bicycle except the Boomazoom. The throttle spins the back wheel up for the wheelie, and the bike can roll back freely.
- Brake and throttle together in a wheelie work like a clutch, without a burnout.
- Wheelies gain speed like normal riding, building up with the throttle.
- New: SFB 1000, Alvino V1, and basic wheelies on the Boomazoom.
- Wheelie heights and the seat stand set up again for each bike. The Aphid no longer does the seat stand.
- The mod remembers how the rider's watch sits for each outfit.
- Fixed: tires no longer screech through a whole wheelie.
- Removed the Tribike. The FCR 1000 is out for now.
- Outside of tricks the bikes are left alone, on steep hills and jumps too.

## 1.1.2

- The rider's watch stays on the wrist when the mod moves the arm.
- The rider's hands reach the bars properly, and the wrists bend a natural amount.
- Crashing in a wheelie throws the rider off the bike instead of leaving them sitting on it.
- New bikes: Aphid and seven bicycles (BMX, Crusher, Scorcher, Erode, Cruiser, Lombike, Tribike). Bicycles don't do the seat stand.
- Tested on Linux. The clothes and watch plugin still hasn't been tried on Windows.

## 1.1.1

- Clothes no longer stretch or stick in the seat stand or with a foot down. The rider's shirt and shorts now follow the whole body.
- Tested on Linux through Proton. The new clothes plugin hasn't been tried on Windows yet.

## 1.1.0

- Foot down in very slow wheelies.
- Seat stand on a tap of the right stick.
- Experimental plugin that keeps the rider's shirt in place in the seat stand.

## 1.0.0

First release: balanced wheelies, loop-outs, leaning turns, stoppies, rider movement and an on-screen timer.
