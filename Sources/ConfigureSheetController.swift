import AppKit
import UniformTypeIdentifiers

/// The "Options…" sheet, built in code.
///
/// A nib would have to be located inside the loaded bundle at runtime, which is a
/// common source of breakage for screen savers; assembling the controls directly
/// avoids that failure mode entirely.
@MainActor
final class ConfigureSheetController: NSObject {
    /// A control bound to one field of `NecoSaverSettings`. Every value travels as
    /// a `Double`: `NSControl.doubleValue` is the state of a checkbox as much as it
    /// is the position of a slider, so one binding covers both.
    private struct Row {
        let control: NSControl
        let valueLabel: NSTextField?
        let describe: (Double) -> String
        let read: (NecoSaverSettings) -> Double
        let write: (inout NecoSaverSettings, Double) -> Void
    }

    let window: NSWindow

    private var settings = NecoSaverSettings.load()
    private let onDismiss: (_ saved: Bool) -> Void
    private var rows: [Row] = []
    private let backdropPopUp = NSPopUpButton()
    private let backdropLabel = NSTextField(labelWithString: "")

    init(onDismiss: @escaping (_ saved: Bool) -> Void) {
        self.onDismiss = onDismiss
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 280),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        super.init()
        window.title = "NecoSaver"
        buildInterface()
        refresh()
    }

    // MARK: - Interface

    private func buildInterface() {
        let root = NSStackView(views: [makeGrid(), makeButtons()])
        root.orientation = .vertical
        root.alignment = .width
        root.spacing = 20
        root.edgeInsets = NSEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)
        root.translatesAutoresizingMaskIntoConstraints = false

        let content = NSView()
        content.addSubview(root)
        NSLayoutConstraint.activate([
            root.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            root.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            root.topAnchor.constraint(equalTo: content.topAnchor),
            root.bottomAnchor.constraint(equalTo: content.bottomAnchor),
        ])

        window.contentView = content
        content.layoutSubtreeIfNeeded()
        window.setContentSize(content.fittingSize)
    }

    private func makeGrid() -> NSGridView {
        let grid = NSGridView(views: makeRows())
        grid.translatesAutoresizingMaskIntoConstraints = false
        grid.column(at: 0).xPlacement = .trailing
        grid.rowSpacing = 10
        grid.columnSpacing = 10
        return grid
    }

    private func makeRows() -> [[NSView]] {
        let integer: (Double) -> String = { String(Int($0.rounded())) }
        let multiplier: (Double) -> String = { String(format: "%.2f×", $0) }
        let points: (Double) -> String = { String(format: "%.0f pt", $0 * Double(Sprites.width)) }
        let percent: (Double) -> String = { String(format: "%.0f%%", $0 * 100) }
        let settings = NecoSaverSettings.self

        return [
            makeRow(title: "Cats:", control: makeStepper(range: settings.catCountRange),
                    describe: integer, read: { Double($0.catCount) },
                    write: { $0.catCount = Int($1.rounded()) }),
            makeRow(title: "Size:", control: makeSlider(range: settings.sizeRange),
                    describe: points, read: { $0.size },
                    write: { $0.size = $1 }),
            makeRow(title: "Speed:", control: makeSlider(range: settings.speedRange),
                    describe: multiplier, read: { $0.speed },
                    write: { $0.speed = $1 }),
            makeBackdropRow(),
            // Named for what it controls rather than "Background", which would sit
            // one row under "Backdrop" and mean something else.
            makeRow(title: "Grey level:", control: makeSlider(range: settings.backgroundRange),
                    describe: percent, read: { $0.background },
                    write: { $0.background = $1 }),
            makeCheckboxRow(title: "Paw prints", read: { $0.pawsEnabled },
                            write: { $0.pawsEnabled = $1 }),
            makeCheckboxRow(title: "Scratch marks", read: { $0.scratchEnabled },
                            write: { $0.scratchEnabled = $1 }),
        ]
    }

    /// The backdrop chooser. Outside the `Row` machinery, which speaks in doubles:
    /// this one carries a menu selection and, alongside it, the name of the file
    /// the user picked.
    private func makeBackdropRow() -> [NSView] {
        backdropPopUp.addItems(withTitles: NecoSaverSettings.Backdrop.allCases.map(\.title))
        backdropPopUp.target = self
        backdropPopUp.action = #selector(backdropChanged)
        backdropPopUp.translatesAutoresizingMaskIntoConstraints = false
        backdropPopUp.widthAnchor.constraint(equalToConstant: 220).isActive = true

        backdropLabel.lineBreakMode = .byTruncatingMiddle
        backdropLabel.textColor = .secondaryLabelColor
        backdropLabel.font = .systemFont(ofSize: NSFont.smallSystemFontSize)

        return [NSTextField(labelWithString: "Backdrop:"), backdropPopUp, backdropLabel]
    }

    private func makeButtons() -> NSStackView {
        let restore = NSButton(title: "Restore Defaults", target: self,
                               action: #selector(restoreDefaults))
        let cancel = NSButton(title: "Cancel", target: self, action: #selector(cancel))
        cancel.keyEquivalent = "\u{1b}"
        let ok = NSButton(title: "OK", target: self, action: #selector(confirm))
        ok.keyEquivalent = "\r"

        let buttons = NSStackView()
        buttons.orientation = .horizontal
        buttons.spacing = 12
        buttons.setViews([restore], in: .leading)
        buttons.setViews([cancel, ok], in: .trailing)
        return buttons
    }

    private func makeRow(
        title: String,
        control: NSControl,
        describe: @escaping (Double) -> String,
        read: @escaping (NecoSaverSettings) -> Double,
        write: @escaping (inout NecoSaverSettings, Double) -> Void
    ) -> [NSView] {
        let valueLabel = NSTextField(labelWithString: "")
        valueLabel.alignment = .right
        // Monospaced digits and a fixed width keep the grid from twitching as the
        // numbers change under the slider.
        valueLabel.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        valueLabel.translatesAutoresizingMaskIntoConstraints = false
        valueLabel.widthAnchor.constraint(equalToConstant: 56).isActive = true

        addRow(control, valueLabel: valueLabel, describe: describe, read: read, write: write)
        return [NSTextField(labelWithString: title), control, valueLabel]
    }

    /// A checkbox carries its own label, so it takes the control column and leaves
    /// the title and value columns empty.
    private func makeCheckboxRow(
        title: String,
        read: @escaping (NecoSaverSettings) -> Bool,
        write: @escaping (inout NecoSaverSettings, Bool) -> Void
    ) -> [NSView] {
        let checkbox = NSButton(checkboxWithTitle: title, target: nil, action: nil)
        addRow(checkbox, valueLabel: nil, describe: { _ in "" },
               read: { read($0) ? 1 : 0 }, write: { write(&$0, $1 != 0) })
        return [NSGridCell.emptyContentView, checkbox, NSGridCell.emptyContentView]
    }

    private func addRow(
        _ control: NSControl,
        valueLabel: NSTextField?,
        describe: @escaping (Double) -> String,
        read: @escaping (NecoSaverSettings) -> Double,
        write: @escaping (inout NecoSaverSettings, Double) -> Void
    ) {
        control.target = self
        control.action = #selector(controlChanged(_:))
        rows.append(Row(control: control, valueLabel: valueLabel,
                        describe: describe, read: read, write: write))
    }

    private func makeStepper(range: ClosedRange<Int>) -> NSStepper {
        let stepper = NSStepper()
        stepper.minValue = Double(range.lowerBound)
        stepper.maxValue = Double(range.upperBound)
        stepper.increment = 1
        stepper.valueWraps = false
        stepper.autorepeat = true
        return stepper
    }

    private func makeSlider(range: ClosedRange<Double>) -> NSSlider {
        let slider = NSSlider()
        slider.minValue = range.lowerBound
        slider.maxValue = range.upperBound
        slider.isContinuous = true
        slider.translatesAutoresizingMaskIntoConstraints = false
        slider.widthAnchor.constraint(equalToConstant: 220).isActive = true
        return slider
    }

    /// Pushes `settings` back out to every control, so one refresh path serves both
    /// the initial load and "Restore Defaults".
    private func refresh() {
        for row in rows {
            let value = row.read(settings)
            row.control.doubleValue = value
            row.valueLabel?.stringValue = row.describe(value)
        }
        backdropPopUp.selectItem(at: settings.backdrop.rawValue)
        backdropLabel.stringValue = pictureName ?? ""
    }

    /// The name of the chosen picture, for the label beside the menu. Nil when
    /// there is none to show — a different backdrop, or a file that has since gone.
    private var pictureName: String? {
        guard settings.backdrop == .customPicture,
              let bookmark = settings.customPicture,
              let url = Wallpaper.url(from: bookmark) else { return nil }
        return url.lastPathComponent
    }

    // MARK: - Actions

    @objc private func controlChanged(_ sender: NSControl) {
        guard let row = rows.first(where: { $0.control === sender }) else { return }
        row.write(&settings, sender.doubleValue)
        refresh()
    }

    /// Choosing "Custom picture…" opens the panel every time, so the same item can
    /// be used to swap one picture for another.
    @objc private func backdropChanged() {
        let previous = settings.backdrop
        settings.backdrop = NecoSaverSettings.Backdrop(rawValue: backdropPopUp.indexOfSelectedItem) ?? previous

        if settings.backdrop == .customPicture {
            choosePicture(revertingTo: previous)
        } else {
            refresh()
        }
    }

    private func choosePicture(revertingTo previous: NecoSaverSettings.Backdrop) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.prompt = "Choose"
        panel.message = "Pick a picture for the cats to walk on."

        panel.beginSheetModal(for: window) { [weak self] response in
            guard let self else { return }
            if response == .OK, let url = panel.url, let bookmark = Wallpaper.bookmark(for: url) {
                settings.customPicture = bookmark
            } else if settings.customPicture == nil {
                // Cancelled with nothing chosen before: there is no custom picture
                // to fall back on, so put the menu back where it was.
                settings.backdrop = previous
            }
            refresh()
        }
    }

    @objc private func restoreDefaults() {
        settings = .standard
        refresh()
    }

    @objc private func confirm() {
        settings.save()
        dismiss(saved: true)
    }

    @objc private func cancel() {
        dismiss(saved: false)
    }

    private func dismiss(saved: Bool) {
        if let parent = window.sheetParent {
            parent.endSheet(window, returnCode: saved ? .OK : .cancel)
        } else {
            // Reachable from the preview app, which shows the sheet standalone.
            if NSApp.modalWindow === window {
                NSApp.stopModal()
            }
            window.orderOut(nil)
        }
        onDismiss(saved)
    }
}
