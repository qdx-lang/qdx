open Ast

type state = {
  toks : Lexer.t array;
  record_names : string list;
  union_names : string list;
  mutable i : int;
}

let tok st = st.toks.(st.i).Lexer.tok

let tok_after st = st.toks.(min (st.i + 1) (Array.length st.toks - 1)).Lexer.tok

let at st = st.toks.(st.i).Lexer.at

let advance st = if st.i < Array.length st.toks - 1 then st.i <- st.i + 1

let describe t =
  match t with
  | Lexer.INT n -> "number " ^ Int64.to_string n
  | Lexer.BYTES _ -> "a bytes literal"
  | Lexer.IDENT s -> "name '" ^ s ^ "'"
  | Lexer.KW s -> "keyword '" ^ s ^ "'"
  | Lexer.SYM s -> "'" ^ s ^ "'"
  | Lexer.EOF -> "end of file"

let is_sym st s = tok st = Lexer.SYM s

let is_kw st s = tok st = Lexer.KW s

let expected st what =
  Diag.fail (at st) ("expected " ^ what ^ " but found " ^ describe (tok st))

let expect_sym st s = if is_sym st s then advance st else expected st ("'" ^ s ^ "'")

let expect_kw st s = if is_kw st s then advance st else expected st ("'" ^ s ^ "'")

let expect_ident st =
  match tok st with
  | Lexer.IDENT s -> advance st; s
  | _ -> expected st "a name"

let parse_type st =
  let p = at st in
  match expect_ident st with
  | "int" -> TInt
  | "bool" -> TBool
  | "bytes" -> TBytes
  | "never" -> TNever
  | other ->
    if List.mem other st.record_names then TRecord other
    else if List.mem other st.union_names then TUnion other
    else
      Diag.fail p
        ("unknown type '" ^ other
         ^ "' (known types: int, bool, bytes, never and declared records and unions)")

let comparison_op t =
  match t with
  | Lexer.SYM "==" -> Some Eq
  | Lexer.SYM "!=" -> Some Ne
  | Lexer.SYM "<" -> Some Lt
  | Lexer.SYM "<=" -> Some Le
  | Lexer.SYM ">" -> Some Gt
  | Lexer.SYM ">=" -> Some Ge
  | _ -> None

let additive_op t =
  match t with
  | Lexer.SYM "+" -> Some Add
  | Lexer.SYM "-" -> Some Sub
  | _ -> None

let multiplicative_op t =
  match t with
  | Lexer.SYM "*" -> Some Mul
  | Lexer.SYM "/" -> Some Div
  | Lexer.SYM "%" -> Some Mod
  | _ -> None

let rec parse_expr st = parse_or st

and parse_or st =
  let rec loop lhs =
    if is_kw st "or" then begin
      let p = at st in
      advance st;
      let rhs = parse_and st in
      loop { pos = p; kind = Binary (Or, lhs, rhs) }
    end
    else lhs
  in
  loop (parse_and st)

and parse_and st =
  let rec loop lhs =
    if is_kw st "and" then begin
      let p = at st in
      advance st;
      let rhs = parse_not st in
      loop { pos = p; kind = Binary (And, lhs, rhs) }
    end
    else lhs
  in
  loop (parse_not st)

and parse_not st =
  if is_kw st "not" then begin
    let p = at st in
    advance st;
    let operand = parse_not st in
    { pos = p; kind = Unary (Not, operand) }
  end
  else parse_comparison st

and parse_comparison st =
  let lhs = parse_additive st in
  match comparison_op (tok st) with
  | Some op ->
    let p = at st in
    advance st;
    let rhs = parse_additive st in
    { pos = p; kind = Binary (op, lhs, rhs) }
  | None -> lhs

and parse_additive st =
  let rec loop lhs =
    match additive_op (tok st) with
    | Some op ->
      let p = at st in
      advance st;
      let rhs = parse_multiplicative st in
      loop { pos = p; kind = Binary (op, lhs, rhs) }
    | None -> lhs
  in
  loop (parse_multiplicative st)

