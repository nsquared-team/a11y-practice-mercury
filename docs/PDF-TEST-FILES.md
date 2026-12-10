# PDF test files

Three PDFs linked from the Reports page, each with a known result when scanned
against PDF/UA-1. They exist to test AAArdvark's PDF scanning.

| File | Expected result |
|---|---|
| `public/reports/weekly-extraction-summary.pdf` | Fails 3 veraPDF rules (4 checks), plus 1 problem only a person will catch |
| `public/accessible/reports/weekly-extraction-summary.pdf` | Passes: 0 failures |
| `public/reports/personnel-shift-analysis.pdf` | Can't be scanned. One Critical issue: "PDF is password-protected and cannot be scanned" |

Password for the personnel report: `caloris-4182`

Both extraction summaries have the same content and design: 3 pages, 2 charts,
and 3 tables. The only differences are the problems listed below.

## Weekly Extraction Summary (broken)

Published at `/reports/weekly-extraction-summary.pdf`. It is tagged and its text
can be selected, with four planted problems:

| Planted problem | Where | veraPDF rule | Failures |
|---|---|---|---|
| Charts have no alt text | Both charts, pages 1 and 3 | 7.3-1 | 2 |
| A font isn't embedded | Arial, the regular-weight body text on every page | 7.21.4.1-1 | 1 |
| Document title isn't shown in the window title bar | `DisplayDocTitle` is `false` | 7.1-10 | 1 |
| Table header cells aren't marked as headers | All 44 column and row headers in all 3 tables | None: **manual check only** | 0 |

veraPDF totals: 103 rules passed, 3 failed; 16,386 checks passed, 4 failed.

**Why the table headers are manual only:** every header cell is tagged as an
ordinary data cell (`TD`). veraPDF checks that the header cells it finds are set
up properly, but it can't tell that a data cell should have been a header.

## Weekly Extraction Summary (accessible)

Published at `/accessible/reports/weekly-extraction-summary.pdf`.

veraPDF totals: 106 rules passed, 0 failed; 16,305 checks passed, 0 failed.

For manual checks:

- Headings: one H1, then H2 sections, with one H3 under "Extraction rate by
  commodity".
- Tables: column headers in all three. The readings and sites tables also have
  row headers. The sites table runs from page 2 to page 3 and is tagged as a
  single table; its repeated header on page 3 isn't read again.
- Charts: alt text gives the trend and the key values.

## Personnel Shift Analysis (password-protected)

Published at `/reports/personnel-shift-analysis.pdf`, root site only.

- Needs the password to open, not just to edit or print.
- Encrypted with AES-256.
- 2 pages: names, roles, shifts, and certifications. Emails, phone numbers, and
  emergency contacts are left out.
- veraPDF reports that it "appears to be an encrypted PDF file and could not be
  processed".

## Rebuilding and checking

Needs Docker and Node. Nothing is installed outside the container.

```sh
tools/pdf/build.sh     # regenerates all three PDFs in public/
tools/pdf/verify.sh    # runs veraPDF and the checks it can't do
```

- `verify.sh` fails if the accessible file has any failure, the planted table
  problem is missing, or the personnel report opens without its password. It
  prints the broken file's failures for you to compare with the table above.
- The results above are from veraPDF 1.30.4. `verify.sh` uses the latest
  version, so the totals may shift slightly.
- Rebuilding gives identical extraction summaries. The personnel report differs
  each time because encryption uses random keys.

## Odd things that aren't bugs

- The commodity chart and the per-site rates don't add up to each other. They
  come from separate sample data (`src/data/ops.js` and `src/data/sites.js`).
- If you build the site in a US time zone, the Reports page shows each "Last run"
  a day earlier than the PDF. The live site builds in UTC, and its dates match.
