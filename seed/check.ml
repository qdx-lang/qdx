open Ast

type context = {
  record_fields : (string * param list) list;
  union_cases : (string * case list) list;
  signatures : (string * (ty list * ty)) list;
}

let type_name t =
  match t with
  | TInt -> "int"
  | TBool -> "bool"
  | TBytes -> "bytes"
  | TNever -> "never"
  | TRecord name | TUnion name -> name

type builtin =
  | Halt
  | Len
  | RawAlloc
  | RawAddr
  | RawPeek
  | RawPoke
  | RawWord
  | RawSyscall
  | RawArgs

let builtins =
  [
    ("halt", (Halt, [ TInt ], TNever));
    ("len", (Len, [ TBytes ], TInt));
    ("raw_alloc", (RawAlloc, [ TInt ], TBytes));
    ("raw_addr", (RawAddr, [ TBytes ], TInt));
    ("raw_peek", (RawPeek, [ TInt ], TInt));
    ("raw_poke", (RawPoke, [ TInt; TInt ], TInt));
    ("raw_word", (RawWord, [ TInt ], TInt));
    ("raw_syscall", (RawSyscall, [ TInt; TInt; TInt; TInt ], TInt));
    ("raw_args", (RawArgs, [], TInt));
  ]

let builtin_signatures =
  List.map (fun (name, (_, param_types, ret)) -> (name, (param_types, ret))) builtins

let builtin_names =
  [
    ("int", "a built-in type");
    ("bool", "a built-in type");
    ("bytes", "a built-in type");
    ("never", "a built-in type");
  ]
  @ List.map (fun (name, _) -> (name, "a built-in function")) builtins

let expect_type pos what want got =
  if got <> TNever && want <> got then
    Diag.fail pos (what ^ " must be " ^ type_name want ^ " but is " ^ type_name got)

let rec field_position fields name index =
  match fields with
  | [] -> None
  | f :: rest ->
    if f.pname = name then Some (index, f.pty) else field_position rest name (index + 1)

let rec case_position cases name index =
  match cases with
  | [] -> None
  | c :: rest ->
    if c.cname = name then Some (index, c.cfields) else case_position rest name (index + 1)

let rec find_case union_cases name =
  match union_cases with
  | [] -> None
  | (union_name, cases) :: rest -> (
    match case_position cases name 0 with
    | Some (index, fields) -> Some (TUnion union_name, Some index, fields)
    | None -> find_case rest name)

let constructor ctx name =
  match List.assoc_opt name ctx.record_fields with
  | Some fields -> Some (TRecord name, None, fields)
  | None -> find_case ctx.union_cases name

let make_target ctx pos name =
  match constructor ctx name with
  | Some target -> target
  | None -> Diag.fail pos ("unknown record or union case '" ^ name ^ "'")

let arm_case union_name cases arm =
  match case_position cases arm.case 0 with
  | Some found -> found
  | None ->
    Diag.fail arm.apos ("'" ^ arm.case ^ "' is not a case of '" ^ union_name ^ "'")

let rec check_expr ctx env e =
  match e.kind with
  | Int _ -> TInt
  | Bool _ -> TBool
  | Bytes _ -> TBytes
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
    if then_type = TNever then else_type
    else begin
      expect_type f.result.pos "'else' branch" then_type else_type;
      then_type
    end
  | Call (name, args) -> check_call ctx env e.pos name args
  | Make (name, inits) -> check_make ctx env e.pos name inits
  | Field (target, name) ->
    let _, field_type = resolve_field ctx env e.pos target name in
    field_type
  | Match (scrutinee, first, rest) -> check_match ctx env e.pos scrutinee first rest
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
     | TBytes | TRecord _ | TUnion _ ->
       Diag.fail a.pos
         ("values of type '" ^ type_name left ^ "' cannot be compared with '==' or '!='")
     | TInt | TBool | TNever -> ());
    expect_type b.pos "right operand" left right;
    TBool
  | And | Or ->
    expect_type a.pos "left operand" TBool left;
    expect_type b.pos "right operand" TBool right;
    TBool

and check_call ctx env pos name args =
  match constructor ctx name with
  | Some _ ->
    if args <> [] then
      Diag.fail pos
        ("fields of '" ^ name ^ "' must be named, as in " ^ name ^ "(field: value)");
    check_make ctx env pos name []
  | None -> check_function_call ctx env pos name args

