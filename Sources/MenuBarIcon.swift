import AppKit

/// Menu bar version of the app icon: the board's open corner behind the four
/// capture brackets. One colour, so macOS tints it for light and dark menu bars.
enum MenuBarIcon {
    private static let svg = """
    <svg xmlns="http://www.w3.org/2000/svg" width="18" height="18" viewBox="0 0 18 18">
    <path fill-rule="evenodd" d="M3.5 1H12Q14.5 1 14.5 3.5V4H12Q12 3.25 11.25 3.25H4Q3.25 3.25 3.25 4V11.25Q3.25 12 4 12V14.5H3.5Q1 14.5 1 12V3.5Q1 1 3.5 1Z \
    M7.5 5.5H10V7.75H7.75V10H5.5V7.5Q5.5 5.5 7.5 5.5Z M12.5 5.5H15Q17 5.5 17 7.5V10H14.75V7.75H12.5Z \
    M5.5 12.5H7.75V14.75H10V17H7.5Q5.5 17 5.5 15Z M14.75 12.5H17V15Q17 17 15 17H12.5V14.75H14.75Z"/>
    </svg>
    """

    static func make() -> NSImage {
        let img = NSImage(data: Data(svg.utf8))!
        img.isTemplate = true
        img.accessibilityDescription = AppInfo.name
        return img
    }
}
