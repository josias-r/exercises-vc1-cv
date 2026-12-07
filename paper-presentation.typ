// ============================================================================
// Fast, Minimum Storage Ray/Triangle Intersection (Möller & Trumbore)
// Full 5-Minute Presentation — Themeable Typst Deck
// Compatible with Typst 0.11+ (zero external package dependencies)
//
// Compile default theme:
//   typst compile paper-presentation.typ
// Compile with a specific theme proposition from themes.typ:
//   typst compile --input theme=nordic-paper paper-presentation.typ
// Available themes:
//   swiss-editorial | nordic-paper | midnight-studio | monochrome-ink |
//   terracotta-warm | slate-teal
// ============================================================================

#import "themes.typ": themes

// Swap theme by changing the default below, or pass `--input theme=<name>`
#let theme-name = sys.inputs.at("theme", default: "terracotta-warm")
#let theme = themes.at(theme-name)
#let c = theme.colors
#let r = theme.radii
#let f = theme.fonts
#let s = theme.strokes
#let ch = theme.chrome

// --- Page & Typography Setup (16:9 Widescreen) ------------------------------
#set page(
  paper: "presentation-16-9",
  margin: (x: 0pt, y: 0pt),
  fill: c.bg,
)

#set text(
  font: f.body,
  size: 16pt,
  fill: c.ink,
)

#set par(leading: 0.65em)

// --- Slide Layout Helper ----------------------------------------------------
#let total-slides = 9

#let slide(
  num,
  section,
  title,
  timing: "",
  body,
) = {
  block(width: 100%, height: 100%, {
    // Top Accent Bar
    place(top + left, rect(width: 100%, height: ch.top-bar-height, fill: c.accent))

    // Header
    place(top + left, dx: 42pt, dy: 22pt, {
      text(size: 10pt, weight: "bold", fill: c.accent, tracking: ch.section-tracking, upper(section))
      v(2pt)
      text(font: f.heading, size: 24pt, weight: "bold", fill: c.ink, title)
    })

    // Subtle divider under header
    place(top + left, dx: 42pt, dy: 85pt, line(length: 100% - 84pt, stroke: s.divider + c.border))

    // Main Content Area
    place(top + left, dx: 42pt, dy: 96pt, box(width: 100% - 84pt, height: 100% - 134pt, body))

    // Footer Bar
    place(bottom + left, dx: 42pt, dy: -14pt, box(width: 100% - 84pt, {
      grid(
        columns: (1fr, auto),
        align: (left, right),
        gutter: 16pt,
        text(size: 9.5pt, fill: c.ink-muted)[Möller & Trumbore — Fast, Minimum Storage Ray/Triangle Intersection],
        text(size: 10pt, weight: "bold", fill: c.ink-soft)[#num / #total-slides],
      )
    }))

    // Progress Bar at very bottom
    let pct = (num / total-slides) * 100%
    place(bottom + left, rect(width: pct, height: ch.progress-bar-height, fill: c.accent))
  })
  if num < total-slides { pagebreak() }
}

// --- Styled Card & Badge Helpers --------------------------------------------
#let card(fill: c.surface, stroke: s.card + c.border, inset: 14pt, radius: r.card, height: auto, body) = {
  rect(
    width: 100%,
    height: height,
    fill: fill,
    stroke: stroke,
    inset: inset,
    radius: radius,
    body,
  )
}

#let badge(bg, fg, label) = {
  box(
    fill: bg,
    inset: (x: 8pt, y: 3pt),
    radius: r.badge,
    text(size: 10.5pt, weight: "bold", fill: fg, label),
  )
}

// --- Pure-Typst Vector Drawing Primitives (Numeric Coordinates in pt) -------
#let pt(p) = (p.at(0) * 1pt, p.at(1) * 1pt)

#let vline(p1, p2, stroke: 1.5pt + c.ink) = {
  place(top + left, line(start: pt(p1), end: pt(p2), stroke: stroke))
}

#let varrow(p1, p2, color: c.ink, width: 1.6pt, head: 7.0, dash: none) = {
  let dx = p2.at(0) - p1.at(0)
  let dy = p2.at(1) - p1.at(1)
  let len = calc.sqrt(dx * dx + dy * dy)
  if len > 0.001 {
    let ux = dx / len
    let uy = dy / len
    let bx = p2.at(0) - head * ux
    let by = p2.at(1) - head * uy
    let hw = head * 0.45
    let left-pt = (bx - hw * uy, by + hw * ux)
    let right-pt = (bx + hw * uy, by - hw * ux)
    let st = if dash != none {
      (paint: color, thickness: width, dash: dash)
    } else {
      width + color
    }
    place(top + left, line(start: pt(p1), end: pt((bx, by)), stroke: st))
    place(top + left, polygon(fill: color, pt(p2), pt(left-pt), pt(right-pt)))
  }
}

#let vdot(p, r: 3.2, fill: c.ink, stroke: none) = {
  place(
    top + left,
    dx: (p.at(0) - r) * 1pt,
    dy: (p.at(1) - r) * 1pt,
    circle(radius: r * 1pt, fill: fill, stroke: stroke),
  )
}

#let vpoly(pts, fill: c.tri-neutral, stroke: 1.4pt + c.ink) = {
  place(top + left, polygon(fill: fill, stroke: stroke, ..pts.map(pt)))
}

#let vlabel(p, body, dx: 0, dy: 0) = {
  place(top + left, dx: (p.at(0) + dx) * 1pt, dy: (p.at(1) + dy) * 1pt, body)
}

#let vaxes(origin, x-len: 100, y-len: 90, z-dx: 42, z-dy: -38, color: c.ink-muted) = {
  varrow(origin, (origin.at(0) + x-len, origin.at(1)), color: color, width: 1.1pt, head: 5.5)
  varrow(origin, (origin.at(0), origin.at(1) - y-len), color: color, width: 1.1pt, head: 5.5)
  varrow(origin, (origin.at(0) + z-dx, origin.at(1) + z-dy), color: color, width: 1.1pt, head: 5.5)
}

