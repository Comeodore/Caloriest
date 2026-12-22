#!/usr/bin/env python3
"""Stand-in for caloriest-api for the app's demo mode. Sample data only, standard library only.

    python3 scripts/demo-server.py [port]

Search words with a special answer: none, fail (503), slow (20 s), partial (one shop is silent), silent (nothing
found and one shop is silent), varus, limit (429), auth (401). For the estimate: none, limit, timeout (504).
Barcodes by last digit: 7 found, 6 found by Gemini, 5 name without nutrition, 4 one shop is silent,
3 sources down, others not found.
Shared recipes: token "demo" works, "expired" is 410, "hostile" carries absurd numbers, others 404.
"""
import json
import re
import sys
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, unquote, urlparse

PRODUCTS = [
    # slug, name, brand, kcal, protein, fat, carbs, liquid, serving, pack, barcode
    ("zakaz:cottage5", "Сир кисломолочний 5% Яготинський для дітей", "Яготинський", 121, 17, 5, 2, False, None, 350, "04820000000017"),
    ("zakaz:gouda", "Сир твердий Гауда 45%", "Комо", 356, 25, 28, 0, False, 30, 185, "04820000000024"),
    ("silpo:milk26", "Молоко 2,6% ультрапастеризоване безлактозне", "Яготинське", 53, 3, 2.6, 4.7, True, 200, 900, "04820000000031"),
    ("zakaz:bread", "Батон нарізний", "Київхліб", 262, 8, 3, 51, False, 40, 500, "04820000000048"),
    ("zakaz:yog", "Йогурт полуниця-банан 1,5%", "Галичина", 71, 2.8, 1.5, 11.6, False, None, 280, None),
    ("varus:buckwheat", "Гречка ядриця", "Жменька", 343, 13, 3.4, 71, False, 80, 1000, "04820000000055"),
]


def hit(p, contract):
    slug, name, brand, kcal, protein, fat, carbs, liquid, serving, pack, barcode = p
    data = {"slug": slug, "name": name, "brand": brand, "kcal100": kcal, "protein100": protein, "fat100": fat,
            "carbs100": carbs, "isLiquid": liquid, "source": slug.split(":")[0], "imageURL": None,
            "defaultServingG": serving if contract == 2 else pack}
    if contract == 2:
        data |= {"barcode": barcode, "packageG": pack}
    return data


def product(p, contract, **extra):
    slug, name, brand, kcal, protein, fat, carbs, liquid, serving, pack, barcode = p
    data = {"found": True, "cached": True, "source": slug.split(":")[0], "barcode": barcode, "slug": slug, "name": name,
            "brand": brand, "isLiquid": liquid, "defaultServingG": serving if contract == 2 else pack,
            "servingName": None, "emoji": None, "imageURL": None,
            "per100g": {"kcal": kcal, "protein": protein, "fat": fat, "carbs": carbs}}
    if contract == 2:
        data["packageG"] = pack
    return data | extra


def visible(contract):
    return [p for p in PRODUCTS if contract == 2 or not p[0].startswith("varus:")]


def shared_recipe(kcal=77.0):
    macros = {"k": kcal, "p": 2.0, "f": 0.1, "c": 17.0}
    return {"v": 1, "d": [{"n": "Деруни від сусідки", "ds": "Натерти, відтиснути, смажити до золотого.", "e": "🥞",
                           "ing": [{"n": "Картопля", "g": 800, "p": macros, "e": "🥔", "s": "zakaz"},
                                   {"n": "Олія", "g": 40, "p": {"k": 884, "p": 0, "f": 100, "c": 0}, "e": "🫒", "s": "zakaz"}],
                           "raw": 840, "ck": 700, "t": macros, "p": macros}]}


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
        contract = 2 if self.headers.get("X-Caloriest-Contract") == "2" else 1
        path = unquote(url.path)
        if path == "/healthz":
            return self.reply(200, {"ok": True})
        if path == "/v1/search":
            return self.search(query.get("q", "").strip().lower(), contract)
        if path == "/v1/product":
            time.sleep(0.4)
            found = next((p for p in visible(contract) if p[0] == query.get("slug")), None)
            return self.reply(200, product(found, contract)) if found else self.reply(404, {"found": False, "per100g": {}})
        if path.startswith("/v1/barcode/"):
            return self.barcode(path.rsplit("/", 1)[1], contract)
        if path == "/v1/ai":
            return self.ai(query.get("q", ""))
        if path.startswith("/v1/recipe-share/"):
            return self.shared(path.rsplit("/", 1)[1])
        return self.reply(404, {"found": False})

    def search(self, q, contract):
        time.sleep(20 if q == "slow" else 1.2)
        if q == "fail":
            return self.reply(503, {"error": "sources_unavailable"})
        if q == "limit":
            return self.reply(429, {"error": "rate_limited"}, {"Retry-After": "30"})
        if q == "auth":
            return self.reply(401, {"error": "unauthorized"})
        if q == "silent":
            return self.reply(404, {"query": q, "page": 0, "count": 0, "items": [], "partial": True})
        items = [] if q in ("none", "xyz") else [hit(p, contract) for p in visible(contract)]
        body = {"query": q, "page": 0, "count": len(items), "items": items}
        if q == "partial":
            body["partial"] = True
        return self.reply(200, body)

    def barcode(self, code, contract):
        time.sleep(0.9)
        last = code[-1]
        if last == "7":
            return self.reply(200, product(PRODUCTS[0], contract))
        if last == "6":
            return self.reply(200, product(PRODUCTS[4], contract, source="gemini", slug=f"gemini:{code}", barcode=code))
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
        return self.reply(200, {"found": True, "cached": False, "source": "gemini", "slug": "gemini:borsch", "barcode": None,
                                "name": "Борщ домашній зі сметаною", "brand": None, "isLiquid": False, "defaultServingG": 300,
                                "servingName": "тарілка", "emoji": "🍲", "imageURL": None,
                                "per100g": {"kcal": 58, "protein": 2.9, "fat": 3.1, "carbs": 4.8}})

    def shared(self, token):
        time.sleep(0.6)
        if token == "demo":
            return self.reply(200, shared_recipe())
        if token == "hostile":
            return self.reply(200, shared_recipe(kcal=1e300))
        if token == "expired":
            return self.reply(410, {"found": False, "reason": "expired"})
        return self.reply(404, {"found": False})

    def do_POST(self):
        self.rfile.read(int(self.headers.get("Content-Length", 0)))
        path = urlparse(self.path).path
        time.sleep(0.8)
        if path == "/v1/recipe-share":
            return self.reply(201, {"token": "demo"})
        if path == "/v1/recipe-image" or re.fullmatch(r"/v1/recipe-image/[\w-]+/copy", path):
            Handler.uploads += 1
            image = f"demo{Handler.uploads}"
            host = "https://caloriest-api.comeodore.services"
            return self.reply(201, {"id": image, "url": f"{host}/v1/recipe-image/{image}"})
        return self.reply(404, {"found": False})

    def do_DELETE(self):
        time.sleep(0.3)
        return self.reply(200, {"deleted": 1 if self.path == "/v1/recipe-image" else True})


if __name__ == "__main__":
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 8099
    print(f"demo server on http://127.0.0.1:{port}", flush=True)
    ThreadingHTTPServer(("127.0.0.1", port), Handler).serve_forever()
