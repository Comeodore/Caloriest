import SwiftUI

struct CollapsibleSection<Content: View, Accessory: View>: View {

    let title: LocalizedStringKey
    @Binding var isOpen: Bool
    var isCollapsible: Bool = true
    @ViewBuilder let content: Content
    @ViewBuilder let accessory: Accessory

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                Button(action: toggle) {
                    DisclosureTitle(title: Text(title), isOpen: isOpen, isCollapsible: isCollapsible)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.dimPress)
                .disabled(!isCollapsible)
                accessory
            }
            .padding(.leading, 4)
            VStack(alignment: .leading, spacing: 0) { content }
                .sectionCollapse(collapsed: isCollapsible && !isOpen)
        }
        .padding(.top, 12)
    }

    private func toggle() {
        withAnimation(AppMotion.ease(duration: AppMotion.Duration.rowCollapse)) {
            isOpen.toggle()
        }
    }
}

extension CollapsibleSection where Accessory == EmptyView {

    init(title: LocalizedStringKey, isOpen: Binding<Bool>, @ViewBuilder content: () -> Content) {
        self.init(title: title, isOpen: isOpen, content: content) { EmptyView() }
    }
}
