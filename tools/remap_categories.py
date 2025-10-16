#!/usr/bin/env python3
"""
tools/remap_categories.py

Simple CSV remapper to fix rows where `kategori` is "Lainnya" by inspecting the product name
and applying keyword-based category rules. Also can generate `kode` values when missing.

Input: any CSV with a header row containing at least `nama` and `kategori` (case-insensitive).
Output: CSV with header: kategori,kode,nama,harga_beli,harga_jual,deskripsi,foto_path

Usage examples:
  python tools/remap_categories.py input.csv output.csv
  python tools/remap_categories.py input.csv output.csv --generate-kode

This is intended as a quick helper you can run on Windows PowerShell or any platform with Python.
"""

import argparse
import csv
import re
import sys
from collections import defaultdict
from pathlib import Path

# Keyword -> category mapping (lowercase keywords)
KEYWORD_MAP = {
    "ac": "AC",
    "air conditioner": "AC",
    "kulkas": "Kulkas",
    "refrigerator": "Kulkas",
    "tv": "TV",
    "televisi": "TV",
    "lcd": "TV",
    "led": "TV",
    "mesin cuci": "Mesin Cuci",
    "washing machine": "Mesin Cuci",
    "speaker": "Audio",
    "sound": "Audio",
    "laptop": "Laptop",
    "notebook": "Laptop",
    "kompor": "Kompor",
    "charger": "Aksesoris",
    "headset": "Aksesoris",
}

# Normalise function
def clean_price(value: str) -> str:
    if value is None:
        return ""
    s = str(value).strip()
    if s == "":
        return ""
    # Remove currency symbols, thousands separator, spaces
    s = re.sub(r"[^0-9,.-]", "", s)
    # Replace comma as decimal/thousands heuristics: if comma and dot both exist, remove commas
    if "," in s and "." in s:
        s = s.replace(",", "")
    # If comma exists and no dot, replace comma with dot (decimal) then remove decimals for rupiah
    s = s.replace(",", "")
    # Remove leading + or other chars
    s = s.lstrip("+")
    # Keep only digits
    digits = re.sub(r"[^0-9]", "", s)
    return digits


def detect_delimiter(sample_bytes: bytes) -> str:
    try:
        sample = sample_bytes.decode("utf-8-sig")
    except Exception:
        sample = sample_bytes.decode(errors="ignore")
    sniffer = csv.Sniffer()
    try:
        dialect = sniffer.sniff(sample)
        return dialect.delimiter
    except Exception:
        return ","


def map_category_from_name(name: str) -> str:
    if not name:
        return ""
    n = name.lower()
    for kw, cat in KEYWORD_MAP.items():
        if kw in n:
            return cat
    return ""


def short_prefix(cat: str) -> str:
    if not cat:
        return "PRD"
    # Take alphanum characters, uppercase, first 3
    s = re.sub(r"[^A-Za-z0-9]", "", cat).upper()
    return (s[:3] if len(s) >= 3 else s.ljust(3, "X"))


def generate_unique_code(prefix: str, counter: dict) -> str:
    idx = counter[prefix] + 1
    counter[prefix] = idx
    return f"{prefix}-{idx:04d}"


def main():
    parser = argparse.ArgumentParser(description="Remap categories from product names and generate codes.")
    parser.add_argument("input_csv", help="Input CSV file path")
    parser.add_argument("output_csv", help="Output CSV file path")
    parser.add_argument("--generate-kode", action="store_true", help="Generate kode when missing")
    parser.add_argument("--kode-column", default="kode", help="Name of kode column in input CSV (default: kode)")
    parser.add_argument("--kategori-column", default="kategori", help="Name of kategori column in input CSV (default: kategori)")
    parser.add_argument("--nama-column", default="nama", help="Name of nama column in input CSV (default: nama)")
    parser.add_argument("--dry-run", action="store_true", help="Don't write file, just print summary")

    args = parser.parse_args()

    inp = Path(args.input_csv)
    outp = Path(args.output_csv)

    if not inp.exists():
        print(f"Input file not found: {inp}")
        sys.exit(2)

    raw = inp.read_bytes()
    delimiter = detect_delimiter(raw)

    text = raw.decode("utf-8-sig", errors="replace")
    reader = csv.DictReader(text.splitlines(), delimiter=delimiter)

    rows = list(reader)
    total = len(rows)
    fixed = 0
    generated_codes = 0

    # prepare counters from existing kode values
    prefix_counter = defaultdict(int)
    existing_codes = set()
    for r in rows:
        kode_val = (r.get(args.kode_column) or "").strip()
        if kode_val:
            existing_codes.add(kode_val)
            # try extract prefix and number
            m = re.match(r"([A-Z0-9]+)[- _]?(\d+)$", kode_val.upper())
            if m:
                prefix = m.group(1)[:3]
                num = int(m.group(2))
                if num > prefix_counter[prefix]:
                    prefix_counter[prefix] = num

    out_fields = ["kategori", "kode", "nama", "harga_beli", "harga_jual", "deskripsi", "foto_path"]
    out_rows = []

    for r in rows:
        kategori = (r.get(args.kategori_column) or "").strip()
        nama = (r.get(args.nama_column) or r.get("product") or "").strip()
        kode = (r.get(args.kode_column) or "").strip()
        harga_beli = clean_price(r.get("harga_beli") or r.get("harga beli") or r.get("purchase_price") or "")
        harga_jual = clean_price(r.get("harga_jual") or r.get("harga jual") or r.get("sell_price") or r.get("harga") or "")
        deskripsi = (r.get("deskripsi") or r.get("description") or "").strip()
        foto = (r.get("foto_path") or r.get("foto") or r.get("image") or "").strip()

        changed = False
        if (not kategori) or kategori.lower() == "lainnya":
            mapped = map_category_from_name(nama)
            if mapped:
                kategori = mapped
                changed = True

        if args.generate_kode and not kode:
            prefix = short_prefix(kategori)
            # ensure prefix_counter has prefix
            # make sure generated code doesn't collide
            attempt = generate_unique_code(prefix, prefix_counter)
            while attempt in existing_codes:
                attempt = generate_unique_code(prefix, prefix_counter)
            kode = attempt
            existing_codes.add(kode)
            generated_codes += 1
            changed = True

        if changed:
            fixed += 1

        out_rows.append({
            "kategori": kategori,
            "kode": kode,
            "nama": nama,
            "harga_beli": harga_beli,
            "harga_jual": harga_jual,
            "deskripsi": deskripsi,
            "foto_path": foto,
        })

    if args.dry_run:
        print(f"Total rows: {total}")
        print(f"Rows fixed (kategori/code): {fixed}")
        print(f"Codes generated: {generated_codes}")
        sys.exit(0)

    # write output CSV with utf-8-sig to help Excel
    outp.parent.mkdir(parents=True, exist_ok=True)
    with outp.open("w", encoding="utf-8-sig", newline="") as fh:
        writer = csv.DictWriter(fh, fieldnames=out_fields, quoting=csv.QUOTE_MINIMAL)
        writer.writeheader()
        for r in out_rows:
            writer.writerow(r)

    print(f"Wrote {len(out_rows)} rows to {outp}. Fixed {fixed} rows, generated {generated_codes} codes.")


if __name__ == "__main__":
    main()
