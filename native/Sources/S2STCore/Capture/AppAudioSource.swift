import AppKit
import CoreAudio
import Foundation

/// A running application that Core Audio knows about as an audio process
/// object (the unit Core Audio Taps can capture per-app).
public struct AudioApp: Hashable, Sendable {
    public let objectID: AudioObjectID
    public let pid: pid_t
    public let bundleID: String
    public let name: String
}

public enum AudioApps {
    private static func propertyAddress(
        _ selector: AudioObjectPropertySelector
    ) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
    }

    private static func readUInt32(
        objectID: AudioObjectID, selector: AudioObjectPropertySelector
    ) -> UInt32? {
        var address = propertyAddress(selector)
        var value: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        let status = AudioObjectGetPropertyData(
            objectID, &address, 0, nil, &size, &value
        )
        return status == noErr ? value : nil
    }

    private static func readString(
        objectID: AudioObjectID, selector: AudioObjectPropertySelector
    ) -> String? {
        var address = propertyAddress(selector)
        var value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        let status = AudioObjectGetPropertyData(
            objectID, &address, 0, nil, &size, &value
        )
        guard status == noErr, let value else { return nil }
        return value.takeRetainedValue() as String
    }

    /// All Core Audio process objects, filtered to apps that are currently
    /// producing output (the picker list, grill P02_02).
    public static func runningOutputProcesses() -> [AudioApp] {
        var address = propertyAddress(kAudioHardwarePropertyProcessObjectList)
        var size: UInt32 = 0
        let system = AudioObjectID(kAudioObjectSystemObject)
        guard AudioObjectGetPropertyDataSize(system, &address, 0, nil, &size) == noErr,
              size > 0 else { return [] }
        var ids = [AudioObjectID](
            repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size
        )
        guard AudioObjectGetPropertyData(system, &address, 0, nil, &size, &ids) == noErr else {
            return []
        }

        var result: [AudioApp] = []
        for id in ids {
            // Running output is a UInt32 flag; skip apps that are silent.
            if let running = readUInt32(objectID: id, selector: kAudioProcessPropertyIsRunningOutput),
               running == 0 {
                continue
            }
            guard let pidValue = readUInt32(objectID: id, selector: kAudioProcessPropertyPID) else {
                continue
            }
            let pid = pid_t(bitPattern: pidValue)
            let bundleID = readString(objectID: id, selector: kAudioProcessPropertyBundleID) ?? ""
            let name = NSRunningApplication(processIdentifier: pid)?.localizedName
                ?? (bundleID.isEmpty ? "pid \(pid)" : bundleID)
            result.append(
                AudioApp(objectID: id, pid: pid, bundleID: bundleID, name: name)
            )
        }
        return result.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    /// Core Audio process-object IDs for a given PID (including processes
    /// that are not currently producing output — needed to exclude our own
    /// process from a global tap).
    public static func objectIDs(forPID pid: pid_t) -> [AudioObjectID] {
        var address = propertyAddress(kAudioHardwarePropertyProcessObjectList)
        var size: UInt32 = 0
        let system = AudioObjectID(kAudioObjectSystemObject)
        guard AudioObjectGetPropertyDataSize(system, &address, 0, nil, &size) == noErr,
              size > 0 else { return [] }
        var ids = [AudioObjectID](
            repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size
        )
        guard AudioObjectGetPropertyData(system, &address, 0, nil, &size, &ids) == noErr else {
            return []
        }
        return ids.filter { id in
            guard let pidValue = readUInt32(objectID: id, selector: kAudioProcessPropertyPID) else {
                return false
            }
            return pid_t(bitPattern: pidValue) == pid
        }
    }

    public static func find(bundleID: String) -> AudioApp? {
        runningOutputProcesses().first { $0.bundleID == bundleID }
    }
}
