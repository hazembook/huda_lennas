#let is-bw-state = state("is-bw", false)

#let lecture-template(
  title: "هُدًى لِّلنَّاسِ",
  bw: none,
  body,
) = {
  let cli-bw = sys.inputs.at("bw", default: "false") in ("true", "1", "yes")
  let active-bw = if bw != none { bw } else { cli-bw }

  let bg-color = if active-bw { white } else { rgb("#faf9f6") }
  let text-color = if active-bw { luma(15) } else { rgb("#263238") }
  let line-color = if active-bw { luma(180) } else { rgb("#c29b38") }

  is-bw-state.update(active-bw)

  set page(
    paper: "a5",
    fill: bg-color,
    margin: (x: 1.8cm, top: 2.2cm, bottom: 2cm),
    header: context {
      let page-num = here().page()
      let headings-before = query(selector(heading.where(level: 1)).before(here()))

      // الترويسة تظهر فقط من الصفحة 3 فصاعداً
      if page-num > 2 [
        #let current-surah = if headings-before.len() > 0 {
          headings-before.last().body
        } else {
          title
        }
        #grid(
          columns: (1fr, 1fr),
          align: (right, left),
          text(size: 9pt, fill: text-color, weight: "bold")[#current-surah], text(size: 8.5pt, fill: luma(90))[#title],
        )
        #v(-0.5em)
        #line(length: 100%, stroke: 0.4pt + line-color)
      ]
    },
    footer: context {
      let pn = counter(page).display("1")
      if here().page() > 2 {
        align(center)[#text(fill: text-color, size: 9pt)[— #pn —]]
      }
    },
  )

  set text(
    font: ("Amiri", "Traditional Arabic", "Noto Naskh Arabic"),
    size: 11pt,
    lang: "ar",
    dir: rtl,
    fill: text-color,
  )

  set par(justify: true, leading: 1.15em, spacing: 1.3em, first-line-indent: 0pt)

  // صفحة فاصلة مستقلة لكل سورة
  show heading.where(level: 1): it => {
    pagebreak(weak: true)
    set page(header: none, footer: none)
    align(center + horizon)[
      #text(size: 28pt, weight: "bold")[#it.body]
    ]
    pagebreak()
  }

  // عناوين المجالس
  show heading.where(level: 2): it => {
    v(0.6cm)
    align(center)[
      #block(stroke: (bottom: 1pt + line-color), inset: (bottom: 6pt))[
        #text(size: 13pt, weight: "bold")[#it.body]
      ]
    ]
    v(0.4cm)
  }

  body
}

#let quran(verse) = context {
  let bw = is-bw-state.get()
  let c = if bw { black } else { rgb("#1b5e20") }
  text(fill: c, weight: "bold", font: ("Amiri Quran", "Amiri"))[﴿#verse﴾]
}

#let hadith(body) = context {
  let bw = is-bw-state.get()
  let c = if bw { black } else { rgb("#00695c") }
  text(fill: c, weight: "bold")[«#body»]
}

#let separator = context {
  let bw = is-bw-state.get()
  let c = if bw { luma(120) } else { rgb("#c29b38") }
  align(center)[#v(0.5em) #text(fill: c, size: 13pt)[✦  •  ✦] #v(0.5em)]
}
