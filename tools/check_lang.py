"""Check flat hg.Lang.Add tables without executing pull request code."""

import re
import sys
from pathlib import Path

LANG = Path(__file__).resolve().parents[1] / "lua/homigrad/lang"
TOKEN = re.compile(
    r"(?P<skip>\s+|--\[(?P<eq>=*)\[.*?\](?P=eq)\]|(?:--|//)[^\n]*|/\*.*?\*/)"
    r"""|(?P<string>"(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*')"""
    r"|\[(?P<level>=*)\[(?P<long>.*?)\](?P=level)\]"
    r"|hg\.Lang\.Add|.",
    re.DOTALL,
)
FORMAT = re.compile(r"%%|%[-+ #0]*[0-9]*(?:\.[0-9]*)?[cdiouxXeEfgGqs]")


def parse(path):
    source = path.read_text(encoding="utf-8")
    if source.startswith("\ufeff"):
        raise ValueError("UTF-8 BOM is not allowed")

    tokens = (m for m in TOKEN.finditer(source) if m["skip"] is None)
    current = next(tokens, None)

    def take(expected=None):
        nonlocal current
        token = current
        current = next(tokens, None)
        if expected is None:
            if token and token["string"]:
                return token[0][1:-1]
            if token and token["long"] is not None:
                return token["long"]
        elif token and token[0] == expected:
            return expected
        line = source.count("\n", 0, token.start() if token else len(source)) + 1
        raise ValueError(f"line {line}: expected {expected or 'a string'}")

    phrases = {}
    while True:
        take("hg.Lang.Add")
        take("(")
        if take() != path.parent.name:
            raise ValueError(f"expected language {path.parent.name!r}")
        take(",")
        take("{")
        while current and current[0] != "}":
            take("[")
            key = take()
            take("]")
            take("=")
            if not key.startswith(path.stem + ".") or key == path.stem + ".":
                raise ValueError(f"{key!r}: expected prefix {path.stem}. and a key")
            if key in phrases:
                raise ValueError(f"duplicate key {key!r}")
            phrases[key] = take()
            if current and current[0] in (",", ";"):
                take(current[0])
            else:
                break
        take("}")
        take(")")
        if current and current[0] == ";":
            take(";")
        if not current:
            return phrases


def placeholders(value):
    # A literal %% consumes no argument. Order, flags, width and precision matter.
    return [fmt for fmt in FORMAT.findall(value) if fmt != "%%"]


def check(root):
    names = {p.name for code in ("en", "tr") for p in (root / code).glob("*.lua")}
    errors = []
    for name in sorted(names):
        tables = {}
        for code in ("en", "tr"):
            path = root / code / name
            try:
                tables[code] = parse(path)
            except (OSError, ValueError) as exc:
                errors.append(f"{path}: {exc}")
        if len(tables) != 2:
            continue
        en, tr = tables["en"], tables["tr"]
        for key in sorted(en.keys() | tr.keys()):
            if key not in en or key not in tr:
                missing = "en" if key not in en else "tr"
                errors.append(f"{missing}/{name}: missing {key!r}")
            elif placeholders(en[key]) != placeholders(tr[key]):
                errors.append(
                    f"{name}: {key!r}: format mismatch "
                    f"en={placeholders(en[key])} tr={placeholders(tr[key])}"
                )
    for error in errors:
        print(error, file=sys.stderr)
    print(f"Checked {len(names)} phrase file pair(s), {len(errors)} error(s).")
    return int(bool(errors))


if __name__ == "__main__":
    sys.exit(check(LANG))
