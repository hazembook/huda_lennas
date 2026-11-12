#import "template.typ": *

#show: lecture-template.with(
  title: "هُدًى لِّلنَّاسِ",
)

// الغلاف الأمامي
#align(center + horizon)[
  #text(size: 13pt, fill: luma(80))[سلسلة تفريغ دروس] \
  #v(0.6cm)
  #text(size: 34pt, weight: "bold")[هُدًى لِّلنَّاسِ] \
  #v(0.4cm)
  #text(size: 15pt)[تأملات وتفسير سور المفصل من القرآن الكريم] \
  #v(2.5cm)
  #text(size: 12pt)[فضيلة الدكتور] \
  #text(size: 18pt, weight: "bold")[أحمد عبد المنعم]
]

// بيانات الإنتاج أسفل الغلاف مباشرة
#align(bottom + center)[
  #text(size: 8.5pt, fill: luma(100))[
    إنتاج المادة المرئية الأصلية: شبكة الطريق إلى الله — إنه القرآن
  ]
]

#pagebreak()

// فهرس المحتويات (سيظهر تلقائياً الآن لوجود عناوين)
#align(center)[
  #text(size: 16pt, weight: "bold")[فهرس السور والمجالس]
  #v(0.5cm)
]
#outline(title: none, indent: 1.5em)

#pagebreak()
#counter(page).update(1)

// ==========================================
// السور والمجالس
// ==========================================
= سورة الحديد
#include "surahs/57-alhadid/01.typ"
#separator
#include "surahs/57-alhadid/02.typ"
// #separator
// #include "surahs/57-alhadid/03.typ"
