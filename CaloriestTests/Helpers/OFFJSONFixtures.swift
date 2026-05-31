import Foundation

enum OFFJSONFixtures {

    static func productResponse(
        barcode: String,
        name: String,
        kcal: Double,
        p: Double,
        f: Double,
        c: Double
    ) -> Data {
        Data("""
        {
            "code": "\(barcode)",
            "status": 1,
            "status_verbose": "product found",
            "product": {
                "code": "\(barcode)",
                "product_name": "\(name)",
                "product_name_en": "\(name)",
                "brands": "Stub Brand",
                "nutriments": {
                    "energy-kcal_100g": \(kcal),
                    "proteins_100g": \(p),
                    "fat_100g": \(f),
                    "carbohydrates_100g": \(c)
                }
            }
        }
        """.utf8)
    }

    static func productResponseNoKcal(barcode: String, name: String) -> Data {
        Data("""
        {
            "code": "\(barcode)",
            "status": 1,
            "status_verbose": "product found",
            "product": {
                "code": "\(barcode)",
                "product_name": "\(name)",
                "nutriments": {
                    "proteins_100g": 5
                }
            }
        }
        """.utf8)
    }

    static func notFound(barcode: String) -> Data {
        Data("""
        {
            "code": "\(barcode)",
            "status": 0,
            "status_verbose": "product not found",
            "product": null
        }
        """.utf8)
    }

    static func emptySearchResponse() -> Data {
        Data("""
        {"count":0,"page":1,"page_size":20,"page_count":0,"products":[],"skip":0}
        """.utf8)
    }

    struct SearchProduct {
        let barcode: String
        let name: String
        let kcal: Double
        let p: Double
        let f: Double
        let c: Double
    }

    static func searchResponse(products: [SearchProduct]) -> Data {
        let encodedProducts = products.map { product in
            """
            {
                "code": "\(product.barcode)",
                "product_name": "\(product.name)",
                "product_name_en": "\(product.name)",
                "brands": "Stub Brand",
                "nutriments": {
                    "energy-kcal_100g": \(product.kcal),
                    "proteins_100g": \(product.p),
                    "fat_100g": \(product.f),
                    "carbohydrates_100g": \(product.c)
                }
            }
            """
        }.joined(separator: ",")
        return Data("""
        {
            "count": \(products.count),
            "page": 1,
            "page_size": 20,
            "page_count": \(products.isEmpty ? 0 : 1),
            "products": [\(encodedProducts)],
            "skip": 0
        }
        """.utf8)
    }
}
