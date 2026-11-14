let stop message =
  prerr_endline message;
  exit 1

let read_file path =
  match open_in_bin path with
  | exception Sys_error message -> stop ("qdx0: " ^ message)
  | ic ->
    let text = really_input_string ic (in_channel_length ic) in
    close_in ic;
    text

let () =
  match Array.to_list Sys.argv with
  | [ _; input; "-o"; output ] ->
    Diag.file := input;
    let prog = Parser.parse_program (Lexer.tokenize (read_file input)) in
    let ctx = Check.check_program prog in
    Elf.write output (Codegen.gen_program ctx prog)
  | _ -> stop "usage: qdx0 <input.qdx> -o <output>"
