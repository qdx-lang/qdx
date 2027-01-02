# Records stored inline (`O1`, step 4)

Status: 28 December 2026, a plan. Steps 1, 2 and 4 are built, and step 3 for records of two words. `ownership.md` says what a record is under ownership, and this says in which order the compiler gets there. "Measured" means on 28 December 2026.

## Where it starts

A record that outlives the function that makes it is a block on the heap, and whatever holds it holds the address of that block. **Measured**, in bytes for each item of a `Vec`, beside the 8 the `Vec` itself takes.

| Record | At the start | Now | Inline |
| --- | --- | --- | --- |
| `One { n: i64 }` | 8 | 0 | 0 |
| `Two { a: i64, b: i64 }` | 16 | 8 | 8 |
| `Line { from: Two, to: Two }` | 48 | 32 | 24 |

The compiler already keeps a record as its fields where nothing needs it whole, and returns up to eleven words in registers (`docs/content/internals/optimiser.md`). It has to prove each time that it may. Here it becomes the rule.

With maps, texts and `Vec`s at one word, as they are today, 544 of the 689 records of `compiler/` and `std/` take eleven words or fewer. 145 take more.

## Two things that decide the order

- **Values and memory have to change together.** Were a record its fields in registers but still a block in memory, reading it from one place and storing it in another would make a new block, where today it copies one address. So a size of record goes inline everywhere at once, and the steps raise the size.
- **Nothing may point into the middle of a block.** A region moves whole blocks, and finds each by its first word. So a record read out of another is copied out as its fields, and never as an address into the block that holds it.

## Where the compiler's blocks come from

**Measured** with `--profile` while the compiler built itself. It made 337 million blocks, and 275 million of them were records, tuples and cases of unions.

| Made | Share of those | Bytes each | Goes away with |
| --- | --- | --- | --- |
| `OrderedNode` | 31.5% | 40 | Nothing here. It is behind a `Box`, and `S4` or the numbers of `I2` make fewer |
| `FastHasher` | 11.3% | 8 | Step 2, one field. Gone now |
| `MapSlot` | 5.2% | 31 | Step 6 |
| `MapEntry` | 4.1% | 16 | Step 3 |
| `Slice` | 3.1% | 16 | Step 3, two fields |

By size, 11.6% take 8 bytes, 28.7% take 16 and 13.4% take 24.

## The steps

Steps 5 and later wait for the checker, which is step 3 of `ownership.md`. Step 4 does not, since `compiler/lex` needs the small `Pos` before the checker can be turned on there. Without the checker the compiler has to guess whether a value has one owner, and larger records make every wrong guess cost more.

Each step is shipped alone, with the whole suite, the fuzzer, and the compiler's own instructions, time and memory before and after.

1. **Count.** `--profile` says for each place in the source how many records it put on the heap, and their bytes. This is built. The compiler's own numbers give the order of what follows, and show later whether a step did what it should.
2. **Records of one field.** A value is its field. It stays one word, so calls, `Vec`s and closures do not change. This puts the layout, regions, stored constants and the reading and making of fields on the new rule while everything is still one word wide. `NonZero` and other records around a number then cost nothing. This is built. The compiler builds itself in 14 MB less. It runs 0.7% fewer instructions for a small program (844.5 to 838.3 million), too few to see in its time, since a block of 8 bytes is quick to make. Hashing a text takes 36 instructions around its loop instead of 50.
3. **Records up to a limit, everywhere.** A record of so many words is laid out inside the record, tuple or case around it, is passed to a function as its words, and lies side by side in a `Vec`. The limit is 2 here, and step 6 raises it.
   - *Where.* A pass over the checked program, beside the one that takes out records of one field. `fields_of` and `cases_of` answer with the words, so the layout, regions and stored constants follow by themselves, and no type changes its name.
   - *Tried without the `Vec`,* on 28 December 2026. Every test and the fuzzer passed, and the compiler built itself 8% slower and with 925 MB in place of 804. A syntax tree is mostly `Vec`s of small records, and each record read from one and put in another took a new block. So these three parts are one step.
   - *Built for two words,* on 28 December 2026, with the `Vec`. The compiler makes 15% fewer blocks for a small program (3.91 to 3.31 million). It builds itself in the same time and memory as before (10.37 and 10.44 s, 758.5 and 759.8 MiB). Building the new source with the old layout took 11.33 s and with the new one 10.95 s, so the layout saves about 3%, and the new passes spent it. Making the ownership pass and `names_bound_once` cheaper paid for the rest.
   - *What it needed.* A record bound whole at the start of a function took a second hold on the `Vec` inside it, and every push copied the `Vec`. `compiler/ir/late` now makes a record in the branch that needs it. The only field of a union case is spread too, or each `Some` of a pair would be a block that the `Vec` used to lend.
   - *Tried with four words,* on 28 December 2026, with items packed as a record is and closures taking words. A loop over a `Vec` of records of four numbers took 0.02 s in place of 0.10 and 0.8 MB in place of 313. The compiler built itself in 12.0 s in place of 10.5 and in 1,133 MB in place of 811. `Pos` is one part of that. It is three words, and most nodes of a syntax tree shared one. With `Pos` left behind its address the compiler took 11.0 s and 1,068 MB. Large records of state are another part. `Map` is three words too, so the record the loader passes around, with eleven maps in it, grows from 152 bytes to 328, and every new value for one field copies it whole. So four words waits until an owned record is changed in place, as in step 6, and until `Pos` is smaller.
   - *Finished for two words,* on the same day. Tuples and closures take records as words too, items of a `Vec` are packed, and a function returns up to 24 words without a block. When branches changed several variables, their `Vec`s were copied by every push, and had been before this plan. That example takes 32 KB in place of 10.7 MB. The compiler builds itself in 10.1 s in place of 10.6 and in 800 MB in place of 811.
   - *Four words again,* with all of that. The compiler took 11.8 s and 1,062 MB. The new layout alone, for the same work, cost 5% of its time and 219 MB, and the names of the additional words cost the rest. So steps 4 and 5 come first.
   - *Found while trying four words.* A function that could panic returned its record on the heap, and so did every call through a function value. A field read before and after its record was passed whole was merged into one read, and then the `Vec` or `Map` in it was copied by the next update. These are fixed for every size. With them the compiler builds itself with four words in 947 MB in place of 1,062.
   - *Left for later.* A `Vec` holds the address of such a record when a field is a float.
