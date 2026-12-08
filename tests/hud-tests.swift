// HUD tests. test.sh appends this to main.swift without its startup and runs it.

var failures = 0

func check(_ ok: Bool, _ what: String) {
    if !ok {
        failures += 1
        print("FAIL: \(what)")
    }
}

// classicLayoutSize: the macOS 26.0 to 27.1 panel keeps its size and corners
do {
    let layout = ClassicHUDLayout()
    check(layout.size == NSSize(width: 292, height: 62), "classic layout is 292 x 62, got \(layout.size)")
    check(layout.cornerRadius == 22, "classic layout has radius 22, got \(layout.cornerRadius)")
    check(layout.glassDarkening == 0.2, "classic glass darkens by 0.2, got \(layout.glassDarkening)")
}

func level(_ db: Double, muted: Bool = false) -> MonitorState {
    MonitorState(raw: Int16(db * 256), muted: muted)
}

// symbolNames: the 27.2 icon follows the level by thirds; nothing to hear is the slash
do {
    let cases: [(MonitorState, String, String)] = [
        (MonitorState(raw: Int16.min, muted: false), "speaker.slash.fill", "silent"),
        (level(-96), "speaker.slash.fill", "-96 dB"),
        (level(-30, muted: true), "speaker.slash.fill", "-30 dB muted"),
        (level(-84), "speaker.wave.1.fill", "-84 dB"),
        (level(-66), "speaker.wave.1.fill", "-66 dB"),
        (level(-62), "speaker.wave.2.fill", "-62 dB"),
        (level(-48), "speaker.wave.2.fill", "-48 dB"),
        (level(-30), "speaker.wave.3.fill", "-30 dB"),
    ]
    for (state, symbol, what) in cases {
        check(state.symbolName == symbol, "\(what) shows \(symbol), got \(state.symbolName)")
    }
}

// segmentGeometry: 16 equal segments 1 pt apart fill the bar end to end
do {
    let frames = SegmentedBar.segmentFrames(width: 213, height: 4)
    check(frames.count == 16, "16 segments, got \(frames.count)")
    if frames.count == 16 {
        check(frames[0].minX == 0, "first segment starts at 0, got \(frames[0].minX)")
        check(abs(frames[15].maxX - 213) < 0.001, "last segment ends at 213, got \(frames[15].maxX)")
        for (index, frame) in frames.enumerated() {
            check(abs(frame.width - frames[0].width) < 0.001, "segment \(index) is as wide as the first")
            check(frame.height == 4, "segment \(index) is 4 pt tall")
            if index > 0 {
                check(abs(frame.minX - frames[index - 1].maxX - 1) < 0.001, "gap before segment \(index) is 1 pt")
            }
        }
    }
}

// wholeLevelsEndInGaps: a level of k whole segments ends the fill between segments
do {
    let frames = SegmentedBar.segmentFrames(width: 213, height: 4)
    for k in 1...15 where frames.count == 16 {
        let end = 213 * CGFloat(k) / 16
        check(end >= frames[k - 1].maxX && end <= frames[k].minX,
              "\(k)/16 ends in the gap (\(frames[k - 1].maxX) to \(frames[k].minX)), got \(end)")
    }
}

// segmentedLayoutSize and layoutChoice
if #available(macOS 14, *) {
    let layout = SegmentedHUDLayout()
    check(layout.size == NSSize(width: 307, height: 64), "segmented layout is 307 x 64, got \(layout.size)")
    check(layout.cornerRadius == 32, "segmented layout has radius 32, got \(layout.cornerRadius)")
    check(layout.glassDarkening == 0.22, "segmented glass darkens by 0.22, got \(layout.glassDarkening)")

    check(makeHUDLayout(override: "26") is ClassicHUDLayout, "IDVOLUME_HUD=26 gives the classic layout")
    check(makeHUDLayout(override: "27.2") is SegmentedHUDLayout, "IDVOLUME_HUD=27.2 gives the segmented layout")
    // this Mac runs macOS 27.2.1
    check(makeHUDLayout(override: "x") is SegmentedHUDLayout, "an unknown IDVOLUME_HUD falls back to the version")
    check(makeHUDLayout(override: nil) is SegmentedHUDLayout, "no IDVOLUME_HUD picks by version")
} else {
    check(false, "the segmented layout tests need macOS 14")
}

if failures > 0 {
    print("\(failures) HUD test(s) failed")
    exit(1)
}
print("all HUD tests passed")
