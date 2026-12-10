#import "common.typ": *
#let data = json(bytes(sys.inputs.data))
#let r = data.extraction
#show: report.with(data, r)

// ---- Figures ---------------------------------------------------------------
// Print-safe steps of the site's amber / teal / blue, dark enough for paper.
#let hues = (mrc: rgb("#b35c00"), spl: rgb("#00876c"), txl: rgb("#2b5fc7"))
#let dashes = (mrc: "solid", spl: "densely-dashed", txl: "dotted")

#let line-chart(s, w: 511pt, h: 290pt) = {
  let (l, rt, t, b) = (30pt, 92pt, 8pt, 18pt)
  let (pw, ph) = (w - l - rt, h - t - b)
  let top = 150
  let x(i) = l + pw * i / (s.labels.len() - 1)
  let y(v) = t + ph * (1 - v / top)
  let tick(body) = text(size: 7.5pt, fill: ink-dim, body)
  box(width: w, height: h, {
    for v in range(0, top + 1, step: 50) {
      place(dx: l, dy: y(v), line(length: pw, stroke: 0.5pt + rule))
      place(dx: 0pt, dy: y(v) - 2.5pt, box(width: l - 6pt, align(right, tick(str(v)))))
    }
    for (i, lab) in s.labels.enumerate() {
      place(dx: x(i) - 18pt, dy: h - b + 6pt, box(width: 36pt, align(center, tick(lab))))
    }
    for one in s.series {
      let pts = one.values.enumerate().map(((i, v)) => (x(i), y(v)))
      let hue = hues.at(one.key)
      place(curve(
        stroke: (paint: hue, thickness: 2pt, dash: dashes.at(one.key), cap: "round", join: "round"),
        curve.move(pts.first()),
        ..pts.slice(1).map(p => curve.line(p)),
      ))
      let (ex, ey) = pts.last()
      place(dx: ex - 4pt, dy: ey - 4pt, circle(radius: 4pt, fill: hue, stroke: 1.5pt + white))
      place(dx: ex + 8pt, dy: ey - 3pt, text(size: 8.5pt)[#one.label *#one.values.last()*])
    }
  })
}

#let bar-chart(sites, w: 511pt, row: 19pt) = {
  let l = 138pt
  let pw = w - l - 40pt
  let top = calc.max(..sites.map(s => s.rate))
  box(width: w, height: row * sites.len(), {
    for (i, s) in sites.enumerate() {
      let y = row * i
      place(dx: 0pt, dy: y + 6pt, box(width: l - 8pt, align(right, text(size: 8.5pt, s.name))))
      place(dx: l, dy: y + 2pt, rect(width: pw * s.rate / top, height: row - 5.5pt, radius: (right: 3pt), fill: hues.mrc))
      place(dx: l + pw * s.rate / top + 5pt, dy: y + 6pt, text(size: 8.5pt, num(s.rate, digits: 1)))
    }
    place(dx: l, dy: 0pt, line(angle: 90deg, length: row * sites.len(), stroke: 0.5pt + ink-dim))
  })
}

// ---- Derived values --------------------------------------------------------
#let sites = r.sites
#let active = sites.filter(s => s.status == "active")
#let total(list, key) = list.map(s => s.at(key)).sum()
#let count(status) = sites.filter(s => s.status == status).len()
#let pct(a, b) = str(calc.round(100 * a / b)) + "%"
#let ranked = active.sorted(key: s => -s.rate)
#let (best, worst) = (ranked.first(), ranked.last())

#let S = r.series
#let by-key(k) = S.series.find(s => s.key == k)
#let peak(s) = calc.max(..s.values)
#let peak-at(s) = S.labels.at(s.values.position(v => v == peak(s)))
#let low(s) = calc.min(..s.values)
#let low-at(s) = S.labels.at(s.values.position(v => v == low(s)))
// The "climbs to midday, falls to evening" wording below holds only while this does.
#assert(S.series.all(s => peak-at(s) == "12:00" and low-at(s) == "20:00"))

// ---- Report ----------------------------------------------------------------
== Key metrics

