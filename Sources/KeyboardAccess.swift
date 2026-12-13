import CoreGraphics

enum KeyboardAccess {
    static let mask: CGEventMask = (1 << CGEventType.keyDown.rawValue)
        | (1 << CGEventType.keyUp.rawValue)
        | (1 << CGEventType.flagsChanged.rawValue)
        | (1 << 14)

    static func coversKeyboard(_ info: CGEventTapInformation, pid: Int32) -> Bool {
        info.tappingProcess == pid && info.enabled && info.options == .defaultTap
            && info.tapPoint == .cgSessionEventTap
            && info.eventsOfInterest & mask == mask
    }

    // A created tap can have unavailable event types removed by the system.
    // Check the effective mask, not just whether creation returned a port.
    static func currentProcessHasFilter(pid: Int32) -> Bool {
        var count: UInt32 = 0
        guard CGGetEventTapList(0, nil, &count) == .success, count > 0 else { return false }
        var taps = [CGEventTapInformation](repeating: CGEventTapInformation(), count: Int(count))
        var written: UInt32 = 0
        let result = taps.withUnsafeMutableBufferPointer {
            CGGetEventTapList(count, $0.baseAddress, &written)
        }
        guard result == .success else { return false }
        return taps.prefix(Int(min(written, count))).contains { coversKeyboard($0, pid: pid) }
    }

    // This probe passes every event through; it never blocks typing.
    static func probe(pid: Int32) -> Bool {
        guard let tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap,
                                         options: .defaultTap, eventsOfInterest: mask,
                                         callback: { _, _, event, _ in Unmanaged.passUnretained(event) },
                                         userInfo: nil) else { return false }
        defer { CGEvent.tapEnable(tap: tap, enable: false); CFMachPortInvalidate(tap) }
        CGEvent.tapEnable(tap: tap, enable: true)
        return CGEvent.tapIsEnabled(tap: tap) && currentProcessHasFilter(pid: pid)
    }
}
