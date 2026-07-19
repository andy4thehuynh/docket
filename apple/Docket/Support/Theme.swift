import SwiftUI

/// The palette, one job per color (light/dark variants live in the Asset
/// Catalog, not here):
/// - `accent`   (soft yellow): selection, active view, primary actions
/// - `structure`(blue):        subtle structure, sync-online dot
/// - `urgent`   (red):         overdue badges and error states
/// - `dimText`  (gray):        subtext and secondary labels
enum Theme {
    static let accent = Color("AccentColor")
    static let structure = Color("AccentBlue")
    static let urgent = Color("OverdueRed")
    static let dimText = Color("TextDim")
}
