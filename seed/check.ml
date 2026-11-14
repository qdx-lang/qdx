open Ast

type context = {
  record_fields : (string * param list) list;
  signatures : (string * (ty list * ty)) list;
}

let type_name t =
  match t with
  | TInt -> "int"
  | TBool -> "bool"
  | TRecord name -> name

let builtin_types = [ "int"; "bool" ]

let builtin_signatures = [ ("put", ([ TInt ], TInt)) ]

let expect_type pos what want got =
  if want <> got then
    Diag.fail pos (what ^ " must be " ^ type_name want ^ " but is " ^ type_name got)

let rec field_position fields name index =
  match fields with
  | [] -> None
  | f :: rest ->
    if f.pname = name then Some (index, f.pty) else field_position rest name (index + 1)

let rec check_expr ctx env e =
  match e.kind with
  | Int _ -> TInt
  | Bool _ -> TBool
  | Var x -> (
    match List.assoc_opt x env with
    | Some t -> t
    | None -> Diag.fail e.pos ("unknown name '" ^ x ^ "'"))
  | Unary (Neg, a) ->
    expect_type a.pos "operand of '-'" TInt (check_expr ctx env a);
    TInt
  | Unary (Not, a) ->
    expect_type a.pos "operand of 'not'" TBool (check_expr ctx env a);
    TBool
  | Binary (op, a, b) -> check_binary ctx env op a b
  | If (c, t, f) ->
    expect_type c.pos "condition of 'if'" TBool (check_expr ctx env c);
    let then_type = check_block ctx env t in
    let else_type = check_block ctx env f in
    expect_type f.result.pos "'else' branch" then_type else_type;
    then_type
  | Call (name, args) -> check_call ctx env e.pos name args
  | Make (name, inits) -> check_make ctx env e.pos name inits
  | Field (target, name) ->
    let _, field_type = resolve_field ctx env e.pos target name in
    field_type
  | Block b -> check_block ctx env b

and check_binary ctx env op a b =
  let left = check_expr ctx env a in
  let right = check_expr ctx env b in
  match op with
  | Add | Sub | Mul | Div | Mod ->
    expect_type a.pos "left operand" TInt left;
    expect_type b.pos "right operand" TInt right;
    TInt
  | Lt | Le | Gt | Ge ->
    expect_type a.pos "left operand" TInt left;
    expect_type b.pos "right operand" TInt right;
    TBool
  | Eq | Ne ->
    (match left with
     | TRecord _ -> Diag.fail a.pos "records cannot be compared with '==' or '!='"
     | TInt | TBool -> ());
    expect_type b.pos "right operand" left right;
    TBool
  | And | Or ->
    expect_type a.pos "left operand" TBool left;
    expect_type b.pos "right operand" TBool right;
    TBool

and check_call ctx env pos name args =
  match List.assoc_opt name ctx.signatures with
  | None -> Diag.fail pos ("unknown function '" ^ name ^ "'")
  | Some (param_types, ret) ->
    if List.length args <> List.length param_types then
      Diag.fail pos
        ("'" ^ name ^ "' takes " ^ string_of_int (List.length param_types)
         ^ " argument(s) but was given " ^ string_of_int (List.length args));
    List.iter2
      (fun (a : expr) want ->
        expect_type a.pos ("argument of '" ^ name ^ "'") want (check_expr ctx env a))
      args param_types;
    ret

and check_make ctx env pos name inits =
  let fields = List.assoc name ctx.record_fields in
  let wanted = List.map (fun f -> f.pname) fields in
  let given = List.map (fun (field, _) -> field) inits in
  if given <> wanted then
    Diag.fail pos
      ("'" ^ name ^ "' takes fields (" ^ String.concat ", " wanted ^ ") in that order");
  List.iter2
    (fun (field, (value : expr)) f ->
      expect_type value.pos
        ("field '" ^ field ^ "' of '" ^ name ^ "'")
        f.pty (check_expr ctx env value))
    inits fields;
  TRecord name

and resolve_field ctx env pos target name =
  match check_expr ctx env target with
  | TRecord record -> (
    match field_position (List.assoc record ctx.record_fields) name 0 with
    | Some found -> found
    | None -> Diag.fail pos ("record '" ^ record ^ "' has no field '" ^ name ^ "'"))
  | (TInt | TBool) as other ->
    Diag.fail target.pos ("only records have fields, but this is " ^ type_name other)

and check_block ctx env b =
  let env = List.fold_left (check_stmt ctx) env b.stmts in
  check_expr ctx env b.result

and check_stmt ctx env s =
  match s with
  | Let (_, name, ann, e) ->
    let t = check_expr ctx env e in
    (match ann with
     | Some want -> expect_type e.pos ("value of '" ^ name ^ "'") want t
     | None -> ());
    (name, t) :: env
  | Expr e ->
    let _ = check_expr ctx env e in
    env

let declare_record record_fields r =
  if List.mem r.rname builtin_types then
    Diag.fail r.rpos ("'" ^ r.rname ^ "' is a built-in type");
  if List.mem_assoc r.rname record_fields then
    Diag.fail r.rpos ("record '" ^ r.rname ^ "' is defined more than once");
  let add_field seen f =
    if List.mem f.pname seen then
      Diag.fail r.rpos
        ("field '" ^ f.pname ^ "' of '" ^ r.rname ^ "' is declared more than once");
    f.pname :: seen
  in
  let _ = List.fold_left add_field [] r.fields in
  (r.rname, r.fields) :: record_fields

let declare_func record_fields signatures f =
  if List.mem_assoc f.name builtin_signatures then
    Diag.fail f.fpos ("'" ^ f.name ^ "' is a built-in function and cannot be redefined");
  if List.mem_assoc f.name record_fields then
    Diag.fail f.fpos ("'" ^ f.name ^ "' is already a record");
  if List.mem_assoc f.name signatures then
    Diag.fail f.fpos ("function '" ^ f.name ^ "' is defined more than once");
  (f.name, (List.map (fun p -> p.pty) f.params, f.ret)) :: signatures

let check_func ctx f =
  let add_param env p =
    if List.mem_assoc p.pname env then
      Diag.fail f.fpos
        ("parameter '" ^ p.pname ^ "' of '" ^ f.name ^ "' is declared more than once");
    (p.pname, p.pty) :: env
  in
  let env = List.fold_left add_param [] f.params in
  let got = check_block ctx env f.body in
  expect_type f.body.result.pos ("result of '" ^ f.name ^ "'") f.ret got

let check_main funcs =
  match List.find_opt (fun f -> f.name = "main") funcs with
  | None -> Diag.fail start_of_file "no 'main' function (expected: fn main() -> int)"
  | Some f ->
    if f.params <> [] || f.ret <> TInt then
      Diag.fail f.fpos "'main' must take no parameters and return int"

let check_program (prog : program) : context =
  let record_fields = List.fold_left declare_record [] prog.records in
  let signatures =
    List.fold_left (declare_func record_fields) builtin_signatures prog.funcs
  in
  let ctx = { record_fields; signatures } in
  List.iter (check_func ctx) prog.funcs;
  check_main prog.funcs;
  ctx