and parse_multiplicative st =
  let rec loop lhs =
    match multiplicative_op (tok st) with
    | Some op ->
      let p = at st in
      advance st;
      let rhs = parse_unary st in
      loop { pos = p; kind = Binary (op, lhs, rhs) }
    | None -> lhs
  in
  loop (parse_unary st)

and parse_unary st =
  if is_sym st "-" then begin
    let p = at st in
    advance st;
    let operand = parse_unary st in
    { pos = p; kind = Unary (Neg, operand) }
  end
  else parse_field_access st

and parse_field_access st =
  let rec loop target =
    if is_sym st "." then begin
      let p = at st in
      advance st;
      let name = expect_ident st in
      loop { pos = p; kind = Field (target, name) }
    end
    else target
  in
  loop (parse_primary st)

and parse_primary st =
  let p = at st in
  match tok st with
  | Lexer.INT n -> advance st; { pos = p; kind = Int n }
  | Lexer.BYTES s -> advance st; { pos = p; kind = Bytes s }
  | Lexer.KW "true" -> advance st; { pos = p; kind = Bool true }
  | Lexer.KW "false" -> advance st; { pos = p; kind = Bool false }
  | Lexer.KW "if" -> parse_if st
  | Lexer.KW "match" -> parse_match st
  | Lexer.IDENT name ->
    advance st;
    if not (is_sym st "(") then { pos = p; kind = Var name }
    else begin
      advance st;
      if starts_named_value st then
        let inits = parse_inits st in
        { pos = p; kind = Make (name, inits) }
      else
        let args = parse_args st in
        { pos = p; kind = Call (name, args) }
    end
  | Lexer.SYM "(" ->
    advance st;
    let e = parse_expr st in
    expect_sym st ")";
    e
  | Lexer.SYM "{" ->
    let b = parse_block st in
    { pos = p; kind = Block b }
  | _ -> expected st "an expression"

and parse_args st =
  if is_sym st ")" then begin advance st; [] end
  else
    let rec loop acc =
      let e = parse_expr st in
      if is_sym st "," then begin advance st; loop (e :: acc) end
      else begin expect_sym st ")"; List.rev (e :: acc) end
    in
    loop []

and starts_named_value st =
  match (tok st, tok_after st) with
  | Lexer.IDENT _, Lexer.SYM ":" -> true
  | _ -> false

and parse_match st =
  let p = at st in
  expect_kw st "match";
  let scrutinee = parse_expr st in
  expect_sym st "{";
  let first = parse_arm st in
  let rec loop acc =
    if is_sym st "," then begin
      advance st;
      let arm = parse_arm st in
      loop (arm :: acc)
    end
    else begin expect_sym st "}"; List.rev acc end
  in
  let rest = loop [] in
  { pos = p; kind = Match (scrutinee, first, rest) }

and parse_arm st =
  let apos = at st in
  let case = expect_ident st in
  expect_sym st "(";
  let binders = parse_binders st in
  expect_sym st "=>";
  let body = parse_expr st in
  { apos; case; binders; body }

and parse_binders st =
  if is_sym st ")" then begin advance st; [] end
  else
    let rec loop acc =
      let binder = expect_ident st in
      if is_sym st "," then begin advance st; loop (binder :: acc) end
      else begin expect_sym st ")"; List.rev (binder :: acc) end
    in
    loop []

and parse_inits st =
  if is_sym st ")" then begin advance st; [] end
  else
    let rec loop acc =
      let field = expect_ident st in
      expect_sym st ":";
      let value = parse_expr st in
      let acc = (field, value) :: acc in
      if is_sym st "," then begin advance st; loop acc end
      else begin expect_sym st ")"; List.rev acc end
    in
    loop []

