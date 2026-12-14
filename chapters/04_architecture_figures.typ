// Figures for the "Resulting Architecture" section of the architecture chapter.
// The diagrams are drawn with plain Typst primitives (no drawing package).
#import "@preview/glossarium:0.5.10": gls

// Shared colours: the same meaning in every figure.
#let fixed-fill = luma(205)
#let protected-fill = rgb("#cfe2f3")
#let writable-fill = white
#let storage-fill = rgb("#fce5cd")

#let swatch(fill) = box(width: 1.1em, height: 0.9em, fill: fill, stroke: 0.5pt, baseline: 0.1em)

#let legend = {
  set text(size: 8pt)
  grid(
    columns: 4,
    column-gutter: 1.4em,
    [#swatch(fixed-fill) Fixed, no cryptography],
    [#swatch(protected-fill) Protected on every boot],
    [#swatch(writable-fill) Writable by the application],
    [#swatch(storage-fill) Protected storage],
  )
}

#let mcuboot = gls("mcuboot", first: false)

// ---------------------------------------------------------------------------
// Minimal diagram helpers. Coordinates are plain numbers in pt, y grows down.
// Every primitive is placed at the canvas origin and drawn at absolute points.
// ---------------------------------------------------------------------------

#let _p(v) = (v.at(0) * 1pt, v.at(1) * 1pt)
#let _add(a, b) = (a.at(0) + b.at(0), a.at(1) + b.at(1))
#let _sub(a, b) = (a.at(0) - b.at(0), a.at(1) - b.at(1))
#let _mul(a, s) = (a.at(0) * s, a.at(1) * s)
#let _unit(a) = {
  let l = calc.sqrt(a.at(0) * a.at(0) + a.at(1) * a.at(1))
  (a.at(0) / l, a.at(1) / l)
}
// Normal pointing to the left of the direction of travel (on screen).
#let _normal(u) = (u.at(1), -u.at(0))

#let _stroke = 0.6pt
#let _dashed = (thickness: _stroke, dash: "dashed")

// Node box. Its size is measured, so edges can be clipped to its border.
#let _node-box(n) = rect(
  fill: n.at("fill", default: white),
  stroke: n.at("stroke", default: _stroke),
  radius: n.at("radius", default: 3pt),
  inset: n.at("inset", default: 6pt),
  align(center, n.body),
)

// Place content so that the given anchor of it sits on point `at`.
#let _put(at, anchor, body) = context {
  let s = measure(body)
  let (w, h) = (s.width.pt(), s.height.pt())
  let (x, y) = at
  let (dx, dy) = if anchor == "above" { (x - w / 2, y - h) }
    else if anchor == "below" { (x - w / 2, y) }
    else if anchor == "left" { (x - w, y - h / 2) }
    else if anchor == "right" { (x, y - h / 2) }
    else { (x - w / 2, y - h / 2) }
  place(top + left, dx: dx * 1pt, dy: dy * 1pt, body)
}

// Point on the border of node `n` in the direction of `toward`.
#let _clip(n, toward) = {
  let d = _sub(toward, n.at)
  let sx = if d.at(0) != 0 { n.w / 2 / calc.abs(d.at(0)) } else { 1e9 }
  let sy = if d.at(1) != 0 { n.h / 2 / calc.abs(d.at(1)) } else { 1e9 }
  _add(n.at, _mul(d, calc.min(sx, sy)))
}

#let _arrowhead(tip, u, double: false) = {
  let (l, w) = if double { (6.5, 3.4) } else { (5.5, 2.2) }
  let n = _normal(u)
  let base = _sub(tip, _mul(u, l))
  place(top + left, polygon(
    fill: black,
    stroke: none,
    _p(tip),
    _p(_add(base, _mul(n, w))),
    _p(_sub(base, _mul(n, w))),
  ))
}

#let _label(body) = box(fill: white, inset: 1.5pt, body)

// Resolve an edge end: a node name or a point.
#let _end(nodes, e, toward) = if type(e) == str { _clip(nodes.at(e), toward) } else { e }
#let _center(nodes, e) = if type(e) == str { nodes.at(e).at } else { e }

