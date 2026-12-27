import Foundation
import SwiftUI

// "1,234.5": at most `precision` decimals (up to 3), half-even. The
// formatters are built once and shared, because building one costs far
// more than using it and every gauge and row formats on each render.
func decimalString(_ value: Double, precision: Int, grouping: Bool = true) -> String {
    let formatters = grouping ? groupedFormatters : ungroupedFormatters
    return formatters[min(max(precision, 0), formatters.count - 1)].string(for: value) ?? ""
}

private let groupedFormatters = decimalFormatters(grouping: true)
private let ungroupedFormatters = decimalFormatters(grouping: false)

private func decimalFormatters(grouping: Bool) -> [NumberFormatter] {
    (0...3).map { precision in
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = precision
        formatter.roundingMode = .halfEven
        formatter.usesGroupingSeparator = grouping
        return formatter
    }
}

extension Double: ValueType, @retroactive CaseIterable {
    func singular() -> Bool {
        return self.round(0) == 1.0
    }

    func formattedString(_ precision: Int = -1) -> String {
        if precision == -1 {
            return self.description
        }

        return decimalString(self, precision: precision)
    }

    func round(_ places:Int = 0) -> Double {
        let divisor = pow(10.0, Double(places))
        return (self * divisor).rounded() / divisor
    }

    public static var allCases: [Double] {
        return []
    }
}

extension Int: ValueType, @retroactive CaseIterable {
    func formattedString(_ max: Int = -1) -> String {
        return self.description
    }

    func singular() -> Bool {
        return self == 1
    }

    public static var allCases: [Int] {
        return []
    }
}

extension String: ValueType, @retroactive CaseIterable {
    func formattedString(_ max: Int = -1) -> String {
        return self
    }

    func singular() -> Bool {
        return true
    }

    public static var allCases: [String] {
        return []
    }
}

extension Bool: ValueType, @retroactive CaseIterable {
    func formattedString(_ max: Int = -1) -> String {
        return self.description
    }

    func singular() -> Bool {
        return true
    }

    public static var allCases: [Bool] {
        return []
    }
}

extension Date: ValueType, @retroactive CaseIterable {
    func formattedString(_ max: Int = -1) -> String {
        return self.description
    }

    func singular() -> Bool {
        return true
    }

    public static var allCases: [Date] {
        return []
    }
}