and parse_if st =
  let p = at st in
  expect_kw st "if";
  let cond = parse_expr st in
  let then_ = parse_block st in
  if not (is_kw st "else") then
    Diag.fail (at st) "'if' needs an 'else' branch, because it produces a value";
  advance st;
  let else_ =
    if is_kw st "if" then { stmts = []; result = parse_if st } else parse_block st
  in
  { pos = p; kind = If (cond, then_, else_) }

and parse_block st =
  expect_sym st "{";
  let rec loop acc =
    if is_kw st "let" then begin
      let p = at st in
      advance st;
      let name = expect_ident st in
      let ann =
        if is_sym st ":" then begin advance st; Some (parse_type st) end else None
      in
      expect_sym st "=";
      let e = parse_expr st in
      expect_sym st ";";
      loop (Let (p, name, ann, e) :: acc)
    end
    else if is_sym st "}" then
      Diag.fail (at st) "a block must end with a result expression"
    else begin
      let e = parse_expr st in
      if is_sym st ";" then begin advance st; loop (Expr e :: acc) end
      else begin
        expect_sym st "}";
        { stmts = List.rev acc; result = e }
      end
    end
  in
  loop []

let parse_typed_names st closer =
  if is_sym st closer then begin advance st; [] end
  else
    let rec loop acc =
      let pname = expect_ident st in
      expect_sym st ":";
      let pty = parse_type st in
      let acc = { pname; pty } :: acc in
      if is_sym st "," then begin advance st; loop acc end
      else begin expect_sym st closer; List.rev acc end
    in
    loop []

let parse_record st =
  let rpos = at st in
  expect_kw st "record";
  let rname = expect_ident st in
  expect_sym st "{";
  let fields = parse_typed_names st "}" in
  { rpos; rname; fields }

let parse_func st =
  let fpos = at st in
  expect_kw st "fn";
  let name = expect_ident st in
  expect_sym st "(";
  let params = parse_typed_names st ")" in
  expect_sym st "->";
  let ret = parse_type st in
  let body = parse_block st in
  { fpos; name; params; ret; body }

let parse_case st =
  let cpos = at st in
  let cname = expect_ident st in
  expect_sym st "(";
  let cfields = parse_typed_names st ")" in
  { cpos; cname; cfields }

let parse_union st =
  let upos = at st in
  expect_kw st "union";
  let uname = expect_ident st in
  expect_sym st "{";
  let rec loop acc =
    let c = parse_case st in
    if is_sym st "," then begin advance st; loop (c :: acc) end
    else begin expect_sym st "}"; List.rev (c :: acc) end
  in
  let cases = loop [] in
  { upos; uname; cases }

let names_declared_with keyword (toks : Lexer.t array) =
  let rec scan i names =
    if i + 1 >= Array.length toks then names
    else
      match (toks.(i).Lexer.tok, toks.(i + 1).Lexer.tok) with
      | Lexer.KW found, Lexer.IDENT name when found = keyword -> scan (i + 1) (name :: names)
      | _ -> scan (i + 1) names
  in
  scan 0 []

let parse_file record_names union_names (records, unions, funcs) toks =
  let st = { toks; record_names; union_names; i = 0 } in
  let rec loop records unions funcs =
    if tok st = Lexer.EOF then (records, unions, funcs)
    else if is_kw st "fn" then
      let f = parse_func st in
      loop records unions (f :: funcs)
    else if is_kw st "record" then
      let r = parse_record st in
      loop (r :: records) unions funcs
    else if is_kw st "union" then
      let u = parse_union st in
      loop records (u :: unions) funcs
    else expected st "'fn', 'record' or 'union'"
  in
  loop records unions funcs

let parse_program (files : Lexer.t array list) : program =
  let record_names = List.concat_map (names_declared_with "record") files in
  let union_names = List.concat_map (names_declared_with "union") files in
  let records, unions, funcs =
    List.fold_left (parse_file record_names union_names) ([], [], []) files
  in
  { records = List.rev records; unions = List.rev unions; funcs = List.rev funcs }
