import SceneKit

/// A row of toggle buttons where exactly one is selected.
public final class SegmentedControlNode: SCNNode {
    public private(set) var buttons: [ButtonNode] = []
    public var onChange: ((Int) -> Void)?

    public var selectedIndex: Int {
        didSet { updateSelection() }
    }

    public init(titles: [String], selectedIndex: Int = 0,
                segmentSize: CGSize = CGSize(width: 3.3, height: 1.15), spacing: CGFloat = 0.35) {
        self.selectedIndex = selectedIndex
        super.init()
        let total = CGFloat(titles.count) * segmentSize.width + CGFloat(titles.count - 1) * spacing
        for (index, title) in titles.enumerated() {
            let button = ButtonNode(title: title, size: segmentSize, style: .toggle) { [weak self] in
                guard let self, self.selectedIndex != index else { return }
                self.selectedIndex = index
                self.onChange?(index)
            }
            button.position.x = -total / 2 + segmentSize.width / 2 + CGFloat(index) * (segmentSize.width + spacing)
            addChildNode(button)
            buttons.append(button)
        }
        updateSelection()
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError() }

    private func updateSelection() {
        for (index, button) in buttons.enumerated() {
            button.isSelected = index == selectedIndex
        }
    }
}