and check_function_call ctx env pos name args =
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
  let made_type, _, fields = make_target ctx pos name in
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
  made_type

and resolve_field ctx env pos target name =
  match check_expr ctx env target with
  | TRecord record -> (
    match field_position (List.assoc record ctx.record_fields) name 0 with
    | Some found -> found
    | None -> Diag.fail pos ("record '" ^ record ^ "' has no field '" ^ name ^ "'"))
  | (TInt | TBool | TBytes | TNever | TUnion _) as other ->
    Diag.fail target.pos ("only records have fields, but this is " ^ type_name other)

and matched_union ctx env scrutinee =
  match check_expr ctx env scrutinee with
  | TUnion name -> (name, List.assoc name ctx.union_cases)
  | (TInt | TBool | TBytes | TNever | TRecord _) as other ->
    Diag.fail scrutinee.pos ("only unions can be matched, but this is " ^ type_name other)

and check_match ctx env pos scrutinee first rest =
  let union_name, cases = matched_union ctx env scrutinee in
  let first_type = check_arm ctx env union_name cases first in
  let check_later (seen, result) arm =
    if List.mem arm.case seen then
      Diag.fail arm.apos ("case '" ^ arm.case ^ "' is matched more than once");
    let arm_type = check_arm ctx env union_name cases arm in
    if result = TNever then (arm.case :: seen, arm_type)
    else begin
      expect_type arm.body.pos ("'" ^ arm.case ^ "' arm") result arm_type;
      (arm.case :: seen, result)
    end
  in
  let seen, result = List.fold_left check_later ([ first.case ], first_type) rest in
  let missing =
    List.filter (fun name -> not (List.mem name seen)) (List.map (fun c -> c.cname) cases)
  in
  if missing <> [] then
    Diag.fail pos
      ("match on '" ^ union_name ^ "' is missing: " ^ String.concat ", " missing);
  result

and check_arm ctx env union_name cases arm =
  let _, fields = arm_case union_name cases arm in
  if List.length arm.binders <> List.length fields then
    Diag.fail arm.apos
      ("'" ^ arm.case ^ "' has " ^ string_of_int (List.length fields)
       ^ " field(s) but the pattern names " ^ string_of_int (List.length arm.binders));
  let bind (seen, env) binder f =
    if List.mem binder seen then
      Diag.fail arm.apos ("pattern names '" ^ binder ^ "' more than once");
    (binder :: seen, (binder, f.pty) :: env)
  in
  let _, env = List.fold_left2 bind ([], env) arm.binders fields in
  check_expr ctx env arm.body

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

let claim names pos name kind =
  (match List.assoc_opt name names with
   | Some existing -> Diag.fail pos ("'" ^ name ^ "' is already " ^ existing)
   | None -> ());
  (name, kind) :: names

let check_fields pos owner fields =
  let add seen f =
    if List.mem f.pname seen then
      Diag.fail pos ("field '" ^ f.pname ^ "' of '" ^ owner ^ "' is declared more than once");
    f.pname :: seen
  in
  let _ = List.fold_left add [] fields in
  ()

let claim_record names r =
  check_fields r.rpos r.rname r.fields;
  claim names r.rpos r.rname "a record"

let claim_case names c =
  check_fields c.cpos c.cname c.cfields;
  claim names c.cpos c.cname "a union case"

let claim_union names u =
  List.fold_left claim_case (claim names u.upos u.uname "a union") u.cases

let claim_func names f = claim names f.fpos f.name "a function"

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
  | None -> Diag.fail_program "no 'main' function (expected: fn main() -> int)"
  | Some f ->
    if f.params <> [] || f.ret <> TInt then
      Diag.fail f.fpos "'main' must take no parameters and return int"

let signature f = (f.name, (List.map (fun p -> p.pty) f.params, f.ret))

let check_program (prog : program) : context =
  let names = List.fold_left claim_record builtin_names prog.records in
  let names = List.fold_left claim_union names prog.unions in
  let _ = List.fold_left claim_func names prog.funcs in
  let ctx =
    {
      record_fields = List.map (fun r -> (r.rname, r.fields)) prog.records;
      union_cases = List.map (fun u -> (u.uname, u.cases)) prog.unions;
      signatures = builtin_signatures @ List.map signature prog.funcs;
    }
  in
  List.iter (check_func ctx) prog.funcs;
  check_main prog.funcs;
  ctx
