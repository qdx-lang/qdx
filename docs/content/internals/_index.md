---
title: Internals
weight: 5
cascade:
  type: docs
---

This section is for working on qdx itself: the compiler, the code it produces, and how the repository builds and tests itself.

{{< cards >}}
  {{< card link="the-compiler" title="The compiler" subtitle="The five stages from source text to executable, and where each lives." >}}
  {{< card link="generated-code" title="Generated code" subtitle="How functions, values and calls look as machine code." >}}
  {{< card link="bootstrapping" title="Bootstrapping" subtitle="How a compiler written in its own language gets built, and how to change it safely." >}}
  {{< card link="tests" title="Tests" subtitle="What the suite checks, how it is laid out, and how to add to it." >}}
  {{< card link="decisions" title="Decisions" subtitle="Why the language has the rules it has." >}}
  {{< card link="this-site" title="This site" subtitle="How the documentation is built and published." >}}
{{< /cards >}}
