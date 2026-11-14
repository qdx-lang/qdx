---
title: qdx
layout: hextra-home
---

<div class="hx:mt-6 hx:mb-6">
{{< hextra/hero-headline >}}
  A small language&nbsp;<br class="hx:sm:block hx:hidden" />that builds itself
{{< /hextra/hero-headline >}}
</div>

<div class="hx:mb-12">
{{< hextra/hero-subtitle >}}
  qdx is the language the quadx engine is written in.&nbsp;<br class="hx:sm:block hx:hidden" />One file compiles your program straight to a Linux executable.
{{< /hextra/hero-subtitle >}}
</div>

<div class="hx:mb-6">
{{< hextra/hero-button text="Read the guide" link="guide" >}}
</div>

<div class="hx:mt-6"></div>

{{< hextra/feature-grid >}}
  {{< hextra/feature-card
    title="One way to write it"
    subtitle="Every construct has a single form. Fields are always named, every match covers every case, and an if always has an else."
  >}}
  {{< hextra/feature-card
    title="Errors that point"
    subtitle="Every mistake is reported with a file, a line and a column, in words that say what was expected and what was found."
  >}}
  {{< hextra/feature-card
    title="Nothing underneath"
    subtitle="The compiler writes the executable itself. There is no assembler, no linker and no C library between your code and the kernel."
  >}}
  {{< hextra/feature-card
    title="Written in itself"
    subtitle="The compiler, the standard library and the build program are all qdx. The repository carries one binary and builds everything else from it."
  >}}
  {{< hextra/feature-card
    title="Values, not variables"
    subtitle="Nothing changes after it is made. There are no loops to get wrong, no null to forget and no state hiding between calls."
  >}}
  {{< hextra/feature-card
    title="Small on purpose"
    subtitle="Four types, records, unions and functions. The whole language fits in one reference page."
  >}}
{{< /hextra/feature-grid >}}