// ============================================================================
// SLIDE 1: TITLE SLIDE (0:00 – 0:20)
// ============================================================================
#block(width: 100%, height: 100%, fill: c.surface-dark, {
  // Left accent strip
  place(top + left, rect(width: ch.title-strip-width, height: 100%, fill: c.accent))

  // Left side: Title & Metadata
  place(top + left, dx: 56pt, dy: 82pt, box(width: 475pt, {
    badge(c.surface-dark-elevated, c.accent-on-dark, "5-MINUTE ALGORITHM WALKTHROUGH")
    v(18pt)
    par(leading: 0.55em)[
      #text(font: f.heading, size: 33pt, weight: "bold", fill: c.on-dark)[
        Fast, Minimum Storage\ Ray/Triangle Intersection
      ]
    ]
    v(14pt)
    text(size: 16pt, fill: c.on-dark-soft)[
      A geometric & algebraic walkthrough of the Möller–Trumbore algorithm
    ]
    v(34pt)
    line(length: 120pt, stroke: 2pt + c.accent-on-dark)
    v(18pt)
    text(size: 13pt, fill: c.on-dark-muted)[
      Based on Tomas Möller & Ben Trumbore\
      #emph[Journal of Graphics Tools] 2(1):21–28 (1997)
    ]
  }))

  // Right side: Hero Vector Graphic (Ray piercing a 3D Triangle)
  place(top + right, dx: -44pt, dy: 68pt, {
    box(width: 280pt, height: 310pt, {
      // Soft backdrop glow
      place(top + left, dx: 20pt, dy: 20pt, circle(radius: 120pt, fill: c.accent-on-dark.transparentize(90%)))

      // Ray segment behind triangle (dashed)
      vline((148, 168), (212, 248), stroke: (paint: c.warm-on-dark, thickness: 2pt, dash: "dashed"))

      // Triangle V0, V1, V2
      let v0 = (68, 222)
      let v1 = (224, 178)
      let v2 = (142, 82)
      vpoly((v0, v1, v2), fill: c.accent-on-dark.transparentize(80%), stroke: 2.2pt + c.accent-on-dark)

      // Edge vectors E1, E2
      varrow(v0, v1, color: c.accent-on-dark, width: 2pt, head: 7.5)
      varrow(v0, v2, color: c.accent-on-dark, width: 2pt, head: 7.5)

      // Ray segment in front of triangle
      let orig = (58, 52)
      let hit = (148, 168)
      varrow(orig, (108, 116), color: c.warm-on-dark, width: 2.6pt, head: 8.5)
      vline((104, 111), hit, stroke: 2.6pt + c.warm-on-dark)

      // Key points
      vdot(orig, r: 4.5, fill: c.warm-on-dark)
      vdot(hit, r: 5.0, fill: c.alert-on-dark, stroke: 1.5pt + c.on-dark)
      vdot(v0, r: 4.0, fill: c.on-dark)
      vdot(v1, r: 4.0, fill: c.on-dark)
      vdot(v2, r: 4.0, fill: c.on-dark)

      // Labels
      vlabel(orig, dx: -16, dy: -20, text(size: 13pt, weight: "bold", fill: c.warm-on-dark)[$O$])
      vlabel((92, 76), text(size: 13pt, weight: "bold", fill: c.warm-on-dark)[$D$])
      vlabel(v0, dx: -24, dy: 4, text(size: 13pt, weight: "bold", fill: c.on-dark)[$V_0$])
      vlabel(v1, dx: 8, dy: -6, text(size: 13pt, weight: "bold", fill: c.on-dark)[$V_1$])
      vlabel(v2, dx: 6, dy: -16, text(size: 13pt, weight: "bold", fill: c.on-dark)[$V_2$])
      vlabel(hit, dx: 10, dy: -8, text(size: 12pt, weight: "bold", fill: c.alert-on-dark)[$(t, u, v)$])
    })
  })

  // Slide 1 footer
  place(bottom + right, dx: -42pt, dy: -16pt, text(size: 10pt, fill: c.on-dark-muted)[1 / #total-slides])
})
#pagebreak()

// ============================================================================
// JOKE SLIDE A: "fin."
// ============================================================================
#block(width: 100%, height: 100%, fill: black, {
  place(center + horizon, text(font: ("Charter", "Georgia"), size: 52pt, style: "italic", fill: white)[fin.])
})
#pagebreak()

// ============================================================================
// JOKE SLIDE B: Strikethrough "fin." + Let's do the math!
// ============================================================================
#block(width: 100%, height: 100%, fill: black, {
  place(
    center + horizon,
    strike(stroke: 2.5pt + c.accent-on-dark)[
      #text(font: ("Charter", "Georgia"), size: 52pt, style: "italic", fill: white)[fin.]
    ],
  )
  place(
    center + horizon,
    dy: 58pt,
    text(font: f.body, size: 18pt, fill: c.on-dark-soft)[Just kidding — let's do the math!],
  )
})
#pagebreak()