#{
  let tile(big, unit, note) = [
    #text(font: mono, size: 19pt, weight: "bold", big)#if unit != none [ #text(size: 10pt, unit)]\
    #text(size: 8.5pt, fill: ink-dim)[#note]
  ]
  table(
    columns: (1fr,) * 4,
    inset: (x: 10pt, y: 5pt),
    fill: panel,
    stroke: (x, y) => (
      left: 3pt + white,
      right: 3pt + white,
      top: if y == 0 { 2pt + amber } else { none },
    ),
    table.header(..([Active sites], [Output today], [Average rate], [Crew on site]).map(t => text(size: 8.5pt, weight: "bold", fill: amber-ink, t))),
    tile([#active.len() of #sites.len()], none, [#count("maintenance") in maintenance, #count("idle") idle, #count("offline") offline]),
    tile(num(total(sites, "progress")), [kg], [#pct(total(sites, "progress"), total(sites, "target")) of the #num(total(sites, "target")) kg daily target]),
    tile(num(total(active, "rate") / active.len(), digits: 1), [kg/h], [Mean of the active sites]),
    tile(str(total(sites, "crew")), none, [Across all #sites.len() sites]),
  )
}

== Extraction rate by commodity

All three commodities follow the same daily cycle. Output climbs from midnight to a
peak at #peak-at(by-key("mrc")), falls to its low at #low-at(by-key("mrc")), and starts to
recover by #S.labels.last(). #by-key("mrc").label leads all day, peaking at #peak(by-key("mrc"))
#S.unit, about twice the peak of #by-key("spl").label.

#figure(
  alt: {
    "Line chart of extraction rate over 24 hours, in kilograms per hour. All three commodities rise from midnight to a peak at 12:00, fall to a low at 20:00, then recover slightly by 22:00. "
    S.series.map(s => s.label + " starts at " + str(s.values.first()) + ", peaks at " + str(peak(s)) + ", and drops to " + str(low(s)) + ".").join(" ")
    " Mercurium is highest throughout, then Solar Platinum, then Thermal Crystals."
  },
  caption: [Extraction rate by commodity over the last 24 hours, in #S.unit. Labels give the #S.labels.last() reading.],
  line-chart(S),
)

=== Readings every two hours

#block(breakable: false, data-table(
  columns: (1.1fr,) + (1fr,) * S.series.len(),
  align: (left,) + (right,) * S.series.len(),
  inset: (x: 5pt, y: 4.4pt),
  header: ([Time],) + S.series.map(s => [#s.label (#S.unit)]),
  rows: S.labels.enumerate().map(((i, t)) => ([#t],) + S.series.map(s => text(font: mono, size: 8.5pt, str(s.values.at(i))))),
))

== All mining sites

Output and target are in kilograms for the current day.

#data-table(
  columns: (1fr,) + (auto,) * 6,
  align: (left, left, left, right, right, right, right),
  inset: (x: 6pt, y: 6pt),
  header: ([Site], [Mineral], [Status], [Rate (kg/h)], [Output (kg)], [Target (kg)], [% of target]),
  rows: sites.map(s => (
    [*#s.name*\ #text(size: 8pt, fill: ink-dim)[#s.id #sym.dot.c #s.location]],
    s.mineral,
    upper(s.status.first()) + s.status.slice(1),
    ..(num(s.rate, digits: 1), num(s.progress), num(s.target), pct(s.progress, s.target)).map(v => text(font: mono, size: 8.5pt, v)),
  )),
)

== Extraction rate by site

#best.name is the fastest of the #active.len() active sites at #num(best.rate, digits: 1) kg/h,
more than three times the rate of #worst.name, the slowest at #num(worst.rate, digits: 1) kg/h.
#assert(best.rate / worst.rate > 3 and best.rate / worst.rate < 4)

#figure(
  alt: {
    "Horizontal bar chart ranking the " + str(active.len()) + " active sites by extraction rate, in kilograms per hour. "
    best.name + " is highest at " + num(best.rate, digits: 1) + ", followed by "
    ranked.slice(1, 4).map(s => s.name + " at " + num(s.rate, digits: 1)).join(", ", last: ", and ")
    ". " + worst.name + " is lowest at " + num(worst.rate, digits: 1) + ". "
    str(active.filter(s => s.rate > 100).len()) + " of the " + str(active.len()) + " sites run above 100."
  },
  caption: [Extraction rate at active sites, in kg/h, highest first.],
  bar-chart(ranked),
)
