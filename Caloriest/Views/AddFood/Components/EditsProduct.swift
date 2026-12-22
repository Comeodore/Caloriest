import SwiftUI

struct EditProductMenuItem: View {

    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            Label("Edit product", systemImage: "pencil")
        }
    }
}

extension View {

    func editsProduct(_ product: Binding<Food?>, uid: String, onSaved: @escaping (SavedProduct) -> Void) -> some View {
        sheet(item: product) { food in
            if let foodId = food.id {
                ProductFormView(
                    editing: food,
                    foodId: foodId,
                    uid: uid,
                    onSaved: onSaved,
                    onClose: { product.wrappedValue = nil }
                )
                .presentationDetents([.large])
            }
        }
    }
}
