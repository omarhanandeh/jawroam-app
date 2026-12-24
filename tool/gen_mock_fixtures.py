#!/usr/bin/env python3
"""Generates the mock API fixtures in assets/mock_api/ (shapes from docs/API.md).

    python3 tool/gen_mock_fixtures.py          # rewrite the fixtures
    python3 tool/gen_mock_fixtures.py --check  # fail if they differ

Overwrites every fixture it writes; assets/mock_api/README.md is left alone.
After running it, `flutter test test/mock_api` checks the result against API.md.

The script is the source of the fixtures: running it on a clean checkout must
leave git clean. `--check` generates into a temporary folder and compares it
byte for byte with assets/mock_api (both ways, so a hand-edited fixture or one
the script doesn't write fails); test/mock_api/generator_test.dart runs it.
"""
import json
import uuid
import shutil
import sys
import tempfile
from pathlib import Path

FIXTURES = Path(__file__).resolve().parent.parent / "assets" / "mock_api"
CHECK = "--check" in sys.argv[1:]
OUT = Path(tempfile.mkdtemp(prefix="mock_api_")) if CHECK else FIXTURES
(OUT / "errors").mkdir(parents=True, exist_ok=True)


def money(a):
    return {"amount": round(float(a), 2), "currency": "JOD"}


def ok(data, message="OK"):
    return {"status": True, "message": message, "data": data}


