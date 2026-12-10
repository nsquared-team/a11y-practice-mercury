"""Builds the three PDF test files. Runs in the container: see build.sh.

Reads the JSON from export-data.mjs on stdin. Typst lays out and tags each
report as PDF/UA-1; pikepdf then finishes the tags, plants the problems in the
broken copy, and encrypts the personnel report.

What each file is meant to contain is documented in docs/PDF-TEST-FILES.md.
"""
import re
import sys
from io import BytesIO
from pathlib import Path

import pikepdf
import typst
from pikepdf import Array, Dictionary, Name, String

ROOT = Path("/repo")
PUBLIC = ROOT / "public"
PASSWORD = "caloris-4182"


def compile_report(source, data):
    return typst.compile(
        str(ROOT / "tools/pdf" / source),
        root=str(ROOT),
        sys_inputs={"data": data},
        pdf_standards=["ua-1"],
    )


def save(pdf, path, **kwargs):
    target = PUBLIC / path
    target.parent.mkdir(parents=True, exist_ok=True)
    pdf.save(target, **kwargs)
    print("wrote", target.relative_to(ROOT))


# --- Tag tree helpers --------------------------------------------------------

def kids(elem):
    k = elem.get("/K")
    items = k if isinstance(k, Array) else [k]
    return [c for c in items if isinstance(c, Dictionary) and "/S" in c]


def find_all(elem, *tags):
    for child in kids(elem):
        if str(child.S).lstrip("/") in tags:
            yield child
        yield from find_all(child, *tags)


def table_attrs(cell):
    """The cell's /Table attribute dictionary, created if missing."""
    attrs = cell.get("/A")
    items = list(attrs) if isinstance(attrs, Array) else [attrs] if attrs is not None else []
    for a in items:
        if a.get("/O") == Name.Table:
            return a
    new = Dictionary(O=Name.Table)
    cell.A = Array(items + [new])
    return cell.A[-1]


def mark_row_headers(pdf):
    """Make the first cell of each body row a row header.

    Typst only tags header rows. Key metrics has a single body row of values,
    with nothing to name it, so one-row tables are left alone.
    """
    root = pdf.Root.StructTreeRoot
    for t, table in enumerate(find_all(root, "Table")):
        rows = [r for body in find_all(table, "TBody") for r in kids(body)]
        if len(rows) < 2:
            continue
        for r, row in enumerate(rows):
            first, *rest = kids(row)
            first.S = Name.TH
            first.ID = String(f"t{t}r{r}")
            table_attrs(first).Scope = Name.Row
            for cell in rest:
                attrs = table_attrs(cell)
                attrs.Headers = Array([first.ID, *attrs.get("/Headers", [])])

    # Every ID in the tree has to be listed in the root's ID tree.
    by_id = {bytes(c.ID): c for c in find_all(root, "TH", "TD") if "/ID" in c}
    names = Array()
    for key in sorted(by_id):
        names.append(String(key.decode("latin-1")))
        names.append(by_id[key])
    root.IDTree = pdf.make_indirect(Dictionary(Names=names))


# --- Planted problems (broken copy only) --------------------------------------

def drop_chart_alt_text(pdf):
    figures = list(find_all(pdf.Root.StructTreeRoot, "Figure"))
    for figure in figures:
        del figure["/Alt"]
    return len(figures)


def demote_table_headers(pdf):
    """Retag every header cell as data, and remove what pointed at it."""
    root = pdf.Root.StructTreeRoot
    demoted = 0
    for cell in find_all(root, "TH", "TD"):
        demoted += cell.S == Name.TH
        cell.S = Name.TD
        if "/ID" in cell:
            del cell["/ID"]
        attrs = table_attrs(cell)
        for key in ("/Scope", "/Headers"):
            if key in attrs:
                del attrs[key]
    for head in find_all(root, "THead"):
        head.S = Name.TBody
    if "/IDTree" in root:
        del root["/IDTree"]
    return demoted


def hide_document_title(pdf):
    pdf.Root.ViewerPreferences.DisplayDocTitle = False


