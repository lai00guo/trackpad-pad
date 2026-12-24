import Foundation

/// Un framework privato di Apple: se manca il framework o un simbolo, `symbol` torna nil.
struct PrivateFramework {
    private let handle: UnsafeMutableRawPointer?

    init(_ name: String) {
        handle = dlopen("/System/Library/PrivateFrameworks/\(name).framework/\(name)", RTLD_NOW)
    }

    func symbol<T>(_ name: String, as type: T.Type) -> T? {
        guard let handle, let address = dlsym(handle, name) else { return nil }
        return unsafeBitCast(address, to: type)
    }
}
