# Volume HUD 27.2 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

Status: done, 2026-12-08, commits 7aa39c2 to d0741c5 and the README; written against d41d56a.
Task 3 changed three values: the capsule is 307 wide, the icon 26 pt at x 16.5, the glass
darkening 0.22 (see the research notes).

**Goal:** On macOS 27.2 and later the level panel looks like the system's new volume indicator; on 26.0 to 27.1 it stays exactly as it is.

**Architecture:** `VolumeHUD` keeps the window, placement, glass and the fall-and-rise animation, and takes its inside, size and corner radius from a `HUDLayout`. Today's inside moves unchanged into `ClassicHUDLayout`; the new one is `SegmentedHUDLayout`. One is picked at launch by macOS version, or by the `IDVOLUME_HUD` environment variable for checks.

**Tech Stack:** Swift, AppKit, Core Animation, one file `main.swift` built by `swiftc` in `build.sh`. Tests run with a new `test.sh`.

**Spec:** [volume-hud-spec.md](volume-hud-spec.md); measurements in [volume-hud-research.md](volume-hud-research.md).

## Global Constraints

- Deployment target stays macOS 13 (`LSMinimumSystemVersion` 13.0); everything newer is behind `#available` / `@available`.
- New look from `#available(macOS 27.2, *)`; 26.0 to 27.1 keep 292 × 62, radius 22, device name, two speakers, a tick every 6 dB.
- 27.2 layout: 308 × 64, radius 32; no device name; 16 segments of 6 dB; bar x 63 to 276, 4 pt tall, gaps 1 pt; empty segments white 55 %, fill white; fill animates 0.2 s.
- Icon: `speaker.slash.fill` when the fraction is 0 (muted, silent or −96 dB), `speaker.wave.1.fill` below 1/3, `speaker.wave.2.fill` below 2/3, else `speaker.wave.3.fill`; changes with the replace transition.
- `VolumeHUD()`, `VolumeHUD.show(_:device:)` and `MonitorState(raw:muted:)` keep their signatures: the snapshot harness builds against the old `main.swift` too.
- Code, comments, docs and commits in English; commits per the `git-workflow` skill, on a branch, not on `main`.

## Review Focus

1. Mute pressed while the panel is up: the icon must switch to the slash and the bar empty, both animated, without the panel re-falling. Covered by the snapshot check in Task 3.
2. Level at exactly a whole segment (for example −84 dB, 2/16): the fill must end in the gap, not one pixel into the next segment. Test `wholeLevelsEndInGaps` in Task 2.
3. The silent value (`0x8000`) and −96 dB both read as zero: slash icon, empty bar. Test `symbolNames` in Task 2.
4. An Xcode older than 26 or macOS older than 14: the build must still compile and show the blurred classic panel. Kept by `@available(macOS 14, *)` on the new layout and the existing `#if compiler(>=6.2)`; checked by reading the diff in Task 2.
5. `IDVOLUME_HUD` set to anything other than `26` or `27.2` falls back to the version choice. Test `layoutChoice` in Task 2.

---

### Task 1: Shared panel with the classic layout, and a test runner

**Files:**
- Modify: `main.swift:161-455` (the HUD section)
- Create: `test.sh`, `tests/hud-tests.swift`, `tests/hud-snapshot.swift`

**Interfaces:**
- Produces:
  - `protocol HUDLayout: AnyObject { var size: NSSize { get }; var cornerRadius: CGFloat { get }; var view: NSView { get }; func show(_ state: MonitorState, device: String, animated: Bool) }`
  - `final class ClassicHUDLayout: HUDLayout`: today's title, two speakers and `LevelBar`, moved without changes; `size` 292 × 62, `cornerRadius` 22.
  - `func makeHUDLayout(override: String? = ProcessInfo.processInfo.environment["IDVOLUME_HUD"]) -> HUDLayout`: returns `ClassicHUDLayout()` in this task.
  - `VolumeHUD.init(layout: HUDLayout = makeHUDLayout())`: uses `layout.size` wherever it used `size`, and `layout.cornerRadius` in `backdrop(for:)`, `lightGlass(for:)` and `roundedMask`.
  - `test.sh`: builds `build/tests/main.swift` from `main.swift` up to (not including) the line `let volumeKeys = VolumeKeys()` plus `tests/hud-tests.swift`, compiles and runs it; fails with a message if that line is missing.
  - `tests/hud-snapshot.swift`: appended the same way by `test.sh snapshot <main.swift> <out.png> <level dB> [muted]`; opens a white window under the panel's spot, calls `VolumeHUD().show(MonitorState(raw: Int16(dB * 256), muted:), device: "Audient iD14")`, waits 1 s, captures the panel's window bounds (found by own PID in `CGWindowListCopyWindowInfo`) with `screencapture -x -R`, exits.

- [ ] **Step 1: Write the failing tests** in `tests/hud-tests.swift`, with a `check(_ ok: Bool, _ what: String)` helper that counts failures and `exit(1)` at the end if any:
  - `classicLayoutSize`: `ClassicHUDLayout().size == NSSize(width: 292, height: 62)`, `cornerRadius == 22`.
