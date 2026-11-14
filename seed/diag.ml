let fail (pos : Ast.pos) (msg : string) =
  prerr_endline
    (pos.Ast.file ^ ":" ^ string_of_int pos.Ast.line ^ ":" ^ string_of_int pos.Ast.col
     ^ ": error: " ^ msg);
  exit 1

let fail_program (msg : string) =
  prerr_endline ("error: " ^ msg);
  exit 1
