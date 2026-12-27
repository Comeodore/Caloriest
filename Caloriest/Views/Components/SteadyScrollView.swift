import SwiftUI
import UIKit

struct ListRoom: Equatable {

    var top: CGFloat = 0
    var bottom: CGFloat = 0
}

struct SteadyScrollView<Content: View>: View {

    let room: ListRoom
    let isInFront: Bool
    let closesAtOnce: Bool
    @ViewBuilder let content: () -> Content

    @State private var given: ListRoom
    @State private var height: CGFloat = 0
    @State private var place = ListPlace()

    init(room: ListRoom, isInFront: Bool, closesAtOnce: Bool, @ViewBuilder content: @escaping () -> Content) {
        self.room = room
        self.isInFront = isInFront
        self.closesAtOnce = closesAtOnce
        self.content = content
        _given = State(initialValue: room)
    }

    var body: some View {
        ScrollView {
            content()
                .frame(minHeight: height, alignment: .top)
                .geometryGroup()
                .padding(.top, given.top)
                .padding(.bottom, given.bottom)
                .background(ListPlaceFinder(place: place))
        }
        .coordinateSpace(.named(ListPlace.space))
        .environment(\.listPlace, place)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        .onChange(of: room) { previous, wanted in
            guard isInFront else {
                give(wanted)
                return
            }
            if closesAtOnce {
                giveStaying(wanted, then: .close)
            } else {
                giveStaying(
                    place.roomToStay(wanted: wanted, given: given),
                    then: wanted.top > previous.top ? .showPickedRow(below: wanted.top) : nil
                )
            }
        }
        .onChange(of: isInFront) { _, _ in
            give(room)
        }
        .task(id: given == room) {
            guard given != room else { return }
            await closeWhenIdle()
        }
    }

    private func closeWhenIdle() async {
        await place.isLeftAlone(for: AppMotion.Duration.heldRoomCloses)
        guard !Task.isCancelled, given != room else { return }
        giveStaying(room, then: .close)
    }

    private func giveStaying(_ room: ListRoom, then move: ListPlace.Move?) {
        guard room != given else { return }
        place.stay(whenRoomGoesFrom: given, to: room, then: move)
        give(room)
    }

    private func give(_ room: ListRoom) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { given = room }
    }
}

final class ListPlace {

    enum Move {
        case showPickedRow(below: CGFloat)
        case close
    }

    private struct Stay {
        let start: ListRoom
        let offset: CGPoint
        var room: ListRoom
        var move: Move?
    }

    static let space = "SteadyScrollView"

    private weak var list: UIScrollView?
    private var sizeObservation: NSKeyValueObservation?
    private var stay: Stay?
    private var pickedRowTop: CGFloat?

    func attach(to found: UIScrollView) {
        guard found !== list else { return }
        list = found
        sizeObservation = found.observe(\.contentSize) { [weak self] list, _ in
            MainActor.assumeIsolated {
                self?.sizeChanged(of: list)
            }
        }
    }

    func stay(whenRoomGoesFrom given: ListRoom, to room: ListRoom, then move: Move?) {
        guard let list else { return }
        var next = stay ?? Stay(start: given, offset: list.contentOffset, room: given)
        next.room = room
        next.move = move
        stay = room == next.start ? nil : next
    }

    func rowPicked(top: CGFloat) {
        pickedRowTop = top
    }

    func roomToStay(wanted: ListRoom, given: ListRoom) -> ListRoom {
        guard let list else { return wanted }
        let shrink = given.top - wanted.top
        let offset = list.contentOffset.y - shrink
        let size = list.contentSize.height - shrink - (given.bottom - wanted.bottom)
        let range = Self.range(of: list, contentHeight: size)
        return ListRoom(
            top: offset < range.lowerBound ? given.top : wanted.top,
            bottom: offset > range.upperBound ? given.bottom : wanted.bottom
        )
    }

    func isLeftAlone(for seconds: Double) async {
        var last = list?.contentOffset
        var still = 0.0
        var wasTouched = false
        while still < (wasTouched ? Self.look : seconds), !Task.isCancelled {
            try? await Task.sleep(for: .seconds(Self.look))
            still += Self.look
            guard let list, list.isTracking || list.contentOffset != last else { continue }
            last = list.contentOffset
            still = 0
            wasTouched = true
        }
    }

    private static let look = 0.1

    private static func range(of list: UIScrollView, contentHeight: CGFloat) -> ClosedRange<CGFloat> {
        let highest = -list.adjustedContentInset.top
        let lowest = contentHeight + list.adjustedContentInset.bottom - list.bounds.height
        return highest ... max(highest, lowest)
    }

    private func sizeChanged(of list: UIScrollView) {
        guard let stay else { return }
        self.stay = nil
        list.contentOffset = CGPoint(x: stay.offset.x, y: stay.offset.y + stay.room.top - stay.start.top)
        Task {
            if let move = stay.move { make(move) }
            pickedRowTop = nil
        }
    }

    private func make(_ move: Move) {
        guard let list else { return }
        let offset = list.contentOffset
        let range = Self.range(of: list, contentHeight: list.contentSize.height)
        let wanted = switch move {
        case let .showPickedRow(edge): offset.y - max(0, edge - (pickedRowTop ?? edge))
        case .close: min(max(offset.y, range.lowerBound), range.upperBound)
        }
        guard wanted != offset.y else { return }
        list.setContentOffset(CGPoint(x: offset.x, y: wanted), animated: true)
    }
}

private struct ListPlaceFinder: UIViewRepresentable {

    let place: ListPlace

    func makeUIView(context _: Context) -> FinderView {
        FinderView(place: place)
    }

    func updateUIView(_: FinderView, context _: Context) {}

    final class FinderView: UIView {

        private let place: ListPlace

        init(place: ListPlace) {
            self.place = place
            super.init(frame: .zero)
            isUserInteractionEnabled = false
        }

        @available(*, unavailable)
        required init?(coder _: NSCoder) {
            nil
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard window != nil,
                  let list = sequence(first: self as UIView, next: \.superview).lazy
                  .compactMap({ $0 as? UIScrollView }).first else { return }
            place.attach(to: list)
        }
    }
}

extension EnvironmentValues {

    @Entry var listPlace: ListPlace?
}

private struct ShownWholeWhenPicked: ViewModifier {

    let picked: Bool

    @Environment(\.listPlace) private var place

    func body(content: Content) -> some View {
        content.background {
            GeometryReader { row in
                Color.clear.onChange(of: picked) { _, isPicked in
                    guard isPicked else { return }
                    place?.rowPicked(top: row.frame(in: .named(ListPlace.space)).minY)
                }
            }
        }
    }
}

extension View {

    func shownWholeWhenPicked(_ picked: Bool) -> some View {
        modifier(ShownWholeWhenPicked(picked: picked))
    }
}
