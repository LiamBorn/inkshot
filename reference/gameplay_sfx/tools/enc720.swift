// Re-encodes an MP4 to a small web copy: H.264 at a set bitrate and size, AAC 128 kb/s audio, fast start.
//   swiftc -O enc720.swift -o enc720 && ./enc720 <in.mp4> <out.mp4> [videoBitrate=1400000] [width=1280] [height=720]
import AVFoundation

let a = CommandLine.arguments
guard a.count >= 3 else { print("usage: enc720 in.mp4 out.mp4 [bitrate] [w] [h]"); exit(1) }
let asset = AVURLAsset(url: URL(fileURLWithPath: a[1]))
let out = URL(fileURLWithPath: a[2])
let bitrate = a.count > 3 ? Int(a[3])! : 1_400_000
let W = a.count > 4 ? Int(a[4])! : 1280, H = a.count > 5 ? Int(a[5])! : 720
try? FileManager.default.removeItem(at: out)
let reader = try AVAssetReader(asset: asset)
let writer = try AVAssetWriter(outputURL: out, fileType: .mp4)
writer.shouldOptimizeForNetworkUse = true
let vt = asset.tracks(withMediaType: .video)[0]
let fps = vt.nominalFrameRate > 0 ? vt.nominalFrameRate : 30
let vOut = AVAssetReaderTrackOutput(track: vt, outputSettings: [
    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
    kCVPixelBufferWidthKey as String: W, kCVPixelBufferHeightKey as String: H])
reader.add(vOut)
let vIn = AVAssetWriterInput(mediaType: .video, outputSettings: [
    AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: W, AVVideoHeightKey: H,
    AVVideoCompressionPropertiesKey: [
        AVVideoAverageBitRateKey: bitrate,
        AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
        AVVideoMaxKeyFrameIntervalKey: Int(fps) * 2,
    ]])
vIn.expectsMediaDataInRealTime = false
writer.add(vIn)
var aOut: AVAssetReaderTrackOutput? = nil
var aIn: AVAssetWriterInput? = nil
if let at = asset.tracks(withMediaType: .audio).first {
    let o = AVAssetReaderTrackOutput(track: at, outputSettings: [AVFormatIDKey: kAudioFormatLinearPCM])
    reader.add(o); aOut = o
    let i = AVAssetWriterInput(mediaType: .audio, outputSettings: [
        AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44100, AVNumberOfChannelsKey: 1, AVEncoderBitRateKey: 128000])
    i.expectsMediaDataInRealTime = false
    writer.add(i); aIn = i
}
reader.startReading()
writer.startWriting()
writer.startSession(atSourceTime: .zero)
let group = DispatchGroup()
func pump(_ input: AVAssetWriterInput, _ output: AVAssetReaderTrackOutput, _ q: String) {
    group.enter()
    input.requestMediaDataWhenReady(on: DispatchQueue(label: q)) {
        while input.isReadyForMoreMediaData {
            if let s = output.copyNextSampleBuffer() { input.append(s) } else { input.markAsFinished(); group.leave(); return }
        }
    }
}
pump(vIn, vOut, "v")
if let i = aIn, let o = aOut { pump(i, o, "a") }
group.wait()
let sem = DispatchSemaphore(value: 0)
writer.finishWriting { sem.signal() }
sem.wait()
if writer.status != .completed { print("failed", writer.error as Any); exit(2) }
let size = (try? FileManager.default.attributesOfItem(atPath: out.path)[.size] as? Int) ?? 0
print("wrote", out.lastPathComponent, size / 1024, "KB")
