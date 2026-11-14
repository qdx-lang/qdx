type pos = { line : int; col : int }

let start_of_file = { line = 1; col = 1 }

type ty = TInt | TBool | TRecord of string

type binop =
  | Add | Sub | Mul | Div | Mod
  | Eq | Ne | Lt | Le | Gt | Ge
  | And | Or

type unop = Neg | Not

type expr = { pos : pos; kind : expr_kind }

and expr_kind =
  | Int of int64
  | Bool of bool
  | Var of string
  | Unary of unop * expr
  | Binary of binop * expr * expr
  | If of expr * block * block
  | Call of string * expr list
  | Make of string * (string * expr) list
  | Field of expr * string
  | Block of block

and stmt =
  | Let of pos * string * ty option * expr
  | Expr of expr

and block = { stmts : stmt list; result : expr }

type param = { pname : string; pty : ty }

type record = { rpos : pos; rname : string; fields : param list }

type func = {
  fpos : pos;
  name : string;
  params : param list;
  ret : ty;
  body : block;
}

type program = { records : record list; funcs : func list }
