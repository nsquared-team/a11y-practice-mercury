#import "common.typ": *
#let data = json(bytes(sys.inputs.data))
#let r = data.personnel
#show: report.with(data, r)

#let everyone = r.shifts.map(s => s.people).flatten()
#let certs(people) = people.map(p => p.certifications).flatten()
#let count(people, status) = certs(people).filter(c => c.status == status).len()

#everyone.len() people work across #r.shifts.len() shifts. Of their
#certs(everyone).len() certifications, #count(everyone, "expiring") are expiring soon and
#count(everyone, "expired") have expired. Both are marked in the tables below.

#for s in r.shifts [
  == #s.name shift

  #s.people.len() people. Certifications expiring soon: #count(s.people, "expiring"). Expired: #count(s.people, "expired").

  #data-table(
    columns: (94pt, 106pt, 1fr),
    align: left,
    size: 8.2pt,
    inset: (x: 4pt, y: 3.4pt),
    header: ([Name], [Role], [Certifications]),
    rows: s.people.map(p => (
      p.name,
      p.role,
      p.certifications.map(c => if c.status == "valid" [#c.name] else [#c.name *(#c.status)*]).join(", "),
    )),
  )
]
