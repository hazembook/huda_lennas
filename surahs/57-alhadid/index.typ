#import "/template.typ": *

#show: lecture-template.with(
  title: "سورة الحديد",
)

// غلاف كتيب السورة المستقل
#align(center + horizon)[
  #text(size: 13pt, fill: luma(80))[برنامج هُدًى لِّلنَّاسِ] \
  #v(0.8cm)
  #text(size: 26pt, weight: "bold")[سورة الحديد] \
  #v(0.4cm)
  #text(size: 13pt)[تفسير وتأملات تربوية] \
  #v(2cm)
  #text(size: 12pt)[فضيلة الدكتور] \
  #text(size: 16pt, weight: "bold")[أحمد عبد المنعم]
]

#pagebreak()
#counter(page).update(1)

// الحلقة الأولى (صدر السورة)
#include "01.typ"

// الحلقة الثانية (عند تجهيزها)
// #separator
// #include "02.typ"

// الحلقة الثالثة (عند تجهيزها)
// #separator
// #include "03.typ"
