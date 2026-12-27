import CaloriestStore
import Foundation

let arguments = CommandLine.arguments
let store = try Store(directory: URL(fileURLWithPath: arguments[1]))
let day = CalendarDay(year: 2026, month: 12, day: 23)
var client: SyncClient?
if arguments.count > 3, let server = URL(string: arguments[2]) {
    client = SyncClient(store: store, transport: HTTPTransport(server: server), token: arguments[3])
}

while true {
    let lines = (0..<20).map { _ in
        CartLine(
            item: .newProduct(NewProduct(name: UUID().uuidString, per100: Nutrition(kcal: 100, macros: nil))),
            grams: 100,
            nutrition: Nutrition(kcal: 100, macros: nil)
        )
    }
    try await store.commitCart(lines, to: .lunch, on: day)
    print("saved")
    fflush(stdout)
    if let client, Bool.random() {
        try await client.sendChanges()
    }
}
