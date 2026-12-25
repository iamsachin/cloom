import SwiftUI

/// Drawing tools and colours, shown under the recording bar while drawing is on.
struct AnnotationToolRow: View {
    let coordinator: RecordingCoordinator
    @State private var selectedTool: AnnotationTool
    @State private var selectedColor: StrokeColor
    @State private var showColorPicker = false
    @State private var customColor: Color = .white

    init(coordinator: RecordingCoordinator) {
        self.coordinator = coordinator
        _selectedTool = State(initialValue: coordinator.annotationCanvas?.currentTool ?? .pen)
        _selectedColor = State(initialValue: coordinator.annotationCanvas?.currentColor ?? .red)
    }

    private var isCustomColor: Bool {
        !StrokeColor.palette.contains(selectedColor)
    }

    private func edit(_ change: (AnnotationStore) -> Void) {
        guard let store = coordinator.annotationStore else { return }
        change(store)
        coordinator.annotationCanvas?.canvasView?.needsDisplay = true
    }

    var body: some View {
        HStack(spacing: 6) {
            annotationToolButton(.pen, icon: "pencil", label: "Pen")
            annotationToolButton(.highlighter, icon: "highlighter", label: "Highlighter")
            annotationToolButton(.text, icon: "textformat", label: "Text")
            annotationToolButton(.arrow, icon: "arrow.up.right", label: "Arrow")
            annotationToolButton(.line, icon: "line.diagonal", label: "Line")
            annotationToolButton(.rectangle, icon: "rectangle", label: "Rectangle")
            annotationToolButton(.ellipse, icon: "circle", label: "Ellipse")
            annotationToolButton(.eraser, icon: "eraser", label: "Eraser")

            Divider().frame(height: 20)

            ForEach(Array(StrokeColor.palette.enumerated()), id: \.offset) { _, color in
                annotationColorSwatch(color)
            }

            Button {
                showColorPicker.toggle()
            } label: {
                ZStack {
                    if isCustomColor {
                        Circle()
                            .fill(Color(cgColor: selectedColor.cgColor))
                            .frame(width: 14, height: 14)
                        Circle()
                            .stroke(.white, lineWidth: 2)
                            .frame(width: 18, height: 18)
                    } else {
                        Circle()
                            .fill(
                                AngularGradient(
                                    colors: [.red, .yellow, .green, .cyan, .blue, .purple, .red],
                                    center: .center
                                )
                            )
                            .frame(width: 14, height: 14)
                    }
                }
            }
            .buttonStyle(.plain)
            .help("Custom color")
            .accessibilityLabel("Custom color picker")
            .popover(isPresented: $showColorPicker) {
                annotationColorPickerPopover
            }

            Divider().frame(height: 20)

            Button { edit { $0.undo() } } label: {
                Image(systemName: "arrow.uturn.backward")
                    .foregroundStyle(.white)
                    .frame(width: 20, height: 20)
            }
            .buttonStyle(.plain)
            .help("Undo")
            .accessibilityLabel("Undo annotation")

            Button { edit { $0.clearAll() } } label: {
                Text("Clear")
                    .foregroundStyle(.white)
                    .frame(height: 20)
            }
            .buttonStyle(.plain)
            .help("Clear all drawings")
            .accessibilityLabel("Clear all annotations")
        }
    }

    private var annotationColorPickerPopover: some View {
        VStack(spacing: 12) {
            ColorPicker("Color", selection: $customColor, supportsOpacity: false)
                .labelsHidden()
                .onChange(of: customColor) {
                    let nsColor = NSColor(customColor)
                    let strokeColor = StrokeColor(nsColor: nsColor)
                    selectedColor = strokeColor
                    coordinator.annotationCanvas?.currentColor = strokeColor
                }

            HStack {
                Text("#")
                    .foregroundStyle(.secondary)
                    .font(.system(.body, design: .monospaced))
                TextField("Hex", text: .init(
                    get: { selectedColor.hexString.dropFirst().description },
                    set: { newValue in
                        if let color = StrokeColor(hex: newValue) {
                            selectedColor = color
                            customColor = Color(cgColor: color.cgColor)
                            coordinator.annotationCanvas?.currentColor = color
                        }
                    }
                ))
                .font(.system(.body, design: .monospaced))
                .frame(width: 70)
                .textFieldStyle(.roundedBorder)
            }
        }
        .padding(12)
        .frame(width: 200)
    }

    private func annotationToolButton(_ tool: AnnotationTool, icon: String, label: String) -> some View {
        Button {
            selectedTool = tool
            coordinator.annotationCanvas?.currentTool = tool
        } label: {
            Image(systemName: icon)
                .font(.system(size: 13))
                .foregroundStyle(.white)
                .frame(width: 24, height: 24)
                .background(selectedTool == tool ? Color.accentColor : .clear, in: .rect(cornerRadius: 6))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(label)
        .accessibilityLabel("\(label) tool")
    }

    private func annotationColorSwatch(_ color: StrokeColor) -> some View {
        Button {
            selectedColor = color
            coordinator.annotationCanvas?.currentColor = color
        } label: {
            Circle()
                .fill(Color(cgColor: color.cgColor))
                .frame(width: 14, height: 14)
                .overlay {
                    if selectedColor == color {
                        Circle()
                            .stroke(.white, lineWidth: 2)
                            .frame(width: 18, height: 18)
                    }
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(color.displayName) color")
    }
}