// Draw one edge. Returns (lines, label) so labels can go on top of nodes.
//   from, to: node name or point
//   double: two parallel lines (signature verification)
//   dashed: dashed line
//   bend: offset of the quadratic control point from the midpoint, along the
//         normal to the left of the direction of travel
//   anchor, gap, pos: where the label sits relative to the point at `pos`
#let _edge(nodes, e) = {
  let c1 = _center(nodes, e.from)
  let c2 = _center(nodes, e.to)
  let bend = e.at("bend", default: 0)
  let double = e.at("double", default: false)
  let stroke = if e.at("dashed", default: false) { _dashed } else { _stroke }

  let ctrl = _add(_mul(_add(c1, c2), 0.5), _mul(_normal(_unit(_sub(c2, c1))), bend))
  let p1 = _end(nodes, e.from, if bend != 0 { ctrl } else { c2 })
  let p2 = _end(nodes, e.to, if bend != 0 { ctrl } else { c1 })

  let u = if bend != 0 { _unit(_sub(p2, ctrl)) } else { _unit(_sub(p2, p1)) }
  let stop = _sub(p2, _mul(u, if double { 5.0 } else { 4.0 }))

  let lines = if bend != 0 {
    place(top + left, curve(stroke: stroke, curve.move(_p(p1)), curve.quad(_p(ctrl), _p(stop))))
  } else if double {
    let n = _mul(_normal(u), 1.1)
    place(top + left, line(stroke: stroke, start: _p(_add(p1, n)), end: _p(_add(stop, n))))
    place(top + left, line(stroke: stroke, start: _p(_sub(p1, n)), end: _p(_sub(stop, n))))
  } else {
    place(top + left, line(stroke: stroke, start: _p(p1), end: _p(stop)))
  }
  lines += _arrowhead(p2, u, double: double)

  let label = none
  if e.at("label", default: none) != none {
    let t = e.at("pos", default: 0.5)
    let at = if bend != 0 {
      _add(_add(_mul(p1, (1 - t) * (1 - t)), _mul(ctrl, 2 * t * (1 - t))), _mul(p2, t * t))
    } else {
      _add(_mul(p1, 1 - t), _mul(p2, t))
    }
    let anchor = e.at("anchor", default: "above")
    let gap = e.at("gap", default: 1.0)
    let shift = if anchor == "above" { (0, -gap) } else if anchor == "below" { (0, gap) }
      else if anchor == "left" { (-gap, 0) } else if anchor == "right" { (gap, 0) } else { (0, 0) }
    label = _put(_add(at, shift), anchor, _label(e.label))
  }
  (lines, label)
}

// Self-loop on the left side of a node, entering it from above.
#let _self-loop(nodes, e) = {
  let n = nodes.at(e.node)
  let x = n.at.at(0) - n.w / 2
  let y = n.at.at(1)
  let r = e.at("size", default: 16)
  let p1 = (x, y + 5)
  let p2 = (x, y - 5)
  let k1 = (x - r * 1.5, y + r * 1.1)
  let k2 = (x - r * 1.5, y - r * 1.1)
  let u = _unit(_sub(p2, k2))
  let stop = _sub(p2, _mul(u, 4.0))
  let lines = place(top + left, curve(stroke: _stroke, curve.move(_p(p1)), curve.cubic(_p(k1), _p(k2), _p(stop))))
  lines += _arrowhead(p2, u)
  let label = if e.at("label", default: none) != none {
    _put((x - r * 1.2 - 2, y), "left", _label(e.label))
  }
  (lines, label)
}

// A canvas of fixed size with nodes, edges and free-standing items.
//   nodes: dictionary name -> (at: (x, y), body, fill, stroke, radius, inset)
//   edges: array of edge dictionaries (see _edge), or (loop: true, node, label)
//   below: items drawn before the edges (e.g. lifelines)
//   above: items drawn after the nodes
#let _diagram(width, height, nodes: (:), edges: (), below: (), above: ()) = context {
  let sized = (:)
  for (k, n) in nodes {
    let s = measure(_node-box(n))
    sized.insert(k, n + (w: s.width.pt(), h: s.height.pt()))
  }
  let drawn = edges.map(e => if e.at("loop", default: false) { _self-loop(sized, e) } else { _edge(sized, e) })
  box(width: width * 1pt, height: height * 1pt, {
    for b in below { b }
    for d in drawn { d.at(0) }
    for (k, n) in sized {
      place(top + left, dx: (n.at.at(0) - n.w / 2) * 1pt, dy: (n.at.at(1) - n.h / 2) * 1pt, _node-box(n))
    }
    for d in drawn { d.at(1) }
    for a in above { a }
  })
}

