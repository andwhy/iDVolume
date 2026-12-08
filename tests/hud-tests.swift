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
}

if failures > 0 {
    print("\(failures) HUD test(s) failed")
    exit(1)
}
print("all HUD tests passed")
