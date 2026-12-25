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

== Architecture Review Protocols
=== Architecture Review 21.12.2026 <architecture-review-breitenmoser>
#table(
  columns: (auto, auto, auto),
  inset: 10pt,
  align: horizon,
  table.header([*Date*], [*Time*], [*Duration*]),
  "21.12.2026", "13:00", "30min",
)

==== Attendees
- Carlo Kirchmeier
- Prof. Dr. Andreas Breitenmoser (Professor for Embedded Systems, IMES Institute for Microelectronics, Embedded Systems and Sensors)
==== Agenda Items
- Architecture Review
==== Feedback
- Zephyr together with MCUboot is a good choice for the project.
- The architecture seems very plausible and well thought out and should now be verified with a proof of concept (#gls("poc", first:false)).
==== Questions
- The architecture itself has little to do with post-quantum cryptography. What is planned in this regard?
  - #gls("rq", first:false)3 will be answered with post-quantum cryptography and the proof of concept will also be using post-quantum cryptography.

==== Suggestions
- It would be a good idea to clarify more where the ideas for this architecture come from and what the related work is.
- Additionally mentioning similar architectures and how they differ from this architecture would be a good idea.

==== Other Notes
- Prof. Dr. Andreas Breitenmoser is willing to support the project further with his expertise and will be available for questions and feedback. He would also be interested in attending the final presentation of the project.

=== Architecture Review 08.01.2027 <architecture-review-tschudi>
#table(
  columns: (auto, auto, auto),
  inset: 10pt,
  align: horizon,
  table.header([*Date*], [*Time*], [*Duration*]),
  "08.01.2027", "14:00", "30min",
)

==== Attendees
- Carlo Kirchmeier
- Dr. Daniel Tschudi (Dozent, INS Institute for Network and Security)
==== Agenda Items
- Architecture Review
==== Feedback
- 
==== Questions
- 

==== Suggestions
- 

==== Other Notes
- 

= Glossary
#print-glossary(glossary-entry-list)

= Bibliography
#bibliography("../bibliography/bibliography.yml", title: none)
