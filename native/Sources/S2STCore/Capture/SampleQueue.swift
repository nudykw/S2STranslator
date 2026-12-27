import Foundation

/// Blocking FIFO of mono 16 kHz samples between the audio thread and the
/// pipeline thread.
public final class SampleQueue: @unchecked Sendable {
    private let condition = NSCondition()
    private var storage: [Float] = []
    private var head = 0
    private var finished = false

    public init() {}

    public func append(_ samples: [Float]) {
        guard !samples.isEmpty else { return }
        condition.lock()
        storage.append(contentsOf: samples)
        condition.broadcast()
        condition.unlock()
    }

    /// Mark end-of-stream: pending readers return what is left, then `[]`.
    public func finish() {
        condition.lock()
        finished = true
        condition.broadcast()
        condition.unlock()
    }

    /// Drop everything currently buffered.
    public func clear() {
        condition.lock()
        storage.removeAll(keepingCapacity: true)
        head = 0
        condition.unlock()
    }

    /// Pull exactly `count` samples (blocking). Returns fewer only when the
    /// stream is finished.
    public func read(samples count: Int) -> [Float] {
        precondition(count > 0)
        var result: [Float] = []
        result.reserveCapacity(count)
        condition.lock()
        while result.count < count {
            let available = storage.count - head
            if available > 0 {
                let take = min(count - result.count, available)
                result.append(contentsOf: storage[head..<(head + take)])
                head += take
                continue
            }
            if finished {
                break
            }
            condition.wait()
        }
        if head > 0, head >= storage.count {
            storage.removeAll(keepingCapacity: true)
            head = 0
        } else if head > 4096 {
            storage.removeFirst(head)
            head = 0
        }
        condition.unlock()
        return result
    }
}