// Figure: boot chain and chain of trust.
#let boot-chain = {
  set text(size: 8pt)
  set par(justify: false)
  block(width: 100%, align(center, stack(
    spacing: 1.2em,
    _diagram(
      400, 125,
      nodes: (
        sel: (at: (25, 22), body: [*Selector*], fill: fixed-fill),
        gen-n: (at: (185, 22), fill: protected-fill, body: align(left)[
          *#mcuboot generation N* \
          boot slot A \
          verifiers, roots, hash function
        ]),
        app: (at: (360, 22), body: [*Application* \ primary slot], fill: writable-fill),
        gen-n1: (at: (185, 100), fill: writable-fill, stroke: _dashed, body: align(left)[
          *#mcuboot generation N+1* \
          boot slot B \
          verifiers, roots, hash function
        ]),
        storage: (at: (360, 100), body: [*Protected storage* \ security version], fill: storage-fill),
      ),
      edges: (
        (from: "sel", to: "gen-n", label: [starts, \ no verification]),
        (from: "gen-n", to: "app", double: true, label: [verifies on \ every boot]),
        (from: "gen-n", to: "gen-n1", double: true, label: [verifies once, \ at installation], anchor: "right", gap: 3),
        (from: "sel", to: "gen-n1", dashed: true, label: [swaps on request], anchor: "left", pos: 0.45, gap: 4),
        (from: "gen-n", to: "storage", dashed: true, label: [checks, raises], anchor: "right", pos: 0.35, gap: 12),
      ),
    ),
    legend,
  )))
}