// ============================================================================
// SLIDE 2: MOTIVATION & MEMORY SAVINGS (0:20 – 0:55)
// ============================================================================
#slide(2, "Motivation", "Why Rethink Ray/Triangle Intersection?", timing: "0:20 – 0:55", {
  grid(
    columns: (1.05fr, 0.95fr),
    gutter: 24pt,

    // Left column: Comparison cards
    stack(
      spacing: 12pt,
      card(fill: c.surface, stroke: s.card + c.border, inset: 12pt, {
        badge(c.alert-soft, c.alert, "TRADITIONAL APPROACH")
        v(6pt)
        text(size: 13.5pt)[
          1. Intersect ray with the triangle's *supporting plane*.
          2. Test if the hit point lies *inside the triangle edges*.
        ]
        v(6pt)
        text(size: 12.5pt, fill: c.alert, weight: "bold")[
          Drawback: Must store a plane equation $(N, d)$ per triangle — or recompute it on every ray test.
        ]
      }),
      card(fill: c.accent-soft, stroke: s.accent + c.accent, inset: 12pt, {
        badge(c.accent, c.on-accent, "MÖLLER–TRUMBORE (1997)")
        v(6pt)
        text(size: 13.5pt)[
          - Solve directly for distance $t$ and barycentric coordinates $(u, v)$ in *one unified step*.
          - *Zero preprocessing* and *zero extra storage* — only the three vertices $V_0, V_1, V_2$ are stored.
          - Free $(u, v)$ coordinates for texture mapping, normal interpolation, and shading.
        ]
      }),
    ),

    // Right column: Visual memory & pipeline graphic
    card(fill: c.surface, inset: 14pt, {
      text(size: 14pt, weight: "bold", fill: c.ink)[Storage Footprint per Triangle Mesh]
      v(12pt)
      stack(
        spacing: 10pt,
        stack(
          spacing: 5pt,
          text(size: 11.5pt, weight: "bold", fill: c.ink-soft)[Traditional (Vertices + Plane Eq.)],
          grid(
            columns: (1.55fr, 1fr),
            gutter: 5pt,
            rect(
              width: 100%,
              height: 28pt,
              radius: r.bar,
              fill: c.secondary-soft,
              stroke: 1pt + c.secondary,
              align(center + horizon, text(size: 11pt, weight: "bold", fill: c.secondary)[Vertices $V_0, V_1, V_2$]),
            ),
            rect(
              width: 100%,
              height: 28pt,
              radius: r.bar,
              fill: c.alert-soft,
              stroke: 1pt + c.alert,
              align(center + horizon, text(size: 11pt, weight: "bold", fill: c.alert)[Plane $(N, d)$]),
            ),
          ),
        ),
        stack(
          spacing: 5pt,
          text(size: 11.5pt, weight: "bold", fill: c.accent)[Möller–Trumbore (Minimal Storage)],
          grid(
            columns: (1.55fr, 1fr),
            gutter: 5pt,
            rect(
              width: 100%,
              height: 28pt,
              radius: r.bar,
              fill: c.accent-soft,
              stroke: s.accent + c.accent,
              align(center + horizon, text(size: 11pt, weight: "bold", fill: c.accent)[Vertices $V_0, V_1, V_2$ only]),
            ),
            rect(
              width: 100%,
              height: 28pt,
              radius: r.bar,
              fill: none,
              stroke: (paint: c.accent, thickness: 1.2pt, dash: "dashed"),
              align(center + horizon, text(size: 11pt, weight: "bold", fill: c.accent)[25%–50% Saved!]),
            ),
          ),
        ),
        text(size: 10.5pt, fill: c.ink-muted)[
          Savings scale with vertex sharing across large triangle meshes.
        ],
      )

      v(6pt)
      line(length: 100%, stroke: 0.7pt + c.border)
      v(8pt)
      grid(
        columns: (1fr, 1fr),
        gutter: 10pt,
        align: center,
        [
          #text(size: 22pt, weight: "bold", fill: c.accent)[25–50%] \
          #text(size: 10.5pt, fill: c.ink-muted)[Mesh memory reduction]
        ],
        [
          #text(size: 22pt, weight: "bold", fill: c.secondary)[0 bytes] \
          #text(size: 10.5pt, fill: c.ink-muted)[Extra per-triangle cache]
        ],
      )
    }),
  )
})

