import AVFoundation
import Foundation

guard CommandLine.arguments.count == 4,
      let duration = Double(CommandLine.arguments[3]),
      duration > 0 else {
    fputs("usage: TrimAudio input.wav output.wav duration-seconds\n", stderr)
    exit(2)
}

let inputURL = URL(fileURLWithPath: CommandLine.arguments[1])
let outputURL = URL(fileURLWithPath: CommandLine.arguments[2])
guard inputURL.standardizedFileURL != outputURL.standardizedFileURL else {
    fputs("error: input and output must be different files\n", stderr)
    exit(2)
}

let input = try AVAudioFile(forReading: inputURL)
let frameCount = AVAudioFrameCount(input.processingFormat.sampleRate * duration)
guard input.length >= AVAudioFramePosition(frameCount) else {
    fputs("error: input is shorter than the requested duration\n", stderr)
    exit(2)
}
guard let buffer = AVAudioPCMBuffer(
    pcmFormat: input.processingFormat,
    frameCapacity: frameCount
) else {
    throw NSError(domain: "TrimAudio", code: 1, userInfo: [
        NSLocalizedDescriptionKey: "Could not allocate the audio buffer."
    ])
}

try input.read(into: buffer, frameCount: frameCount)
guard buffer.frameLength == frameCount else {
    fputs("error: could not read the requested number of frames\n", stderr)
    exit(1)
}

if FileManager.default.fileExists(atPath: outputURL.path) {
    try FileManager.default.removeItem(at: outputURL)
}
var output: AVAudioFile? = try AVAudioFile(
    forWriting: outputURL,
    settings: input.fileFormat.settings,
    commonFormat: input.processingFormat.commonFormat,
    interleaved: input.processingFormat.isInterleaved
)
try output?.write(from: buffer)
output = nil // Close and finalize the WAV header before reporting success.
print(outputURL.path)
