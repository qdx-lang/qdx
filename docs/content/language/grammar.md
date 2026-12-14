---
title: Grammar
weight: 13
---

Square brackets mean optional, braces mean repeated zero or more times, a bar separates alternatives, and text in quotes is written as shown.

```text
letter  = "a" ... "z" | "A" ... "Z" | "_" ;
digit   = "0" ... "9" ;
name    = letter { letter | digit } ;
integer = digit { digit | "_" } | "0x" hex { hex | "_" } ;
digits  = digit { digit | "_" } ;
float   = digits ( "." digits [ exponent ] | exponent ) ;
exponent = "e" [ "+" | "-" ] digits ;
bytes   = '"' { any byte except '"', "\" and line end | escape } '"' ;
escape  = "\n" | "\t" | "\\" | '\"' | "\x" hex hex | number-escape ;
number-escape = "\u{" hex [ hex ] [ hex ] [ hex ] [ hex ] [ hex ] "}" ;
character = "'" ( any character except "'", "\" and line end | character-escape ) "'" ;
character-escape = "\n" | "\t" | "\\" | "\'" | "\x" hex hex | number-escape ;
hex     = digit | "a" ... "f" | "A" ... "F" ;

program     = { declaration | target-os | extern } ;
declaration = notes [ "pub" ] ( function | constant | ambient | record | union | component | world | trait )
            | notes "pub" "opaque" ( record | union ) | impl ;
target-os   = "target" "os" "{" [ os-branch { "," os-branch } ] "}" ;
os-branch   = name "=>" "{" { declaration | extern } "}" ;
extern      = "extern" ( "qdx" | bytes ) "{" { extern-fn } "}" ;
extern-fn   = [ "pub" ] "fn" name "(" [ typed-names ] ")" [ "->" type ] using ;
notes       = { "#[" note-item { "," note-item } "]" } ;
note-item   = name [ "=" expression ] ;
trait       = "trait" name ( "{" { trait-function } "}" | "=" type { "|" type } ) ;
trait-function = "fn" name [ fn-type-params ] "(" [ trait-params ] ")" "->" type [ using ] [ "derived" [ "needs" reference { "+" reference } ] block ] ;
trait-params   = ( "self" | param ) { "," param } ;
impl        = "impl" [ fn-type-params ] reference "for" type "{" { function } "}" ;
address     = "@" segment { "/" segment } ;
segment     = "a" ... "z" { "a" ... "z" | digit | "_" } ;
reference   = name [ address ] ;
constant    = "const" name "=" expression ;
ambient     = "ambient" [ "mut" ] name ":" type ;
using       = "using" "(" reference { "," reference } ")" ;
function    = "fn" name [ fn-type-params ] "(" [ params ] ")" "->" type [ using ] block { test }
            | "fn" name "(" "self" { "," param } ")" "->" type [ using ] "derived" [ "needs" reference { "+" reference } ] block ;
test        = "test" name [ "stops" bytes ] block ;
record      = "record" name [ type-params ] [ view ] "{" [ noted-fields ] "}" ;
union       = "union" name [ type-params ] [ view ] "{" case { "," case } "}" ;
view        = ( "compared" | "ordered" ) "as" name ;
type-params = "[" name { "," name } "]" ;
fn-type-params = "[" fn-type-param { "," fn-type-param } "]" ;
fn-type-param  = [ "explicit" ] name [ ":" reference { "+" reference } ] ;
type-args   = "[" type { "," type } "]" ;
case        = notes name "(" [ noted-fields ] ")" ;
component   = "component" name "{" [ typed-names ] "}" ;
world       = "world" name "keeps" integer "{" reference { "," reference } "}" ;
typed-names = name ":" type { "," name ":" type } ;
params      = param { "," param } ;
param       = [ "const" | "template" | ".." ] name ":" type ;
noted-fields = notes name ":" type { "," notes name ":" type } ;
type        = "u8" | "u16" | "u32" | "u64" | "i8" | "i16" | "i32" | "i64"
            | "u8x32" | "u16x16" | "u32x8" | "u64x4" | "i8x32" | "i16x16" | "i32x8" | "i64x4"
            | "bool" | "bytes" | "string" | "char" | "never" | "entity" | "pointer" | "vec" "[" type "]" | tuple-type | fn-type | name "." "type" | reference [ type-args ] ;
tuple-type  = "(" [ type "," [ type { "," type } ] ] ")" ;
fn-type     = "fn" "(" [ type { "," type } ] ")" "->" type ;

block     = "{" { statement } [ expression ] "}" ;
statement = "let" [ "mut" ] name [ ":" type ] "=" expression ";"
          | "let" "(" name { "," name } ")" "=" expression ";"
          | expression ";"
          | ( if | match | with-expr | region | block ) [ ";" ] ;

expression     = or ;
or             = and { "or" and } ;
and            = not { "and" not } ;
not            = "not" not | comparison ;
comparison     = operands [ compare operands ] ;
operands       = additive | unary bits unary { bits unary } ;
bits           = "&" | "|" | "^" | "<<" | ">>" | ">>>" ;
compare        = "==" | "!=" | "<" | "<=" | ">" | ">=" ;
additive       = multiplicative { ( "+" | "-" | "++" ) multiplicative } ;
multiplicative = unary { ( "*" | "/" | "%" ) unary } ;
unary          = ( "-" | "~" ) unary | update ;
update         = access { "with" "{" name ":" expression { "," name ":" expression } "}" } ;
access         = primary { "." ( call | name | integer ) | "(" [ expression { "," expression } ] ")" | "?" } ;
primary        = integer | float | bytes | character | "true" | "false" | reference [ type-args ]
               | assign | call | make | closure | if | match | with-expr | region | block | list | tuple | fold | build
               | "(" expression ")" ;
assign         = reference "=" expression ;
with-expr      = "with" [ "mut" ] reference "=" expression { "," [ "mut" ] reference "=" expression } block ;
tuple          = "(" ")" | "(" expression "," [ expression { "," expression } ] ")" ;
closure        = ( "|" [ name { "," name } ] "|" | "||" ) expression ;
fold           = "fold" name "in" expression [ "," expression ] from [ "else" block ] ;
build          = "build" ( "self" [ "case" expression ] | "like" expression ) from [ "else" block ] ;
from           = "from" name "=" expression block ;
list           = "[" [ expression { "," expression } ] "]" ;
call           = reference [ type-args ] "(" [ expression { "," expression } ] ")" ;
make           = reference [ type-args ] "(" name ":" expression { "," name ":" expression } ")" ;
if             = "if" expression block [ "else" ( if | block ) ] ;
match          = "match" expression "{" arm { "," arm } "}" ;
arm            = pattern { "|" pattern } "=>" expression
               | "others" "=>" "derived" expression ;
pattern        = name "(" [ name { "," name } ] ")" ;
region         = "region" block ;
```

- Spaces, tabs and line ends separate tokens and otherwise mean nothing.
- Lists never end with a comma.
- With nothing between the parentheses, `point()` makes a record or union case if `point` is one, and calls a function otherwise.
- After a dot, a name followed by an address, type arguments or `(` is a call, and a name alone reads a field.
- A type name can be used before, or in a different file from, its declaration.
- `trait`, `impl`, `for`, `target`, `os` and `extern` are contextual words only where an item starts, so they can still name a variable or a field. Inside a trait, `self` is also a type.
- `fold` and `build` start an expression only when a name follows them, and `derived` and `needs` only after a trait function's result type. `with` starts a record update only right after an `access` expression. In a type, `field.type` names the type of the field a `build` is making.
- An address is one token: no space comes between the name, the `@` and the path.
