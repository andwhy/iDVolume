# Volume HUD research

What was tried to show or copy the macOS volume indicator, what it showed, and how the copy of the
27.2 look was matched to it. Current as of 2026-12-08, macOS 27.2.1 (26B131), Xcode 27.2, on a
Mac16,12 with a 5K Studio Display.

## Can a third-party app show the system indicator?

No, on macOS 27.0.1 and still on 27.2.1.

- The private `OSD.framework` is still there. `+[OSDManager sharedManager]` answers, and
  `showImage:onDisplayID:priority:msecUntilFade:filledChiclets:totalChiclets:locked:` (note the
  spelling, *Chiclets*) can be called.
- On 27.0.1 the call went to the `com.apple.SystemBanner` service. On 27.2.1 it opens a connection
  to `com.apple.OSDUIHelper` instead, but launchd never starts `OSDUIHelper` (`runs = 0`), and
  nothing appears on screen.
- The banners under the menu bar are drawn by `MenuBarAgent` (`MenuBarCore`'s
  `SystemBannerController`, `SystemBannerServiceServer`). It shows them only for clients with the
  private entitlement `com.apple.private.menubar.system-banners`.
- `com.apple.private.*` entitlements are honoured only in binaries Apple signs. An ad hoc or
  Developer ID app that claims one is killed at launch by AMFI. Getting around that needs SIP and
  AMFI turned off for the whole system, which is not an option for this app.
- The 27.2 SDK has no public API for the volume or brightness banner.

The only way to get the real indicator would be for macOS to see a volume control on the iD14,
that is, a virtual audio driver in front of it. That was rejected earlier: an admin install, extra
latency and a new place for audio to glitch, for the sake of a panel.

## How to capture the system indicator for comparison

- Synthetic brightness keys (`NX_KEYTYPE_BRIGHTNESS_UP`, posted as `NSEvent.otherEvent` at
  `.cghidEventTap`) showed the brightness banner on 27.0.1 but show nothing on 27.2.1.
- Synthetic volume keys work, but iDVolume catches them while the iD14 is the default output. With
  iDVolume stopped (`launchctl bootout gui/$UID/local.idvolume`), macOS shows its banner for a device
  without volume: a plain line instead of segments.
- For the normal banner, make an output with a volume control the default for a few seconds
  (`kAudioHardwarePropertyDefaultOutputDevice`), at a quiet level, press the keys, then put
  everything back. The Zoom and Teams virtual devices can't be the default output
  (`kAudioDevicePropertyDeviceCanBeDefaultDevice` is 0); the MacBook speakers can.
- Banners last about 1.5 s, so a single `screencapture` usually misses them. Record the corner with
  `screencapture -v -V 5 -R 2100,0,460,260 out.mov` and pull frames out with `ffmpeg`.
- Shift+Option on posted volume keys did not give the quarter step: macOS seems to read the real
  modifier state.

## The macOS 27.2 indicator

Introduced in macOS 27.2 beta 2 ([MacRumors](https://www.macrumors.com/2026/09/21/macos-27-2-slider-design/),
[iThinkDifferent](https://www.ithinkdiff.com/macos-golden-gate-27-2-beta-2-redesigns-volume-and-brightness-sliders/)).
27.0.1 still had the one iDVolume copied on 2026-10-29. Measured from 2x frames, in points:

| Part | macOS 27.0 | macOS 27.2 |
|---|---|---|
| Shape | rounded rectangle, radius 22 | capsule, radius 32 |
| Size | 292 × 62 | about 308 × 64 |
| Title | device name, 12 pt medium | none |
| Icons | small speaker at each end of the bar | one speaker on the left, about 22 pt tall, centred in the round end (about x 31, y 32) |
| Bar | a line with a tick every 1/16 | 16 segments, about 1 pt apart, 4 pt tall, x 63 to 276, centred vertically; rounded only at its two outer ends |
| Filled | white | white |
| Empty | white 40 % | white about 55 % (229 on the 198 grey glass over white) |

- The icon follows the level: `speaker.wave.1.fill` at 1/16 and 2/16, `speaker.wave.2.fill` at
  8/16 (beta photo), `speaker.slash.fill` when muted and at zero. It changes with a short morph.
- Muted, the bar empties and the icon gets the slash.
- The fill moves in about 0.2 s.
- It still hangs 11 pt under the menu bar, centred under the Sound or Control Center item, and
  still fades in while growing out of the menu bar, in about 0.4 s.
- Over white the glass comes out at 198 grey (253 behind it): about 78 % brightness, a thin dark
  rim at the sides and a light one along the top.
- For a device without volume the bar is a plain line and the icon is `speaker.wave.2.fill`.

## Matching the copy

The copy (`SegmentedHUDLayout`) was compared with the system frame at 2/16 over white, both
measured the same way: edges from the first pixel darker than 235 along the middle row, glass as
the median below the bar, icon ink as pixels 25 levels over the glass. `./test.sh snapshot`
gives our side.

| Part | System, 27.2.1 | First cut | As built |
|---|---|---|---|
| Capsule | 307.2 × 64 pt (sub-pixel edges) | 308 × 64 | 307 × 64 |
| Glass over white | 198 (white reads 253) | 204 (white 255), darkening 0.2 | 199, darkening 0.22 |
| Icon ink, `speaker.wave.1.fill` | 45 × 45 px, left 20.5 pt, centre 31.8, 32.2 | 42 × 41 px at 24 pt | 45 × 45 px at 26 pt regular, x 16.5: same left and centre |
| Segments | start every 13.375 pt from x 63 | the same | the same |
| Filled / empty | 253 / 229 | 255 / 232 | 255 / 230 |

- The system's frames come from a screen recording, which reads white as 253; our snapshots are
  stills, white 255. The table keeps each side's own numbers.
- Rendered offline at 2x, `speaker.wave.1.fill` at 26 pt regular has the system icon's ink box and
  the same widths along its middle row (body 30 px, wave 4 px); 25 and 27 pt and the medium
  weight do not.
- The four speaker symbols draw the same body inside different image boxes: at 26 pt the slashed
  one's box is 33 pt tall against 28 for one wave. Centring the boxes put the slashed speaker 1.5 pt
  higher and 0.5 pt right of the others; placing each by its `alignmentRect` keeps the body still,
  as the system does. Lining up the rendered bodies gives the same offsets as the alignment rects.
- The segment pitch fixes the bar at x 63 to 276 (213 wide): a bar 1 pt narrower would put the
  last segment's start 1 pt left of the system's.
- Not matched: over flat white the system's capsule shows a thin dark rim at the sides and a
  lighter band along the top and bottom; ours shows none there, like the 26.0 to 27.1 copy. Over
  real content glass variant 13 gives our panel an edge of its own.
- A recording through -84, -82, -62, -30, mute, unmute and -96 dB showed the replace transition
  between icons, and on mute the slash and the bar emptying without the panel dropping again.
