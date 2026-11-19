// Puts an audio file (AAC .m4a) under a silent MP4 and writes a web-ready MP4 (fast start).
//   swiftc -O mux.swift -o mux && ./mux <video.mp4> <audio.m4a> <out.mp4>
import AVFoundation

let a = CommandLine.arguments
guard a.count >= 4 else { print("usage: mux video.mp4 audio.m4a out.mp4"); exit(1) }
let video = AVURLAsset(url: URL(fileURLWithPath: a[1]))
let audio = AVURLAsset(url: URL(fileURLWithPath: a[2]))
let out = URL(fileURLWithPath: a[3])
try? FileManager.default.removeItem(at: out)
let comp = AVMutableComposition()
let range = CMTimeRange(start: .zero, duration: video.duration)
let vt = comp.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)!
try vt.insertTimeRange(range, of: video.tracks(withMediaType: .video)[0], at: .zero)
let at = comp.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)!
let audioRange = CMTimeRange(start: .zero, duration: CMTimeMinimum(audio.duration, video.duration))
try at.insertTimeRange(audioRange, of: audio.tracks(withMediaType: .audio)[0], at: .zero)
guard let ex = AVAssetExportSession(asset: comp, presetName: AVAssetExportPresetPassthrough) else { print("no export"); exit(1) }
ex.outputURL = out
ex.outputFileType = .mp4
ex.shouldOptimizeForNetworkUse = true
let sem = DispatchSemaphore(value: 0)
ex.exportAsynchronously { sem.signal() }
sem.wait()
if ex.status != .completed { print("failed", ex.error as Any); exit(2) }
let size = (try? FileManager.default.attributesOfItem(atPath: out.path)[.size] as? Int) ?? 0
print("wrote", out.lastPathComponent, size / 1024, "KB")
