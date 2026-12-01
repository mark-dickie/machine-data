import Foundation

/// Runs one of macOS's own tools and collects what it prints, giving up after a set time,
/// so a tool that stalls can never stop the readings.
enum ToolRun {
    struct Outcome {
        /// What the tool printed. Missing when it could not be started, failed, or ran out of time.
        let output: String?
        /// The tool itself, when it ran out of time and was told to stop. It may take a while to go.
        let stalled: Process?
    }

    static func output(of path: String, arguments: [String], within limit: TimeInterval) -> Outcome {
        let giveUpAt = Date().addingTimeInterval(limit)
        let tool = Process()
        tool.executableURL = URL(fileURLWithPath: path)
        tool.arguments = arguments
        let pipe = Pipe()
        tool.standardOutput = pipe
        tool.standardError = FileHandle.nullDevice
        do {
            try tool.run()
        } catch {
            return Outcome(output: nil, stalled: nil)
        }

        // The pipe is read on another thread, and to its end, so a tool that prints a lot never waits on a full pipe.
        let collected = Collected()
        let finished = DispatchSemaphore(value: 0)
        let reading = pipe.fileHandleForReading
        DispatchQueue.global(qos: .utility).async {
            collected.set(reading.readDataToEndOfFile())
            finished.signal()
        }

        // Printing can end a moment before the tool does, so the same limit covers the wait for it to go.
        var done = finished.wait(timeout: .now() + limit) == .success
        while done, tool.isRunning {
            if Date() >= giveUpAt {
                done = false
            } else {
                usleep(5_000)
            }
        }
        guard done else {
            tool.terminate()
            return Outcome(output: nil, stalled: tool)
        }
        guard tool.terminationStatus == 0 else { return Outcome(output: nil, stalled: nil) }
        return Outcome(output: String(decoding: collected.data, as: UTF8.self), stalled: nil)
    }

    /// What the reading thread hands back to the thread that waits for it.
    private final class Collected: @unchecked Sendable {
        private let lock = NSLock()
        private var held = Data()

        var data: Data {
            lock.lock()
            defer { lock.unlock() }
            return held
        }

        func set(_ data: Data) {
            lock.lock()
            held = data
            lock.unlock()
        }
    }
}