4. **A small `Pos`.** It takes 24 bytes, for a text and two numbers, and nearly every node of a syntax tree has one. While a record was an address, many nodes shared one, so its size did not matter. Two words, with line and column in one number, made the compiler use 20 MB more with a limit of 2, since the nodes no longer share one. It has to be one word, with a number for the file.
   - *Built* on 1 January 2027. A `Pos` is one copied word with 20 bits for the file, 23 for the line and 20 for the column. A line or column too large for its bits is given as the largest that fits. `Files` (`compiler/qdx/src/source/files.qdx`) has the names, and every function that reports an error takes it as a parameter, alone or inside a record such as `Context`. The compiler builds itself in 1,283 MB in place of 1,661, and about 500 clones of a `Pos` are gone. Most of that memory was file names, which each clone had copied. On 2 January 2027 `Span` and `SourceMap` of `qdx_span` took the place of both (`packages.md`).
   - *Measured again* on 2 January 2027, for the table of types. A step from record to record in a list took 2.6 ns for records of two words and 5.8 for six, where Rust took 2.6 and 3.7.
5. **A record changed in place.** `let mut updated = self; updated.n = 1` makes a new record today. When nothing else uses the old one, the field is written into it, as is done for a `Vec`. A record of many maps is then not copied for each new value of one field.
6. **Every record.** The limit goes to 4 and then 11, measured each time, with one rule for every record whatever its fields are. A record above that lives in the frame of the function that makes it, and is passed as an address the callee only reads. After this no record has a limit, and the compiler puts none on the heap by itself.
7. **Unions.** A value is its case number and the words of its largest case, or fewer by the rules for numbers and addresses that are built. `Option[i64]` is two words then, and never a block.
8. **What is left.** `List` gets a `Box` in its tail, a type that contains itself without one is refused, and the parts of `compiler/ir/unbox` that have nothing left to do are removed.

The first plan raised the limit before a record could be changed in place. Trying it showed that the order was wrong, since every larger record made each of those copies larger.

## What a program can notice

- `heap_size()` grows less.
- A type that contains itself needs a `Box`, from step 8.
- Nothing else. Records are values already, so no program can tell whether two names share a block.

## Risks

- **More moves.** A record of eleven words fills every register a call has. If a limit makes the compiler slower, the limit before it stays, and the reason is found before going on.
- **Function values.** A closure is called without knowing which one it is, so all of one type have to take their words in the same places. The entry of a closure (`compiler/runtime/closures`) does this for words and vectors today.
- **Regions.** A region gives back one address. A record with two texts in it has two, so the copy has to start from several.
- **Size of the compiler.** Each field of a `let` becomes a name, and names are what most passes spend their time on.

## Not in this plan

`string`, `bytes` and `Vec` stay one address, with their length in the block. Making them an address, a length and a capacity belongs with the allocator and borrowed parts (steps 5 and 3 of `ownership.md`), which are what need it.
