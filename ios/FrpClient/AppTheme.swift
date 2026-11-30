import SwiftUI
import UIKit

/// The connection utility shares the R-L visual family while retaining its own mark.
enum AppTheme {
    static let accent = Color(UIColor { $0.userInterfaceStyle == .dark
        ? UIColor(white: 0.90, alpha: 1)
        : UIColor(red: 0.00, green: 0.43, blue: 0.40, alpha: 1) })
    static let onAccent = Color(UIColor { $0.userInterfaceStyle == .dark ? .black : .white })
    static let background = Color(UIColor { $0.userInterfaceStyle == .dark
        ? .black : UIColor(red: 0.955, green: 0.970, blue: 0.980, alpha: 1) })
    static let surface = Color(UIColor { $0.userInterfaceStyle == .dark
        ? UIColor(white: 0.11, alpha: 1) : .white })
    static let inset = Color(UIColor { $0.userInterfaceStyle == .dark
        ? UIColor(white: 0.16, alpha: 1) : UIColor(white: 0.96, alpha: 1) })

    static func scheme(_ appearance: String) -> ColorScheme? {
        appearance == "dark" ? .dark : appearance == "light" ? .light : nil
    }
}

struct BrandMark: View {
    var size: CGFloat = 48
    var body: some View {
        Image("BrandIcon").resizable().interpolation(.high)
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.23, style: .continuous))
            .accessibilityHidden(true)
    }
}

extension View {
    func cardStyle() -> some View {
        padding(18).background(AppTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
    @ViewBuilder func dismissKeyboardWhenScrolling() -> some View {
        if #available(iOS 16.0, *) { self.scrollDismissesKeyboard(.interactively) }
        else { self }
    }
    @ViewBuilder func clearEditorBackground() -> some View {
        if #available(iOS 16.0, *) { self.scrollContentBackground(.hidden) }
        else { self }
    }
}
