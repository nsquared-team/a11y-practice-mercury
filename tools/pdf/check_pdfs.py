"""Checks what veraPDF can't. Runs in the container: see verify.sh."""
import sys
from pathlib import Path

import pikepdf

from build_pdfs import PASSWORD, PUBLIC, find_all

failures = 0


def check(label, ok):
    global failures
    failures += not ok
    print("  ok  " if ok else "  FAIL", label)


def opens(path, password):
    try:
        pikepdf.open(path, password=password).close()
        return True
    except pikepdf.PasswordError:
        return False


def tag_count(pdf, *tags):
    return len(list(find_all(pdf.Root.StructTreeRoot, *tags)))


good = pikepdf.open(PUBLIC / "accessible/reports/weekly-extraction-summary.pdf")
bad = pikepdf.open(PUBLIC / "reports/weekly-extraction-summary.pdf")

print("Extraction summary, accessible:")
check("has header cells", tag_count(good, "TH") > 0)
check("every chart has alt text", all("/Alt" in f for f in find_all(good.Root.StructTreeRoot, "Figure")))
check("sites table continues onto another page as one table", any(
    len({cell.Pg.objgen for cell in find_all(t, "TH", "TD", "Strong") if "/Pg" in cell}) > 1
    for t in find_all(good.Root.StructTreeRoot, "Table")))

print("Extraction summary, broken:")
check("tagged", bool(bad.Root.MarkInfo.Marked))
check("no header cells (veraPDF does not flag this)", tag_count(bad, "TH", "THead") == 0)
check("same number of table cells as the accessible one",
      tag_count(bad, "TD") == tag_count(good, "TH", "TD"))

print("Personnel report:")
locked = PUBLIC / "reports/personnel-shift-analysis.pdf"
check("will not open without a password", not opens(locked, ""))
check("will not open with the wrong password", not opens(locked, "wrong"))
check("opens with the password", opens(locked, PASSWORD))
with pikepdf.open(locked, password=PASSWORD) as pdf:
    e = pdf.encryption
    check(f"AES-256 (R={e.R}, {e.bits}-bit, {e.stream_method.name})",
          (e.R, e.bits, e.stream_method.name) == (6, 256, "aesv3"))

sys.exit(failures > 0)