// ============================================================================
// SLIDE 3: MATHEMATICAL FORMULATION (0:55 – 1:30)
// ============================================================================
#slide(3, "Formulation", "Setting Up the Linear System", timing: "0:55 – 1:30", {
  grid(
    columns: (1.15fr, 0.85fr),
    gutter: 24pt,

    // Left: Equations step by step
    stack(
      spacing: 9pt,
      card(inset: 10pt, {
        text(size: 11.5pt, weight: "bold", fill: c.warm)[1. Parametric Ray]
        v(2pt)
        align(center, text(size: 15pt)[$R(t) = O + t D$])
        text(
          size: 11.5pt,
          fill: c.ink-muted,
        )[Origin $O$, normalized direction $D$, signed distance $t$ ($t >= 0$ for forward hits).]
      }),
      card(inset: 10pt, {
        text(size: 11.5pt, weight: "bold", fill: c.accent)[2. Barycentric Point on Triangle]
        v(2pt)
        align(center, text(size: 15pt)[$T(u, v) = (1 - u - v) V_0 + u V_1 + v V_2$])
        align(center, text(size: 12pt, fill: c.ink-soft)[
          Inside triangle #h(4pt) $<==>$ #h(4pt) $u >= 0, #h(8pt) v >= 0, #h(8pt) u + v <= 1$
        ])
      }),
      card(fill: c.secondary-soft, stroke: s.accent + c.secondary, inset: 10pt, {
        text(size: 11.5pt, weight: "bold", fill: c.secondary)[3. Equate $R(t) = T(u, v)$ & Rearrange]
        v(4pt)
        align(center, text(size: 13.5pt, context {
          let mat-m = $mat(
            delim: "[",
            column-gap: #0.8em,
            row-gap: #0.15em,
            bar.v, bar.v, bar.v;
            -D, V_1 - V_0, V_2 - V_0;
            bar.v, bar.v, bar.v
          )$
          let inner-m = $mat(
            delim: #none,
            column-gap: #0.8em,
            row-gap: #0.15em,
            bar.v, bar.v, bar.v;
            -D, V_1 - V_0, V_2 - V_0;
            bar.v, bar.v, bar.v
          )$
          let w-mat = measure(mat-m).width
          let w-inner = measure(inner-m).width
          let pad = (w-mat - w-inner) / 2
          let w1 = measure($mat(delim: #none, -D)$).width
          let w2 = measure($mat(delim: #none, V_1 - V_0)$).width
          let w3 = measure($mat(delim: #none, V_2 - V_0)$).width
          let gap = (w-inner - w1 - w2 - w3) / 2
          let w-t = measure($O - V_0$).width

          grid(
            columns: (auto, auto, auto, auto),
            column-gutter: 5pt,
            row-gutter: (2pt, 4pt),
            align: (_, row) => if row == 0 { center + horizon } else { center + top },
            mat-m, $vec(delim: "[", t, u, v)$, $=$, $O - V_0$,
            grid(
              columns: (pad, w1, gap, w2, gap, w3, pad),
              align: center,
              [],
              [],
              [],
              $underbrace(#box(height: 0pt, width: w2 - 2pt), #text(size: 11.5pt, fill: c.accent)[$E_1$])$,
              [],
              $underbrace(#box(height: 0pt, width: w3 - 2pt), #text(size: 11.5pt, fill: c.accent)[$E_2$])$,
              [],
            ),
            [],
            [],
            $underbrace(#box(height: 0pt, width: w-t), #text(size: 11.5pt, fill: c.secondary)[$T$])$,

            $underbrace(#box(height: 0pt, width: w-mat), #text(size: 11.5pt, fill: c.ink, weight: "bold")[$M$])$,
            [],
            [],
            [],
          )
        }))
      }),
    ),

    // Right: Diagram of Ray & Triangle edges
    card(fill: c.surface, {
      text(size: 13pt, weight: "bold", fill: c.ink)[Ray & Triangle Geometry]
      v(4pt)
      box(width: 100%, height: 245pt, {
        let v0 = (48, 195)
        let v1 = (232, 182)
        let v2 = (128, 62)
        let hit = (138, 146)
        let orig = (36, 36)

        // Triangle fill
        vpoly((v0, v1, v2), fill: c.tri-accent, stroke: 1.5pt + c.accent)

        // Edge vectors E1 and E2
        varrow(v0, v1, color: c.accent, width: 2.2pt, head: 7.5)
        varrow(v0, v2, color: c.accent, width: 2.2pt, head: 7.5)

        // T vector (O - V0)
        varrow(v0, orig, color: c.secondary, width: 1.6pt, head: 6.5, dash: "dashed")

        // Ray R(t)
        varrow(orig, (95, 100), color: c.warm, width: 2.4pt, head: 8.0)
        vline((92, 97), hit, stroke: 2.4pt + c.warm)
        vline(hit, (182, 194), stroke: (paint: c.warm, thickness: 1.5pt, dash: "dashed"))

        // Vertices & hit
        vdot(v0, r: 3.8, fill: c.ink)
        vdot(v1, r: 3.8, fill: c.ink)
        vdot(v2, r: 3.8, fill: c.ink)
        vdot(orig, r: 4.2, fill: c.warm)
        vdot(hit, r: 4.5, fill: c.alert, stroke: 1.5pt + c.surface)

        // Labels
        vlabel(v0, dx: -18, dy: 5, text(size: 12pt, weight: "bold")[$V_0$])
        vlabel(v1, dx: 6, dy: -6, text(size: 12pt, weight: "bold")[$V_1$])
        vlabel(v2, dx: 6, dy: -12, text(size: 12pt, weight: "bold")[$V_2$])
        vlabel((86, 198), text(size: 11.5pt, weight: "bold", fill: c.accent)[$E_1 = V_1 - V_0$])
        vlabel((66, 120), text(size: 12pt, weight: "bold", fill: c.accent)[$E_2$])
        vlabel((18, 108), text(size: 11.5pt, weight: "bold", fill: c.secondary)[$T$])
        vlabel(orig, dx: -16, dy: -16, text(size: 12pt, weight: "bold", fill: c.warm)[$O$])
        vlabel((74, 56), text(size: 12pt, weight: "bold", fill: c.warm)[$D$])
        vlabel(hit, dx: 8, dy: -10, text(size: 11.5pt, weight: "bold", fill: c.alert)[$T(u, v)$])
      })
    }),
  )
})

// ============================================================================
// SLIDE 4: GEOMETRIC INTUITION — 3-STAGE TRANSFORMATION (1:30 – 2:15)
// ============================================================================
#slide(4, "Geometric Intuition", "Change of Basis: Moving to the Unit Triangle", timing: "1:30 – 2:15", {
  text(size: 13.5pt, fill: c.ink-soft)[
    Solving $M [t, u, v]^T = O - V_0$ is geometrically equivalent to *translating* the triangle to the origin and *transforming* it via $M^(-1)$ into a unit right triangle in the $(u, v)$ plane with the ray aligned along the $t$-axis:
  ]
  v(6pt)

  // 3-panel vector graphic recreating Figure 1 of Möller & Trumbore
  card(inset: 12pt, {
    align(center, box(width: 636pt, height: 194pt, {
      // --- PANEL 1: Original Space ---
      let o1 = (24, 166)
      vlabel((14, 0), badge(c.secondary-soft, c.secondary, "1. Original World Space"))
      vaxes(o1, x-len: 130, y-len: 115, z-dx: 96, z-dy: -80)

      let p1v0 = (56, 144)
      let p1v1 = (130, 122)
      let p1v2 = (94, 66)
      let p1orig = (44, 32)
      let p1hit = (94, 110)

      vline(p1hit, (140, 184), stroke: (paint: c.warm, thickness: 1.5pt, dash: "dashed"))
      vpoly((p1v0, p1v1, p1v2), fill: c.tri-neutral, stroke: 1.6pt + c.ink)
      varrow(p1orig, (72, 74), color: c.warm, width: 2pt, head: 7.0)
      vline((70, 71), p1hit, stroke: 2pt + c.warm)
      vdot(p1orig, r: 3.5, fill: c.warm)
      vdot(p1hit, r: 3.5, fill: c.alert)

      vlabel(p1v0, dx: 2, dy: 6, text(size: 10.5pt, weight: "bold")[$V_0$])
      vlabel(p1v1, dx: 4, dy: -4, text(size: 10.5pt, weight: "bold")[$V_1$])
      vlabel(p1v2, dx: 4, dy: -12, text(size: 10.5pt, weight: "bold")[$V_2$])
      vlabel((68, 42), text(size: 11pt, weight: "bold", fill: c.warm)[$D$])

      // Transition Arrow 1 -> 2
      varrow((168, 100), (214, 100), color: c.accent, width: 2.2pt, head: 8.0)
      vlabel((170, 78), text(size: 11pt, weight: "bold", fill: c.accent)[$-V_0$])

      // --- PANEL 2: Translated to Origin ---
      let o2 = (242, 166)
      vlabel((230, 0), badge(c.accent-soft, c.accent, "2. Translate by −V₀"))
      vaxes(o2, x-len: 130, y-len: 115, z-dx: 96, z-dy: -80)

      let p2v0 = o2
      let p2v1 = (316, 144)
      let p2v2 = (280, 88)
      let p2orig = (230, 52)
      let p2hit = (280, 132)

      vline(p2hit, (316, 190), stroke: (paint: c.warm, thickness: 1.5pt, dash: "dashed"))
      vpoly((p2v0, p2v1, p2v2), fill: c.tri-accent, stroke: 1.6pt + c.accent)
      varrow(p2orig, (258, 96), color: c.warm, width: 2pt, head: 7.0)
      vline((256, 93), p2hit, stroke: 2pt + c.warm)
      vdot(p2orig, r: 3.5, fill: c.warm)
      vdot(p2hit, r: 3.5, fill: c.alert)

      vlabel(p2orig, dx: -44, dy: -6, text(size: 10.5pt, weight: "bold", fill: c.warm)[$O - V_0$])
      vlabel(p2v1, dx: 4, dy: -4, text(size: 10.5pt, weight: "bold", fill: c.accent)[$E_1$])
      vlabel(p2v2, dx: 4, dy: -12, text(size: 10.5pt, weight: "bold", fill: c.accent)[$E_2$])

      // Transition Arrow 2 -> 3
      varrow((388, 100), (434, 100), color: c.secondary, width: 2.2pt, head: 8.0)
      vlabel((396, 76), text(size: 11.5pt, weight: "bold", fill: c.secondary)[$M^(-1)$])

      // --- PANEL 3: Unit Triangle Space ---
      let o3 = (464, 166)
      vlabel((452, 0), badge(c.warm-soft, c.warm, "3. Unit Triangle Space"))
      vaxes(o3, x-len: 140, y-len: 115, z-dx: 96, z-dy: -80)

      // Unit triangle in (u, v) plane
      let p3v0 = o3
      let p3v1 = (568, 166)
      let p3v2 = (518, 121)
      let p3orig = (496, 42)
      let p3hit = (496, 152)

      vline(p3hit, (496, 190), stroke: (paint: c.warm, thickness: 1.5pt, dash: "dashed"))
      vpoly((p3v0, p3v1, p3v2), fill: c.tri-warm, stroke: 1.8pt + c.warm)
      varrow(p3orig, (496, 98), color: c.warm, width: 2.2pt, head: 7.5)
      vline((496, 94), p3hit, stroke: 2.2pt + c.warm)
      vdot(p3orig, r: 3.8, fill: c.warm)
      vdot(p3hit, r: 4.0, fill: c.alert, stroke: 1pt + c.surface)

      vlabel(p3orig, dx: 6, dy: -8, text(size: 9.5pt, weight: "bold", fill: c.ink)[$M^(-1)(O - V_0) = (t, u, v)$])
      vlabel((452, 44), text(size: 11pt, weight: "bold", fill: c.ink-muted)[$t$])
      vlabel((598, 170), text(size: 11pt, weight: "bold", fill: c.ink-muted)[$u$])
      vlabel((562, 78), text(size: 11pt, weight: "bold", fill: c.ink-muted)[$v$])
      vlabel(p3v1, dx: -3, dy: 5, text(size: 9pt, weight: "bold", fill: c.warm)[$1$])
      vlabel(p3v2, dx: -10, dy: -12, text(size: 9pt, weight: "bold", fill: c.warm)[$1$])
      vlabel(p3hit, dx: 6, dy: -9, text(size: 10pt, weight: "bold", fill: c.alert)[$(0, u, v)$])
    }))
  })

  v(10pt)
  align(center, text(size: 11pt, fill: c.ink-soft)[
    *Key Insight:* Unlike Arenberg (1988), $M = [-D, E_1, E_2]$ uses the *ray direction $D$* instead of the triangle normal — avoiding normal storage entirely.
  ])
})

// ============================================================================
// SLIDE 5: ALGEBRAIC SOLUTION VIA CRAMER'S RULE (2:15 – 3:00)
// ============================================================================
#slide(5, "Algebraic Derivation", "Solving Directly with Cramer's Rule", timing: "2:15 – 3:00", {
  grid(
    columns: (1fr, 1fr),
    gutter: 20pt,

    // Left: Cramer's Rule + Triple Product Identity
    stack(
      spacing: 12pt,
      card(inset: 14pt, {
        badge(c.secondary-soft, c.secondary, "STEP A — CRAMER'S RULE")
        v(6pt)
        text(size: 13.5pt)[
          $
            vec(delim: "[", t, u, v) = frac(1, mat(delim: "|", gap: #0.5em, -D, E_1, E_2)) vec(
              delim: "[",
              mat(delim: "|", gap: #0.5em, T, E_1, E_2),
              mat(delim: "|", gap: #0.5em, -D, T, E_2),
              mat(delim: "|", gap: #0.5em, -D, E_1, T)
            )
          $
        ]
      }),
      card(inset: 14pt, {
        badge(c.warm-soft, c.warm, "STEP B — SCALAR TRIPLE PRODUCT")
        v(6pt)
        text(size: 13pt)[Recall the $3 times 3$ determinant identity:]
        v(2pt)
        align(center, text(size: 14pt)[
          $|A, B, C| = -(A times C) dot B = -(C times B) dot A$
        ])
        v(4pt)
        text(size: 12pt, fill: c.ink-muted)[
          Applying this rewrites all four determinants using only *two* cross products!
        ]
      }),
    ),

    // Right: Factored final form with P and Q highlighted
    card(fill: c.surface-dark, stroke: s.card + c.border-dark, inset: 16pt, {
      badge(c.surface-dark-elevated, c.accent-on-dark, "STEP C — FACTORED CLOSED FORM")
      v(8pt)
      text(size: 14.5pt, fill: c.on-dark)[
        $
          vec(delim: "[", t, u, v) = frac(1, (D times E_2) dot E_1) vec(
            delim: "[",
            (T times E_1) dot E_2,
            (D times E_2) dot T,
            (T times E_1) dot D
          )
        $
      ]
      v(6pt)
      line(length: 100%, stroke: 0.8pt + c.border-dark)
      v(6pt)
      text(size: 15.5pt, fill: c.on-dark, weight: "bold")[
        $
          vec(delim: "[", t, u, v) = frac(1, #text(fill: c.accent-on-dark)[$P$] dot E_1) vec(delim: "[", #text(fill: c.warm-on-dark)[$Q$] dot E_2, #text(fill: c.accent-on-dark)[$P$] dot T, #text(fill: c.warm-on-dark)[$Q$] dot D)
        $
      ]
      v(10pt)
      grid(
        columns: (1fr, 1fr),
        gutter: 10pt,
        rect(width: 100%, fill: c.surface-dark-elevated, radius: r.inner, inset: 10pt, stroke: 1pt + c.accent-on-dark, {
          align(center, text(size: 14pt, fill: c.accent-on-dark, weight: "bold")[$P = D times E_2$])
          align(center, text(size: 10.5pt, fill: c.on-dark-soft)[Reused for $det$ and $u$])
        }),
        rect(width: 100%, fill: c.surface-dark-elevated, radius: r.inner, inset: 10pt, stroke: 1pt + c.warm-on-dark, {
          align(center, text(size: 14pt, fill: c.warm-on-dark, weight: "bold")[$Q = T times E_1$])
          align(center, text(size: 10.5pt, fill: c.on-dark-soft)[Reused for $v$ and $t$])
        }),
      )
    }),
  )
})

// ============================================================================
// SLIDE 6: STEP-BY-STEP ALGORITHM & EARLY EXITS (3:00 – 3:50)
// ============================================================================
#slide(6, "Algorithm Walkthrough", "Lazy Evaluation & Barycentric Early Exits", timing: "3:00 – 3:50", {
  grid(
    columns: (1.28fr, 0.72fr),
    gutter: 20pt,

    // Left: Visual Pipeline Flowchart (Steps 1 -> 5)
    card(inset: 12pt, {
      text(size: 12.5pt, weight: "bold", fill: c.ink)[Execution Pipeline (Culling Branch — Zero Division Until Hit)]
      v(6pt)
      box(width: 100%, height: 252pt, {
        let step-box(y, num, title, eq, fill: c.surface-alt, border: c.border, dark: false) = {
          let title-col = if dark { c.on-accent } else { c.ink }
          let eq-col = if dark { c.on-accent } else { c.ink-soft }
          let circ-bg = if dark { c.on-accent } else { c.ink }
          let circ-fg = if dark { c.accent } else { c.surface }
          place(top + left, dx: 0pt, dy: y * 1pt, rect(
            width: 268pt,
            height: 42pt,
            radius: r.inner,
            fill: fill,
            stroke: 1.2pt + border,
            inset: (x: 10pt, y: 0pt),
            align(horizon, grid(
              columns: (20pt, 1fr),
              column-gutter: 8pt,
              align: (center + horizon, left + horizon),
              circle(radius: 9.5pt, inset: 0pt, fill: circ-bg, align(
                center + horizon,
                text(
                  size: 9.5pt,
                  weight: "bold",
                  fill: circ-fg,
                  top-edge: "cap-height",
                  bottom-edge: "baseline",
                )[#num],
              )),
              stack(spacing: 3pt, text(size: 10.5pt, weight: "bold", fill: title-col)[#title], text(
                size: 9.8pt,
                fill: eq-col,
              )[#eq]),
            )),
          ))
        }

        let reject-box(y, cond) = {
          varrow((268, y + 21), (298, y + 21), color: c.alert, width: 1.5pt, head: 6.0)
          place(top + left, dx: 300pt, dy: (y + 5) * 1pt, rect(
            width: 132pt,
            height: 32pt,
            radius: r.inner,
            fill: c.alert-soft,
            stroke: 1pt + c.alert,
            inset: 4pt,
            align(center + horizon, text(size: 9pt, weight: "bold", fill: c.alert)[Miss: #cond]),
          ))
        }

        step-box(
          0,
          "1",
          "Edges & Determinant",
          [$E_1, E_2$, $P = D times E_2$, $det = E_1 dot P$],
          fill: c.secondary-soft,
          border: c.secondary,
        )
        reject-box(0, [$det < epsilon$])
        varrow((134, 42), (134, 52), color: c.ink-soft, width: 1.4pt, head: 5.5)

        step-box(
          52,
          "2",
          "Compute U Parameter",
          [$T = O - V_0$, #h(4pt) $u' = T dot P$],
          fill: c.accent-soft,
          border: c.accent,
        )
        reject-box(52, [$u' < 0$ or $u' > det$])
        varrow((134, 94), (134, 104), color: c.ink-soft, width: 1.4pt, head: 5.5)

        step-box(
          104,
          "3",
          "Compute V Parameter",
          [$Q = T times E_1$, #h(4pt) $v' = D dot Q$],
          fill: c.accent-soft,
          border: c.accent,
        )
        reject-box(104, [$v' < 0$ or $u'+v' > det$])
        varrow((134, 146), (134, 156), color: c.ink-soft, width: 1.4pt, head: 5.5)

        step-box(
          156,
          "4",
          "Compute Distance t",
          [$t' = E_2 dot Q$ #h(6pt) (skip divide for shadow rays!)],
          fill: c.warm-soft,
          border: c.warm,
        )
        varrow((134, 198), (134, 208), color: c.accent, width: 1.6pt, head: 6.0)

        step-box(
          208,
          "5",
          "Single Deferred Division",
          [$"inv" = 1 #sym.slash det$, #h(4pt) $(t, u, v) = (t', u', v') dot "inv"$ #h(4pt) $->$ *HIT!*],
          fill: c.accent,
          border: c.accent,
          dark: true,
        )
      })
    }),

    // Right: 2D (u, v) Barycentric Clipping Diagram
    card(inset: 12pt, {
      text(size: 12.5pt, weight: "bold", fill: c.ink)[How Bounds Prune Misses]
      v(4pt)
      box(width: 100%, height: 185pt, {
        let orig = (36, 152)
        let u1 = (156, 152)
        let v1 = (36, 32)

        // Shaded u in [0, 1] vertical strip (Step 2 pass region)
        place(top + left, dx: 36pt, dy: 16pt, rect(
          width: 120pt,
          height: 136pt,
          fill: c.secondary-soft,
          stroke: none,
        ))

        // Dashed line u = 1 (parallel to edge u=0)
        vline((156, 16), (156, 152), stroke: (paint: c.secondary, thickness: 1.2pt, dash: "dashed"))

        // Valid Triangle u>=0, v>=0, u+v<=1
        vpoly((orig, u1, v1), fill: c.tri-accent, stroke: 2pt + c.accent)

        // Axes
        varrow((16, 152), (195, 152), color: c.ink, width: 1.4pt, head: 6.0)
        varrow((36, 170), (36, 12), color: c.ink, width: 1.4pt, head: 6.0)

        // Labels
        vlabel((186, 156), text(size: 11pt, weight: "bold")[$u$])
        vlabel((22, 8), text(size: 11pt, weight: "bold")[$v$])
        vlabel((146, 156), text(size: 10pt, fill: c.secondary, weight: "bold")[$u=1$])
        vlabel((2, 26), text(size: 10pt, fill: c.accent, weight: "bold")[$v=1$])
        vlabel((54, 106), text(size: 11pt, weight: "bold", fill: c.ink)[HIT\ $u+v<=1$])
        vlabel((110, 48), text(size: 9.5pt, fill: c.alert, weight: "bold")[Step 3\ rejects])
        vlabel((162, 78), text(size: 9.5pt, fill: c.alert, weight: "bold")[Step 2\ rejects])
      })
      v(4pt)
      text(size: 11pt, fill: c.ink-muted)[
        Testing $u in [0, 1]$ first checks a strip parallel to $u=0$, ruling out most misses before $Q$ or $v$ is ever computed.
      ]
    }),
  )
})

// ============================================================================
// SLIDE 7: IMPLEMENTATION DETAILS — CULLING VS TWO-SIDED (3:50 – 4:25)
// ============================================================================
#slide(7, "Implementation", "One-Sided Culling vs. Two-Sided Intersection", timing: "3:50 – 4:25", {
  grid(
    columns: (1fr, 1fr),
    gutter: 20pt,

    // Left: One-sided culling branch
    card(fill: c.accent-soft, stroke: s.accent + c.accent, inset: 12pt, {
      badge(c.accent, c.on-accent, "#ifdef TEST_CULL (ONE-SIDED)")
      v(6pt)
      text(size: 12.5pt)[
        - Rejects parallel *and* back-facing triangles immediately: `if (det < EPSILON) return 0;`
        - Because $det > 0$, we compare $u$ and $v$ directly against `det` instead of `1.0`.
        - *Delays the single division* (`1.0 / det`) until a hit is 100% confirmed.
        - *Shadow rays:* skip the division entirely!
      ]
      v(6pt)
      rect(width: 100%, fill: c.surface-dark, stroke: s.card + c.border-dark, radius: r.code, inset: 9pt, {
        par(leading: 0.42em)[
          #text(font: f.mono, size: 8.8pt, fill: c.code-fg)[
            `if (det < EPSILON) return 0;` \
            `u = DOT(tvec, pvec);` \
            `if (u < 0.0 || u > det) return 0;` \
            `CROSS(qvec, tvec, edge1);` \
            `v = DOT(dir, qvec);` \
            `if (v < 0.0 || u + v > det) return 0;` \
            `t = DOT(edge2, qvec);` \
            `inv_det = 1.0 / det;` \
            `t *= inv_det; u *= inv_det; v *= inv_det;` \
            `return 1;`
          ]
        ]
      })
    }),

    // Right: Non-culling branch + engineering notes
    stack(
      spacing: 12pt,
      card(inset: 12pt, {
        badge(c.secondary-soft, c.secondary, "#else (TWO-SIDED / NON-CULLING)")
        v(6pt)
        text(size: 12.5pt)[
          - Parallel check around zero:
            #box(fill: c.surface-alt, inset: (x: 5pt, y: 2pt), radius: r.pill, stroke: 0.6pt + c.border, text(
              font: f.mono,
              size: 9.5pt,
              fill: c.ink,
            )[if (det > -EPSILON && det < EPSILON) return 0;])
          - Computes `inv_det = 1.0 / det` up front so $u, v$ test against $[0, 1]$ (or branch on `sign(det)` to defer division).
        ]
      }),
      card(fill: c.warm-soft, stroke: s.accent + c.warm, inset: 12pt, {
        badge(c.warm, c.on-accent, "PRACTICAL ENGINEERING NOTES")
        v(6pt)
        text(size: 12.3pt)[
          - *Numerical stability:* `EPSILON = 1e-6` reliably guards against parallel rays.
          - *Edge pre-storage:* If vertices are *not* shared and $V_1, V_2$ aren't needed elsewhere, store $E_1, E_2$ in place of $V_1, V_2$ to skip two vector subtractions per ray.
          - *Signed $t$:* Routine returns signed $t$; the ray tracer checks $t > 0$ and $t < t_"best"$.
        ]
      }),
    ),
  )
})

// ============================================================================
// SLIDE 8: BENCHMARK RESULTS (4:25 – 4:50)
// ============================================================================
#slide(8, "Evaluation", "Runtime Performance vs. Badouel (1990)", timing: "4:25 – 4:50", {
  text(size: 13.5pt, fill: c.ink-soft)[
    Both non-culling routines were benchmarked in a full ray tracer on an HP 9000/735 workstation across three complex scenes:
  ]
  v(10pt)

  grid(
    columns: (1.05fr, 0.95fr),
    gutter: 22pt,

    // Left: Clean Data Table
    card(inset: 14pt, {
      text(size: 13pt, weight: "bold", fill: c.ink)[Scene Complexity & Render Runtimes]
      v(8pt)
      show table.cell: set text(size: 12pt)
      table(
        columns: (1.45fr, 1.05fr, 0.7fr, 0.9fr, 0.9fr),
        inset: (x: 6pt, y: 8pt),
        align: (left, right, right, right, right),
        stroke: (x: none, y: 0.6pt + c.border),
        fill: (_, row) => if row == 0 { c.surface-dark } else if calc.odd(row) { c.surface-alt } else { c.surface },
        table.header(
          text(size: 11pt, weight: "bold", fill: c.on-dark)[Scene],
          text(size: 11pt, weight: "bold", fill: c.on-dark)[Polygons],
          text(size: 11pt, weight: "bold", fill: c.on-dark)[Lights],
          text(size: 11pt, weight: "bold", fill: c.accent-on-dark)[M–T (s)],
          text(size: 11pt, weight: "bold", fill: c.on-dark-soft)[Badouel],
        ),
        [*Car*], [83,408], [1], text(weight: "bold", fill: c.accent)[365], [413],
        [*Mandala*], [91,743], [2], text(weight: "bold", fill: c.accent)[242], [244],
        [*Fallingwater*], [182,166], [15], text(weight: "bold", fill: c.accent)[3,143], [3,184],
      )
      v(10pt)
      text(size: 12pt, fill: c.ink-muted)[
        *Result:* Comparable or faster across every scene (up to *11.6% faster* on Car) — without storing any plane equations.
      ]
    }),

    // Right: Native Typst Normalized Speed Comparison Chart
    card(inset: 14pt, {
      text(size: 13pt, weight: "bold", fill: c.ink)[Relative Runtime (Lower is Better)]
      v(6pt)
      // Legend
      grid(
        columns: (auto, auto),
        gutter: 16pt,
        [#box(width: 10pt, height: 10pt, radius: r.bar, fill: c.accent) #h(3pt) #text(size: 10.5pt)[Möller–Trumbore]],
        [#box(width: 10pt, height: 10pt, radius: r.bar, fill: c.bar-baseline) #h(3pt) #text(
            size: 10.5pt,
          )[Badouel (100% baseline)]],
      )
      v(10pt)

      let bar-row(name, mt-pct, mt-label, bad-label, speedup) = {
        stack(
          spacing: 4pt,
          grid(
            columns: (1fr, auto),
            text(size: 11.5pt, weight: "bold", fill: c.ink)[#name], badge(c.accent-soft, c.accent, speedup),
          ),
          // M-T bar
          grid(
            columns: (1fr, 52pt),
            gutter: 6pt,
            align: (left + horizon, right + horizon),
            rect(width: mt-pct, height: 13pt, radius: r.bar, fill: c.accent),
            text(size: 10pt, weight: "bold", fill: c.accent)[#mt-label],
          ),
          // Badouel bar
          grid(
            columns: (1fr, 52pt),
            gutter: 6pt,
            align: (left + horizon, right + horizon),
            rect(width: 100%, height: 13pt, radius: r.bar, fill: c.bar-baseline),
            text(size: 10pt, fill: c.ink-muted)[#bad-label],
          ),
        )
      }

      stack(
        spacing: 12pt,
        bar-row("Car", 88.4%, "365 s", "413 s", "-11.6%"),
        bar-row("Mandala", 99.2%, "242 s", "244 s", "-0.8%"),
        bar-row("Fallingwater", 98.7%, "3,143 s", "3,184 s", "-1.3%"),
      )
    }),
  )
})

// ============================================================================
// SLIDE 9: TAKEAWAYS & WRAP-UP (4:50 – 5:00)
// ============================================================================
#slide(9, "Conclusion", "Why Möller–Trumbore Remains a Graphics Classic", timing: "4:50 – 5:00", {
  v(4pt)
  grid(
    columns: (1fr, 1fr, 1fr),
    gutter: 18pt,
    card(fill: c.surface, stroke: s.accent + c.accent, inset: 16pt, height: 168pt, {
      badge(c.accent-soft, c.accent, "01  MINIMAL STORAGE")
      v(10pt)
      text(size: 15pt, weight: "bold", fill: c.ink)[No Plane Equations]
      v(6pt)
      text(size: 13pt, fill: c.ink-soft)[
        Stores only raw triangle vertices — saving *25%–50%* mesh memory with zero preprocessing.
      ]
    }),
    card(fill: c.surface, stroke: s.accent + c.secondary, inset: 16pt, height: 168pt, {
      badge(c.secondary-soft, c.secondary, "02  ELEGANT ALGEBRA")
      v(10pt)
      text(size: 15pt, weight: "bold", fill: c.ink)[Direct $(t, u, v)$]
      v(6pt)
      text(size: 13pt, fill: c.ink-soft)[
        Cramer's rule + scalar triple products reuse $P = D times E_2$ and $Q = T times E_1$ cleanly.
      ]
    }),
    card(fill: c.surface, stroke: s.accent + c.warm, inset: 16pt, height: 168pt, {
      badge(c.warm-soft, c.warm, "03  LAZY EXECUTION")
      v(10pt)
      text(size: 15pt, weight: "bold", fill: c.ink)[Fast Early Exits]
      v(6pt)
      text(size: 13pt, fill: c.ink-soft)[
        Rejects parallel, back-facing, and out-of-bounds rays early — matching or beating plane-based methods.
      ]
    }),
  )

  v(22pt)
  align(center, grid(
    columns: (auto, auto),
    column-gutter: 24pt,
    align: center + horizon,
    link("https://buymeacoffee.com/josias_r", image("paper-coffee-button.png", height: 42pt)),
    link("https://buymeacoffee.com/josias_r", rect(
      fill: c.on-dark,
      stroke: s.card + c.border,
      radius: r.inner,
      inset: 5pt,
      image("paper-coffee-qr-code.png", height: 86pt),
    )),
  ))

  place(bottom + right, dx: -32pt, dy: 35pt, image("please.png", height: 185pt))
})
