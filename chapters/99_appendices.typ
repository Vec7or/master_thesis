#import "../glossary/glossary.typ": glossary-entry-list
#import "@preview/glossarium:0.5.10": gls, glspl, print-glossary

// = Usage rights
// The same usage rights as for the first project work apply (see below).
// #figure(
//   image("../assets/Usage_Rights.svg", width: 96%),
//   caption: "Usage rights for the first project work",
// )

= Protocols
== Meeting Protocols

=== Meeting 15.12.2026
#table(
  columns: (auto, auto, auto),
  inset: 10pt,
  align: horizon,
  table.header([*Date*], [*Time*], [*Duration*]),
  "15.12.2026", "15:30", "1h",
)

==== Attendees
- Carlo Kirchmeier
- Prof. Dr. Daniel P. Politze
==== Agenda Items
- Status of Project
- Architecture Review
==== Decisions
- Properties of the architecture need to be argued and justified better
  - The thinking process during their derivation needs to be documented more clearly
  - Are there optional properties that could also not be included?
  - A systematic approach needs to be visible
==== Questions
- 
==== Open Issues
#table(
  columns: (auto, auto),
  inset: 10pt,
  align: horizon,
  table.header([*Issue*], [*Responsible*]),
  "Carlo Kirchmeier", "Contact Andreas Breitenmoser and Dani Tschudi for an architecture review (30min Feedback)",
)
==== Next Meeting
#table(
  columns: (auto, auto),
  inset: 10pt,
  align: horizon,
  table.header([*Date*], [*Time*]),
  "19.01.2026", "11:00",
)

= Glossary
#print-glossary(glossary-entry-list)

= Bibliography
#bibliography("../bibliography/bibliography.yml", title: none)
