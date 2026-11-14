type pos = { file : string; line : int; col : int }

let first_line = 1
let first_col = 1

type ty = TInt | TBool | TBytes | TNever | TRecord of string | TUnion of string

type binop =
  | Add | Sub | Mul | Div | Mod
  | Eq | Ne | Lt | Le | Gt | Ge
  | And | Or

type unop = Neg | Not

type expr = { pos : pos; kind : expr_kind }

and expr_kind =
  | Int of int64
  | Bool of bool
  | Bytes of string
  | Var of string
  | Unary of unop * expr
  | Binary of binop * expr * expr
  | If of expr * block * block
  | Call of string * expr list
  | Make of string * (string * expr) list
  | Field of expr * string
  | Match of expr * arm * arm list
  | Block of block

and stmt =
  | Let of pos * string * ty option * expr
  | Expr of expr

and block = { stmts : stmt list; result : expr }

and arm = { apos : pos; case : string; binders : string list; body : expr }

type param = { pname : string; pty : ty }

type record = { rpos : pos; rname : string; fields : param list }

type case = { cpos : pos; cname : string; cfields : param list }

type union = { upos : pos; uname : string; cases : case list }

type func = {
  fpos : pos;
  name : string;
  params : param list;
  ret : ty;
  body : block;
}

type program = { records : record list; unions : union list; funcs : func list }
