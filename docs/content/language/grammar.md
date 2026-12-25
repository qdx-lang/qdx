---
title: Grammar
weight: 14
---

Square brackets mean optional, braces mean repeated zero or more times, a bar separates alternatives, and text in quotes is written as shown.

```text
capital = "A" ... "Z" ;
small   = "a" ... "z" | "_" ;
letter  = capital | small ;
digit   = "0" ... "9" ;
name    = small { letter | digit } ;
type-name = capital { letter | digit } ;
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
declaration = notes [ "pub" ] ( function | constant | static | ambient | record | union | trait )
            | notes "pub" "opaque" ( record | union ) | impl ;
target-os   = "target" "os" "{" [ os-branch { "," os-branch } ] "}" ;
os-branch   = name "=>" "{" { declaration | extern } "}" ;
extern      = "extern" ( "qdx" | bytes ) "{" { extern-fn } "}" ;
extern-fn   = [ "pub" ] "fn" ( name | type-name ) "(" [ typed-names ] ")" [ "->" type ] using ;
notes       = { "#[" note-item { "," note-item } "]" } ;
note-item   = name [ "=" expression ] | "derive" "(" type-reference { "," type-reference } ")" ;
trait       = "trait" type-name ( [ ":" traits ] "{" { trait-function } "}" | "=" type { "|" type } ) ;
trait-function = [ "const" ] "fn" name [ fn-type-params ] "(" [ trait-params ] ")" "->" type [ using ] [ block | [ "const" ] "derived" [ "needs" traits ] block ] ;
trait-params   = ( "self" | param ) { "," param } ;
impl        = "impl" [ fn-type-params ] type-reference "for" type "{" { function } "}" ;
address     = "@" segment { "/" segment } ;
segment     = "a" ... "z" { "a" ... "z" | digit | "_" } ;
reference   = name [ address ] ;
type-reference = type-name [ address ] ;
constant    = "const" name ":" type "=" expression ;
static      = "static" name ":" type "=" expression ;
ambient     = "ambient" [ "mut" ] name ":" type ;
using       = "using" "(" reference { "," reference } ")" ;
function    = [ "const" ] "fn" name [ fn-type-params ] "(" [ params ] ")" "->" type [ using ] block { test }
            | [ "const" ] "fn" name "(" "self" { "," param } ")" "->" type [ using ] "derived" [ "needs" traits ] block ;
test        = "test" name [ "stops" bytes ] block ;
record      = "record" type-name [ type-params ] [ view ] "{" [ noted-fields ] "}" ;
union       = "union" type-name [ type-params ] [ view ] "{" case { "," case } "}" ;
view        = ( "compared" | "ordered" ) "as" name ;
type-params = "[" [ "trait" ] type-name { "," [ "trait" ] type-name } "]" ;
fn-type-params = "[" fn-type-param { "," fn-type-param } "]" ;
fn-type-param  = [ "explicit" ] type-name [ ":" traits ] | "trait" type-name ;
traits         = type-reference { "+" type-reference } ;
type-args   = "[" type-arg { "," type-arg } "]" ;
type-arg    = type | traits ;
case        = notes type-name "(" [ noted-fields ] ")" ;
typed-names = name ":" type { "," name ":" type } ;
params      = param { "," param } ;
param       = [ "const" | "template" | ".." ] name ":" [ "&" "mut" ] type ;
noted-fields = notes name ":" type { "," notes name ":" type } ;
type        = "u8" | "u16" | "u32" | "u64" | "i8" | "i16" | "i32" | "i64"
            | "u8x32" | "u16x16" | "u32x8" | "u64x4" | "i8x32" | "i16x16" | "i32x8" | "i64x4"
            | "bool" | "bytes" | "string" | "char" | "never" | "pointer" | "Vec" "[" type "]" | tuple-type | fn-type | name "." "type" | type-reference [ type-args ] ;
tuple-type  = "(" [ type "," [ type { "," type } ] ] ")" ;
fn-type     = "fn" "(" [ [ "&" "mut" ] type { "," [ "&" "mut" ] type } ] ")" "->" type ;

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
unary          = ( "-" | "~" ) unary | "&" "mut" reference | field-assign | access ;
field-assign   = reference "." name { "." name } "=" expression ;
access         = primary { "." ( call | name | integer ) | "(" [ expression { "," expression } ] ")" | "?" } ;
primary        = integer | float | bytes | character | "true" | "false" | reference [ type-args ]
               | assign | call | make | closure | if | match | with-expr | region | block | list | tuple | fold | build
               | "code" block | "$" name | "$" "(" expression ")" | "(" expression ")" ;
assign         = reference "=" expression ;
with-expr      = "with" [ "mut" ] reference "=" expression { "," [ "mut" ] reference "=" expression } block ;
tuple          = "(" ")" | "(" expression "," [ expression { "," expression } ] ")" ;
closure        = [ "fn" fn-type-params ] ( "|" [ name { "," name } ] "|" | "||" ) expression ;
list           = "[" [ expression { "," expression } ] "]" ;
call           = reference [ type-args ] "(" [ expression { "," expression } ] ")" ;
make           = type-reference [ type-args ] "(" [ name ":" expression { "," name ":" expression } ] ")" ;
if             = "if" expression block [ "else" ( if | block ) ] ;
match          = "match" expression "{" arm { "," arm } "}" ;
arm            = pattern { "|" pattern } "=>" expression
               | "others" "=>" [ "derived" ] expression ;
pattern        = type-name "(" [ arg-pattern { "," arg-pattern } | ".." ] ")"
               | "(" [ arg-pattern { "," arg-pattern } ] ")" ;
arg-pattern    = sub-pattern { "|" sub-pattern } ;
sub-pattern    = pattern | name | "_" ;
region         = "region" block ;
```

- Spaces, tabs and line ends separate tokens and otherwise mean nothing.
- Lists never end with a comma.
- A name in an `extern` block, and a call of it, can start with a capital letter, since a library chose it. With nothing between the parentheses, `NtYieldExecution()` is therefore a call if such a function is declared, and otherwise a record or union case.
- After a dot, a name followed by an address, type arguments or `(` is a call, and a name alone reads a field.
- A type can be used before, or in a different file from, its declaration.
- `static`, `trait`, `impl`, `for`, `target`, `os` and `extern` are contextual words only where an item starts, so they can still name a variable or a field. Inside a trait, `self` is also a type.
- `code` is a contextual word only right before a `{`.
- `derived` is a contextual word only after a trait function's result type, and `needs` only after `derived`. `mut` after `&` and in `let mut`, `ambient mut` and `with mut` is a contextual word, so it can still name a variable. A `&mut` reference is accepted only as the argument of a call whose parameter is `&mut`. In a type, `f.type` names the type of the field `f` in a reflection closure of a derived body.
- An address is one token: no space comes between the name, the `@` and the path.
