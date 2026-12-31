import ReplayKit
import AVFoundation
import CoreMedia

final class SampleHandler: RPBroadcastSampleHandler {
    private let queue = DispatchQueue(label:"capture.writer")
    private var writer: AVAssetWriter?
    private var input: AVAssetWriterInput?
    private var output: URL?
    private var partial: URL?
    private var failed = false
    override func broadcastStarted(withSetupInfo setupInfo: [String:NSObject]?) {
        guard FileManager.default.containerURL(forSecurityApplicationGroupIdentifier:"group.com.tinyasr.capture") != nil else {
            finishBroadcastWithError(NSError(domain:"TinyCapture",code:1,userInfo:[NSLocalizedDescriptionKey:"App Group 不可用"]))
            return
        }
    }
    override func processSampleBuffer(_ sampleBuffer: CMSampleBuffer, with sampleBufferType: RPSampleBufferType) {
        guard sampleBufferType == .audioApp, CMSampleBufferDataIsReady(sampleBuffer) else { return }
        queue.sync {
            guard !failed else { return }
            do {
                if writer == nil {
                    guard let dir = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier:"group.com.tinyasr.capture") else { throw NSError(domain:"TinyCapture",code:2) }
                    let name = "capture-" + UUID().uuidString
                    let temp = dir.appendingPathComponent(name+".partial")
                    partial = temp
                    output = dir.appendingPathComponent(name+".m4a")
                    let w = try AVAssetWriter(outputURL:temp,fileType:.m4a)
                    let i = AVAssetWriterInput(mediaType:.audio,outputSettings:[AVFormatIDKey:kAudioFormatMPEG4AAC,AVSampleRateKey:48000,AVNumberOfChannelsKey:2,AVEncoderBitRateKey:96000])
                    i.expectsMediaDataInRealTime = true
                    guard w.canAdd(i) else { throw NSError(domain:"TinyCapture",code:3) }
                    w.add(i)
                    guard w.startWriting() else { throw w.error ?? NSError(domain:"TinyCapture",code:4) }
                    w.startSession(atSourceTime:CMSampleBufferGetPresentationTimeStamp(sampleBuffer))
                    writer = w; input = i
                }
                if let i = input, i.isReadyForMoreMediaData {
                    guard i.append(sampleBuffer) else { throw writer?.error ?? NSError(domain:"TinyCapture",code:5) }
                } else { throw NSError(domain:"TinyCapture",code:6,userInfo:[NSLocalizedDescriptionKey:"Audio writer backpressure"]) }
            } catch { failed = true; finishBroadcastWithError(error) }
        }
    }
    override func broadcastFinished() {
        queue.sync {
            guard let w = writer, w.status == .writing else { return }
            input?.markAsFinished()
            let done = DispatchSemaphore(value:0)
            w.finishWriting { done.signal() }
            if done.wait(timeout:.now()+8) == .success, w.status == .completed, let p = partial, let o = output {
                try? FileManager.default.moveItem(at:p,to:o)
            }
        }
    }
}
