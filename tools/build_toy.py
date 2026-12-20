"""Build the offline, read-only Bilibili Toy from a single release's field guide."""

from __future__ import annotations

import argparse
import hashlib
import html
import io
import json
import re
from html.parser import HTMLParser
from pathlib import Path
from zipfile import BadZipFile, ZIP_DEFLATED, ZipFile, ZipInfo


TEMPLATES = Path(__file__).with_name("toy")
PAGES = ("index", "wands", "materials", "spells", "combos", "settings", "updates")
MAX_SIZE = 50_000_000
IDENTIFIER = r"[A-Za-z0-9_-]+"


def _id(value: str) -> str:
    if not re.fullmatch(IDENTIFIER, value):
        raise ValueError(f"Invalid Toy identifier: {value!r}")
    return value


def _image(path: str, assets: set[str]) -> str:
    path = path.removeprefix("../").removeprefix("./")
    if not re.fullmatch(r"assets/(?:[\w-]+/)*[\w-]+\.(?:png|webp)", path, re.ASCII):
        raise ValueError(f"Invalid Toy image: {path!r}")
    assets.add(path)
    return "./" + path


def _route(href: str, lang: str, page: str) -> str:
    if href.startswith("#"):
        return f"#{lang}/{page}/{_id(href[1:])}"
    target, separator, anchor = href.partition("#")
    if target.startswith("spells.html?card="):
        return f"#{lang}/spells/card-{_id(target.split('=', 1)[1])}"
    if not target.endswith(".html") or target[:-5] not in PAGES:
        raise ValueError(f"Unsupported Toy link: {href!r}")
    return f"#{lang}/{target[:-5]}" + ("/" + _id(anchor) if separator else "")


class _Body(HTMLParser):
    """Re-emit only guide markup. Never copy active HTML or arbitrary attributes."""

    tags = frozenset((
        "a article aside b button dd dialog div dl dt em fieldset figcaption figure footer "
        "h1 h2 h3 header i img label legend li main nav noscript ol option p section select "
        "small span strong ul"
    ).split())
    attributes = frozenset((
        "alt aria-current aria-hidden aria-label aria-labelledby autofocus class data-build "
        "data-mod-version data-release-version height id lang loading role type value width"
    ).split())

    def __init__(self, lang: str, page: str, assets: set[str]):
        super().__init__()
        self.lang, self.page, self.assets = lang, page, assets
        self.parts = []

    def handle_starttag(self, tag, attrs):
        if tag not in self.tags:
            raise ValueError(f"Unsupported Toy element <{tag}> in {self.lang}/{self.page}")
        self.parts.append("<" + tag)
        for key, value in attrs:
            if key == "href" and tag == "a":
                value = _route(value, self.lang, self.page)
            elif key == "src" and tag == "img":
                value = _image(value, self.assets)
            elif key not in self.attributes:
                raise ValueError(f"Unsupported Toy attribute: {tag}.{key}")
            self.parts.append(" " + key + (f'="{html.escape(value)}"' if value is not None else ""))
        self.parts.append(">")

    def handle_endtag(self, tag):
        if tag not in self.tags:
            raise ValueError(f"Unsupported Toy element </{tag}>")
        self.parts.append(f"</{tag}>")

    def handle_data(self, data):
        self.parts.append(html.escape(data, quote=False))


def _catalog(raw, lang, assets):
    cards = []
    fields = "id name category rarity tags tagIds effect detailedEffect modeValues fields sources station iconIndex"
    for source in raw["cards"]:
        card = {key: source[key] for key in fields.split()}
        _id(card["id"])
        if "subgroup" in source:
            card["subgroup"] = source["subgroup"]
        if type(card["iconIndex"]) is not int or not 0 <= card["iconIndex"] < 16 * 16:
            raise ValueError("Toy requires the guide's 16 × 16 icon atlas")
        card["recipes"] = []
        for recipe in source["recipes"]:
            ingredients = []
            for material in recipe["ingredients"]:
                item = {key: material[key] for key in ("prefab", "name", "count")}
                item["icon"] = _image(material["icon"], assets)
                if material.get("href") and not material.get("wiki"):
                    item["href"] = _route(material["href"], lang, "spells")
                ingredients.append(item)
            card["recipes"].append({"name": recipe["name"], "station": recipe["station"], "ingredients": ingredients})
        cards.append(card)
    if not cards or len({c["id"] for c in cards}) != len(cards):
        raise ValueError(f"Empty or duplicate Toy catalog entries ({lang})")
    return {"cards": cards, "tags": raw["tags"]}