def unembed_body_font(pdf):
    """Replace the embedded Liberation Sans with a reference to Arial.

    Deleting the font file alone would not do: the text is stored as glyph
    numbers that only mean something to that file, so it would turn to
    gibberish. Re-encode it as plain WinAnsi. Arial has the same character
    widths, so the layout does not move.
    """
    old = {}
    for page in pdf.pages:
        for key, font in page.Resources.Font.items():
            if re.fullmatch(r"/([A-Z]{6}\+)?LiberationSans(-Regular)?", str(font.BaseFont)):
                old[font.objgen] = font
        for xobj in page.Resources.get("/XObject", {}).values():
            assert "/Font" not in xobj.get("/Resources", {}), "text inside a form XObject"
    (type0,) = old.values()

    to_char = read_tounicode(type0.ToUnicode.read_bytes().decode("latin-1"))
    advances = read_widths(type0.DescendantFonts[0])
    widths = [0] * 256
    for cid, char in to_char.items():
        widths[char.encode("cp1252")[0]] = advances[cid]

    arial = pdf.make_indirect(Dictionary(
        Type=Name.Font, Subtype=Name.TrueType, BaseFont=Name.ArialMT,
        Encoding=Name.WinAnsiEncoding, FirstChar=32, LastChar=255,
        Widths=Array(widths[32:]),
        FontDescriptor=pdf.make_indirect(Dictionary(
            Type=Name.FontDescriptor, FontName=Name.ArialMT, Flags=32,
            FontBBox=Array([-665, -325, 2000, 1040]), ItalicAngle=0,
            Ascent=905, Descent=-212, CapHeight=716, StemV=80,
        )),
    ))

    def recode(operand):
        raw = bytes(operand)
        cids = [int.from_bytes(raw[i:i + 2], "big") for i in range(0, len(raw), 2)]
        # Pass bytes: given text, pikepdf would switch to UTF-16 for some characters.
        return String("".join(to_char[c] for c in cids).encode("cp1252"))

    for page in pdf.pages:
        fonts = page.Resources.Font
        swapped = {k for k, f in fonts.items() if f.objgen in old}
        in_swapped, stack, out = False, [], []
        for operands, operator in pikepdf.parse_content_stream(page):
            op, operands = str(operator), list(operands)
            if op == "q":
                stack.append(in_swapped)
            elif op == "Q":
                in_swapped = stack.pop()
            elif op == "Tf":
                in_swapped = str(operands[0]) in swapped
            elif in_swapped and op == "Tj":
                operands = [recode(operands[0])]
            elif in_swapped and op == "TJ":
                operands = [Array([recode(x) if isinstance(x, String) else x for x in operands[0]])]
            out.append((operands, operator))
        page.Contents = pdf.make_stream(pikepdf.unparse_content_stream(out))
        for key in swapped:
            fonts[key] = arial


def read_tounicode(cmap):
    """Glyph number -> character, from a ToUnicode map."""
    char = lambda h: bytes.fromhex(h).decode("utf-16-be")
    out = {}
    for block in re.findall(r"beginbfchar(.*?)endbfchar", cmap, re.S):
        for src, dst in re.findall(r"<(\w+)>\s*<(\w+)>", block):
            out[int(src, 16)] = char(dst)
    for block in re.findall(r"beginbfrange(.*?)endbfrange", cmap, re.S):
        for lo, hi, dst in re.findall(r"<(\w+)>\s*<(\w+)>\s*<(\w+)>", block):
            for n, cid in enumerate(range(int(lo, 16), int(hi, 16) + 1)):
                out[cid] = chr(ord(char(dst)) + n)
    return out


def read_widths(cidfont):
    """Glyph number -> advance width, from a CID font's /W array."""
    out, items = {}, list(cidfont.W)
    while items:
        first, second = int(items.pop(0)), items.pop(0)
        if isinstance(second, Array):
            for n, w in enumerate(second):
                out[first + n] = w
        else:
            w = items.pop(0)
            for cid in range(first, int(second) + 1):
                out[cid] = w
    return out


# --- Build -------------------------------------------------------------------

def main():
    data = sys.stdin.read()

    extraction = compile_report("extraction.typ", data)
    with pikepdf.open(BytesIO(extraction)) as pdf:
        mark_row_headers(pdf)
        save(pdf, "accessible/reports/weekly-extraction-summary.pdf", deterministic_id=True)

        # Same document from here on, with problems added.
        print("  charts without alt text:", drop_chart_alt_text(pdf))
        print("  header cells demoted:", demote_table_headers(pdf))
        hide_document_title(pdf)
        unembed_body_font(pdf)
        pdf.remove_unreferenced_resources()
        save(pdf, "reports/weekly-extraction-summary.pdf", deterministic_id=True)

    with pikepdf.open(BytesIO(compile_report("personnel.typ", data))) as pdf:
        mark_row_headers(pdf)
        # R=6 is AES-256. A user password is the one needed to open the file.
        save(
            pdf, "reports/personnel-shift-analysis.pdf",
            encryption=pikepdf.Encryption(user=PASSWORD, owner=PASSWORD, R=6),
        )


if __name__ == "__main__":
    main()
