#!/usr/bin/env python3
"""Stand-in for caloriest-api for the app's demo mode, with sample data.

    python3 scripts/demo-server.py [port]

Search words, last digits of barcodes and tokens of shared recipes with a special answer: search, ai, barcode, shared.
"""
import json
import sys
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, unquote, urlparse

PRODUCTS = [
    ("zakaz:cottage5", "Сир кисломолочний 5% Яготинський для дітей", "Яготинський", 121, 17, 5, 2, False, 350, "04820000000017"),
    ("zakaz:gouda", "Сир твердий Гауда 45%", "Комо", 356, 25, 28, 0, False, 185, "04820000000024"),
    ("silpo:milk26", "Молоко 2,6% ультрапастеризоване безлактозне", "Яготинське", 53, 3, 2.6, 4.7, True, 900, "04820000000031"),
    ("zakaz:bread", "Батон нарізний", "Київхліб", 262, 8, 3, 51, False, 500, "04820000000048"),
    ("zakaz:yog", "Йогурт полуниця-банан 1,5%", "Галичина", 71, 2.8, 1.5, 11.6, False, 280, None),
    ("varus:buckwheat", "Гречка ядриця", "Жменька", 343, 13, 3.4, 71, False, 1000, "04820000000055"),
]


def hit(p):
    slug, name, brand, kcal, protein, fat, carbs, liquid, pack, barcode = p
    return {"slug": slug, "barcode": barcode, "name": name, "brand": brand, "kcal100": kcal, "protein100": protein, "fat100": fat,
            "carbs100": carbs, "isLiquid": liquid, "source": slug.split(":")[0], "imageURL": None, "packageG": pack,
            "defaultServingG": None}


def product(p, **extra):
    slug, name, brand, kcal, protein, fat, carbs, liquid, pack, barcode = p
    data = {"found": True, "source": slug.split(":")[0], "barcode": barcode, "slug": slug, "name": name,
            "brand": brand, "isLiquid": liquid, "packageG": pack, "defaultServingG": None,
            "servingName": None, "imageURL": None,
            "per100g": {"kcal": kcal, "protein": protein, "fat": fat, "carbs": carbs}}
    return data | extra


