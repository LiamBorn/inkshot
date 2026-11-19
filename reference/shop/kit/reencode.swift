// Re-encodes an MP4 to H.264 at a chosen size and bitrate (to fit upload limits). No ffmpeg on this Mac.
//   swiftc -O reencode.swift -o reencode && ./reencode in.mp4 out.mp4 1280 720 800000
import AVFoundation
import Foundation

let a = CommandLine.arguments
guard a.count >= 6 else { print("usage: reencode in.mp4 out.mp4 width height bitrate"); exit(1) }
let src = AVURLAsset(url: URL(fileURLWithPath: a[1])), out = URL(fileURLWithPath: a[2])
let w = Int(a[3])!, h = Int(a[4])!, br = Int(a[5])!
guard let track = src.tracks(withMediaType: .video).first else { exit(2) }
let reader = try AVAssetReader(asset: src)
let rout = AVAssetReaderTrackOutput(track: track, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
reader.add(rout)
try? FileManager.default.removeItem(at: out)
let writer = try AVAssetWriter(outputURL: out, fileType: .mp4)
let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
    AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: w, AVVideoHeightKey: h,
    AVVideoScalingModeKey: AVVideoScalingModeResizeAspect,
    AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: br, AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel, AVVideoMaxKeyFrameIntervalKey: 60],
])
input.expectsMediaDataInRealTime = false
writer.add(input)
reader.startReading(); writer.startWriting(); writer.startSession(atSourceTime: .zero)
var n = 0
while let sb = rout.copyNextSampleBuffer() {
    while !input.isReadyForMoreMediaData { usleep(2000) }
    input.append(sb); n += 1
}
input.markAsFinished()
let done = DispatchSemaphore(value: 0)
writer.finishWriting { done.signal() }
done.wait()
if writer.status != .completed { print("failed:", writer.error as Any); exit(3) }
let size = (try? FileManager.default.attributesOfItem(atPath: out.path)[.size] as? Int) ?? 0
print("wrote", out.lastPathComponent, n, "frames,", size / 1024, "KB")
