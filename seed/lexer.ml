type token =
  | INT of int64
  | BYTES of string
  | IDENT of string
  | KW of string
  | SYM of string
  | EOF

type t = { tok : token; at : Ast.pos }

let keywords =
  [ "fn"; "record"; "union"; "let"; "if"; "else"; "match"; "true"; "false"; "and"; "or";
    "not" ]

let two_char_symbols = [ "->"; "=>"; "=="; "!="; "<="; ">=" ]

let one_char_symbols = "(){},.:;+-*/%<>="

let is_digit c = c >= '0' && c <= '9'

let is_ident_start c = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c = '_'

let is_ident_char c = is_ident_start c || is_digit c

let escaped c =
  match c with
  | 'n' -> Some '\n'
  | 't' -> Some '\t'
  | '\\' -> Some '\\'
  | '"' -> Some '"'
  | _ -> None

let hex_value c =
  if c >= '0' && c <= '9' then Char.code c - Char.code '0'
  else if c >= 'A' && c <= 'F' then Char.code c - Char.code 'A' + 10
  else -1

let tokenize (file : string) (src : string) : t array =
  let n = String.length src in
  let rec scan_while i pred = if i < n && pred src.[i] then scan_while (i + 1) pred else i in
  let rec scan_bytes at j rev_chars =
    if j >= n || src.[j] = '\n' then
      Diag.fail at "a bytes literal must end on the line it starts on"
    else if src.[j] = '"' then (j + 1, rev_chars)
    else if src.[j] = '\\' && j + 1 < n then
      if src.[j + 1] = 'x' then
        if j + 3 < n && hex_value src.[j + 2] >= 0 && hex_value src.[j + 3] >= 0 then
          let value = (hex_value src.[j + 2] * 16) + hex_value src.[j + 3] in
          scan_bytes at (j + 4) (Char.chr value :: rev_chars)
        else Diag.fail at "\\x must be followed by two hexadecimal digits (0-9, A-F)"
      else
        match escaped src.[j + 1] with
        | Some c -> scan_bytes at (j + 2) (c :: rev_chars)
        | None -> Diag.fail at ("unknown escape '\\" ^ String.make 1 src.[j + 1] ^ "'")
    else scan_bytes at (j + 1) (src.[j] :: rev_chars)
  in
  let rec go i line col acc =
    let at = { Ast.file; line; col } in
    if i >= n then List.rev ({ tok = EOF; at } :: acc)
    else
      let c = src.[i] in
      if c = '\n' then go (i + 1) (line + 1) Ast.first_col acc
      else if c = ' ' || c = '\t' || c = '\r' then go (i + 1) line (col + 1) acc
      else if is_digit c then begin
        let j = scan_while i is_digit in
        if j < n && is_ident_start src.[j] then
          Diag.fail at "a number cannot be followed directly by a letter";
        let text = String.sub src i (j - i) in
        match Int64.of_string_opt text with
        | Some v -> go j line (col + (j - i)) ({ tok = INT v; at } :: acc)
        | None -> Diag.fail at ("number " ^ text ^ " does not fit in 64 bits")
      end
      else if c = '"' then begin
        let j, rev_chars = scan_bytes at (i + 1) [] in
        let text = String.of_seq (List.to_seq (List.rev rev_chars)) in
        go j line (col + (j - i)) ({ tok = BYTES text; at } :: acc)
      end
      else if is_ident_start c then begin
        let j = scan_while i is_ident_char in
        let text = String.sub src i (j - i) in
        let tok = if List.mem text keywords then KW text else IDENT text in
        go j line (col + (j - i)) ({ tok; at } :: acc)
      end
      else if i + 1 < n && List.mem (String.sub src i 2) two_char_symbols then
        go (i + 2) line (col + 2) ({ tok = SYM (String.sub src i 2); at } :: acc)
      else if String.contains one_char_symbols c then
        go (i + 1) line (col + 1) ({ tok = SYM (String.make 1 c); at } :: acc)
      else Diag.fail at ("unexpected character '" ^ String.make 1 c ^ "'")
  in
  Array.of_list (go 0 Ast.first_line Ast.first_col [])