def shared_recipe(state="new", kcal=77.0):
    made = {"createdAt": "2026-12-26T10:00:00.000Z"}
    foods = [{"id": f"00000000-0000-4000-8000-00000000000{n}", "inLibrary": False, "name": name, "brand": None, "source": "zakaz", "catalogSlug": None,
              "hasImage": False, "barcode": None, "isLiquid": False, "kcalPer100": numbers[0], "proteinPer100": numbers[1],
              "fatPer100": numbers[2], "carbsPer100": numbers[3], "servingG": None, "packageG": None, "lastUsedInRecipeAt": None, **made}
             for n, name, numbers in ((1, "Картопля", (kcal, 2, 0.1, 17)), (2, "Олія", (884, 0, 100, 0)))]
    recipe = {"id": "00000000-0000-4000-8000-000000000003", "inLibrary": True, "name": "Деруни від сусідки", "photoId": None,
              "description": "Натерти, відтиснути, смажити до золотого.", "isLiquid": False, "cookedWeightG": 700, "isReceived": True,
              "authorName": "Anna", **made, "ingredients": [
                  {"id": f"00000000-0000-4000-8000-00000000001{n}", "foodId": food["id"], "grams": grams} for n, (food, grams) in enumerate(zip(foods, (800, 40)))]}
    return {"recipes": [{"state": state, "recipe": recipe, "foods": foods}]}


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    uploads = 0

    def reply(self, status, body, headers=None):
        data = json.dumps(body, ensure_ascii=False).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        for key, value in (headers or {}).items():
            self.send_header(key, value)
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, fmt, *args):
        print(self.command, unquote(self.path), "contract", self.headers.get("X-Caloriest-Contract", "1"), args[1], flush=True)

    def do_GET(self):
        url = urlparse(self.path)
        query = {k: v[0] for k, v in parse_qs(url.query).items()}
        path = unquote(url.path)
        if path == "/healthz":
            return self.reply(200, {"ok": True})
        if path == "/v1/search":
            return self.search(query.get("q", "").strip().lower())
        if path == "/v1/product":
            time.sleep(0.4)
            found = next((p for p in PRODUCTS if p[0] == query.get("slug")), None)
            return self.reply(200, product(found)) if found else self.reply(404, {"found": False, "per100g": {}})
        if path.startswith("/v1/barcode/"):
            return self.barcode(path.rsplit("/", 1)[1])
        if path == "/v1/ai":
            return self.ai(query.get("q", ""))
        if path.startswith("/v1/recipe-invite/"):
            return self.shared(path.rsplit("/", 1)[1])
        return self.reply(404, {"found": False})

    def search(self, q):
        time.sleep(20 if q == "slow" else 1.2)
        if q == "fail":
            return self.reply(503, {"error": "sources_unavailable"})
        if q == "limit":
            return self.reply(429, {"error": "rate_limited"}, {"Retry-After": "30"})
        if q == "auth":
            return self.reply(401, {"error": "unauthorized"})
        if q == "silent":
            return self.reply(200, {"items": [], "partial": True})
        items = [] if q in ("none", "xyz") else [hit(p) for p in PRODUCTS]
        body = {"items": items}
        if q == "partial":
            body["partial"] = True
        return self.reply(200, body)

    def barcode(self, code):
        time.sleep(0.9)
        last = code[-1]
        if last == "7":
            return self.reply(200, product(PRODUCTS[0]))
        if last == "6":
            return self.reply(200, product(PRODUCTS[4], source="gemini", slug=f"gemini:{code}", barcode=code))
        if last == "3":
            return self.reply(503, {"error": "sources_unavailable"})
        if last == "4":
            return self.reply(404, {"found": False, "barcode": code, "partial": True})
        if last == "5":
            return self.reply(404, {"found": False, "reason": "no_macros", "barcode": code, "name": "Limofresh Мохіто 0,5 л",
                                    "brand": "Limofresh", "per100g": {"kcal": 31, "protein": None, "fat": None, "carbs": 7.6}})
        return self.reply(404, {"found": False, "barcode": code})

    def ai(self, q):
        time.sleep(4)
        if q.lower() in ("none", "xyz"):
            return self.reply(404, {"found": False, "reason": "no_macros"})
        if q.lower() == "timeout":
            return self.reply(504, {"error": "timeout"})
        if q.lower() == "limit":
            return self.reply(429, {"error": "rate_limited", "reason": "ai_rate_limited"})
        return self.reply(200, {"found": True, "source": "gemini", "slug": "gemini:borsch", "barcode": None,
                                "name": "Борщ домашній зі сметаною", "brand": None, "isLiquid": False, "defaultServingG": 300,
                                "servingName": "тарілка", "imageURL": None,
                                "per100g": {"kcal": 58, "protein": 2.9, "fat": 3.1, "carbs": 4.8}})

    def shared(self, token):
        time.sleep(0.6)
        if token == "demo":
            return self.reply(200, shared_recipe())
        if token in ("added", "yours"):
            return self.reply(200, shared_recipe(token))
        if token == "full":
            return self.reply(200, shared_recipe())
        return self.reply(404, {"code": "not_found"})

    def do_POST(self):
        self.rfile.read(int(self.headers.get("Content-Length", 0)))
        path = urlparse(self.path).path
        time.sleep(0.8)
        if path == "/v1/recipe-invite":
            return self.reply(200, {"token": "demo"})
        if path.endswith("/accept") and path.split("/")[-2] == "full":
            return self.reply(409, {"code": "too_many_readers"})
        if path.endswith("/accept"):
            return self.reply(200, {"recipeIds": []})
        if path == "/v1/recipe-image":
            Handler.uploads += 1
            image = f"demo{Handler.uploads}"
            host = "https://caloriest-api.comeodore.services"
            return self.reply(201, {"id": image, "url": f"{host}/v1/recipe-image/{image}"})
        return self.reply(404, {"found": False})

    def do_DELETE(self):
        time.sleep(0.3)
        return self.reply(200, {"deleted": True})


if __name__ == "__main__":
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 8099
    print(f"demo server on http://127.0.0.1:{port}", flush=True)
    ThreadingHTTPServer(("127.0.0.1", port), Handler).serve_forever()
