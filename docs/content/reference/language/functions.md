---
title: Functions
weight: 3
---

A function names each parameter with its type, and its result type after `->`. The body is a block, and the block's value is the result. There is no `return`. Arguments are passed by position.

```qdx
fn area(width: i64, height: i64) -> i64 { width * height }

fn main() -> i64 { print("{}", area(6, 7)) }
```

```output
42
```

## Calls with `self`

A function whose first parameter is named `self` is called with a dot, so `value.name(rest)` calls `name` with `value` as its first argument. Every other function is called with its arguments in brackets. Each function has one form, decided by its declaration, and the compiler refuses the other form and shows the right one.

```qdx
record Point { x: i64, y: i64 }

fn moved_right(self: Point, by: i64) -> Point { Point(x: self.x + by, y: self.y) }

fn main() -> i64 {
  let moved = Point(x: 1, y: 2)
    .moved_right(10)
    .moved_right(30);
  print("{}", moved.x)
}
```

```output
41
```

- **Declaring.** Inside the body, `self` is a parameter like any other. Its type is written as any other is, including with type parameters, as in `fn count[T](self: List[T]) -> i64`.
- **Calling.** The value before the dot is the first argument, so it is worked out before the arguments in brackets. An address and type arguments follow the name, as in `p.shown@texts()` and `items.count[string]()`.
- **Finding the function.** A dot call looks first for a function declared for the type of the value before the dot in that type's directory, then in the file's own directory, then in the prelude's modules, then among the built-ins, and the first that declares the name for that type wins. A directory that declares the name only for other types is passed over, so a program's own `contains` for `Point` leaves `text.contains("a")` to the prelude. Trait functions belong to their traits rather than to a type's directory, so a program's own `trait Show` still wins over the prelude's `Show` on `bool` and `List`. The directory of the integer types, `bool` and `bytes` is the prelude's modules together. For a type parameter it looks in the directory of each trait the parameter is constrained by. So once a program holds a `body` from `engine/physics`, `b.step()` needs no address, and a type's own function wins over one of the same name declared elsewhere. A function found this way takes no address, and the compiler refuses one. A function declared anywhere else is written with its address.
- **A value typed by its use.** A bare case such as `Rect(width: 2, height: 3)` gets its type from where it is used, so before a dot it has no type to look in. The call is then found by name, in the file's own directory and then the prelude's modules, and that function's `self` gives the value its type. If the type's own directory also declares the name, the compiler refuses the call rather than pick one silently, and the value is written with its address, as `Rect@arena/shapes(width: 2, height: 3)`. If the directory found declares the name for more than one type, nothing gives the value a type, so it needs its address in the same way.
- **Fields and calls.** `p.x` reads a field and `p.moved_right(1)` calls a function, so the brackets tell them apart. A `self` function cannot share its name with a field of its `self` type.
- **Chains** may break before a dot, so a pipeline can put one step on each line and read in the order it runs.
- **Records and union cases** are not functions, so they are always made as `Point(x: 1, y: 2)`.

A function takes `self` when its first parameter is the value it works on, which is the value a reader would name as the subject of the call, as in `items.len()`, `text.slice(0, 4)`, `n.to_text()` and `m.with_entry(key, value)`. It stays a plain call in four cases.

- Its first argument is a message, or a position an error is reported at, as in `panic("negative score")`.
- Its first argument is a number or a `bool` that selects something, as in `arg(0)` and `largest[u32]()`.
- It hands its first argument to the system, such as a path, a file descriptor or an address, as in `read_file(path)` and `halt(7)`.
- Its first arguments are parts of equal standing with no subject among them, as in `area(width, height)` above.

[The library]({{< relref "/reference/library" >}}) shows each function in the form it is called.

## Function values

A function's name written where a value goes gives the function as a value, whose type `fn(A, B) -> R` lists the parameter types and the result. A value of that type is called like a function, and the call is checked against its type.

```qdx
#[derive(Equal, Show)]
record Rule { name: string, apply: fn(i64) -> i64 }

fn double(n: i64) -> i64 { n * 2 }

fn twice(k: i64) -> i64 { k * 2 }

fn run(self: Rule, value: i64) -> i64 { (self.apply)(value) }

fn main() -> i64 {
  let first = Rule(name: "a", apply: double);
  let second = Rule(name: "a", apply: twice);
  print("{} {} {}", first.show(), (first == second).show(), first.run(21))
}
```

