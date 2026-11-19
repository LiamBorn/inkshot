// Rewrites an MP4 with its index (moov) at the front, no re-encode, so browsers can start playing at once.
//   swiftc -O faststart.swift -o faststart && ./faststart in.mp4 out.mp4
import AVFoundation
let a = CommandLine.arguments
let src = URL(fileURLWithPath: a[1]), dst = URL(fileURLWithPath: a[2])
try? FileManager.default.removeItem(at: dst)
let asset = AVURLAsset(url: src)
guard let ex = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetPassthrough) else { print("no session"); exit(1) }
ex.outputURL = dst
ex.outputFileType = .mp4
ex.shouldOptimizeForNetworkUse = true
let sem = DispatchSemaphore(value: 0)
ex.exportAsynchronously { sem.signal() }
sem.wait()
if ex.status == .completed { print("ok", dst.lastPathComponent) } else { print("failed", ex.error?.localizedDescription ?? "?"); exit(1) }
