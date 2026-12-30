import AppKit
import Foundation
import IOKit

struct PeripheralBattery {
    enum Kind: String {
        case keyboard
        case trackpad

        var title: String {
            switch self {
            case .keyboard: return "Клавиатура"
            case .trackpad: return "Трекпад"
            }
        }

        var symbolName: String {
            switch self {
            case .keyboard: return "keyboard"
            case .trackpad: return "rectangle.and.hand.point.up.left"
            }
        }
    }

    let kind: Kind
    let name: String
    let percent: Int
    let transport: String
}

enum HIDBatteryReader {
    static func readDevices() -> [PeripheralBattery] {
        var result: [PeripheralBattery] = []
        var seenKinds = Set<PeripheralBattery.Kind>()

        let serviceClasses = [
            "AppleDeviceManagementHIDEventService",
            "AppleBluetoothHIDKeyboard"
        ]

        for className in serviceClasses {
            guard let matching = IOServiceMatching(className) else { continue }
            var iterator: io_iterator_t = 0
            guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS else {
                continue
            }
            defer { IOObjectRelease(iterator) }

            var service = IOIteratorNext(iterator)
            while service != 0 {
                defer {
                    IOObjectRelease(service)
                    service = IOIteratorNext(iterator)
                }

                guard let pctObj = IORegistryEntryCreateCFProperty(
                    service, "BatteryPercent" as CFString, kCFAllocatorDefault, 0
                )?.takeRetainedValue() as? NSNumber else {
                    continue
                }
                let percent = pctObj.intValue
                guard (0...100).contains(percent) else { continue }

                let product = (IORegistryEntryCreateCFProperty(
                    service, "Product" as CFString, kCFAllocatorDefault, 0
                )?.takeRetainedValue() as? String) ?? ""

                let transport = (IORegistryEntryCreateCFProperty(
                    service, "Transport" as CFString, kCFAllocatorDefault, 0
                )?.takeRetainedValue() as? String) ?? "Bluetooth"

                let primaryUsage = (IORegistryEntryCreateCFProperty(
                    service, "PrimaryUsage" as CFString, kCFAllocatorDefault, 0
                )?.takeRetainedValue() as? NSNumber)?.intValue ?? 0

                let lower = product.lowercased()
                let kind: PeripheralBattery.Kind
                if lower.contains("trackpad") || primaryUsage == 13 {
                    kind = .trackpad
                } else if lower.contains("keyboard") || className == "AppleBluetoothHIDKeyboard" || primaryUsage == 6 || lower.isEmpty {
                    kind = .keyboard
                } else {
                    continue
                }

                if !seenKinds.contains(kind) {
                    seenKinds.insert(kind)
                    let displayName = product.isEmpty ? kind.title : product
                    result.append(PeripheralBattery(
                        kind: kind,
                        name: displayName,
                        percent: percent,
                        transport: transport
                    ))
                }
            }
        }

        return result.sorted { $0.kind.rawValue < $1.kind.rawValue }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var timer: Timer?
    private var devices: [PeripheralBattery] = []

    private let launchAgentURL: URL = {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/local.keyboard-battery.plist")
    }()

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        refresh()

        timer = Timer.scheduledTimer(withTimeInterval: 60.0, repeats: true) { [weak self] _ in
            self?.refresh()
        }
        if let timer {
            RunLoop.main.add(timer, forMode: .common)
        }

        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(handleWake),
            name: NSWorkspace.didWakeNotification,
            object: nil
        )
    }

    @objc private func handleWake() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { [weak self] in
            self?.refresh()
        }
    }

    @objc private func refresh() {
        devices = HIDBatteryReader.readDevices()
        updateStatusButton()
        updateMenu()
    }

    private func updateStatusButton() {
        guard let button = statusItem.button else { return }

        if devices.isEmpty {
            button.image = NSImage(systemSymbolName: "keyboard", accessibilityDescription: "Keyboard Battery")
            button.image?.isTemplate = true
            button.title = " —"
            button.toolTip = "Устройства не подключены"
            return
        }

        let attr = NSMutableAttributedString()
        let font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)

        for (index, dev) in devices.enumerated() {
            if index > 0 {
                attr.append(NSAttributedString(string: "  ", attributes: [.font: font]))
            }
            if let img = NSImage(systemSymbolName: dev.kind.symbolName, accessibilityDescription: dev.kind.title) {
                let cfg = NSImage.SymbolConfiguration(pointSize: 12, weight: .regular)
                let configured = img.withSymbolConfiguration(cfg) ?? img
                configured.isTemplate = true
                let attachment = NSTextAttachment()
                attachment.image = configured
                attachment.bounds = CGRect(x: 0, y: -2, width: configured.size.width, height: configured.size.height)
                attr.append(NSAttributedString(attachment: attachment))
                attr.append(NSAttributedString(string: " ", attributes: [.font: font]))
            }
            let color: NSColor = dev.percent <= 15 ? .systemRed : (dev.percent <= 25 ? .systemOrange : .labelColor)
            attr.append(NSAttributedString(
                string: "\(dev.percent)%",
                attributes: [.font: font, .foregroundColor: color]
            ))
        }

        button.image = nil
        button.attributedTitle = attr
        button.toolTip = devices.map { "\($0.name): \($0.percent)%" }.joined(separator: " · ")
    }

    private func updateMenu() {
        let menu = NSMenu()
        let header = NSMenuItem(title: "Заряд клавиатуры и трекпада", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        menu.addItem(.separator())

        if devices.isEmpty {
            let empty = NSMenuItem(title: "Устройства не подключены", action: nil, keyEquivalent: "")
            empty.isEnabled = false
            menu.addItem(empty)
        } else {
            for dev in devices {
                let title = "\(dev.name): \(dev.percent)%  (\(dev.transport))"
                let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
                item.isEnabled = false
                if let img = NSImage(systemSymbolName: dev.kind.symbolName, accessibilityDescription: dev.kind.title) {
                    img.isTemplate = true
                    item.image = img
                }
                menu.addItem(item)
            }
        }

        menu.addItem(.separator())

        let refreshItem = NSMenuItem(title: "Обновить", action: #selector(refresh), keyEquivalent: "r")
        refreshItem.target = self
        menu.addItem(refreshItem)

        let launchItem = NSMenuItem(title: "Запускать при входе", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
        launchItem.target = self
        launchItem.state = FileManager.default.fileExists(atPath: launchAgentURL.path) ? .on : .off
        menu.addItem(launchItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Выход", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    @objc private func toggleLaunchAtLogin() {
        let exists = FileManager.default.fileExists(atPath: launchAgentURL.path)
        if exists {
            try? FileManager.default.removeItem(at: launchAgentURL)
        } else {
            let execPath = Bundle.main.executablePath ?? "/Applications/Keyboard Battery.app/Contents/MacOS/KeyboardBattery"
            let plist: [String: Any] = [
                "Label": "local.keyboard-battery",
                "ProgramArguments": [execPath],
                "RunAtLoad": true,
                "ProcessType": "Interactive"
            ]
            do {
                try FileManager.default.createDirectory(
                    at: launchAgentURL.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
                try data.write(to: launchAgentURL)
            } catch {
                let alert = NSAlert()
                alert.messageText = "Не удалось изменить автозапуск"
                alert.informativeText = error.localizedDescription
                alert.runModal()
            }
        }
        updateMenu()
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = AppDelegate()
app.delegate = delegate
app.run()
