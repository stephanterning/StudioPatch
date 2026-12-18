import AppKit
import CoreAudio
import Darwin

@main struct StudioPatchService {
    @MainActor static func main() {
        let directory=RuntimeConnection.directory
        try? FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
        let lock=open(directory.appendingPathComponent("runtime.lock").path,O_CREAT|O_RDWR|O_CLOEXEC,0o600)
        guard lock>=0, flock(lock,LOCK_EX|LOCK_NB)==0 else { return }
        #if !STUDIOPATCH_FAKE_AUDIO
        // Only opt out the service's continuous hardware I/O. Clients of the
        // virtual device keep their own Core Audio sleep policy.
        var address = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertySleepingIsAllowed,
                                                 mScope: kAudioObjectPropertyScopeGlobal,
                                                 mElement: kAudioObjectPropertyElementMain)
        var allowSleep: UInt32 = 1
        let status = AudioObjectSetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address,
                                                0, nil, UInt32(MemoryLayout<UInt32>.size), &allowSleep)
        if status != noErr {
            NSLog("StudioPatchService: could not allow idle sleep (Core Audio %d)", status)
        }
        #endif
        // Keep the lock descriptor for the process lifetime. The panel is not our parent owner.
        let model=RuntimeController()
        withExtendedLifetime(model) { RunLoop.main.run() }
        close(lock)
    }
}
