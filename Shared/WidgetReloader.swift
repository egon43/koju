import WidgetKit

enum WidgetReloader {
    /// Widgets show the destination and next trip, so refresh them when either changes.
    static func reload() {
        WidgetCenter.shared.reloadAllTimelines()
    }
}
