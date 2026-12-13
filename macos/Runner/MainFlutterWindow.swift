import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    // EColors.background (0xFF1A1B2E). The window and Flutter view show this
    // until the first frame, so launch never flashes white.
    let launchBackground = NSColor(srgbRed: 26 / 255, green: 27 / 255, blue: 46 / 255, alpha: 1)
    self.appearance = NSAppearance(named: .darkAqua)
    self.backgroundColor = launchBackground
    flutterViewController.backgroundColor = launchBackground

    RegisterGeneratedPlugins(registry: flutterViewController)

    self.minSize = NSSize(width: 900, height: 560)

    super.awakeFromNib()
  }
}
