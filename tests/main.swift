import Foundation

var failures = 0
func check(_ name: String, _ got: [KeyDecision], _ want: [KeyDecision]) {
    let ok = got == want
    if !ok { failures += 1 }
    print(ok ? "ok  " : "FAIL", name)
    if !ok { print("  got ", got, "\n  want", want) }
}
let q = 12, w = 13, x = 7, up = KeyLogic.up, dn = KeyLogic.down
let eaten = KeyDecision(swallow: true), pass = KeyDecision.pass
func did(_ o: KeyOutput...) -> KeyDecision { KeyDecision(swallow: true, outputs: o) }
func D(_ c: Int, shift: Bool = false, mod: Bool = false) -> KeyInput { .down(code: c, shift: shift, otherModifiers: mod) }
func run(_ events: [(KeyInput, Double)], active: Bool = true) -> [KeyDecision] {
    var l = KeyLogic(boundCodes: [q, w])
    return events.map { e in l.handle(e.0, at: e.1, isActive: { active }) }
}
check("hold and arrows, no tap afterwards", run([(D(q),0),(D(up),0.1),(D(up),0.2),(.up(code: up),0.3),(D(dn),0.3),(.up(code: dn),0.3),(.up(code: q),0.35)]),
      [eaten, did(.nudge(code: q, steps: 1)), did(.nudge(code: q, steps: 1)), eaten, did(.nudge(code: q, steps: -1)), eaten, did(.finishedNudging)])
check("shift is 4x", run([(D(q),0),(D(up, shift: true),0.1),(D(dn, shift: true),0.1)]),
      [eaten, did(.nudge(code: q, steps: 4)), did(.nudge(code: q, steps: -4))])
check("quick tap is replayed", run([(D(q),0),(.up(code: q),0.1)]), [eaten, did(.tap(code: q, shift: false))])
check("shift tap keeps shift", run([(D(q, shift: true),0),(.up(code: q),0.1)]), [eaten, did(.tap(code: q, shift: true))])
check("long hold does nothing", run([(D(q),0),(D(q),0.4),(D(q),0.8),(.up(code: q),0.9)]), [eaten, eaten, eaten, eaten])
check("arrow repeating after release stays eaten", run([(D(q),0),(D(up),0.1),(.up(code: q),0.2),(D(up),0.3),(.up(code: up),0.4),(D(up),0.5)]),
      [eaten, did(.nudge(code: q, steps: 1)), did(.finishedNudging), eaten, eaten, pass])
check("arrows alone pass", run([(D(up),0),(.up(code: up),0.1)]), [pass, pass])
check("cmd/ctrl/opt pass", run([(D(q, mod: true),0),(.up(code: q),0.1)]), [pass, pass])
check("inactive passes", run([(D(q),0),(D(up),0.1),(.up(code: q),0.2)], active: false), [pass, pass, pass])
check("second letter takes over, order kept", run([(D(q),0),(D(w),0.1),(D(up),0.2),(.up(code: q),0.3),(D(up),0.4),(.up(code: w),0.5)]),
      [eaten, did(.tap(code: q, shift: false)), did(.nudge(code: w, steps: 1)), eaten, did(.nudge(code: w, steps: 1)), did(.finishedNudging)])
check("unbound key flushes the tap first", run([(D(q),0),(D(x),0.1),(.up(code: q),0.2)]),
      [eaten, KeyDecision(swallow: false, outputs: [.tap(code: q, shift: false)]), eaten])

let codes = try Settings.defaults.byKeyCode()
if codes.count != 8 || Set(codes.values.map(\.slider)) != Settings.sliders { failures += 1; print("FAIL defaults") }
for bad in [Binding(key: "É", slider: "Tint", step: 1), Binding(key: "Q", slider: "Clarity", step: 1), Binding(key: "Q", slider: "Tint", step: 0)] {
    if (try? Settings(bindings: [bad]).byKeyCode()) != nil { failures += 1; print("FAIL accepted", bad) }
}
print(failures == 0 ? "ALL PASS" : "\(failures) FAILED")
exit(failures == 0 ? 0 : 1)
