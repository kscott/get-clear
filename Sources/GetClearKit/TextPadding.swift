// TextPadding.swift
//
// Pads text to a column width, for the aligned columns in list output.

public extension String {
    /// Right-aligns the string in `length` columns; a longer string is returned whole.
    func leftPad(_ length: Int) -> String {
        if count >= length { return self }
        return String(repeating: " ", count: length - count) + self
    }

    /// Left-aligns the string in `length` columns; a longer string is returned whole.
    func rightPad(_ length: Int) -> String {
        if count >= length { return self }
        return self + String(repeating: " ", count: length - count)
    }
}
