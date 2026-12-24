import Foundation
import PadCore

/// MediaRemote risponde solo a `osascript`, non all'app, quindi si passa da lì.
enum NowPlaying {
    struct State {
        let position: Double
        let duration: Double
    }

    /// `done` arriva sul thread principale; nil se non c'è un video con una durata nota.
    static func read(_ done: @escaping (State?) -> Void) {
        run(readScript, []) { output in
            let fields = output.split(separator: " ").map { Double($0) }
            guard fields.count == 4, let duration = fields[0], duration.isFinite, duration > 0,
                  let elapsed = fields[1], elapsed.isFinite else { return done(nil) }
            let position = SliderMath.livePosition(elapsed: elapsed, rate: fields[2] ?? 0, timestamp: fields[3],
                                                   now: Date().timeIntervalSince1970)
            done(State(position: min(max(position, 0), duration), duration: duration))
        }
    }

    static func seek(to seconds: Double, _ done: @escaping () -> Void) {
        run(seekScript, [String(seconds)]) { _ in done() }
    }

    private static let queue = DispatchQueue(label: "nowplaying")

    private static func run(_ script: String, _ arguments: [String], _ done: @escaping (String) -> Void) {
        queue.async {
            let process = Process()
            let pipe = Pipe()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
            process.arguments = ["-l", "JavaScript", "-e", script] + arguments
            process.standardOutput = pipe
            process.standardError = FileHandle.nullDevice
            var output = ""
            if (try? process.run()) != nil {
                output = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
                process.waitUntilExit()
            }
            let text = output.trimmingCharacters(in: .whitespacesAndNewlines)
            DispatchQueue.main.async { done(text) }
        }
    }

    private static let loadMediaRemote = """
    ObjC.import('Foundation');
    $.NSBundle.bundleWithPath('/System/Library/PrivateFrameworks/MediaRemote.framework/').load;
    """

    /// Stampa: durata, posizione, velocità, istante della posizione (secondi dal 1970).
    private static let readScript = loadMediaRemote + """
    function run() {
      const item = $.NSClassFromString('MRNowPlayingRequest').localNowPlayingItem;
      if (!item || item.isNil()) return 'none';
      const info = item.nowPlayingInfo;
      const get = k => info.valueForKey('kMRMediaRemoteNowPlayingInfo' + k);
      const number = k => { const v = get(k); return v.isNil() ? 'none' : String(ObjC.unwrap(v.description)); };
      const time = get('Timestamp');
      return [number('Duration'), number('ElapsedTime'), number('PlaybackRate'),
              time.isNil() ? 'none' : time.timeIntervalSince1970].join(' ');
    }
    """

    /// L'attesa finale lascia partire il messaggio prima che il processo si chiuda.
    private static let seekScript = loadMediaRemote + """
    ObjC.bindFunction('MRMediaRemoteSetElapsedTime', ['void', ['double']]);
    function run(argv) { $.MRMediaRemoteSetElapsedTime(Number(argv[0])); delay(0.1); }
    """
}
