import Foundation
import IOKit.pwr_mgt

final class SleepInhibitor {
    private var assertions: [IOPMAssertionID] = []
    private let create: (String) -> IOPMAssertionID?
    private let release: (IOPMAssertionID) -> Void

    init(create: @escaping (String) -> IOPMAssertionID? = { type in
        var id: IOPMAssertionID = 0
        let result = IOPMAssertionCreateWithName(type as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn), "Cleaning Helper protected cleaning" as CFString, &id)
        return result == kIOReturnSuccess ? id : nil
    }, release: @escaping (IOPMAssertionID) -> Void = { _ = IOPMAssertionRelease($0) }) {
        self.create = create
        self.release = release
    }

    func acquire() -> Bool {
        end()
        for type in [kIOPMAssertionTypePreventUserIdleSystemSleep, kIOPMAssertionTypePreventUserIdleDisplaySleep] {
            guard let id = create(type) else { end(); return false }
            assertions.append(id)
        }
        return true
    }

    func end() {
        assertions.forEach(release)
        assertions.removeAll()
    }

    deinit { end() }
}
