import AVFoundation
let url = URL(fileURLWithPath: CommandLine.arguments[1])
let asset = AVURLAsset(url: url)
let dur = CMTimeGetSeconds(asset.duration)
for t in asset.tracks(withMediaType: .video) {
  let s = t.naturalSize.applying(t.preferredTransform)
  print("video \(abs(s.width))x\(abs(s.height)) fps \(t.nominalFrameRate) dur \(dur)")
}
for t in asset.tracks(withMediaType: .audio) { print("audio track, dur \(CMTimeGetSeconds(t.timeRange.duration))") }
