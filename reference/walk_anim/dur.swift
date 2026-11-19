import AVFoundation
let a = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[1]))
print(CMTimeGetSeconds(a.duration))
for t in a.tracks(withMediaType: .video) { print(t.naturalSize, t.nominalFrameRate) }
