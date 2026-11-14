let file = ref ""

let fail (pos : Ast.pos) (msg : string) =
  prerr_endline
    (!file ^ ":" ^ string_of_int pos.Ast.line ^ ":" ^ string_of_int pos.Ast.col
     ^ ": error: " ^ msg);
  exit 1