def write(name, body):
    path = OUT / name
    path.write_text(json.dumps(body, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


CDN = "https://jawroam.com/storage"

# ---------------------------------------------------------------- destinations


# `name` is the Arabic name (the fixtures answer as `Accept-Language: ar`);
# `name_alt` is the name in the other language, English (API.md §2.2).


def country(id_, code, slug, name, name_alt, price, popular=True, image=True):
    return {
        "id": id_, "type": "country", "code": code, "slug": slug, "name": name,
        "name_alt": name_alt,
        "flag_url": f"{CDN}/flags/{code.lower()}.svg",
        "image_url": f"{CDN}/countries/{slug}.jpg" if image else None,
        "countries_count": None, "from_price": money(price), "is_popular": popular,
    }


def region(id_, type_, code, slug, name, name_alt, count, price, popular=False):
    return {
        "id": id_, "type": type_, "code": code, "slug": slug, "name": name,
        "name_alt": name_alt,
        "flag_url": None, "image_url": f"{CDN}/countries/{slug}.jpg",
        "countries_count": count, "from_price": money(price), "is_popular": popular,
    }


TURKEY = country(7, "TR", "turkey", "تركيا", "Turkey", 2.5)
COUNTRIES = [
    TURKEY,
    country(12, "AE", "united-arab-emirates", "الإمارات العربية المتحدة", "United Arab Emirates", 3.5),
    country(15, "SA", "saudi-arabia", "السعودية", "Saudi Arabia", 4.0),
    country(21, "EG", "egypt", "مصر", "Egypt", 3.0),
    country(33, "GB", "united-kingdom", "المملكة المتحدة", "United Kingdom", 5.0, popular=False),
    country(48, "TH", "thailand", "تايلاند", "Thailand", 4.5, popular=False, image=False),
]
EUROPE = region(40, "region", "EU-42", "europe", "أوروبا", "Europe", 42, 6.0, popular=True)
REGIONS = [
    EUROPE,
    region(41, "region", "ME-12", "middle-east", "الشرق الأوسط", "Middle East", 12, 7.5),
    region(42, "region", "AS-14", "asia", "آسيا", "Asia", 14, 8.0),
]
# `is_popular` is `countries.is_featured`: featured regions and global are
# the ones `home.featured_regions` lists (API.md §3.2).
GLOBAL = region(90, "global", "GL-120", "global", "عالمي", "Global", 120, 15.0, popular=True)

write("destinations_country.json", ok({"items": COUNTRIES, "total": len(COUNTRIES)}))
write("destinations_region.json", ok({"items": REGIONS, "total": len(REGIONS)}))
write("destinations_global.json", ok({"items": [GLOBAL], "total": 1}))

# ---------------------------------------------------------------- packages


def data_pkg(pid, name, mb, days, price, original=None, best=False, popular=False,
             operators=("Turkcell", "Vodafone"), validity="on_first_use", covered=1,
             speed="4G/5G", topup=False):
    return {
        "offer_id": str(pid), "package_id": pid, "type": "data", "name": name, "days": days,
        "data_gb": round(mb / 1024, 2), "data_mb": mb, "daily_cap": None,
        "price": money(price), "original_price": money(original) if original else None,
        "best_value": best, "popular": popular, "speed": speed,
        "operators": list(operators), "topup_supported": topup,
        "validity_starts": validity, "covered_countries_count": covered,
    }


def unl_pkg(pid, name, days, price, cap, popular=False, operators=("Turkcell", "Vodafone"),
            validity="on_first_use", covered=1, speed="4G/5G", topup=False):
    return {
        "offer_id": f"{pid}:{days}", "package_id": pid, "type": "unlimited", "name": name,
        "days": days, "data_gb": None, "data_mb": None, "daily_cap": cap,
        "price": money(price), "original_price": None, "best_value": False, "popular": popular,
        "speed": speed, "operators": list(operators), "topup_supported": topup,
        "validity_starts": validity, "covered_countries_count": covered,
    }


# eSIM Access: per-day cap; one offer per period (3/7/14/30), price = 3.0 × days.
ESIM_ACCESS_CAP = {"data_gb": 1, "data_mb": 1024, "after_cap": "512 Kbps", "period": "day"}
PKG_500MB = data_pkg(304, "Turkey 500MB 3 Days", 512, 3, 2.5)
PKG_1GB = data_pkg(301, "Turkey 1GB 7 Days", 1024, 7, 4.5)
PKG_3GB = data_pkg(302, "Turkey 3GB 15 Days", 3072, 15, 9.0, popular=True)
PKG_5GB = data_pkg(303, "Turkey 5GB 30 Days", 5120, 30, 13.5, original=15.0, best=True)
TURKEY_UNL = [
    unl_pkg(318, "Turkey Unlimited", d, 3.0 * d, ESIM_ACCESS_CAP, popular=(d == 7))
    for d in (3, 7, 14, 30)
]

write("destination_country.json", ok({
    "destination": TURKEY,
    "covered_countries": [],
    "packages": [PKG_500MB, PKG_1GB, PKG_3GB, PKG_5GB, *TURKEY_UNL],
    "covering_regions": [EUROPE, GLOBAL],
    # eSIM Access country: chips by data amount (API.md §3.4).
    "filter_by": "volume",
}))

EU_OPS = ("Vodafone", "Orange", "Telekom")
# The 42 countries of EU-42 (Arabic names; the English ones come from
# lib/core/mock/mock_localization.dart).
EU_COVERED = [
    {"code": c, "name": n, "flag_url": f"{CDN}/flags/{c.lower()}.svg"}
    for c, n in [
        ("DE", "ألمانيا"), ("FR", "فرنسا"), ("IT", "إيطاليا"), ("ES", "إسبانيا"),
        ("NL", "هولندا"), ("TR", "تركيا"), ("GB", "بريطانيا"), ("PT", "البرتغال"),
        ("BE", "بلجيكا"), ("AT", "النمسا"), ("CH", "سويسرا"), ("GR", "اليونان"),
        ("IE", "أيرلندا"), ("PL", "بولندا"), ("SE", "السويد"), ("NO", "النرويج"),
        ("DK", "الدنمارك"), ("FI", "فنلندا"), ("CZ", "التشيك"), ("HU", "هنغاريا"),
        ("RO", "رومانيا"), ("BG", "بلغاريا"), ("HR", "كرواتيا"), ("SI", "سلوفينيا"),
        ("SK", "سلوفاكيا"), ("LU", "لوكسمبورغ"), ("MT", "مالطا"), ("CY", "قبرص"),
        ("EE", "إستونيا"), ("LV", "لاتفيا"), ("LT", "ليتوانيا"), ("IS", "آيسلندا"),
        ("LI", "ليختنشتاين"), ("UA", "أوكرانيا"), ("RS", "صربيا"), ("ME", "الجبل الأسود"),
        ("MK", "مقدونيا الشمالية"), ("AL", "ألبانيا"), ("BA", "البوسنة والهرسك"),
        ("MD", "مولدوفا"), ("MC", "موناكو"), ("AD", "أندورا"),
    ]
]
assert len(EU_COVERED) == 42

# eSIM Access regional unlimited: one offer per period, 2 GB a day.
EU_ESIM_ACCESS_CAP = {"data_gb": 2, "data_mb": 2048, "after_cap": "512 Kbps", "period": "day"}
EU_UNL = {
    d: unl_pkg(460, "Europe Unlimited", d, price, EU_ESIM_ACCESS_CAP, operators=EU_OPS,
               covered=42, validity="on_install")
    for d, price in ((3, 12.0), (7, 19.5), (14, 32.0), (30, 55.0))
}
write("destination_region.json", ok({
    "destination": EUROPE,
    "covered_countries": EU_COVERED,
    "packages": [
        data_pkg(401, "Europe 3GB 15 Days", 3072, 15, 6.0, operators=EU_OPS, covered=42,
                 validity="on_install", topup=True),
        data_pkg(402, "Europe 10GB 30 Days", 10240, 30, 16.0, best=True, operators=EU_OPS,
                 covered=42, validity="on_install", topup=True),
        EU_UNL[3],
        EU_UNL[7],
        # Roamify: one offer for the whole duration; the cap is per day (B-8.1).
        unl_pkg(450, "Europe Unlimited 10 Days", 10, 24.0,
                {"data_gb": 1, "data_mb": 1024, "after_cap": "384 Kbps", "period": "day"},
                popular=True, operators=EU_OPS, covered=42, validity=None, speed=None),
        EU_UNL[14],
        EU_UNL[30],
    ],
    "covering_regions": [],
    # The region's own supplier row: chips by duration.
    "filter_by": "days",
}))

# ---------------------------------------------------------------- home, config, tutorials


def dest_link(d):
    return {"slug": d["slug"], "type": d["type"]}


write("home.json", ok({
    "banners": [
        {"id": 1, "title": "سافر بلا حدود", "image_url": f"{CDN}/banners/welcome.jpg",
         "link": {"type": "none", "value": None, "destination": None}},
        {"id": 2, "title": "كيف تعمل الشريحة الإلكترونية؟", "image_url": f"{CDN}/banners/how.jpg",
         "link": {"type": "url", "value": "https://jawroam.com/ar/how-it-works", "destination": None}},
        {"id": 3, "title": "تركيا بأسعار مميزة", "image_url": f"{CDN}/banners/turkey.jpg",
         "link": {"type": "country", "value": "turkey", "destination": dest_link(TURKEY)}},
        {"id": 4, "title": "باقات أوروبا", "image_url": f"{CDN}/banners/europe.jpg",
         "link": {"type": "region", "value": "europe", "destination": dest_link(EUROPE)}},
        {"id": 5, "title": "تركيا 5 GB لمدة 30 يوماً", "image_url": f"{CDN}/banners/turkey-5gb.jpg",
         "link": {"type": "package", "value": "303", "destination": dest_link(TURKEY)}},
    ],
    "popular": [d for d in COUNTRIES if d["is_popular"]],
    # One region and one global destination; `type` alone says which.
    "featured_regions": [d for d in REGIONS + [GLOBAL] if d["is_popular"]],
    "tabs": {
        "countries": {"count": len(COUNTRIES)},
        "regions": {"count": len(REGIONS)},
        "global": {"count": 1},
    },
}))

write("app_config.json", ok({
    "min_app_version": {"ios": "1.0.0", "android": "1.0.0"},
    "latest_app_version": {"ios": "1.0.0", "android": "1.0.0"},
    "store_urls": {
        "ios": "https://apps.apple.com/app/jawroam/id0000000000",
        "android": "https://play.google.com/store/apps/details?id=com.jawroam.app",
    },
    "features": {"card_payment": False, "saved_cards": False, "push_notifications": False,
                 "notifications_inbox": False},
    "links": {"devices_url": "https://jawroam.com/ar/devices"},
    "legal": {
        "terms_url": "https://jawroam.com/ar/terms",
        "privacy_url": "https://jawroam.com/ar/privacy",
        "terms_version": "1.0",
        "privacy_version": "1.0",
    },
    "support": {
        "whatsapp_number": "+962790000000",
        "whatsapp_url": "https://wa.me/962790000000",
        "email": "support@jawroam.com",
    },
}))

# The server answers `title` and `body` in the `Accept-Language` language
# (API.md §3.5); the mock reads the `_en` files when the app is in English.
TUTORIAL_TEXT = {
    "ar": {
        "title": "تثبيت الشريحة على {device}",
        "body": "## قبل البدء\n\n- تأكد من اتصالك بالإنترنت عبر Wi-Fi.\n\n"
                "## الخطوات\n\n1. افتح {settings}.\n2. امسح رمز QR أو استخدم التثبيت السريع.\n"
                "3. فعّل التجوال للبيانات على الشريحة الجديدة عند وصولك.",
        "settings": {"ios": "الإعدادات ← الخلوي ← إضافة شريحة eSIM",
                     "android": "الإعدادات ← الاتصالات ← مدير شرائح SIM ← إضافة شريحة eSIM"},
        "qr_title": "التثبيت باستخدام رمز QR من جهاز آخر",
        "qr_body": "افتح رمز QR على جهاز آخر، ثم امسحه من إعدادات الشرائح في هاتفك.",
    },
    "en": {
        "title": "Install your eSIM on {device}",
        "body": "## Before you start\n\n- Make sure you're connected to Wi-Fi.\n\n"
                "## Steps\n\n1. Open {settings}.\n2. Scan the QR code or use quick install.\n"
                "3. Turn on data roaming for the new eSIM when you arrive.",
        "settings": {"ios": "Settings → Cellular → Add eSIM",
                     "android": "Settings → Connections → SIM manager → Add eSIM"},
        "qr_title": "Install with a QR code from another device",
        "qr_body": "Open the QR code on another device, then scan it from your phone's SIM settings.",
    },
}

# The Android brands with their own guides (`brands`, API.md §3.5): the
# brand picker's chips. Each has a `tutorials_install_android_<slug>.json`,
# the answer with `brand=<slug>`: that brand's guide first, then the general
# ones. Their bodies have a step image (an absolute URL, as the server sends).
BRANDS = [
    {"id": 11, "slug": "samsung", "name": {"ar": "سامسونج", "en": "Samsung"},
     "settings": {"ar": "الإعدادات ← الاتصالات ← مدير شرائح SIM ← إضافة شريحة eSIM",
                  "en": "Settings → Connections → SIM manager → Add eSIM"}},
    {"id": 12, "slug": "xiaomi", "name": {"ar": "شاومي", "en": "Xiaomi"},
     "settings": {"ar": "الإعدادات ← بطاقات SIM وشبكات الجوال ← إضافة eSIM",
                  "en": "Settings → SIM cards & mobile networks → Add eSIM"}},
    {"id": 13, "slug": "honor", "name": {"ar": "هونر", "en": "HONOR"},
     "settings": {"ar": "الإعدادات ← شبكة الجوال ← إدارة SIM ← إضافة eSIM",
                  "en": "Settings → Mobile network → SIM management → Add eSIM"}},
]
BRAND_TEXT = {
    "ar": {"title": "تثبيت الشريحة على {brand}",
           "body": "## الخطوات\n\n1. افتح {settings}.\n2. امسح رمز QR.\n\n"
                   "![شاشة إضافة eSIM]({image})"},
    "en": {"title": "Install your eSIM on {brand}",
           "body": "## Steps\n\n1. Open {settings}.\n2. Scan the QR code.\n\n"
                   "![The Add eSIM screen]({image})"},
}


def brand_ref(brand, lang):
    return {"slug": brand["slug"], "name": brand["name"][lang]}


def general_guides(platform, device, text):
    return [
        {"id": 5 if platform == "ios" else 6, "slug": f"install-{platform}",
         "title": text["title"].format(device=device), "platform": platform, "stage": "install",
         "brand": None, "youtube_id": "dQw4w9WgXcQ",
         "body": text["body"].format(settings=text["settings"][platform])},
        {"id": 9, "slug": "install-qr-other-device", "title": text["qr_title"],
         "platform": "all", "stage": "install", "brand": None, "youtube_id": None,
         "body": text["qr_body"]},
    ]


for platform, device in [("ios", "iPhone"), ("android", "Android")]:
    for lang, text in TUTORIAL_TEXT.items():
        suffix = "" if lang == "ar" else f"_{lang}"
        brands = [brand_ref(b, lang) for b in BRANDS] if platform == "android" else []
        write(f"tutorials_install_{platform}{suffix}.json", ok({
            "items": general_guides(platform, device, text), "brands": brands}))

for brand in BRANDS:
    for lang, text in TUTORIAL_TEXT.items():
        suffix = "" if lang == "ar" else f"_{lang}"
        guide = {
            "id": brand["id"], "slug": f"install-{brand['slug']}",
            "title": BRAND_TEXT[lang]["title"].format(brand=brand["name"][lang]),
            "platform": "android", "stage": "install", "brand": brand_ref(brand, lang),
            "youtube_id": None,
            "body": BRAND_TEXT[lang]["body"].format(
                settings=brand["settings"][lang],
                image=f"{CDN}/tutorials/2026/12/{brand['slug']}-{lang}-step1.png"),
        }
        write(f"tutorials_install_android_{brand['slug']}{suffix}.json", ok({
            "items": [guide] + general_guides("android", "Android", text),
            "brands": [brand_ref(b, lang) for b in BRANDS]}))

# ---------------------------------------------------------------- devices

# The supported-devices catalogue (API.md §3.6) and the phone checks (§3.7),
# in Arabic (`devices.json`) and English (`devices_en.json`). `name` is the
# Latin model name in both languages; brand names and notes follow the
# language. The mock answers a check by model code
# (MockDevicesRepository.checkFixtures): iPhone16,1 → supported,
# SM-A145F → unsupported, SM-A356E → varies, any other code → unknown.

DEVICES_VERSION = "3f0c9a1b2c4d5e6f7a8b9c0d1e2f3a4b5c6d7e8f"
DEVICE_BRANDS = {
    "apple": {"ar": "أبل", "en": "Apple"},
    "samsung": {"ar": "سامسونج", "en": "Samsung"},
    "google": {"ar": "جوجل", "en": "Google"},
    "honor": {"ar": "هونر", "en": "Honor"},
}
CHINA_NOTE = {
    "ar": "أجهزة iPhone المباعة في الصين القارية ما بتدعم eSIM.",
    "en": "iPhone models sold in mainland China don’t support eSIM.",
}
REGION_NOTE = {
    "ar": "دعم eSIM بهالنسخة بيعتمد على البلد اللي انباع فيه الجهاز.",
    "en": "eSIM support on this version depends on the country the phone was sold in.",
}
# id, brand, Latin name, Arabic name, esim, popular, note
DEVICES = [
    ("apple-iphone-16-pro-max", "apple", "iPhone 16 Pro Max", "آيفون 16 برو ماكس", "supported", True, CHINA_NOTE),
    ("apple-iphone-15-pro", "apple", "iPhone 15 Pro", "آيفون 15 برو", "supported", True, CHINA_NOTE),
    ("apple-iphone-13", "apple", "iPhone 13", "آيفون 13", "supported", False, CHINA_NOTE),
    ("apple-iphone-x", "apple", "iPhone X", "آيفون X", "unsupported", False, None),
    ("samsung-galaxy-s24-ultra", "samsung", "Galaxy S24 Ultra", "جالاكسي S24 الترا", "supported", True, None),
    ("samsung-galaxy-s23", "samsung", "Galaxy S23", "جالاكسي S23", "supported", True, None),
    ("samsung-galaxy-a35-5g", "samsung", "Galaxy A35 5G", "جالاكسي A35", "varies", False, REGION_NOTE),
    ("samsung-galaxy-a14", "samsung", "Galaxy A14", "جالاكسي A14", "unsupported", False, None),
    ("google-pixel-9", "google", "Pixel 9", "بكسل 9", "supported", True, None),
    ("google-pixel-3", "google", "Pixel 3", "بكسل 3", "varies", False, REGION_NOTE),
    ("honor-x9d", "honor", "Honor X9d", "هونر X9d", "varies", False, REGION_NOTE),
]


def device(row, lang):
    id_, brand, name, name_ar, esim, popular, note = row
    names = DEVICE_BRANDS[brand]
    terms = []
    for term in (name, name_ar, names["en"], names["ar"]):
        if term not in terms:
            terms.append(term)
    return {
        "id": id_, "brand": {"id": brand, "name": names[lang]}, "name": name,
        "search_terms": terms, "esim": esim, "popular": popular,
        "note": note[lang] if note else None,
    }


DEVICE = {row[0]: row for row in DEVICES}

for lang in ("ar", "en"):
    suffix = "" if lang == "ar" else f"_{lang}"
    items = [device(r, lang) for r in DEVICES]
    write(f"devices{suffix}.json", ok({
        "brands": [{"id": b, "name": n[lang], "devices_count": sum(1 for r in DEVICES if r[1] == b)}
                   for b, n in DEVICE_BRANDS.items()],
        "items": items, "total": len(items), "data_version": DEVICES_VERSION,
    }))
    for status, device_id, model in [("supported", "apple-iphone-15-pro", "iPhone16,1"),
                                      ("unsupported", "samsung-galaxy-a14", "SM-A145F"),
                                      ("varies", "samsung-galaxy-a35-5g", "SM-A356E")]:
        d = device(DEVICE[device_id], lang)
        write(f"devices_check_{status}{suffix}.json", ok({
            "status": status, "matched_by": "identifier", "model": model,
            "device": d, "note": d["note"],
        }))
    write(f"devices_check_unknown{suffix}.json", ok({
        "status": "unknown", "matched_by": None, "model": "23049PCD8G",
        "device": None, "note": None,
    }))

# ---------------------------------------------------------------- auth and account

USER = {
    "id": 42, "name": "Omar Ali", "initials": "OA", "email": "omar@example.com",
    "phone": "+962791234567", "phone_verified": True, "locale": "ar",
    "created_at": "2026-11-01T10:00:00+00:00",
}
NEW_USER = {**USER, "id": 77, "name": "Sara Khaled", "initials": "SK",
            "email": "sara@example.com", "phone": "+962795550101",
            "created_at": "2026-12-14T08:00:00+00:00"}
TOKEN = "12|mockTokenAbcdefghijklmnopqrstuvwxyz0123456"

write("auth_register.json", ok({"phone": "+962795550101", "whatsapp_available": True}))
write("auth_otp_send.json", ok({
    "phone": "+962795550101", "channel": "whatsapp", "expires_in": 300,
    "resend_cooldown": 60, "sends_remaining": 3, "blocked_until": None,
}, message="تم إرسال الرمز"))
write("auth_otp_verify_register.json", ok({"token": "13|mockTokenNewUser0123456789abcdefghijkl",
                                           "user": NEW_USER}, message="تم إنشاء الحساب"))
write("auth_otp_verify_reset.json", ok({"reset_token": "mock-reset-token-5f2c9a", "expires_in": 900}))
write("auth_login.json", ok({"token": TOKEN, "user": USER}, message="تم تسجيل الدخول"))
write("auth_reset_password.json", ok({"token": "14|mockTokenAfterReset0123456789abcdefgh",
                                      "user": USER}, message="تم تغيير كلمة السر"))
write("auth_me.json", ok({"user": USER, "esims": {"total": 11, "awaiting_payment": 1},
                          "notifications": {"unread_count": 2}}))
write("profile.json", ok({"user": USER}, message="تم حفظ التغييرات"))
write("empty_ok.json", ok({}))

# ---------------------------------------------------------------- checkout


# Today's open CliQ order, with `cliq_daily_limit` (API.md §6.1 `open_order`,
# §6.2 `data`): order 1201 of the lists, which is awaiting payment.
OPEN_ORDER = {"order_id": 1201, "status": "awaiting_payment"}


def method(original, package_discount, coupon_discount, payment_discount, total,
           coupon=None, available=True, reason=None):
    return {
        "method": "cliq", "available": available, "unavailable_reason": reason,
        "open_order": OPEN_ORDER if reason == "cliq_daily_limit" else None,
        "original": money(original), "package_discount": money(package_discount),
        "coupon_discount": money(coupon_discount), "payment_discount": money(payment_discount),
        "payment_discount_percent": 5 if payment_discount else 0, "total": money(total),
        "coupon": coupon,
    }


CONTACT = {"phone": USER["phone"]}


def checkout_dest(d):
    """`data.destination` of `GET /checkout/options` (API.md §6.1)."""
    return {k: d[k] for k in ("slug", "type", "name", "name_alt", "flag_url")}


CHECKOUT_TR = checkout_dest(TURKEY)
# 3 GB, 15 days: 9.00 − 5 % CliQ discount (0.45) = 8.55
write("checkout_options.json", ok({
    "package": PKG_3GB,
    "destination": CHECKOUT_TR,
    "methods": [method(9.0, 0, 0, 0.45, 8.55)],
    "coupon": None,
    "contact": CONTACT,
}))

UNAVAILABLE = ["cliq_unavailable", "cliq_jordan_only", "cliq_jordan_package",
               "package_not_supported", "cliq_disabled", "cliq_daily_limit"]
write("checkout_options_unavailable.json", {
    r: ok({"package": PKG_3GB, "destination": CHECKOUT_TR,
           "methods": [method(9.0, 0, 0, 0.45, 8.55, available=False, reason=r)],
           "coupon": None, "contact": CONTACT})
    for r in UNAVAILABLE
})


def coupon_state(applied, reason, percentage, floor=False):
    return {"applied": applied, "reason": reason, "percentage": percentage,
            "reduced_by_floor": floor}


def coupon_variant(code, m, package=PKG_3GB):
    return ok({"package": package, "destination": CHECKOUT_TR, "methods": [m],
               "coupon": {"code": code},
               "contact": CONTACT})


NOT_APPLIED_3GB = lambda reason, pct, floor=False: method(  # noqa: E731
    9.0, 0, 0, 0.45, 8.55, coupon=coupon_state(False, reason, pct, floor))
COUPONS = {
    # 9.00 − 10 % (0.90) = 8.10; − 5 % CliQ (0.41) = 7.69
    "applied": coupon_variant("SAVE10", method(
        9.0, 0, 0.9, 0.41, 7.69, coupon=coupon_state(True, None, 10))),
    "coupon_invalid": coupon_variant("BADCODE", NOT_APPLIED_3GB("coupon_invalid", None)),
    "coupon_expired": coupon_variant("EXPIRED", NOT_APPLIED_3GB("coupon_expired", None)),
    "coupon_used_up": coupon_variant("USEDUP", NOT_APPLIED_3GB("coupon_used_up", None)),
    "coupon_customer_limit": coupon_variant(
        "ONCEONLY", NOT_APPLIED_3GB("coupon_customer_limit", None)),
    "coupon_not_for_package": coupon_variant(
        "EUROPEONLY", NOT_APPLIED_3GB("coupon_not_for_package", None)),
    "coupon_not_for_payment_method": coupon_variant(
        "CARDONLY", NOT_APPLIED_3GB("coupon_not_for_payment_method", None)),
    # 5 GB, 30 days: 15.00 − package discount 1.50 = 13.50; − 5 % CliQ (0.68) = 12.82.
    # The 5 % coupon would save only 0.75, so the package discount wins.
    "coupon_package_offer_better": coupon_variant("PKGBETTER", method(
        15.0, 1.5, 0, 0.68, 12.82,
        coupon=coupon_state(False, "coupon_package_offer_better", 5)), package=PKG_5GB),
    "coupon_no_saving": coupon_variant("NOSAVING", NOT_APPLIED_3GB("coupon_no_saving", 0)),
    "coupon_below_minimum_price": coupon_variant(
        "FLOOR", NOT_APPLIED_3GB("coupon_below_minimum_price", 50, floor=True)),
}
write("checkout_options_coupon.json", COUPONS)

# ---------------------------------------------------------------- orders

TR_DEST = {"code": "TR", "slug": "turkey", "name": "تركيا", "flag_url": TURKEY["flag_url"],
           "type": "country"}
EU_DEST = {"code": "EU-42", "slug": "europe", "name": "أوروبا", "flag_url": None, "type": "region"}


def order_pkg(p, dest):
    return {k: p[k] for k in ("package_id", "type", "name", "data_gb", "data_mb", "days",
                              "daily_cap")} | {"destination": dest}


def discount(code, original, package_d, coupon_d, payment_d):
    return {"coupon_code": code, "original": money(original),
            "package_discount": money(package_d), "coupon_discount": money(coupon_d),
            "payment_discount": money(payment_d)}


def install(oid, ready=True):
    if not ready:
        return {"available": False, "lpa": None, "ios_install_url": None,
                "android_install_url": None, "qr_image_url": None, "share_url": None}
    lpa = f"LPA:1$smdp.example.com${oid}-ABCD-1234"
    return {
        "available": True, "lpa": lpa,
        "ios_install_url": f"https://esimsetup.apple.com/esim_qrcode_provisioning?carddata={lpa}",
        "android_install_url": f"https://esimsetup.android.com/esim_qrcode_provisioning?carddata={lpa}",
        "qr_image_url": f"https://jawroam.com/orders/{oid}/qr.png",
        "share_url": f"https://jawroam.com/i/mk{oid}Xk3",
    }


GB = 1024 ** 3


def usage(used, total, unlimited=False, at="2026-12-13T09:00:00+00:00"):
    return {"used_bytes": used, "total_bytes": total,
            "remaining_bytes": None if total is None else max(0, total - used),
            "unlimited": unlimited, "updated_at": at,
            # null for every order until API.md §8.3 check 4 is verified.
            "daily": None}


def esim(oid, activated=None, expires=None, ready=True, use=None, top_up=False):
    # can_top_up (API.md §2.4): only active_data is true. Unlimited (daily-cap)
    # plans and expired eSIMs are always false.
    return {"iccid": f"89852000012345{oid:05d}" if ready else None,
            "activated_at": activated, "expires_at": expires,
            "install": install(oid, ready), "usage": use, "can_top_up": top_up}


def order(oid, number, status, pkg, dest, price, created, paid_at, cliq_status,
          disc=None, esim_=None, cancel_reason=None, ref="482913", method="cliq"):
    # Only CliQ orders have a cliq block (API.md §2.4).
    return {
        "id": oid, "order_number": number, "status": status, "cancel_reason": cancel_reason,
        "payment_method": method, "price": money(price), "created_at": created,
        "paid_at": paid_at, "package": order_pkg(pkg, dest),
        "cliq": {"payment_ref": ref, "alias": "JAWROAM", "amount": money(price),
                 "status": cliq_status} if method == "cliq" else None,
        "discount": disc, "esim": esim_,
    }


CLIQ_DISCOUNT_3GB = discount(None, 9.0, 0, 0, 0.45)
UNL7 = TURKEY_UNL[1]
O = {}
O["awaiting_payment"] = order(
    1201, "JW-20261214-0050", "awaiting_payment", PKG_3GB, TR_DEST, 8.55,
    "2026-12-14T09:30:00+00:00", None, "pending", disc=CLIQ_DISCOUNT_3GB)
O["processing"] = order(
    1202, "JW-20261213-0047", "processing", PKG_1GB, TR_DEST, 4.28,
    "2026-12-13T16:05:00+00:00", "2026-12-13T16:40:00+00:00", "approved",
    disc=discount(None, 4.5, 0, 0, 0.22), ref="771204")
O["ready"] = order(
    1203, "JW-20261212-0041", "ready", PKG_3GB, TR_DEST, 9.0,
    "2026-12-12T11:00:00+00:00", "2026-12-12T11:20:00+00:00", "approved",
    esim_=esim(1203), ref="330918")
O["ready_preparing"] = order(
    1204, "JW-20261211-0038", "ready", PKG_1GB, TR_DEST, 4.5,
    "2026-12-11T18:00:00+00:00", "2026-12-11T18:25:00+00:00", "approved",
    esim_=esim(1204, ready=False), ref="104455")
# JAW20 replaced the 1.50 package discount: 15.00 − 3.00 coupon − 0.60 CliQ = 11.40.
O["active_data"] = order(
    1205, "JW-20261210-0033", "active", PKG_5GB, TR_DEST, 11.4,
    "2026-12-10T08:15:00+00:00", "2026-12-10T08:40:00+00:00", "approved",
    disc=discount("JAW20", 15.0, 0, 3.0, 0.6),
    esim_=esim(1205, "2026-12-12T07:15:00+00:00", "2027-01-11T07:15:00+00:00",
               use=usage(1288490188, 5 * GB), top_up=True), ref="562210")
O["active_unlimited"] = order(
    1206, "JW-20261209-0029", "active", UNL7, TR_DEST, 21.0,
    "2026-12-09T13:00:00+00:00", "2026-12-09T13:30:00+00:00", "approved",
    esim_=esim(1206, "2026-12-11T06:00:00+00:00", "2026-12-18T06:00:00+00:00",
               use=usage(3 * GB, None, unlimited=True)), ref="908812")
O["active_no_usage"] = order(
    1207, "JW-20261208-0024", "active", PKG_3GB, TR_DEST, 9.0,
    "2026-12-08T10:00:00+00:00", "2026-12-08T10:15:00+00:00", "approved",
    esim_=esim(1207, "2026-12-14T07:00:00+00:00", "2026-12-29T07:00:00+00:00"), ref="245561")
EU_3GB = {"package_id": 401, "type": "data", "name": "Europe 3GB 15 Days", "data_gb": 3.0,
          "data_mb": 3072, "days": 15, "daily_cap": None}
O["expired"] = order(
    1208, "JW-20261020-0011", "expired", EU_3GB, EU_DEST, 6.0,
    "2026-10-20T09:00:00+00:00", "2026-10-20T09:30:00+00:00", "approved",
    esim_=esim(1208, "2026-10-25T12:00:00+00:00", "2026-11-09T12:00:00+00:00",
               use=usage(3 * GB, 3 * GB, at="2026-11-09T09:00:00+00:00")), ref="610033")
O["cancelled"] = order(
    1209, "JW-20261005-0007", "cancelled", PKG_1GB, TR_DEST, 4.5,
    "2026-10-05T15:00:00+00:00", None, "rejected", cancel_reason="rejected", ref="390127")
O["failed"] = order(
    1210, "JW-20261001-0003", "failed", PKG_500MB, TR_DEST, 2.5,
    "2026-10-01T07:45:00+00:00", "2026-10-01T08:10:00+00:00", "approved", ref="118402")
# Placed by an agent for this customer (linked by phone): no CliQ block. The
# lists show it by its date, between 1207 and 1208, next to the CliQ orders.
O["agent"] = order(
    1212, "JW-20261207-0020", "active", PKG_3GB, TR_DEST, 9.0,
    "2026-12-07T12:00:00+00:00", "2026-12-07T12:00:00+00:00", None, method="agent",
    esim_=esim(1212, "2026-12-08T09:00:00+00:00", "2026-12-23T09:00:00+00:00",
               use=usage(512 * 1024 * 1024, 3 * GB)))

for state, o in O.items():
    write(f"esim_{state}.json", ok({"order": o}))

# Newest first (API.md §6.4): 11 orders in pages of 6.
PAGE1 = ["awaiting_payment", "processing", "ready", "ready_preparing", "active_data",
         "active_unlimited"]
PAGE2 = ["active_no_usage", "agent", "expired", "cancelled", "failed"]
LIST_TOTAL = len(PAGE1) + len(PAGE2)
write("esims_list.json", ok({"items": [O[s] for s in PAGE1],
                             "pagination": {"page": 1, "per_page": 6, "total": LIST_TOTAL,
                                            "has_more": True}}))
write("esims_list_page2.json", ok({"items": [O[s] for s in PAGE2],
                                   "pagination": {"page": 2, "per_page": 6, "total": LIST_TOTAL,
                                                  "has_more": False}}))
write("esims_empty.json", ok({"items": [],
                              "pagination": {"page": 1, "per_page": 20, "total": 0, "has_more": False}}))

write("orders_create.json", ok({"order": O["awaiting_payment"]}, message="تم إنشاء الطلب"))
write("orders_create_coupon.json", ok({"order": order(
    1211, "JW-20261214-0051", "awaiting_payment", PKG_3GB, TR_DEST, 7.69,
    "2026-12-14T09:45:00+00:00", None, "pending",
    disc=discount("SAVE10", 9.0, 0, 0.9, 0.41), ref="527730")}, message="تم إنشاء الطلب"))

# ---------------------------------------------------------------- notifications inbox

# GET /notifications (API.md §5.7): one entry per push event (§6.6), with the
# push texts rendered by the server in the request language. Two events this
# app doesn't know (an expiry reminder about an order, and an entry without
# an order) show that the app uses `title` and `body` as they come. The mock
# moves the times so the newest is 15 minutes old.
INBOX_NS = uuid.UUID("6f1c9a0e-8b5d-5c1e-9a43-2d7f0b1e4c55")


def note(key, event, order_id, created, read_at, ar, en):
    def item(text):
        return {"id": str(uuid.uuid5(INBOX_NS, key)), "event": event, "title": text[0],
                "body": text[1], "order_id": order_id, "read_at": read_at, "created_at": created}
    return item(ar), item(en)


INBOX = [
    note("order:1203:esim_ready", "esim_ready", 1203, "2026-12-21T12:00:00+00:00", None,
         ("شريحتك جاهزة", "شريحة تركيا جاهزة للتثبيت. افتح التطبيق وثبّتها قبل ما تسافر."),
         ("Your eSIM is ready",
          "Your Turkey eSIM is ready to install. Open the app and install it before you travel.")),
    note("order:1205:data_low:1", "data_low", 1205, "2026-12-21T10:00:00+00:00", None,
         ("باقتك قرّبت تخلص",
          "ضايلك 1 GB بس من باقة تركيا. بتقدر تشحن نفس الشريحة بدون تثبيت جديد، راسلنا على واتساب ومنساعدك."),
         ("Your data is running low",
          "Only 1 GB left on your Turkey plan. You can top up the same eSIM with no new install. "
          "Message us on WhatsApp and we’ll help.")),
    note("order:1205:topup_ready:31", "topup_ready", 1205, "2026-12-20T15:30:00+00:00",
         "2026-12-20T16:00:00+00:00",
         ("تم شحن شريحتك ✅", "انضافلك 3 GB على باقة تركيا، وصالحة 7 أيام. ما بدك تثبّت إشي جديد."),
         ("Your eSIM is topped up ✅",
          "3 GB added to your Turkey plan, valid for 7 days. No new install needed.")),
    note("order:1201:payment_reminder", "payment_reminder", 1201, "2026-12-20T09:00:00+00:00",
         "2026-12-20T09:05:00+00:00",
         ("بانتظار تحويلك", "طلبك لسه بانتظار تحويل CliQ، حوّل عشان نجهّزلك الشريحة"),
         ("We’re waiting for your transfer",
          "Your order is still waiting for your CliQ transfer. Send it so we can prepare your eSIM.")),
    note("order:1210:order_failed", "order_failed", 1210, "2026-12-18T08:20:00+00:00",
         "2026-12-18T09:00:00+00:00",
         ("في مشكلة بطلبك",
          "صارت مشكلة واحنا بنجهّز شريحة تركيا. فريقنا بيتابعها، وبتقدر تحكي معنا على واتساب."),
         ("There’s a problem with your order",
          "Something went wrong while preparing your Turkey eSIM. Our team is following it up, "
          "and you can reach us on WhatsApp.")),
    note("order:1209:order_rejected", "order_rejected", 1209, "2026-12-16T11:00:00+00:00",
         "2026-12-16T12:00:00+00:00",
         ("ما وصلنا تحويلك",
          "لغينا طلب تركيا لأنه ما وصلنا تحويل CliQ. تأكّد من التحويل، وإذا حوّلت تواصل معنا على واتساب."),
         ("We didn’t receive your transfer",
          "We cancelled your Turkey order because your CliQ transfer didn’t reach us. Check your "
          "transfer, and if you sent it, contact us on WhatsApp.")),
    # Page 2.
    note("order:1206:esim_ready", "esim_ready", 1206, "2026-12-11T13:30:00+00:00",
         "2026-12-11T14:00:00+00:00",
         ("شريحتك جاهزة", "تمت الموافقة على طلبك ✅ وشريحتك جاهزة للتثبيت"),
         ("Your eSIM is ready", "Your order is approved ✅ and your eSIM is ready to install")),
    note("order:1207:expiry_reminder", "expiry_reminder", 1207, "2026-12-10T09:00:00+00:00",
         "2026-12-10T10:00:00+00:00",
         ("باقتك بتخلص بكرا", "باقة تركيا بتخلص بكرا. إذا بدك تضل متصل، اشتري باقة جديدة من التطبيق."),
         ("Your plan ends tomorrow",
          "Your Turkey plan ends tomorrow. To stay connected, get a new plan in the app.")),
    note("service:2026-12", "service_update", None, "2026-12-01T10:00:00+00:00",
         "2026-12-01T11:00:00+00:00",
         ("عندك إشعار جديد", "حسّنّا تجهيز الشرائح، فصارت توصلك أسرع."),
         ("You have a new notification", "We’ve improved how we prepare eSIMs, so yours arrives faster.")),
]
INBOX_PAGE1, INBOX_PAGE2 = INBOX[:6], INBOX[6:]
INBOX_UNREAD = sum(1 for ar, _ in INBOX if ar["read_at"] is None)


def inbox_page(rows, lang, page, has_more):
    return ok({"items": [r[lang] for r in rows],
               "pagination": {"page": page, "per_page": 6, "total": len(INBOX),
                              "has_more": has_more},
               "unread_count": INBOX_UNREAD})


for suffix, lang in (("", 0), ("_en", 1)):
    write(f"notifications{suffix}.json", inbox_page(INBOX_PAGE1, lang, 1, True))
    write(f"notifications_page2{suffix}.json", inbox_page(INBOX_PAGE2, lang, 2, False))
write("notifications_empty.json", ok({
    "items": [], "pagination": {"page": 1, "per_page": 20, "total": 0, "has_more": False},
    "unread_count": 0}))
# POST /notifications/{id}/read (§5.8) on the newest entry.
write("notifications_read.json", ok({
    "notification": {**INBOX[0][0], "read_at": "2026-12-21T12:20:00+00:00"},
    "unread_count": INBOX_UNREAD - 1}))
# POST /notifications/read-all (§5.9).
write("notifications_read_all.json", ok({"unread_count": 0}))

# ---------------------------------------------------------------- errors


def err(code, status, message, data=None, errors=None):
    body = {"status": False, "message": message, "error_code": code}
    if errors is not None:
        body["errors"] = errors
    if data is not None:
        body["data"] = data
    write(f"errors/{code}.json", {"http_status": status, "body": body})


E = [
    # Common (§1.7)
    ("unauthenticated", 401, "سجّل دخولك عشان تكمّل."),
    ("account_suspended", 403, "حسابك موقوف. تواصل معنا على واتساب."),
    ("forbidden", 403, "ما عندك صلاحية لهالإشي."),
    ("not_found", 404, "ما لقينا اللي بتدوّر عليه."),
    ("invalid_client", 422, "صار خطأ بالاتصال. حدّث التطبيق، وإذا ضلت المشكلة تواصل معنا."),
    ("update_required", 426, "في إصدار جديد من التطبيق. حدّثه عشان تكمّل."),
    ("server_error", 500, "صار خطأ. جرّب مرة ثانية."),
    ("maintenance", 503, "عم نعمل صيانة سريعة. جرّب بعد شوي."),
    # Catalogue (§3)
    ("destination_not_found", 404, "ما لقينا هالوجهة."),
    # Auth (§4)
    ("phone_taken", 409, "هالرقم مسجّل عنا من قبل. سجّل دخولك بدل ما تعمل حساب جديد."),
    ("email_taken", 409, "هالإيميل مستخدم بحساب ثاني."),
    ("otp_send_failed", 503, "ما قدرنا نبعتلك الرمز. جرّب مرة ثانية."),
    ("otp_expired", 422, "الرمز خلصت صلاحيته. اطلب رمز جديد."),
    ("otp_max_attempts", 429, "جرّبت الرمز كثير. اطلب رمز جديد."),
    ("otp_not_found", 404, "ما في رمز لهالرقم. اطلب رمز جديد."),
    ("invalid_credentials", 401, "الرقم أو كلمة السر غلط."),
    ("invalid_reset_token", 422, "طلب تغيير كلمة السر خلص وقته. ابدأ من جديد."),
    # Account (§5)
    ("wrong_password", 403, "كلمة السر الحالية غلط."),
    ("password_unchanged", 422, "كلمة السر الجديدة نفس القديمة. اختار وحدة ثانية."),
    # Checkout (§6.1, §6.2)
    ("package_not_found", 404, "هالباقة مش متوفرة هلأ."),
    ("days_required", 422, "اختار عدد أيام الباقة."),
    ("cliq_unavailable", 409, "الدفع بـ CliQ مش متاح هلأ."),
    ("cliq_jordan_only", 409, "الدفع بـ CliQ بس للأرقام الأردنية."),
    ("cliq_jordan_package", 409, "الدفع بـ CliQ مش متاح لباقات الأردن."),
    ("package_not_supported", 409, "هالباقة ما بتنفع تندفع بـ CliQ."),
    ("cliq_disabled", 409, "الدفع بـ CliQ مش مفعّل على حسابك. تواصل معنا على واتساب."),
    ("currency_unavailable", 503, "الأسعار مش متاحة هلأ. جرّب بعد شوي."),
    ("coupon_invalid", 422, "كود الخصم مش صحيح."),
    ("coupon_expired", 422, "كود الخصم خلصت صلاحيته."),
    ("coupon_used_up", 422, "كود الخصم خلص."),
    ("coupon_customer_limit", 422, "استخدمت هالكود قبل."),
    ("coupon_not_for_package", 422, "كود الخصم ما بيشمل هالباقة."),
    ("coupon_not_for_payment_method", 422, "كود الخصم ما بينفع مع الدفع بـ CliQ."),
    # Orders (§6.5)
    ("order_not_found", 404, "ما لقينا هالطلب."),
    # Notifications inbox (§5.8)
    ("notification_not_found", 404, "ما لقينا هالإشعار."),
]
for code, status, message in E:
    err(code, status, message)

err("validation_failed", 422, "تأكد من الحقول المحددة.", errors={
    "phone": ["رقم الهاتف غير صالح."],
    "email": ["يرجى إدخال بريد إلكتروني صحيح."],
})
err("too_many_requests", 429, "محاولات كثيرة. استنى شوي وجرّب مرة ثانية.", data={"retry_after": 30})
err("too_many_attempts", 429, "محاولات كثيرة. جرّب بعد ربع ساعة.",
    data={"retry_after": 900})
err("otp_cooldown", 429, "استنى شوي قبل ما تطلب رمز جديد.",
    data={"resend_cooldown": 42, "blocked_until": None})
err("otp_blocked", 429, "وقفنا إرسال الرموز لهالرقم مؤقتًا. جرّب بعدين.",
    data={"resend_cooldown": None, "blocked_until": "2026-12-14T10:30:00+00:00"})
err("otp_invalid", 422, "الرمز غلط.", data={"attempts_remaining": 3})
err("cliq_daily_limit", 429, "بتقدر تعمل طلب CliQ واحد باليوم. جرّب بكرا أو تواصل معنا على واتساب.",
    data=OPEN_ORDER)
err("account_has_open_orders", 409,
    "ما بتقدر تحذف حسابك وعندك طلب لسا ما خلص دفعه أو تجهيزه. استنى لحد ما يخلص أو يتلغى، أو تواصل معنا على واتساب.",
    data={"open_orders": [{"id": 1201, "order_number": "JW-20261214-0050",
                           "status": "awaiting_payment"}]})



def json_files(root):
    return {p.relative_to(root).as_posix() for p in root.rglob("*.json")}


if CHECK:
    generated, committed = json_files(OUT), json_files(FIXTURES)
    differ = [n for n in sorted(generated & committed)
              if (OUT / n).read_bytes() != (FIXTURES / n).read_bytes()]
    shutil.rmtree(OUT)
    problems = [f"not generated (hand-only?): {n}" for n in sorted(committed - generated)]
    problems += [f"generated but missing: {n}" for n in sorted(generated - committed)]
    problems += [f"differs from the generator: {n}" for n in differ]
    if problems:
        print("\n".join(problems))
        print("Edit tool/gen_mock_fixtures.py, not the JSON, then run it without --check.")
        sys.exit(1)
    print("ok", len(generated), "files match")
else:
    print("ok", len(json_files(OUT)), "files")
