import Foundation
import BooVt

// Create a terminal with a small grid
var terminal: BooTerminal?
let result = boo_terminal_new(nil, &terminal, 80, 24)
guard result == BOO_SUCCESS, let terminal else {
    fatalError("Failed to create terminal")
}

// Write some VT-encoded content
let text = "Hello from \u{1b}[1mSwift\u{1b}[0m via xcframework!\r\n"
text.withCString { ptr in
    boo_terminal_vt_write(terminal, ptr, strlen(ptr))
}

// Format the terminal contents as plain text
var fmtOpts = BooFormatterTerminalOptions()
fmtOpts.size = MemoryLayout<BooFormatterTerminalOptions>.size
fmtOpts.emit = BOO_FORMATTER_FORMAT_PLAIN
fmtOpts.trim = true

var formatter: BooFormatter?
let fmtResult = boo_formatter_terminal_new(nil, &formatter, terminal, fmtOpts)
guard fmtResult == BOO_SUCCESS, let formatter else {
    fatalError("Failed to create formatter")
}

var buf: UnsafeMutablePointer<UInt8>?
var len: Int = 0
let allocResult = boo_formatter_format_alloc(formatter, nil, &buf, &len)
guard allocResult == BOO_SUCCESS, let buf else {
    fatalError("Failed to format")
}

print("Plain text (\(len) bytes):")
let data = Data(bytes: buf, count: len)
print(String(data: data, encoding: .utf8) ?? "<invalid UTF-8>")

boo_free(nil, buf, len)
boo_formatter_free(formatter)
boo_terminal_free(terminal)
