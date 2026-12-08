# Volume HUD spec: the macOS 27.2 look

How iDVolume's level panel follows the volume indicator macOS 27.2 introduced. Built, 2026-12-08,
on branch `claude/volume-hud-27-2` (commit d0741c5); written against d41d56a. Measurements and how
they were taken: [volume-hud-research.md](volume-hud-research.md). As built, the capsule is 307 pt
wide, not 308, the icon 26 pt regular and the glass darkening 0.22: the research notes say why.

## Why

iDVolume shows its own copy of the system volume indicator, because macOS lets only Apple's
processes show the real one. The copy should look like the system's, so the volume keys feel the
same with the iD14 as with any other output. macOS 27.2 redrew the indicator, so on 27.2 the copy
now looks out of place.

## Goals

- On macOS 27.2 and later, the panel looks and behaves like the 27.2 indicator.
- On macOS 26.0 to 27.1 the panel stays exactly as it is now.
- Before macOS 26, and with an SDK older than Xcode 26, the blurred fallback stays as it is.

Not goals: turning the Control Center icon into a speaker as the system does, showing dB, showing
the panel when the knob turns.

Failure even if it works: any change to the look on 26.0 to 27.1; anything that needs SIP or AMFI
off.

## Approaches

1. **One panel, two insides (chosen).** The window, placement, glass and the fall-and-rise
   animation stay shared. What the panel holds, its size and its corner radius come from one of two
   layouts, picked once by macOS version. The current layout moves into its own type unchanged.
   Shared fixes reach both looks; the old one can't drift because its drawing code isn't touched.
2. **Two whole panels.** Copy today's `VolumeHUD` as a frozen class and write a new one. The old
   look is untouched to the letter, but about 200 lines are duplicated and every placement or
   animation fix has to be made twice.
3. **One layout with version checks inside.** The least code, but the two looks get tangled, and a
   change for one can break the other.

The owner left the how to Claude; approach 1 was picked as the best balance of safety and size.

## Design

The version check is `#available(macOS 27.2, *)`: 27.0.1 is known to have the old indicator and the
new one came with 27.2 beta 2.

The 27.2 layout:

- A capsule 308 × 64 pt, corner radius 32, with the same light glass as now (backdrop blur, darkening,
  glass variant 13 at the edge). Placed like now: 11 pt under the menu bar, centred under the Sound
  or Control Center item, kept 11 pt from the screen edge.
- No device name, as in the system's.
- One white SF Symbol, about 22 pt tall, centred in the left round end:
  - `speaker.slash.fill` when muted or at the bottom of the range,
  - `speaker.wave.1.fill` up to a third,
  - `speaker.wave.2.fill` up to two thirds,
  - `speaker.wave.3.fill` above that.
  It changes with the system's replace transition. *Claude's call:* the thresholds by thirds fit
  the levels seen (1/16 and 2/16 with one wave, 8/16 with two) and the menu bar's own icon.
- A bar from x 63 to 276, 4 pt tall, centred vertically: 16 segments about 1 pt apart, rounded only
  at the bar's two outer ends. Empty segments are white at about 55 %, the filled part white.
- One segment is 6 dB, like today's ticks, so the full bar is still −96 to 0 dB. *Claude's call:*
  the fill moves continuously and can end inside a segment. The system's key step is a whole
  segment, but iDVolume's is 2 dB, a third of one; filling whole segments only would leave two
  presses out of three without a visible change.
- Muted, the bar empties and the icon shows the slash, as now.
- The fill animates in about 0.2 s. The fall and rise stay as they are.

The 26.0 to 27.1 layout is today's: 292 × 62, radius 22, the device name, a speaker at each end, a
tick every 6 dB.

## Left to the builder

- The icon's point size and weight, matched against the captured frames.
- The glass darkening, if a side-by-side with the system on the same background shows a
  difference. It applies only to the 27.2 layout.
- README: the panel description, the requirements and the limitations, in their own commit.

## How it's checked

- Build with `./build.sh` and compare against the system's banner on the same background, with the
  quiet output switch from the research notes.
- Render the 26 layout once in a scratch harness and compare it with the current build, to make sure
  it hasn't changed.
