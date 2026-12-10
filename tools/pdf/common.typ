// Shared look for the Discover Mercury reports: the site's amber-on-slate
// identity, turned into ink on white paper.

#let ink = rgb("#16202b")
#let ink-dim = rgb("#4a5866")
#let rule = rgb("#c9d1d9")
#let panel = rgb("#f3f5f7")
#let amber = rgb("#ff9e3d") // decoration only: too light for text on white
#let amber-ink = rgb("#8f4a00")
#let mono = "JetBrains Mono"

#let long-date(iso) = {
  let (y, m, d) = iso.split("-").map(int)
  datetime(year: y, month: m, day: d).display("[month repr:long] [day padding:none], [year]")
}

// 12345.6 -> "12,345.6"
#let num(n, digits: 0) = {
  let parts = str(calc.round(float(n), digits: digits)).split(".")
  let int-part = parts.at(0)
  let out = ""
  for (i, c) in int-part.clusters().enumerate() {
    if i > 0 and calc.rem(int-part.len() - i, 3) == 0 { out += "," }
    out += c
  }
  if digits > 0 {
    let frac = if parts.len() > 1 { parts.at(1) } else { "" }
    while frac.len() < digits { frac += "0" }
    out += "." + frac
  }
  out
}

#let report(data, meta, body) = {
  let (y, m, d) = meta.date.split("-").map(int)
  set document(
    title: meta.name + ", " + long-date(meta.date),
    author: data.org,
    description: meta.description,
    date: datetime(year: y, month: m, day: d, hour: 12, minute: 0, second: 0),
  )
  set page(
    paper: "us-letter",
    margin: (x: 0.7in, top: 0.8in, bottom: 0.8in),
    footer: context {
      set text(size: 8pt, fill: ink-dim)
      line(length: 100%, stroke: 0.5pt + rule)
      v(-4pt)
      grid(
        columns: (1fr, auto),
        [#data.org #sym.dot.c #meta.name],
        [Page #counter(page).display() of #counter(page).final().first()],
      )
    },
  )
  // Ligatures off so every glyph maps to one plain character.
  set text(font: "Liberation Sans", size: 10.5pt, fill: ink, lang: "en", region: "US", ligatures: false)
  set par(leading: 0.62em, spacing: 0.9em)
  set table(stroke: none)
  set table.cell(breakable: false)

  show heading: set text(fill: ink)
  show heading.where(level: 1): set text(size: 22pt)
  show heading.where(level: 1): set block(above: 0pt, below: 8pt)
  show heading.where(level: 2): set text(size: 14pt)
  show heading.where(level: 2): set block(above: 22pt, below: 9pt, sticky: true)
  show figure.caption: set text(size: 8.5pt, fill: ink-dim)
  show figure.caption: set align(left)
  show figure: set align(left)
  show figure: set block(above: 16pt)

  // Masthead. The mark is decorative: the name is right beside it.
  block(below: 7pt, {
    place(pdf.artifact(image("/public/mercury-logo.svg", width: 26pt)))
    pad(left: 35pt, top: 3pt, bottom: 2pt, {
      set par(spacing: 6pt)
      par(text(weight: "bold", size: 11pt, data.org))
      par(text(size: 8.5pt, fill: ink-dim, data.colony))
    })
  })
  line(length: 100%, stroke: 2pt + amber)
  v(16pt)

  heading(level: 1, meta.name)
  text(fill: ink-dim)[
    #meta.id #sym.dot.c Report date: #long-date(meta.date) #sym.dot.c
    Runs #meta.schedule
  ]
  v(4pt)
  body
}

// Data tables: one header row, the first column naming each row. Typst tags the
// header row itself; build_pdfs.py marks the first column as row headers.
#let data-table(columns: (), align: (), header: (), rows: (), size: 9pt, inset: (x: 5pt, y: 4.5pt)) = {
  set text(size: size)
  set par(leading: 0.5em)
  table(
    columns: columns,
    align: align,
    inset: inset,
    fill: (_, y) => if y == 0 { panel },
    stroke: (_, y) => if y == 0 { (bottom: 1pt + amber) } else {
      (top: if y == 1 { 1pt + amber }, bottom: 0.5pt + rule)
    },
    table.header(..header.map(h => text(weight: "bold", h))),
    ..rows.flatten(),
  )
}