def _featured(builds, cards, lang, assets):
    en = lang == "en"
    order, draw, slots = (("Non-shuffle", "Spells per cast 1", "Spell slots") if en
                          else ("非乱序", "释放数 1", "法术槽位"))
    wand = _image("assets/azure.webp", assets)
    rows, icons = [], {}
    for number, build in enumerate(builds, 1):
        key = _id(build["id"])
        if key in icons or not build["spells"]:
            raise ValueError(f"Duplicate or empty Toy combo: {key}")
        tiles, links = [], []
        for slot, spell in enumerate(build["spells"], 1):
            card = cards[spell]
            tile = f'<span class="tile" data-icon="{card["iconIndex"]}" aria-hidden="true"></span>'
            tiles.append(tile)
            links.append(
                f'<li><a class="example-spell" href="#{lang}/spells/card-{spell}" data-spell="{spell}">'
                f'<small>{slot:02}</small><span class="example-frame">{tile}</span>'
                f'<span>{html.escape(card["name"])}</span></a></li>'
            )
        icons[key] = "".join(tiles)
        rows.append(
            f'<article id="{key}" class="combo-entry wand-example"><div class="example-heading">'
            f'<small>{number:02}</small><h3>{html.escape(build["name"][int(en)])}</h3></div>'
            f'<div class="example-panel"><div class="example-wand"><img src="{wand}" alt="">'
            f'<div><strong>{order}</strong><span>{draw}</span></div></div>'
            f'<ol class="example-sequence" aria-label="{slots}">{"".join(links)}</ol></div>'
            f'<p class="example-notes">{html.escape(build["notes"][int(en)])}</p></article>'
        )
    return icons, '<section id="featured" class="combo-list">' + "".join(rows) + "</section>"


def _page(source, lang, page, version, assets, icons, combos):
    en = lang == "en"
    title = html.unescape(re.search(r"<title>([^<]+)</title>", source)[1])
    body = re.search(r"<body>(.*?)</body>", source, re.S)[1]
    versions = re.findall(r"<span data-mod-version>v([^<]+)</span>", body)
    if not versions or set(versions) != {version}:
        raise ValueError(f"Toy version mismatch in {lang}/{page}")
    if page == "updates" and re.search(r'data-release-version="([^"]+)"', body)[1] != version:
        raise ValueError(f"Toy release history mismatch ({lang})")
    if page == "combos":
        # Keep just the introduction. The regular site's editor and saved builds are interactive.
        intro, tail = body.split("</section>", 1)
        hint = "Select a spell to view its effects and recipe." if en else "点选组合里的法术卡，可查看效果和制作配方。"
        body = intro.removesuffix("</p>") + f" {hint}</p></section></main>" + tail.split("</main>", 1)[1]
    elif page == "spells":
        body = re.sub(r'<form id="filters"><label class="query">.*?</label>', '<div id="filters">', body, flags=re.S)
        body = re.sub(r'<div class="search-options">.*?</form>', "</div>", body, flags=re.S)
        body = body.replace('<button type="reset">', '<button type="button" id="reset-filters">')
        body = body.replace("图鉴检索", "图鉴筛选").replace("Search the archive", "Filter the archive")
        body = body.replace("搜索和展开", "筛选和展开").replace("search and open", "filter and open")
    elif page == "index":
        label = "Browse spells →" if en else "查看法术图鉴 →"
        body = re.sub(r'<a class="button" href="https://[^"]+">[^<]*</a>', f'<a class="button" href="spells.html">{label}</a>', body)
        body = body.replace("一起探索，随时交流", "联机与模组设置").replace("Explore together, share your discoveries", "Multiplayer and mod settings")
        body = body.replace("欢迎分享卡组，也欢迎通过 GitHub 反馈问题。", "").replace(" Share your builds and report issues on GitHub.", "")
        body = body.replace("具体材料可在图鉴中检索。", "点开图鉴中的法术卡即可查看所需材料。").replace("Search the archive for exact materials.", "Open a card in the archive for exact materials.")
    body = re.sub(r"<script\b[^>]*>.*?</script>", "", body, flags=re.S)
    body = re.sub(r'<a\b[^>]*\bhref="https?://[^"]+"[^>]*>.*?</a>', "", body, flags=re.S)
    body = re.sub(r'<p>\s*·?\s*</p>|<div class="wrap foot">\s*</div>', "", body)
    parser = _Body(lang, page, assets)
    parser.feed(body)
    parser.close()
    body = "".join(parser.parts)
    other, label = ("zh", "中文") if en else ("en", "English")
    picker = f'<a class="language-picker" lang="{other}" href="#{other}/{page}">{label}</a>'
    if body.count("</nav>") < 1:
        raise ValueError(f"Missing Toy navigation in {page}")
    body = body.replace("</nav>", "</nav>" + picker, 1)
    if page == "index":
        body = re.sub(r'(<div [^>]*data-build="([^"]+)"[^>]*>)</div>',
                      lambda match: match[1] + icons[match[2]] + "</div>", body)
    if page == "combos":
        body = body.replace("</main>", combos + "</main>", 1)
    return title, body


