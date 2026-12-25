import SwiftUI

struct EditProductMenuItem: View {

    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            Label("Edit product", systemImage: "pencil")
        }
    }
}

struct DeleteProductMenuItem: View {

    let onTap: () -> Void

    var body: some View {
        Button(role: .destructive, action: onTap) {
            Label("Delete from products", systemImage: "trash")
        }
    }
}

extension View {

    func editsProduct(_ product: Binding<Presented<Food>?>, uid: String, onSaved: @escaping (SavedProduct) -> Void) -> some View {
        sheet(item: product) { edited in
            if let foodId = edited.value.id {
                ProductFormView(
                    editing: edited.value,
                    foodId: foodId,
                    uid: uid,
                    onSaved: onSaved,
                    onClose: { product.wrappedValue = nil }
                )
                .presentationDetents([.large])
                .id(edited.id)
            }
        }
    }
}
