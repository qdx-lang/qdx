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

let rec split_args args inputs =
  match args with
  | [ "-o"; output ] -> if inputs = [] then None else Some (List.rev inputs, output)
  | [] | "-o" :: _ -> None
  | input :: rest -> split_args rest (input :: inputs)

let () =
  match split_args (List.tl (Array.to_list Sys.argv)) [] with
  | Some (inputs, output) ->
    let files = List.map (fun path -> Lexer.tokenize path (read_file path)) inputs in
    let prog = Parser.parse_program files in
    let ctx = Check.check_program prog in
    Elf.write output (Codegen.gen_program ctx prog)
  | None -> stop "usage: qdx0 <input.qdx>... -o <output>"
