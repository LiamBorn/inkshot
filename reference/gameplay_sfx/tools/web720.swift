// Re-encodes an MP4 to a 1280x720 web copy (H.264, fast start) with AVAssetExportSession.
//   swiftc -O web720.swift -o web720 && ./web720 <in.mp4> <out.mp4>
import AVFoundation
let a = CommandLine.arguments
let asset = AVURLAsset(url: URL(fileURLWithPath: a[1]))
let out = URL(fileURLWithPath: a[2]); try? FileManager.default.removeItem(at: out)
guard let ex = AVAssetExportSession(asset: asset, presetName: AVAssetExportPreset1280x720) else { print("no export session"); exit(1) }
ex.outputURL = out; ex.outputFileType = .mp4; ex.shouldOptimizeForNetworkUse = true
let sem = DispatchSemaphore(value: 0)
ex.exportAsynchronously { sem.signal() }
sem.wait()
if ex.status == .completed { let s = (try? FileManager.default.attributesOfItem(atPath: out.path)[.size] as? Int) ?? 0; print("wrote", out.lastPathComponent, s / 1024, "KB") } else { print("failed", ex.error as Any); exit(1) }
