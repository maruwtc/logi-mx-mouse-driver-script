import Foundation
import CoreGraphics
import IOKit.hid

var lastMX3TabTime: CFAbsoluteTime = 0

func openMissionControl() {
    let task = Process()
    task.executableURL = URL(fileURLWithPath: "/usr/bin/open")
    task.arguments = ["-a", "Mission Control"]
    try? task.run()
}

// Listen specifically for Logitech (0x046D) sending the Tab key (0x07 / 0x2B)
let hidCallback: IOHIDValueCallback = { _, _, _, value in
    let elem = IOHIDValueGetElement(value)
    let usagePage = IOHIDElementGetUsagePage(elem)
    let usage = IOHIDElementGetUsage(elem)
    let intValue = IOHIDValueGetIntegerValue(value)

    if usagePage == 0x07 && usage == 0x2B && intValue == 1 {
        lastMX3TabTime = CFAbsoluteTimeGetCurrent()
    }
}

let hidManager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
let matching: [String: Any] = [kIOHIDVendorIDKey as String: 0x046D]
IOHIDManagerSetDeviceMatching(hidManager, matching as CFDictionary)
IOHIDManagerRegisterInputValueCallback(hidManager, hidCallback, nil)
IOHIDManagerScheduleWithRunLoop(hidManager, CFRunLoopGetCurrent(), CFRunLoopMode.commonModes.rawValue)
IOHIDManagerOpen(hidManager, IOOptionBits(kIOHIDOptionsTypeNone))

let eventMask =
    (1 << CGEventType.scrollWheel.rawValue) |
    (1 << CGEventType.keyDown.rawValue) |
    (1 << CGEventType.keyUp.rawValue)

func callback(proxy: CGEventTapProxy, type: CGEventType, event: CGEvent, refcon: UnsafeMutableRawPointer?) -> Unmanaged<CGEvent>? {
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        return nil
    }

    // Only intercept Cmd + Tab if the MX3 emitted Tab within the last 100 ms
    if type == .keyDown || type == .keyUp {
        let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
        let flags = event.flags
        let isCmdTab = keyCode == 48
            && flags.contains(.maskCommand)
            && !flags.contains(.maskControl)
            && !flags.contains(.maskAlternate)
            && !flags.contains(.maskShift)

        if isCmdTab && (CFAbsoluteTimeGetCurrent() - lastMX3TabTime) < 0.1 {
            if type == .keyDown && event.getIntegerValueField(.keyboardEventAutorepeat) == 0 {
                openMissionControl()
            }
            return nil // Swallow only MX3's Cmd + Tab
        }
        return Unmanaged.passUnretained(event)
    }

    // 0 = discrete mouse wheel, 1 = trackpad / continuous scroll
    if type == .scrollWheel {
        let isContinuous = event.getIntegerValueField(.scrollWheelEventIsContinuous)
        if isContinuous == 0 {
            // Flip vertical (Axis 1)
            let deltaY = event.getDoubleValueField(.scrollWheelEventDeltaAxis1)
            let fixedY = event.getDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1)
            let pointY = event.getDoubleValueField(.scrollWheelEventPointDeltaAxis1)

            event.setDoubleValueField(.scrollWheelEventDeltaAxis1, value: -deltaY)
            event.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1, value: -fixedY)
            event.setDoubleValueField(.scrollWheelEventPointDeltaAxis1, value: -pointY)

            // Flip horizontal (Axis 2)
            let deltaX = event.getDoubleValueField(.scrollWheelEventDeltaAxis2)
            let fixedX = event.getDoubleValueField(.scrollWheelEventFixedPtDeltaAxis2)
            let pointX = event.getDoubleValueField(.scrollWheelEventPointDeltaAxis2)

            event.setDoubleValueField(.scrollWheelEventDeltaAxis2, value: -deltaX)
            event.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis2, value: -fixedX)
            event.setDoubleValueField(.scrollWheelEventPointDeltaAxis2, value: -pointX)
        }
    }

    return Unmanaged.passUnretained(event)
}

guard let eventTap = CGEvent.tapCreate(
    tap: .cgSessionEventTap,
    place: .headInsertEventTap,
    options: .defaultTap,
    eventsOfInterest: CGEventMask(eventMask),
    callback: callback,
    userInfo: nil
) else {
    print("Error: Permission denied. Enable System & App Protection Override and Input Monitoring.")
    exit(1)
}

let runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, eventTap, 0)
CFRunLoopAddSource(CFRunLoopGetCurrent(), runLoopSource, .commonModes)
CGEvent.tapEnable(tap: eventTap, enable: true)

print("Mouse scroll reverser + MX3 side button -> Mission Control running...")
CFRunLoopRun()
