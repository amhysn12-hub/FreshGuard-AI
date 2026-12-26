"""Read the Flutter sources for parity checks, never during migration."""
import json
import re
from pathlib import Path
from urllib.parse import urlparse
from urllib.request import url2pathname

FRONTEND = Path(__file__).resolve().parents[2] / "frontend"
SRC = FRONTEND / "lib/src"
EXPORT = SRC / "features/export/models"


def read(path):
    return path.read_text(encoding="utf-8")


def market_codes(key):
    source = read(SRC / "validators/markets.dart")
    body = re.search(rf"const {key} = \[(.*?)\];", source, re.S)[1]
    return re.findall(r"'([A-Z]+)'", body)


def regions():
    source = read(EXPORT / "market_city.dart")
    blocks = re.findall(r"'([A-Z]{2})': \{([^}]*)\}", source)
    result = {}
    for code, block in blocks:
        pairs = re.findall(r'"([^"]+)":\s*"([^"]+)"', block)
        assert len(pairs) == len(block.strip().splitlines())
        result[code] = pairs
    assert set(result) == set(market_codes("countries"))
    return result


def countries():
    config = FRONTEND / ".dart_tool/package_config.json"
    packages = json.loads(read(config))["packages"]
    uri = next(p["rootUri"] for p in packages if p["name"] == "country_picker")
    res = config.parent / url2pathname(urlparse(uri).path) / "lib/src/res"
    en, ar = (
        dict(re.findall(r'"([A-Z]{2})":\s*"([^"]+)"', read(res / f"strings/{lang}.dart")))
        for lang in ("en", "ar")
    )
    codes = re.findall(r'"e164_cc":\s*"(\d+)",\s*"iso2_cc":\s*"([A-Z]{2})"', read(res / "country_codes.dart"))
    phones = {iso: phone for phone, iso in codes}
    return [(iso, en[iso], ar[iso], phones[iso]) for iso in market_codes("countries")]


def products():
    source = read(EXPORT / "export_draft.dart")
    strings = read(SRC / "localization/app_strings.dart")
    names = re.search(r"enum Fruit\s*\{([^;]+);", source)[1]
    path = re.search(r"String get asset => '([^']+)'", source)[1]
    rows = []
    for code in map(str.strip, names.split(",")):
        ar, en = re.search(rf"String get {code} => isArabic \? '([^']+)' : '([^']+)'", strings).groups()
        image = path.replace("$name", code)
        assert (FRONTEND / image).is_file()
        rows.append((code, en, ar, image))
    return rows
