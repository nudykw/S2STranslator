import CoreAudio
import Foundation

func addr(_ selector: AudioObjectPropertySelector,
          _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeOutput) -> AudioObjectPropertyAddress {
    AudioObjectPropertyAddress(mSelector: selector, mScope: scope,
                               mElement: kAudioObjectPropertyElementMain)
}

func fail(_ msg: String) -> Never {
    FileHandle.standardError.write(Data("error: \(msg)\n".utf8))
    exit(1)
}

func listDevices() -> [AudioObjectID] {
    var address = addr(kAudioHardwarePropertyDevices, kAudioObjectPropertyScopeGlobal)
    var size: UInt32 = 0
    guard AudioObjectGetPropertyDataSize(AudioObjectID(1), &address, 0, nil, &size) == noErr else { return [] }
    var devices = [AudioObjectID](repeating: kAudioObjectUnknown, count: Int(size) / MemoryLayout<AudioObjectID>.stride)
    guard AudioObjectGetPropertyData(AudioObjectID(1), &address, 0, nil, &size, &devices) == noErr else { return [] }
    return devices.filter { $0 != kAudioObjectUnknown }
}

func cfStringProp(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector) -> String? {
    var address = addr(selector, kAudioObjectPropertyScopeGlobal)
    var ref: Unmanaged<CFString>?
    var size: UInt32 = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
    guard AudioObjectGetPropertyData(id, &address, 0, nil, &size, &ref) == noErr, let ref else { return nil }
    return ref.takeRetainedValue() as String
}

func streamChannels(_ id: AudioObjectID) -> Int {
    var address = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyStreamConfiguration,
                                             mScope: kAudioObjectPropertyScopeOutput,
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

guard CommandLine.arguments.count == 3,
      let value = Float32(CommandLine.arguments[2]), (0.0...1.0).contains(value) else {
    fail("usage: set_volume <device name substring> <0.0-1.0>")
}
var valueBox = value
let needle = CommandLine.arguments[1].lowercased()
var target: AudioObjectID?
for id in listDevices() {
    guard let name = cfStringProp(id, kAudioDevicePropertyDeviceNameCFString),
          name.lowercased().contains(needle), streamChannels(id) > 0 else { continue }
    target = id
    print("device: \(name) (id \(id))")
    break
}
guard let id = target else { fail("output device matching \(CommandLine.arguments[1]) not found") }
var address = addr(kAudioDevicePropertyVolumeScalar)
let status = AudioObjectSetPropertyData(id, &address, 0, nil,
                                        UInt32(MemoryLayout<Float32>.size),
                                        UnsafeMutableRawPointer(&valueBox))
guard status == noErr else { fail("set volume failed: \(status)") }
print("volume set to \(value)")
