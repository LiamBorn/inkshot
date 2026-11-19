// Adds a WAV/AIFF soundtrack to a silent MP4 (no ffmpeg on this Mac): video is copied as-is, audio becomes AAC.
//   swiftc -O muxav.swift -o muxav && ./muxav <video.mp4> <audio.wav> <out.mp4>
import AVFoundation
import Foundation

let a = CommandLine.arguments
guard a.count == 4 else { print("usage: muxav video.mp4 audio.wav out.mp4"); exit(1) }
let vURL = URL(fileURLWithPath: a[1]), aURL = URL(fileURLWithPath: a[2]), out = URL(fileURLWithPath: a[3])
let vAsset = AVURLAsset(url: vURL), aAsset = AVURLAsset(url: aURL)
let vTrack = vAsset.tracks(withMediaType: .video).first!
let aTrack = aAsset.tracks(withMediaType: .audio).first!
let dur = vAsset.duration
try? FileManager.default.removeItem(at: out)
let writer = try AVAssetWriter(outputURL: out, fileType: .mp4)

// video: passthrough
let vReader = try AVAssetReader(asset: vAsset)
let vOut = AVAssetReaderTrackOutput(track: vTrack, outputSettings: nil)
vReader.add(vOut)
let vIn = AVAssetWriterInput(mediaType: .video, outputSettings: nil, sourceFormatHint: (vTrack.formatDescriptions.first as! CMFormatDescription))
vIn.expectsMediaDataInRealTime = false
writer.add(vIn)

// audio: decode to PCM, encode AAC, cut at the video's length
let aReader = try AVAssetReader(asset: aAsset)
aReader.timeRange = CMTimeRange(start: .zero, duration: dur)
let aOut = AVAssetReaderTrackOutput(track: aTrack, outputSettings: [AVFormatIDKey: kAudioFormatLinearPCM])
aReader.add(aOut)
let aIn = AVAssetWriterInput(mediaType: .audio, outputSettings: [
    AVFormatIDKey: kAudioFormatMPEG4AAC, AVNumberOfChannelsKey: 2, AVSampleRateKey: 48000, AVEncoderBitRateKey: 192000,
])
aIn.expectsMediaDataInRealTime = false
writer.add(aIn)

vReader.startReading(); aReader.startReading()
writer.startWriting(); writer.startSession(atSourceTime: .zero)
let group = DispatchGroup()
func pump(_ input: AVAssetWriterInput, _ output: AVAssetReaderTrackOutput, _ q: String) {
    group.enter()
    input.requestMediaDataWhenReady(on: DispatchQueue(label: q)) {
        while input.isReadyForMoreMediaData {
            if let s = output.copyNextSampleBuffer() { input.append(s) } else { input.markAsFinished(); group.leave(); return }
        }
    }
}
pump(vIn, vOut, "v"); pump(aIn, aOut, "a")
group.wait()
let done = DispatchSemaphore(value: 0)
writer.finishWriting { done.signal() }
done.wait()
if writer.status != .completed { print("failed:", writer.error as Any); exit(2) }
let size = (try? FileManager.default.attributesOfItem(atPath: out.path)[.size] as? Int) ?? 0
print("wrote", out.lastPathComponent, size / 1024, "KB")
