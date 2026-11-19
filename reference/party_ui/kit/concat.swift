// Joins MP4s end to end (same size / fps) into one MP4. No ffmpeg on this Mac.
//   swiftc -O concat.swift -o concat && ./concat out.mp4 a.mp4 b.mp4 ...
import AVFoundation
import Foundation

let args = CommandLine.arguments
guard args.count >= 3 else { print("usage: concat out.mp4 in1.mp4 [in2.mp4 ...]"); exit(1) }
let out = URL(fileURLWithPath: args[1])
let comp = AVMutableComposition()
guard let track = comp.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) else { exit(2) }
var cursor = CMTime.zero
for path in args[2...] {
    let asset = AVURLAsset(url: URL(fileURLWithPath: path))
    guard let src = asset.tracks(withMediaType: .video).first else { print("no video in", path); exit(3) }
    try track.insertTimeRange(CMTimeRange(start: .zero, duration: asset.duration), of: src, at: cursor)
    cursor = CMTimeAdd(cursor, asset.duration)
    print("added", path, CMTimeGetSeconds(asset.duration))
}
try? FileManager.default.removeItem(at: out)
guard let ex = AVAssetExportSession(asset: comp, presetName: AVAssetExportPresetPassthrough) else { exit(4) }
ex.outputURL = out
ex.outputFileType = .mp4
let done = DispatchSemaphore(value: 0)
ex.exportAsynchronously { done.signal() }
done.wait()
if ex.status != .completed { print("failed:", ex.error as Any); exit(5) }
print("wrote", out.lastPathComponent, CMTimeGetSeconds(cursor), "s")
