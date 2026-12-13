import CoreGraphics

var info = CGEventTapInformation()
info.tappingProcess = 42
info.enabled = true
info.options = .defaultTap
info.tapPoint = .cgSessionEventTap
info.eventsOfInterest = KeyboardAccess.mask
assert(KeyboardAccess.coversKeyboard(info, pid: 42))
assert(!KeyboardAccess.coversKeyboard(info, pid: 43))
info.options = .listenOnly
assert(!KeyboardAccess.coversKeyboard(info, pid: 42))
info.options = .defaultTap
info.enabled = false
assert(!KeyboardAccess.coversKeyboard(info, pid: 42))
info.enabled = true
info.eventsOfInterest &= ~(1 << CGEventType.keyDown.rawValue)
assert(!KeyboardAccess.coversKeyboard(info, pid: 42))
info.eventsOfInterest = KeyboardAccess.mask
info.tapPoint = .cgAnnotatedSessionEventTap
assert(!KeyboardAccess.coversKeyboard(info, pid: 42))
print("6 keyboard-filter capability cases passed")

// Exercise assertion cleanup without changing the host's power settings.
var created = 0
var released: [UInt32] = []
let sleeper = SleepInhibitor(create: { _ in
    created += 1
    return UInt32(created)
}, release: { released.append($0) })
assert(created == 0)
assert(sleeper.acquire())
assert(created == 2 && released.isEmpty)
sleeper.end()
assert(released == [1, 2])
sleeper.end()
assert(released == [1, 2])
assert(sleeper.acquire())
assert(sleeper.acquire())
assert(released == [1, 2, 3, 4])
sleeper.end()
assert(released == [1, 2, 3, 4, 5, 6])
var attempted = 0
var rolledBack: [UInt32] = []
let failing = SleepInhibitor(create: { _ in
    attempted += 1
    return attempted == 1 ? 77 : nil
}, release: { rolledBack.append($0) })
assert(!failing.acquire())
assert(rolledBack == [77])
failing.end()
assert(rolledBack == [77])
var deinitialized: [UInt32] = []
do {
    let scoped = SleepInhibitor(create: { _ in 99 }, release: { deinitialized.append($0) })
    assert(scoped.acquire())
}
assert(deinitialized == [99, 99])
print("Sleep assertion tests passed: acquire, release, idempotence, reacquire, rollback, deinit")

var exitCases = 0
for cleaning in [false, true] {
    for protected in [false, true] {
        for verified in [false, true] {
            let expected = !(cleaning && protected && !verified)
            assert(ExitPolicy.permitsExit(cleaning: cleaning, protected: protected, passwordVerified: verified) == expected)
            exitCases += 1
        }
    }
}
assert(!PasswordVerifier.verify(""))
print("\(exitCases) exit gate cases and empty-password rejection passed; no real credentials tested")