def _files(guide, version, guide_hash):
    def read(name):
        return guide.read(name).decode("utf-8-sig").replace("\r", "")

    # Parse only the JSON assignment. Never evaluate or bundle the site's JavaScript.
    featured = re.search(r"window\.featuredBuilds\s*=\s*", read("featured.js"))
    builds, _ = json.JSONDecoder().raw_decode(featured.string, featured.end())
    if not builds:
        raise ValueError("Missing featured builds")
    assets = set()
    data, titles, pages = {}, {}, []
    for lang, prefix, catalog in (("zh", "", "catalog.json"), ("en", "en/", "catalog.en.json")):
        data[lang] = _catalog(json.loads(read(catalog)), lang, assets)
        cards = {card["id"]: card for card in data[lang]["cards"]}
        icons, combos = _featured(builds, cards, lang, assets)
        for page in PAGES:
            route = f"{lang}/{page}"
            titles[route], body = _page(read(prefix + page + ".html"), lang, page, version, assets, icons, combos)
            pages.append(f'<template data-route="{route}">{body}</template>' if pages else f'<div id="guide">{body}</div>')
    index = (
        '<!doctype html>\n<html lang="zh-CN"><head><meta charset="utf-8">'
        '<meta name="viewport" content="width=device-width, initial-scale=1">'
        '<meta name="theme-color" content="#f6f2e8">'
        f'<meta name="spellwoven-release" content="{version}:{guide_hash}">'
        f'<title>{html.escape(titles["zh/index"])}</title><link rel="stylesheet" href="./guide.css">'
        '<script defer src="./guide.js"></script></head><body>' + "".join(pages) + "</body></html>"
    ).encode()
    if len(index) >= 1_000_000:
        raise ValueError("Toy index.html must be smaller than 1 MB")
    css = (TEMPLATES / "guide.css").read_text(encoding="utf-8")
    for reference in re.findall(r'url\(([^)]+)\)', css):
        _image(reference.strip("\"'"), assets)
    indices = {card["iconIndex"] for catalog in data.values() for card in catalog["cards"]}
    for i in sorted(indices):
        css += f'.tile[data-icon="{i}"]{{background-position:{i % 16 / 15:.6%} {i // 16 / 15:.6%}}}\n'
    js = "".join(
        f"const {name}=" + json.dumps(value, ensure_ascii=False, separators=(",", ":"), allow_nan=False) + ";\n"
        for name, value in (("guideData", data), ("titles", titles))
    ) + (TEMPLATES / "guide.js").read_text(encoding="utf-8")
    if re.search(rb"(?:https?:)?//[a-z0-9]", index + css.encode() + js.encode(), re.I):
        raise ValueError("Unexpected external URL in Toy content")
    yield "index.html", index
    yield "guide.css", css.encode()
    yield "guide.js", js.encode()
    if len({path.casefold() for path in assets}) != len(assets):
        raise ValueError("Case-insensitive Toy image path collision")
    for path in sorted(assets):
        raw = guide.read(path)
        if not (raw.startswith(b"\x89PNG\r\n\x1a\n") if path.endswith(".png")
                else raw.startswith(b"RIFF") and raw[8:12] == b"WEBP"):
            raise ValueError(f"Invalid Toy image content: {path}")
        yield path, raw


def build_toy(guide_zip: Path, output_zip: Path, version: str) -> None:
    """Write a new Toy ZIP; never replace a previous artifact or the source guide."""
    if not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", version):
        raise ValueError(f"Invalid Toy release version: {version}")
    try:
        buffer = io.BytesIO()
        source = guide_zip.read_bytes()
        guide_hash = hashlib.sha256(source).hexdigest()
        with ZipFile(io.BytesIO(source)) as guide, ZipFile(buffer, "w") as target:
            if len(guide.namelist()) != len(set(guide.namelist())):
                raise ValueError("Duplicate field-guide ZIP entries")
            for name, content in _files(guide, version, guide_hash):
                target.writestr(ZipInfo(name), content, compress_type=ZIP_DEFLATED, compresslevel=9)
        if buffer.tell() > MAX_SIZE:
            raise ValueError("Toy ZIP exceeds 50 MB")
        output_zip.parent.mkdir(parents=True, exist_ok=True)
        with output_zip.open("xb") as output:
            output.write(buffer.getbuffer())
    except (OSError, BadZipFile, KeyError, IndexError, AttributeError, TypeError) as exc:
        raise RuntimeError(f"Cannot build Toy from {guide_zip}: {exc}") from exc


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--guide", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--version", required=True)
    args = parser.parse_args()
    try:
        build_toy(args.guide, args.output, args.version)
    except (ValueError, RuntimeError) as exc:
        parser.exit(1, f"Toy build failed: {exc}\n")


if __name__ == "__main__":
    main()
