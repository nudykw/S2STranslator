import CoreAudio
import Foundation

let aggregateName = "S2STrabslator Multi-Output"
let aggregateUID = "com.s2st.multio"

func addr(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
    AudioObjectPropertyAddress(mSelector: selector,
                               mScope: kAudioObjectPropertyScopeGlobal,
                               mElement: kAudioObjectPropertyElementMaster)
}

func fail(_ msg: String) -> Never {
    FileHandle.standardError.write(Data("error: \(msg)\n".utf8))
    exit(1)
}

func listDevices() -> [AudioObjectID] {
    var address = addr(kAudioHardwarePropertyDevices)
    var size: UInt32 = 0
    guard AudioObjectGetPropertyDataSize(AudioObjectID(1), &address, 0, nil, &size) == noErr else {
        fail("cannot get device list size")
    }
    var devices = [AudioObjectID](repeating: kAudioObjectUnknown, count: Int(size) / MemoryLayout<AudioObjectID>.stride)
    guard AudioObjectGetPropertyData(AudioObjectID(1), &address, 0, nil, &size, &devices) == noErr else {
        fail("cannot get device list")
    }
    return devices.filter { $0 != kAudioObjectUnknown }
}

func cfStringProp(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector) -> String? {
    var address = addr(selector)
    var ref: Unmanaged<CFString>?
    var size: UInt32 = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
    guard AudioObjectGetPropertyData(id, &address, 0, nil, &size, &ref) == noErr, let ref else {
        return nil
    }
    return ref.takeRetainedValue() as String
}

func deviceName(_ id: AudioObjectID) -> String? { cfStringProp(id, kAudioDevicePropertyDeviceNameCFString) }
func deviceUID(_ id: AudioObjectID) -> String? { cfStringProp(id, kAudioDevicePropertyDeviceUID) }


func streamChannels(_ id: AudioObjectID, scope: AudioObjectPropertyScope) -> Int {
    var address = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyStreamConfiguration,
                                             mScope: scope,
                                             mElement: kAudioObjectPropertyElementMain)
    var size: UInt32 = 0
    guard AudioObjectGetPropertyDataSize(id, &address, 0, nil, &size) == noErr, size > 0 else { return 0 }
    let raw = UnsafeMutableRawPointer.allocate(byteCount: Int(size), alignment: MemoryLayout<AudioBufferList>.alignment)
    let bufferList = raw.bindMemory(to: AudioBufferList.self, capacity: 1)
    let status = AudioObjectGetPropertyData(id, &address, 0, nil, &size, bufferList)
    guard status == noErr else { raw.deallocate(); return 0 }
    var total = 0
    for i in 0..<Int(bufferList.pointee.mNumberBuffers) {
        total += Int(bufferList.advanced(by: i).pointee.mBuffers.mNumberChannels)
    }
    raw.deallocate()
    return total
}

func findByName(_ needle: String, preferOutput: Bool) -> (id: AudioObjectID, name: String, uid: String)? {
    let lower = needle.lowercased()
    var fallback: (id: AudioObjectID, name: String, uid: String)?
    for id in listDevices() {
        guard let name = deviceName(id), let uid = deviceUID(id),
              name.lowercased().contains(lower) else { continue }
        let channels = preferOutput ? streamChannels(id, scope: kAudioObjectPropertyScopeOutput)
                                    : streamChannels(id, scope: kAudioObjectPropertyScopeInput)
        if channels > 0 { return (id, name, uid) }
        if fallback == nil { fallback = (id, name, uid) }
    }
    return fallback
}

func currentDefaultOutputID() -> AudioObjectID? {
    var address = addr(kAudioHardwarePropertyDefaultOutputDevice)
    var id: AudioObjectID = kAudioObjectUnknown
    var size: UInt32 = UInt32(MemoryLayout<AudioObjectID>.size)
    guard AudioObjectGetPropertyData(AudioObjectID(1), &address, 0, nil, &size, &id) == noErr else {
        return nil
    }
    return id == kAudioObjectUnknown ? nil : id
}

let args = CommandLine.arguments
let captureNeedle = args.count > 1 ? args[1] : "BlackHole 2ch"
let outputNeedle = args.count > 2 ? args[2] : nil

guard let capture = findByName(captureNeedle, preferOutput: false) else {
    fail("capture device matching \(captureNeedle) not found")
}
let output: (id: AudioObjectID, name: String, uid: String)
if let needle = outputNeedle {
    guard let found = findByName(needle, preferOutput: true) else { fail("output device matching \(needle) not found") }
    output = found
} else if let id = currentDefaultOutputID(), let name = deviceName(id), let uid = deviceUID(id) {
    output = (id, name, uid)
} else {
    fail("no default output device found")
}

print("capture: \(capture.name) (uid: \(capture.uid))")
print("output:  \(output.name) (uid: \(output.uid))")

// Destroy an existing aggregate with the same name, if present.
if let existing = findByName(aggregateName, preferOutput: true) {
    print("removing existing aggregate \(existing.name) (id \(existing.id))")
    let status = AudioHardwareDestroyAggregateDevice(existing.id)
    if status != noErr { fail("destroy existing aggregate failed: \(status)") }
    Thread.sleep(forTimeInterval: 1.0)
}

let captureSubdevice: [String: Any] = [
    kAudioSubDeviceUIDKey: capture.uid,
    kAudioSubDeviceInputChannelsKey: NSNumber(value: 0),
    kAudioSubDeviceOutputChannelsKey: NSNumber(value: 2),
]
let outputSubdevice: [String: Any] = [
    kAudioSubDeviceUIDKey: output.uid,
    kAudioSubDeviceInputChannelsKey: NSNumber(value: 0),
    kAudioSubDeviceOutputChannelsKey: NSNumber(value: 2),
]
let description: [String: Any] = [
    kAudioAggregateDeviceNameKey: aggregateName,
    kAudioAggregateDeviceUIDKey: aggregateUID,
    kAudioAggregateDeviceSubDeviceListKey: [
        captureSubdevice as CFDictionary,
        outputSubdevice as CFDictionary,
    ],
    kAudioAggregateDeviceMainSubDeviceKey: output.uid,
    kAudioAggregateDeviceClockDeviceKey: output.uid,
    kAudioAggregateDeviceIsStackedKey: NSNumber(value: 1), // stacked: all sub-devices get the same data
]

var newID: AudioObjectID = kAudioObjectUnknown
let status = AudioHardwareCreateAggregateDevice(description as CFDictionary, &newID)
guard status == noErr, newID != kAudioObjectUnknown else {
    fail("AudioHardwareCreateAggregateDevice failed: \(status)")
}
print("aggregate created: id \(newID)")

// Make it the default output device.
var address = addr(kAudioHardwarePropertyDefaultOutputDevice)
let setStatus = AudioObjectSetPropertyData(AudioObjectID(1), &address, UInt32(1), nil,
                                           UInt32(MemoryLayout<AudioObjectID>.size),
                                           UnsafeMutableRawPointer(&newID))
if setStatus != noErr {
    fail("aggregate created but setting default output failed: \(setStatus)")
}
print("default output set to \(aggregateName)")