- [ ] **Step 2: Run** `./test.sh`. Expected: compile error, `ClassicHUDLayout` not found.
- [ ] **Step 3: Move today's inside into `ClassicHUDLayout`** and make `VolumeHUD` take a layout, as in Interfaces. No change to any value, colour, frame or font.
- [ ] **Step 4: Run** `./test.sh`. Expected: `all HUD tests passed`.
- [ ] **Step 5: Check the classic look is unchanged.** Run `git show d41d56a:main.swift > build/old-main.swift`, then `./test.sh snapshot build/old-main.swift build/classic-old.png -60` and `IDVOLUME_HUD=26 ./test.sh snapshot main.swift build/classic-new.png -60`. Compare the two PNGs (same size; mean channel difference under 2, PIL). Expected: identical within that tolerance.
- [ ] **Step 6: Commit** `main.swift test.sh tests/` on the branch: "Give the volume panel its inside from a layout".

### Task 2: The 27.2 layout

**Files:**
- Modify: `main.swift` (`MonitorState`, HUD section)
- Modify: `tests/hud-tests.swift`

**Interfaces:**
- Consumes: `HUDLayout`, `makeHUDLayout(override:)`, `VolumeHUD.init(layout:)` from Task 1.
- Produces:
  - `extension MonitorState { var symbolName: String }` per the icon rule in Global Constraints, from `fraction`.
  - `final class SegmentedBar: NSView` with `static let segments = 16`, `static let gap: CGFloat = 1`, `static func segmentFrames(width: CGFloat, height: CGFloat) -> [CGRect]` (equal widths, first at x 0, last ending at `width`), and `func set(_ fraction: Double, animated: Bool)` (fill width `fraction * bounds.width`, 0.2 s when animated). Track white 0.55 and fill white 1.0 sit under one mask made of the segment rects; the first segment rounds only its left corners, the last only its right, radius 2.
  - `@available(macOS 14, *) final class SegmentedHUDLayout: HUDLayout`: `size` 308 × 64, `cornerRadius` 32; an `NSImageView` with the symbol at `pointSize 24, weight .regular`, white, `imageAlignment .alignLeft`, left edge x 18.5, vertically centred; a `SegmentedBar` at x 63, width 213, height 4, vertically centred. `show` sets the bar and calls `setSymbolImage(_:contentTransition: .replace)` only when the name changes. `device` is not shown.
  - `makeHUDLayout(override:)`: `"26"` → classic; `"27.2"` → segmented where macOS 14 is available; otherwise `#available(macOS 27.2, *)` → segmented, else classic.

- [ ] **Step 1: Write the failing tests:**
  - `symbolNames`: raw `Int16.min` → `speaker.slash.fill`; −96 dB → slash; −30 dB muted → slash; −84 dB → `speaker.wave.1.fill`; −66 dB (0.3125) → wave.1; −62 dB (0.354) → wave.2; −48 dB → wave.2; −30 dB → `speaker.wave.3.fill`.
  - `segmentGeometry`: `segmentFrames(width: 213, height: 4)` has 16 frames, first `minX == 0`, last `maxX` within 0.001 of 213, all widths equal within 0.001, each gap within 0.001 of 1.
  - `wholeLevelsEndInGaps`: for k in 1...15, `213 * k / 16` lies between `frames[k-1].maxX` and `frames[k].minX`.
  - `segmentedLayoutSize`: `SegmentedHUDLayout().size == NSSize(width: 308, height: 64)`, `cornerRadius == 32`.
  - `layoutChoice`: override `"26"` is `ClassicHUDLayout`; `"27.2"` is `SegmentedHUDLayout`; `"x"` and `nil` are `SegmentedHUDLayout` on this Mac (27.2.1).
- [ ] **Step 2: Run** `./test.sh`. Expected: compile errors for the missing names.
- [ ] **Step 3: Implement** `symbolName`, `SegmentedBar`, `SegmentedHUDLayout` and the new `makeHUDLayout` as in Interfaces. Keep `ClassicHUDLayout` and `LevelBar` untouched.
- [ ] **Step 4: Run** `./test.sh`. Expected: `all HUD tests passed`. Re-run Task 1 Step 5: the classic look is still identical.
- [ ] **Step 5: Commit** "Show the level in a copy of the macOS 27.2 volume indicator".

### Task 3: Match the system's look

**Files:**
- Modify: `main.swift` (only `SegmentedHUDLayout` / `SegmentedBar` values, and the darkening of the light glass when the layout is segmented, if needed)

- [ ] **Step 1: Snapshot ours** at −84 dB, −30 dB and −84 dB muted: `./test.sh snapshot main.swift build/new-84.png -84` and so on.
- [ ] **Step 2: Compare with the system** frame at 2/16 over white (the research notes say how to capture it; the earlier capture's values are the target): capsule about 308 × 64 at the same spot, glass 198 over 253 white, wave.1 icon ink 22 × 21.5 pt with its centre about 31.5 pt from the left end, segments starting at x 63, filled 253 and empty 229 over that glass. Adjust the icon point size and left edge, the bar values and the glass darkening until each is within 1 pt or 4 grey levels. Check mute and the change between icons by eye in a short recording.
- [ ] **Step 3: Run** `./test.sh` and Task 1 Step 5 again. Expected: both pass.
- [ ] **Step 4: Commit** "Match the new volume panel to the system's".

### Task 4: Documents

**Files:**
- Modify: `README.md` (What it does: the panel; How it works: the two looks and `IDVOLUME_HUD`; Requirements; Limitations), `docs/volume-hud-spec.md` (status line), `docs/volume-hud-research.md` (anything Task 3 measured)

- [ ] **Step 1: Update** the documents; the README says what the panel looks like on 26.0 to 27.1 and on 27.2 and later, and how to run `./test.sh`.
- [ ] **Step 2: Commit** the README in its own commit, the docs in another.
- [ ] **Step 3: Build and install** with `./build.sh` and `./install.sh` once the owner agrees; the rebuild needs the Accessibility switch turned on again.