// Figure: flash layout as a memory map.
#let flash-layout = {
  set text(size: 8pt)
  set par(justify: false)
  let region(name, fill) = table.cell(fill: fill)[*#name*]
  table(
    columns: (9.5em, 1fr, 1fr, 1fr),
    inset: 5pt,
    align: left + horizon,
    table.header([*Region*], [*Content*], [*Written by*], [*Protection*]),
    region([Selector], fixed-fill), [Slot selection, swap, revert. No cryptography and no roots.], [Nobody after commissioning], [Write-protected on every boot (@adr-write-protection)],
    region([Boot slot A], protected-fill), [Active #mcuboot generation with its verifiers, roots and hash function (@adr-roots-in-boot-stage)], [Selector, when swapping], [Write-protected on every boot],
    region([Boot slot B], writable-fill), [Next generation during an update, previous generation afterwards], [Application (download), selector (swap)], [None, verified before activation],
    region([Boot state], protected-fill), [Swap flag, test flag], [Active stage, selector], [Write-protected on every boot],
    region([Application primary slot], writable-fill), [Running application with its confirmation flag], [#mcuboot (swap), application (confirmation)], [None, verified on every boot],
    region([Application secondary slot], writable-fill), [Downloaded application image], [Application], [None, verified before activation],
    table.cell(colspan: 4, inset: 2pt, stroke: none)[],
    region([Protected storage], storage-fill), [Security version, outside the flash in #gls("otp", first: false), fuses or a monotonic counter], [Active stage, after confirmation], [Can only be raised (@prop-revocation)],
  )
}

// Figure: states of the selector.
#let selector-states = {
  set text(size: 8pt)
  set par(justify: false)
  let state(x, y, body) = (at: (x, y), body: body, fill: fixed-fill, inset: 5pt)
  align(center, _diagram(
    442, 170,
    nodes: (
      normal: state(101, 62, [*Normal boot* \ start boot slot A]),
      swap: state(242, 62, [*Swap* \ exchange slots A and B, \ resumed after power loss]),
      test: state(391, 62, [*Test boot* \ start new generation \ with the test flag set]),
      revert: state(391, 145, [*Revert* \ exchange slots back, \ resumed after power loss]),
    ),
    edges: (
      (from: "normal", to: "swap", label: [swap flag set]),
      (from: "swap", to: "test", label: [swap complete]),
      (from: "test", to: "normal", bend: -85, label: [new generation confirmed: test flag cleared], anchor: "center"),
      (from: "test", to: "revert", label: [test flag still set, \ e.g. watchdog reset], anchor: "left", gap: 3),
      (from: "revert", to: "normal", label: [previous generation restored], anchor: "center", pos: 0.45),
      (loop: true, node: "normal", label: [no flag set]),
    ),
  ))
}

// Figure: complete root migration as a sequence diagram.
#let migration-sequence = {
  set text(size: 7.5pt)
  set par(justify: false)

  let actors = (
    [*Signer*],
    [*Application*],
    [*#mcuboot N* \ (old roots)],
    [*Selector*],
    [*#mcuboot N+1* \ (new roots)],
    [*Protected \ storage*],
  )
  let fills = (white, writable-fill, protected-fill, fixed-fill, writable-fill, storage-fill)
  let xs = (17, 71, 167, 265, 365, 428)

  // Rows: each message or step gets its own row.
  let rows = (
    (kind: "phase", body: [1 #h(0.4em) Install the bridge application (@adr-bridge-application)]),
    (kind: "msg", from: 0, to: 1, body: [bridge app]),
    (kind: "step", at: 2, body: [verifies it under the old root \ (old signature), swaps, test boot]),
    (kind: "msg", from: 1, to: 2, body: [confirms itself]),
    (kind: "phase", body: [2 #h(0.4em) Activate the new boot stage (@adr-boot-stage-slots)]),
    (kind: "msg", from: 0, to: 1, body: [#mcuboot N+1]),
    (kind: "msg", from: 1, to: 4, body: [writes it into boot slot B, resets]),
    (kind: "step", at: 2, body: [verifies slot B under the old root]),
    (kind: "msg", from: 2, to: 5, body: [checks the security version], dashed: true),
    (kind: "msg", from: 2, to: 3, body: [swap flag, reset]),
    (kind: "step", at: 3, body: [swaps the slots]),
    (kind: "msg", from: 3, to: 4, body: [starts in test mode]),
    (kind: "step", at: 4, body: [verifies the bridge application \ under the new root (new signature)]),
    (kind: "msg", from: 4, to: 5, body: [raises version], dashed: true),
    (kind: "msg", from: 4, to: 1, body: [clears the test flag, starts the application]),
    (kind: "phase", body: [3 #h(0.4em) Operate under the new root]),
    (kind: "msg", from: 0, to: 1, body: [new root only]),
  )
  let row-height = (phase: 22, msg: 22, step: 30)

  let width = xs.last() + 27
  let head-y = 16
  let nodes = (:)
  for (i, a) in actors.enumerate() {
    nodes.insert("a" + str(i), (at: (xs.at(i), head-y), body: align(center, a), fill: fills.at(i), radius: 2pt, inset: 4pt))
  }

  let edges = ()
  let above = ()
  let y = head-y + 22
  for (j, r) in rows.enumerate() {
    let h = row-height.at(r.kind)
    let mid = y + h / 2
    if r.kind == "phase" {
      above.push(_put(((xs.first() + xs.last()) / 2, mid), "center", rect(
        width: (xs.last() - xs.first()) * 1pt, fill: luma(238), stroke: none, inset: 2.5pt,
        align(center, text(weight: "bold", r.body)),
      )))
    } else if r.kind == "step" {
      nodes.insert("s" + str(j), (at: (xs.at(r.at), mid), body: align(center, r.body), radius: 2pt, inset: 3.5pt, stroke: 0.5pt))
    } else {
      let ly = mid + 4
      edges.push((
        from: (xs.at(r.from), ly), to: (xs.at(r.to), ly),
        dashed: r.at("dashed", default: false), label: r.body, gap: 2.5,
      ))
    }
    y += h
  }
  let end = y + 6

  let lifelines = xs.map(x => place(top + left, line(
    start: _p((x, head-y)), end: _p((x, end)),
    stroke: (paint: luma(150), dash: "dashed", thickness: 0.5pt),
  )))

  align(center, _diagram(width, end, nodes: nodes, edges: edges, below: lifelines, above: above))
}
