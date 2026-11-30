"""Convert Eldamo XML into the offline Elvish Study lexicon."""
import argparse
import hashlib
import json
import re
import unicodedata
import xml.etree.ElementTree as ET
from pathlib import Path

LANGUAGES = {
    "q": ("Quenya", "Late Quenya"), "s": ("Sindarin", "Sindarin"),
    "nq": ("Quenya", "Neo-Quenya"), "ns": ("Sindarin", "Neo-Sindarin"),
    "eq": ("Quenya", "Early Qenya"), "mq": ("Quenya", "Middle Quenya"),
    "aq": ("Quenya", "Ancient Quenya"), "n": ("Sindarin", "Noldorin"),
    "en": ("Sindarin", "Early Noldorin"), "os": ("Sindarin", "Old Sindarin"),
    "norths": ("Sindarin", "North Sindarin"), "on": ("Sindarin", "Old Noldorin"),
}
NON_PRIMARY = {"neologisms", "secondary", "index"}
UNCERTAIN = "#*^?"


def canonical(word):
    word = word.replace("’", "'").strip()
    return unicodedata.normalize("NFC", re.sub(r"[⁰¹²³⁴⁵⁶⁷⁸⁹]+$", "", word)).casefold()


def convert(root):
    themes = {cat.get("id"): group.get("label") for group in root.findall("./cats/cat-group")
              for cat in group}
    categories = {cat.get("id"): cat.get("label") for cat in root.findall("./cats/cat-group/cat")}
    sources = {source.get("prefix"): source for source in root.findall("source")}

    def primary_reference(ref, spelling):
        citation = ref.get("source", "")
        source = sources.get(citation.partition("/")[0])
        return (
            source is not None and source.get("type") not in NON_PRIMARY
            and canonical(ref.get("v", "")) == canonical(spelling)
            and not any(mark in ref.get("mark", "") for mark in UNCERTAIN + "-")
        )

    entries = []
    for word in root.findall("word"):
        code = word.get("l")
        spelling, meaning, page = (word.get(name, "") for name in ("v", "gloss", "page-id"))
        if code not in LANGUAGES or not spelling or not meaning or not page.isdecimal():
            continue
        language, period = LANGUAGES[code]
        mark = word.get("mark", "")
        references = word.findall("ref")
        direct = [ref.get("source") for ref in references if primary_reference(ref, spelling)]
        if "!" in mark and code in {"nq", "ns"}:
            origin = "Community coinage"
        elif any(symbol in mark for symbol in UNCERTAIN):
            origin = "Community reconstruction"
        elif direct and code not in {"nq", "ns"}:
            origin = "Tolkien-attested"
        else:
            origin = "Unverified"

        forms = []
        if code not in {"nq", "ns"}:
            for ref in references:
                variant = ref.get("v", "")
                inflection = ref.find("inflect")
                if variant and inflection is not None and primary_reference(ref, variant):
                    forms.append(dict(word=variant, grammar=inflection.get("form", "inflected form"),
                                      citation=ref.get("source"), gloss=ref.get("gloss", "")))

        category = word.get("cat", "").split()
        key = category[0] if category else ""
        credit = word.get("created")
        citations = list(dict.fromkeys(direct or [r.get("source") for r in references if r.get("source")]))
        if credit:
            citations.insert(0, f"Community credit in Eldamo: {credit}")
        entries.append(dict(
            language=language, period=period, word=spelling, meaning=meaning,
            theme=themes.get(key, "Other"), category=categories.get(key, ""),
            origin=origin, speech=word.get("speech", ""), citations=citations,
            page=page, mark=mark, forms=forms,
        ))
    return entries


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("xml", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    xml = args.xml.read_bytes()
    root = ET.fromstring(xml)
    entries = convert(root)
    if len(entries) < 5000 or len({entry["page"] for entry in entries}) != len(entries):
        raise ValueError("Unexpected lexicon size or duplicate page IDs")
    payload = dict(version=root.attrib["version"], sha256=hashlib.sha256(xml).hexdigest(),
                   entries=entries)
    args.output.write_text(json.dumps(payload, ensure_ascii=False, separators=(",", ":")) + "\n",
                           encoding="utf-8")
    print(f"Imported {len(entries):,} glossed entries from Eldamo {payload['version']}")


if __name__ == "__main__":
    main()