```output
Rule(name: "a", apply: fn#76d1a0bc40c364d1) true 42
```

- **Naming one.** A generic function takes its type arguments, written as `first[i64]` or worked out from the type expected where it is used. A `self` function is named the same way, and when its name belongs to several types the expected type's first parameter chooses, so `let size_of: fn(Rect) -> i64 = size` picks the `size` for `Rect`. A name that still matches more than one function is refused. A test cannot be taken as a value.
- **Calling one.** `f(a, b)` calls the value `f`. A field holding a function is called through brackets, as in `(self.apply)(value)`, because `self.apply(value)` is a dot call, and a dot call finds its function by the type of the value before the dot. A parameter or `let` of a function type hides a function of the same name, as any later name hides an earlier one.
- **What a value is.** A function value is its code. Two functions with the same parameter types, result and body are the same value whatever they and their parameters are called, which is why `first == second` is true above. Renaming a function never changes its value, while editing its body does. The code is known by its BLAKE3 hash, worked out from the checked body, so the hash is the same in every build and on every machine.
- **Traits.** Every function type has `Equal`, `Order`, `Hash`, `Clone`, `Show`, `Encode`, `Decode` and `Report` from the prelude, and any trait with an `impl` for `Function`, so a record or union holding functions can derive all of them. Values are ordered by their hashes. `show` gives `fn#` and the first 16 hex digits of the hash, never a name. Encoding writes the 32-byte hash, and decoding finds the function of the program with that hash and type, or gives `UnknownFunction(hash)` when the program has none, so a saved value never loads as different code. A closure that captures values goes through them as well, after its code, as described below.
- **Shape functions.** The functions and closures of type `F` a program takes as values are its cases, in ascending order of hash. `function_count[F]()` counts them, `f.case_index()` gives a value's place, `function_hash_at[F](index)` gives the 32-byte hash at a place, and `f.function_hash()` gives a value's own. `function_at[F](index)` gives the function at a place, and stops the program outside them or at a closure, which cannot be made without its captured values. In an `impl` for `Function`, a [macro]({{< relref "/reference/language/macros#function-values" >}}) goes through a closure's captured values.

A closure writes a function where its value is used, as in `|a, b| a * 10 + b`, or `|| 7` for one with no parameters. Its parameter and result types come from the function type expected where it is written, so they are never written on the closure, except for [type parameters of its own](#functions-that-work-for-every-type). A closure with no expected type, as in `let f = |x| x + 1`, is refused with the form that gives it one. The body is an expression, so a longer one is a block, as in `|x| { let y = x * 2; y + 1 }`.

```qdx
fn twice[T](f: fn(T) -> T, x: T) -> T { f(f(x)) }

fn add_one(n: i64) -> i64 { n + 1 }

fn main() -> i64 {
  let inc: fn(i64) -> i64 = |x| x + 1;
  print("{} {}", twice(|s| s ++ "!", "hi"), (inc == add_one).show())
}
```

```output
hi!! true
```

A closure is a function whose code is its body, so `|x| x + 1` is the same value as `add_one` above, with the same hash. A closure may also use the names of the function around it, such as a `let` or a parameter, and it captures their values when it is made. Values never change, so there is nothing more to choose about how a name is captured.

```qdx
fn adder(k: i64) -> fn(i64) -> i64 { |x| x + k }

fn main() -> i64 {
  let five = adder(5);
  print("{} {} {} {}", five(10), (five == adder(5)).show(), (five == adder(6)).show(), five.show())
}
```

```output
15 true false closure#0ad543ed26ed83b7(5)
```

A closure's contents are its code and its captured values, so two closures made apart are equal when both match. `show` gives `closure#`, the first 16 hex digits of the code's hash, and the captured values in the order the body first uses them, never their names. Ordering, hashing and encoding go through the captured values after the code, and decoding rebuilds the closure from them. A trait used on a function type is required on a closure's captured values only where that closure can reach the trait's use, or for every closure of the type when the trait constructs values from outside, as `decode` does. When a captured value lacks the trait, the closure is refused where it is written, naming the captured variable, its type and the place the trait is used. That way, a closure capturing a value with no `==` or `<`, such as an opaque type that gives no view, can still be called, passed and kept even in a program that compares or shows other closures of the same type.

A trait is the form for behaviour that belongs to a type, so `items.sort()` sorts by the order the item type has everywhere. A function value is the caller's choice for one call. Use a function value only when callers choose different behaviour for the same type, since a search for a function's name finds where it is passed but not what a call through a parameter reaches.

## Functions that work for every type

The type of a function value can have type parameters of its own, written after `fn` as they are after a function's name. The function that takes such a value can call it with values of different types.

```qdx
fn on_both(f: fn[T: Show](T) -> string) -> string { f(1) ++ " and " ++ f(true) }

fn loud[T: Show](x: T) -> string { x.show() ++ "!" }

fn main() -> i64 {
  print("{}", on_both(fn[F: Show]|x| "<" ++ x.show() ++ ">"));
  print("{}", on_both(|x| x.show()));
  print("{}", on_both(loud));
  0
}
```

```output
<1> and <true>
1 and true
1! and true!
```

- **A closure can write its type parameters**, as `fn[F: Show]|x| ...` does. The body can then use the name `F`, as in `let kept: List[F] = [x]`, and only the traits written there. It can ask for fewer traits than the expected type gives, and not for others. Without them, a closure has the traits of the expected type and no name for its types.
- **A named generic function** is passed by its name. So is a function of a trait, as `show` in `on_both(show)`.
- **The type parameter ends with the closure.** Two calls can have two different types, so no value of type `F` can leave the closure, and its name cannot be one that is in use around it.
- **Storing one.** Such a value can be a field, an item of a list or a result, as other function values can. A call finds the function that the value holds with a `match` on it, and each type it is called with gets its own copy.

## Parameters known when compiling

A parameter written `const name: type` takes its argument when the program is compiled. The argument is a literal, a constant, or a `const` parameter of the calling function, and literals can be joined with `++`. The type is a number, `bool`, `char`, `string` or `bytes`.

```qdx
fn scaled(const by: i64, n: i64) -> i64 { if by == 1 { n } else { n * by } }

fn main() -> i64 { print("{}", scaled(6, 7)) }
```

```output
42
```

Each value gets its own copy of the function, with everything that depends only on it worked out, so the copy for 1 above has no test and no multiplication. A [macro]({{< relref "/reference/language/macros#refusing-a-use" >}}) can take the value of a `const` parameter, and one that fails is reported at the call that gave the value. A call whose arguments are all known is worked out when compiling, unless it reads or changes something outside itself. It is left for run time when it takes too long or would stop the program.

A function with a `const` parameter can be called but is not a [function value]({{< relref "/reference/language/functions#function-values" >}}), and an `impl` writes `const` where its trait does.

A `string` parameter written `template name: string`, with the rest of the arguments right after it, is a `const` parameter that can also name variables. In a literal given for it, `{name}` becomes `{}`, and the variable `name` at the call becomes the argument for it, in the order of the holes. `{name:options}` becomes `{:options}` in the same way, and `{{` is left alone. What the holes then mean is up to the function, as [`print`]({{< relref "/reference/library/io#templates" >}}) shows. Only a function without `self` can have one.

```qdx
fn filled[T: Show](template text: string, ..values: T) -> string { text ++ " " ++ values.show() }

fn main() -> i64 {
  let a = 1;
  print("{}", filled("{a} {} {a:x}", 2))
}
```

```output
{} {} {:x} (1, 2, 1)
```

## The rest of the arguments

The last parameter can be written `..name: type`. It takes every argument from its place on, as one [tuple]({{< relref "/reference/language/types#tuples" >}}), which is `()` when there are none. Its type is a type parameter, or a tuple type that fixes what the call gives.

```qdx
fn listed[T: Show](label: string, ..values: T) -> string { label ++ values.show() }

fn main() -> i64 { print("{}{}", listed("a", 1, "x"), listed("b")) }
```

```output
a(1, "x")b()
```

## Constants

A constant names a value that the compiler works out once and that never changes. It always writes its type, and it is used by its name, without parentheses.

```qdx
const page: i64 = 4096

const word: i64 = 8

const words_per_page: i64 = page / word

fn main() -> i64 { print("{}", words_per_page - 500) }
```

```output
12
```

The value can be of any type a program can hold, such as a record, a `Vec`, a `Map` or a function. It is worked out from literals, other constants, operators and calls of [`const fn`]({{< relref "/reference/language/macros" >}}).

```qdx
const ports: Map[string, i64] = empty_map().with_entry("http", 80).with_entry("https", 443)

const primes: List[i64] = [2, 3, 5, 7]

const fn total(items: List[i64]) -> i64 { items.fold(0, |sum, n| sum + n) }

const sum: i64 = total(primes)

fn main() -> i64 { print("{}", ports.value_of("http").unwrap() + sum) }
```

```output
97
```

- **Order.** Constants can appear in any order. A constant defined in terms of itself is a compile error, and so is one whose calculation would stop a program, such as a division by zero.
- **Operators** mean the same as in a function, so `+`, `-` and `*` on integers wrap. `count.checked_mul(width).unwrap()` refuses to compile instead. A float is rounded after every step, so `const sum: f64 = 0.1 + 0.2` has the same bits as that sum at run time.
- **Changing a copy.** `let mut mine = limits;` makes a copy that can change, and `push` on a constant `Vec` gives a new `Vec`. The constant keeps its value.
- **Cost.** A use of a constant takes no heap. The compiler puts a number into the code and stores a larger value once in the executable.

`embed(path)` is the contents of a file, read when the program is compiled. It gives a `string` or `bytes`, whichever is needed, and a `string` must be valid UTF-8. The path starts at the root of the project and means the same file wherever it is written. It takes no `/` at its start and no `..`. A missing file is a compile error. `embed` runs only in the compiler, so it is called in a constant, a `const fn` or a `$`.

```text
const greeting: string = embed("data/greeting.txt")
```

## Statics

A `static` is a value that never changes and that has a place in the executable. It is written as a constant is, with its type, and is private to its directory unless `pub` comes before it. A program reads one exactly as it reads a constant, at the same cost.

```qdx
static limit: i64 = 40

#[keep]
static build: string = "qdx-build 1.2.0"

fn main() -> i64 { print("{}", limit + 2) }
```

```output
42
```

- **Use a constant** unless something outside the program has to find the value in the file. A constant promises only its value, and the compiler decides whether and where to store it.
- **What stays.** A static that the program reaches is in the executable, and one it does not reach is left out, as with a function. `#[keep]` keeps it even then, as for a build stamp that a tool searches the file for. It holds in every directory the program loads, so a library that uses it makes every program that loads that directory larger.
- **Its value** is worked out when compiling, by the rules of a constant. Code that runs in the compiler can read a static, and that alone does not put it in the executable.
- **`static mut`** is not built yet, so a value that changes is an [`ambient mut`]({{< relref "/reference/language/ambients" >}}) or a parameter.

## Blocks and let

A block is a sequence in braces. Every line but the last ends with a semicolon and is either a `let` or an expression whose value is dropped. The last line has no semicolon and is the value of the block. A block that is empty or ends with a semicolon produces `()`.

A statement that starts with `if`, `match`, `with`, `region` or `{` ends at its closing brace, as in Rust, so it needs no semicolon when its value is `()`, as `if late { count = count + 1; }` is. Such a statement whose value is not `()` is refused, since nothing would use it, and an operator right after its brace is refused too, since the statement has already ended. Writing it in parentheses makes it an ordinary expression again, as in `(if a { 1 } else { 2 }) + 3`.

`let` names a value from the next line to the end of its block. The name cannot be assigned again unless it is declared with [`let mut`](#let-mut), but a later `let` can reuse it. A type may be written after the name: `let total: i64 = 0;`. A tuple can be taken apart in a `let`, including nested tuples and `_` to ignore an element: `let (a, _) = pair;`.

```qdx
fn main() -> i64 {
  let sum = 2 + 3;
  let sum = sum * 2;
  let inner = { let sum = 100; sum + 1 };
  print("{}", sum + inner)
}
```

```output
111
```

## `let mut`

`let mut` declares a name that can be given a new value with `name = expr`. The rest of the block sees the new value, including after an `if`, a `match` arm or a block that assigned it.

```qdx
fn score(rolls: i64, doubled: bool) -> i64 {
  let mut total = rolls * 10;
  if doubled { total = total * 2; }
  total = total + 1;
  total
}

fn main() -> i64 {
  print("{} {}", score(3, false), score(3, true))
}
```

```output
31 61
```

- **Type.** The name keeps the type it was declared with, so every value assigned to it must have that type.
- **Shadowing.** A later `let` or `let mut` of the same name hides it as it hides any name, and may give it another type. A `match` arm that binds the name hides it too, so assigning to it inside that arm is refused.
- **Updating.** There is no `+=`, `-=` or `++`, so an update is written out in full, as in `total = total + 1`.
- **Fields.** When the name holds a record, `p.x = v` gives one field a new value and `p.a.b = v` one field of a nested record, as described under [records]({{< relref "/reference/language/records#changing-a-field" >}}).
- **Calls.** Passing the name to a function passes its value at that moment. Only a call that passes it as `&mut name` to a [`&mut` parameter](#mut-parameters) gives it a new value, so any other change stays inside the function that declared it.
- **Closures.** A closure cannot capture a `let mut` name, because a closure keeps the values it captures and this one may still change.

```qdx
fn main() -> i64 {
  let mut total = 1;
  total = true;
  total
}
```

```error
3:11: error: assigned value for 'total' must be i64 but is bool
```

```qdx
fn main() -> i64 {
  let mut total = 1;
  let add: fn(i64) -> i64 = |x| x + total;
  add(1)
}
```

```error
3:29: error: a closure cannot capture mutable variable 'total'
```

A value that changes as calls go down and come back, such as a counter the whole program shares, is an [`ambient mut`]({{< relref "/reference/language/ambients" >}}) instead.

## `&` parameters

A parameter whose type is written `&T` borrows a value to read it. The call says so too, with `&` before the value.

```qdx
record Player { name: string, score: i64 }

fn label(p: &Player) -> string { p.name ++ " " ++ p.score.to_text() }

fn is_ahead(self: &Player, other: &Player) -> bool { self.score > other.score }

fn main() -> i64 {
  let ada = Player(name: "ada", score: 7);
  let bo = Player(name: "bo", score: 3);
  print("{} {}", label(&ada), ada.is_ahead(&bo));
  0
}
```

- **Reading.** Fields, methods, `match` and `for` work on a `&T` as they do on a `T`, and a `&T` is accepted where a `T` is expected, also inside another type, so an `Option[&T]` is accepted for an `Option[T]`.
- **Before the dot.** The value before a dot needs no `&`, as in `ada.is_ahead(&bo)`.
- **Operators and written text.** The two sides of `++` need none either, and neither does a text written in the source, as in `name.starts_with("a")`. Such a text is part of the program and nothing owns it.
- **Slices.** `&[T]` borrows the items of a `Vec` and `&Vec[T]` the whole `Vec`. A `&Vec[T]` is accepted where a `&[T]` is expected.
- **In a trait.** A trait function that only reads its receiver writes `&self`, as in `fn label(&self) -> string`, and an `impl` for `Player` writes `self: &Player`.
- **In a `let`.** `let q = &p;` gives `p` a borrowed name, and `let q: &Player = &p;` writes its type.
- **Where it is written.** `&T` is written before the type of a parameter, also in a function type or inside another type as in `Option[&T]`, before the type of a `let`, and in a [result](#borrowed-results). A record field cannot have such a type.

## Borrowed results

A function that gives back a part of what it reads returns a borrow. The result names the parameter it borrows from by a lifetime, which is a name after a `'`, declared in the brackets after the function's name.

```qdx
record Player { name: string, score: i64 }

fn name_of['a](p: &'a Player) -> &'a string { &p.name }

fn best['a](players: &'a Vec[Player], fallback: &'a Player) -> &'a Player {
  let mut found = fallback;
  for p in players { if p.score > found.score { found = &p; } }
  found
}

fn main() -> i64 {
  let nobody = Player(name: "nobody", score: 0);
  let players = [Player(name: "ada", score: 7), Player(name: "bo", score: 3)].to_vec();
  print("{}", name_of(&best(&players, &nobody)));
  0
}
```

```output
ada
```

- **The call gives the value itself,** as a field does. A number is copied, so `let mut n = scores.at(0)` is an `i64`. `&name_of(p)` borrows the result, to keep it or to pass it on, and `name_of(p).clone()` makes a second one.
- **Every borrowed result has a lifetime,** also inside another type, as in `Option[&'a Player]`. Nothing is guessed from the parameters. A `&[T]` in a result may leave it out for now.
- **A parameter has one only when the result borrows from it.** A lifetime that no parameter has, or that the result does not use, is refused.
- **Only a function declares one,** before its type parameters, as in `fn item['a, T](v: &'a Vec[T], i: i64) -> &'a T`. A trait and its `impl` write the same ones.
- **What is not checked yet** is that the borrowed value stays unchanged for as long as the borrow is used. Values are copied where that matters today, so the program is right either way.

## `&mut` parameters

A parameter whose type is written `&mut T` can be given a new value, or have a field assigned, inside the function, and the caller sees the new value when the call returns. The caller writes `&mut` and the name of a `let mut`, an `ambient mut` or its own `&mut` parameter. A call with a dot passes the value before the dot without `&mut`, so `p.move_by(1, 2)` changes `p`.

```qdx
record Player { name: string, x: i64, y: i64 }

fn move_by(self: &mut Player, dx: i64, dy: i64) -> () {
  self.x = self.x + dx;
  self.y = self.y + dy;
}

fn bumped(n: &mut i64, by: i64) -> i64 {
  n = n + by;
  n * 10
}

fn main() -> i64 {
  let mut p = Player(name: "mira", x: 1, y: 2);
  let kept = p;
  p.move_by(10, 20);
  let mut n = 3;
  let r = bumped(&mut n, 4);
  print("{} {} {} {} {}", p.x, p.y, kept.x, n, r)
}
```

```output
11 22 1 7 70
```

- **Value semantics.** `p.move_by(1, 2)` means exactly what `p = p.moved_by(1, 2)` would, so a copy taken earlier, such as `kept`, keeps its old value. Nothing else can see the change while it happens.
- **One access at a time.** A call that passes `&mut v` may not pass `v` in any other argument, so `f(&mut v, v)` is refused. Another argument may call something that changes `v`. The arguments are worked out first, so `f` then starts from the changed value.
- **Part of the type.** The mode is part of the function's type, as in `fn(&mut player, i64, i64) -> ()`, and of a `trait` function's signature. A closure takes its modes from the type it is given, and its `&mut` parameters can be assigned like any other.
- **Where it is written.** `&mut` is written only before the type of a parameter, in a function type and before the name a call passes. A record field cannot be `&mut`, and neither can a parameter that is also `const`, `template` or `..`.
- **Cost.** The value is passed in registers and the changed value comes back in registers, as an [`ambient mut`]({{< relref "/reference/language/ambients" >}}) does, so no value is placed in memory to be passed by its address.
- **Errors.** A change made before a `?` returns an error goes back to the caller with the error.

## if

`if` chooses between blocks and produces the value of the one it runs. The condition is a `bool` and every branch produces the same type. When `else` is omitted, it defaults to `else { () }`, so the `then` branch must produce `()` (or `never`).

```qdx
fn digits(self: i64) -> i64 {
  if self < 10 { 1 } else if self < 100 { 2 } else { 3 }
}

fn main() -> i64 { print("{}", 5.digits() * 100 + 50.digits() * 10 + 500.digits()) }
```

```output
123
```

## Calls that repeat

A call that is the last thing a function does reuses the caller's stack frame, whichever function it calls, so a function calling itself, or functions calling each other, can repeat without limit. "Last" means the call is the value of the function body, or of an `if` branch, a `match` arm, the final line of a block or the right side of `and` or `or` in that position, since `a or b` is `if a { true } else { b }`. A call inside a `region` is not last, because the region still has the value to copy when the call returns. A function that makes a record or union case directly around the value of its call to itself, such as `Cons(head: x, tail: tail.doubled())`, also runs in constant stack by filling the new cell in place.

```qdx
fn count_down(remaining: i64) -> i64 {
  if remaining == 0 { 7 } else { count_down(remaining - 1) }
}

fn main() -> i64 { print("{}", count_down(10000000)) }
```

```output
7
```

Any other call uses stack until it returns. The stack is 64 MB on every machine, which is about 1.7 million calls of an ordinary function. A recursion that goes deeper stops the program with `error: this recursion is too deep for a stack of 64 MB`.
