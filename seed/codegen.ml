open Ast

let word = 8
let bits_per_byte = 8
let imm32_size = 4
let saved_words_above_frame_base = 2
let union_tag_words = 1
let record_tag_words = 0
let bytes_length_size = word
let bytes_terminator_size = 1

type fn_state = {
  ctx : Check.context;
  slots : int ref;
  self_name : string;
  self_param_disps : int list;
  body_start : int;
}

let rev_code : int list ref = ref []
let length = ref 0
let patches : (int * int) list ref = ref []
let calls : (int * string) list ref = ref []
let literals : (int * string) list ref = ref []
let func_addrs : (string * int) list ref = ref []
let alloc_addr = ref 0

let here () = !length

let byte b =
  rev_code := b land 0xFF :: !rev_code;
  length := !length + 1

let bytes bs = List.iter byte bs

let rec little_endian count (v : int64) =
  if count > 0 then begin
    byte (Int64.to_int (Int64.logand v 0xFFL));
    little_endian (count - 1) (Int64.shift_right v bits_per_byte)
  end

let i32 v = little_endian imm32_size (Int64.of_int v)

let i64 v = little_endian word v

let hole () =
  let p = here () in
  i32 0;
  p

let patch_value p v = patches := (p, v) :: !patches

let patch_jump p target = patch_value p (target - (p + imm32_size))

let push_rax () = byte 0x50
let pop_rax () = byte 0x58
let push_rcx () = byte 0x51
let pop_rcx () = byte 0x59
let pop_rdx () = byte 0x5A
let pop_rsi () = byte 0x5E
let pop_rdi () = byte 0x5F
let push_rbp () = byte 0x55
let pop_rbp () = byte 0x5D
let ret () = byte 0xC3
let syscall () = bytes [ 0x0F; 0x05 ]

let mov_rax_imm64 v = bytes [ 0x48; 0xB8 ]; i64 v
let mov_eax_imm32 v = byte 0xB8; i32 v
let mov_ecx_imm32 v = byte 0xB9; i32 v
let xor_edi_edi () = bytes [ 0x31; 0xFF ]

let mov_rbp_rsp () = bytes [ 0x48; 0x89; 0xE5 ]
let mov_rsp_rbp () = bytes [ 0x48; 0x89; 0xEC ]
let mov_rcx_rax () = bytes [ 0x48; 0x89; 0xC1 ]
let mov_rax_rcx () = bytes [ 0x48; 0x89; 0xC8 ]
let mov_rax_rdx () = bytes [ 0x48; 0x89; 0xD0 ]
let mov_rdi_rax () = bytes [ 0x48; 0x89; 0xC7 ]
let mov_rcx_r15 () = bytes [ 0x4C; 0x89; 0xF9 ]
let mov_r15_rax () = bytes [ 0x49; 0x89; 0xC7 ]
let mov_r14_rax () = bytes [ 0x49; 0x89; 0xC6 ]
let mov_r13_rsp () = bytes [ 0x49; 0x89; 0xE5 ]
let mov_rax_r13 () = bytes [ 0x4C; 0x89; 0xE8 ]

let mov_rax_from_frame disp = bytes [ 0x48; 0x8B; 0x85 ]; i32 disp
let mov_frame_from_rax disp = bytes [ 0x48; 0x89; 0x85 ]; i32 disp
let mov_rax_from_rax_plus disp = bytes [ 0x48; 0x8B; 0x80 ]; i32 disp
let mov_rax_plus_from_rcx disp = bytes [ 0x48; 0x89; 0x88 ]; i32 disp
let movzx_eax_byte_at_rax () = bytes [ 0x0F; 0xB6; 0x00 ]
let mov_byte_at_rcx_al () = bytes [ 0x88; 0x01 ]
let lea_rax_rip_plus () = bytes [ 0x48; 0x8D; 0x05 ]; hole ()

let add_rax_rcx () = bytes [ 0x48; 0x01; 0xC8 ]
let sub_rax_rcx () = bytes [ 0x48; 0x29; 0xC8 ]
let imul_rax_rcx () = bytes [ 0x48; 0x0F; 0xAF; 0xC1 ]
let cqo () = bytes [ 0x48; 0x99 ]
let idiv_rcx () = bytes [ 0x48; 0xF7; 0xF9 ]
let neg_rax () = bytes [ 0x48; 0xF7; 0xD8 ]
let xor_rax_1 () = bytes [ 0x48; 0x83; 0xF0; 0x01 ]
let add_rax_imm8 v = bytes [ 0x48; 0x83; 0xC0; v ]
let and_rax_imm8 v = bytes [ 0x48; 0x83; 0xE0; v ]
let add_r15_rax () = bytes [ 0x49; 0x01; 0xC7 ]
let lea_rdi_r15_plus disp = bytes [ 0x49; 0x8D; 0xBF ]; i32 disp
let and_rdi_imm32 v = bytes [ 0x48; 0x81; 0xE7 ]; i32 v

let test_rax_rax () = bytes [ 0x48; 0x85; 0xC0 ]
let cmp_rax_rcx () = bytes [ 0x48; 0x39; 0xC8 ]
let cmp_rax_imm32 v = bytes [ 0x48; 0x3D ]; i32 v
let cmp_r15_r14 () = bytes [ 0x4D; 0x39; 0xF7 ]
let movzx_rax_al () = bytes [ 0x48; 0x0F; 0xB6; 0xC0 ]
let set_al condition = bytes [ 0x0F; condition; 0xC0 ]

let if_equal = 0x94
let if_not_equal = 0x95
let if_less = 0x9C
let if_less_or_equal = 0x9E
let if_greater = 0x9F
let if_greater_or_equal = 0x9D

let sub_rsp_imm32 () = bytes [ 0x48; 0x81; 0xEC ]; hole ()
let add_rsp_imm32 v = bytes [ 0x48; 0x81; 0xC4 ]; i32 v

let jz_rel32 () = bytes [ 0x0F; 0x84 ]; hole ()
let jnz_rel32 () = bytes [ 0x0F; 0x85 ]; hole ()
let jbe_rel32 () = bytes [ 0x0F; 0x86 ]; hole ()
let jmp_rel32 () = byte 0xE9; hole ()

let call_rel32 name =
  byte 0xE8;
  let site = hole () in
  calls := (site, name) :: !calls

let call_addr target =
  byte 0xE8;
  let site = hole () in
  patch_jump site target

let compare condition =
  cmp_rax_rcx ();
  set_al condition;
  movzx_rax_al ()

let types env = List.map (fun (name, (_, t)) -> (name, t)) env

let rec store_fields tag_words index =
  if index >= 0 then begin
    pop_rcx ();
    mov_rax_plus_from_rcx (word * (tag_words + index));
    store_fields tag_words (index - 1)
  end

let new_slot fs =
  fs.slots := !(fs.slots) + 1;
  -word * !(fs.slots)

let gen_raw_alloc () =
  pop_rax ();
  push_rax ();
  add_rax_imm8 (bytes_length_size + bytes_terminator_size + (word - 1));
  and_rax_imm8 (-word);
  call_addr !alloc_addr;
  pop_rcx ();
  mov_rax_plus_from_rcx 0

let gen_builtin_body builtin =
  match builtin with
  | Check.Len -> pop_rax (); mov_rax_from_rax_plus 0
  | Check.RawAlloc -> gen_raw_alloc ()
  | Check.RawAddr -> pop_rax (); add_rax_imm8 bytes_length_size
  | Check.RawPeek -> pop_rax (); movzx_eax_byte_at_rax ()
  | Check.RawPoke -> pop_rax (); pop_rcx (); mov_byte_at_rcx_al ()
  | Check.RawWord -> pop_rax (); mov_rax_from_rax_plus 0
  | Check.RawSyscall -> pop_rdx (); pop_rsi (); pop_rdi (); pop_rax (); syscall ()
  | Check.RawArgs -> mov_rax_r13 ()

let rec gen_expr fs env tail e =
  match e.kind with
  | Int n -> mov_rax_imm64 n
  | Bool b -> mov_rax_imm64 (if b then 1L else 0L)
  | Bytes s ->
    let site = lea_rax_rip_plus () in
    literals := (site, s) :: !literals
  | Var x ->
    let disp, _ = List.assoc x env in
    mov_rax_from_frame disp
  | Unary (Neg, a) -> gen_expr fs env false a; neg_rax ()
  | Unary (Not, a) -> gen_expr fs env false a; xor_rax_1 ()
  | Binary (op, a, b) -> gen_binary fs env op a b
  | If (c, t, f) -> gen_if fs env tail c t f
  | Call (name, args) -> gen_named_call fs env tail name args
  | Make (name, inits) ->
    let _, tag, _ = Check.make_target fs.ctx e.pos name in
    gen_make fs env tag inits
  | Match (scrutinee, first, rest) -> gen_match fs env tail scrutinee (first :: rest)
  | Field (target, name) ->
    let index, _ = Check.resolve_field fs.ctx (types env) e.pos target name in
    gen_expr fs env false target;
    mov_rax_from_rax_plus (word * index)
  | Block b -> gen_block fs env tail b

and gen_binary fs env op a b =
  match op with
  | And -> gen_short_circuit fs env jz_rel32 a b
  | Or -> gen_short_circuit fs env jnz_rel32 a b
  | Add -> gen_operands fs env a b; add_rax_rcx ()
  | Sub -> gen_operands fs env a b; sub_rax_rcx ()
  | Mul -> gen_operands fs env a b; imul_rax_rcx ()
  | Div -> gen_operands fs env a b; cqo (); idiv_rcx ()
  | Mod -> gen_operands fs env a b; cqo (); idiv_rcx (); mov_rax_rdx ()
  | Eq -> gen_operands fs env a b; compare if_equal
  | Ne -> gen_operands fs env a b; compare if_not_equal
  | Lt -> gen_operands fs env a b; compare if_less
  | Le -> gen_operands fs env a b; compare if_less_or_equal
  | Gt -> gen_operands fs env a b; compare if_greater
  | Ge -> gen_operands fs env a b; compare if_greater_or_equal

and gen_operands fs env a b =
  gen_expr fs env false a;
  push_rax ();
  gen_expr fs env false b;
  mov_rcx_rax ();
  pop_rax ()

and gen_short_circuit fs env jump_when_decided a b =
  gen_expr fs env false a;
  test_rax_rax ();
  let decided = jump_when_decided () in
  gen_expr fs env false b;
  patch_jump decided (here ())

and gen_if fs env tail c t f =
  gen_expr fs env false c;
  test_rax_rax ();
  let to_else = jz_rel32 () in
  gen_block fs env tail t;
  let to_end = jmp_rel32 () in
  patch_jump to_else (here ());
  gen_block fs env tail f;
  patch_jump to_end (here ())

and gen_named_call fs env tail name args =
  match Check.constructor fs.ctx name with
  | Some (_, tag, _) -> gen_make fs env tag []
  | None -> (
    match List.assoc_opt name Check.builtins with
    | Some (builtin, _, _) ->
      gen_pushed_args fs env args;
      gen_builtin_body builtin
    | None ->
      if tail && name = fs.self_name then gen_self_tail_call fs env args
      else gen_call fs env name args)

and gen_pushed_args fs env args =
  List.iter (fun a -> gen_expr fs env false a; push_rax ()) args

and gen_call fs env name args =
  gen_pushed_args fs env args;
  call_rel32 name;
  if args <> [] then add_rsp_imm32 (word * List.length args)

and gen_self_tail_call fs env args =
  gen_pushed_args fs env args;
  List.iter (fun disp -> pop_rax (); mov_frame_from_rax disp) (List.rev fs.self_param_disps);
  let back_to_start = jmp_rel32 () in
  patch_jump back_to_start fs.body_start

and gen_make fs env tag inits =
  List.iter (fun (_, value) -> gen_expr fs env false value; push_rax ()) inits;
  let count = List.length inits in
  match tag with
  | None ->
    mov_eax_imm32 (word * (record_tag_words + count));
    call_addr !alloc_addr;
    store_fields record_tag_words (count - 1)
  | Some case_index ->
    mov_eax_imm32 (word * (union_tag_words + count));
    call_addr !alloc_addr;
    store_fields union_tag_words (count - 1);
    mov_ecx_imm32 case_index;
    mov_rax_plus_from_rcx 0

and gen_match fs env tail scrutinee arms =
  let union_name, cases = Check.matched_union fs.ctx (types env) scrutinee in
  gen_expr fs env false scrutinee;
  let subject = new_slot fs in
  mov_frame_from_rax subject;
  gen_arms fs env tail union_name cases subject arms

and gen_arms fs env tail union_name cases subject arms =
  match arms with
  | [] -> ()
  | [ last ] -> gen_arm fs env tail union_name cases subject last
  | arm :: later ->
    let case_index, _ = Check.arm_case union_name cases arm in
    mov_rax_from_frame subject;
    mov_rax_from_rax_plus 0;
    cmp_rax_imm32 case_index;
    let to_next_arm = jnz_rel32 () in
    gen_arm fs env tail union_name cases subject arm;
    let to_end = jmp_rel32 () in
    patch_jump to_next_arm (here ());
    gen_arms fs env tail union_name cases subject later;
    patch_jump to_end (here ())

and gen_arm fs env tail union_name cases subject arm =
  let _, fields = Check.arm_case union_name cases arm in
  let bind env index binder =
    let f = List.nth fields index in
    mov_rax_from_frame subject;
    mov_rax_from_rax_plus (word * (union_tag_words + index));
    let disp = new_slot fs in
    mov_frame_from_rax disp;
    (binder, (disp, f.pty)) :: env
  in
  let env, _ =
    List.fold_left (fun (env, index) binder -> (bind env index binder, index + 1)) (env, 0)
      arm.binders
  in
  gen_expr fs env tail arm.body

and gen_block fs env tail b =
  let env = List.fold_left (gen_stmt fs) env b.stmts in
  gen_expr fs env tail b.result

and gen_stmt fs env s =
  match s with
  | Let (_, name, _, e) ->
    let t = Check.check_expr fs.ctx (types env) e in
    gen_expr fs env false e;
    let disp = new_slot fs in
    mov_frame_from_rax disp;
    (name, (disp, t)) :: env
  | Expr e ->
    gen_expr fs env false e;
    env

let gen_func ctx f =
  func_addrs := (f.name, here ()) :: !func_addrs;
  let n = List.length f.params in
  let param_disp i = word * (saved_words_above_frame_base + (n - 1 - i)) in
  let env = List.mapi (fun i p -> (p.pname, (param_disp i, p.pty))) f.params in
  push_rbp ();
  mov_rbp_rsp ();
  let frame_size = sub_rsp_imm32 () in
  let fs =
    {
      ctx;
      slots = ref 0;
      self_name = f.name;
      self_param_disps = List.mapi (fun i _ -> param_disp i) f.params;
      body_start = here ();
    }
  in
  gen_block fs env true f.body;
  patch_value frame_size (word * !(fs.slots));
  mov_rsp_rbp ();
  pop_rbp ();
  ret ()

let gen_entry () =
  mov_r13_rsp ();
  xor_edi_edi ();
  mov_eax_imm32 Linux.sys_brk;
  syscall ();
  mov_r15_rax ();
  mov_r14_rax ();
  call_rel32 "main";
  mov_rdi_rax ();
  mov_eax_imm32 Linux.sys_exit;
  syscall ()

let gen_alloc () =
  alloc_addr := here ();
  mov_rcx_r15 ();
  add_r15_rax ();
  cmp_r15_r14 ();
  let enough_memory = jbe_rel32 () in
  lea_rdi_r15_plus (Linux.page_size - 1);
  and_rdi_imm32 (-Linux.page_size);
  mov_eax_imm32 Linux.sys_brk;
  push_rcx ();
  syscall ();
  pop_rcx ();
  mov_r14_rax ();
  patch_jump enough_memory (here ());
  mov_rax_rcx ();
  ret ()

let gen_literal (site, text) =
  patch_jump site (here ());
  i64 (Int64.of_int (String.length text));
  String.iter (fun c -> byte (Char.code c)) text;
  byte 0

let assemble () =
  let code = Bytes.create !length in
  List.iteri (fun i b -> Bytes.set code (!length - 1 - i) (Char.chr b)) !rev_code;
  List.iter (fun (p, v) -> Bytes.set_int32_le code p (Int32.of_int v)) !patches;
  code

let gen_program (ctx : Check.context) (prog : program) : Bytes.t =
  gen_entry ();
  gen_alloc ();
  List.iter (gen_func ctx) prog.funcs;
  List.iter gen_literal (List.rev !literals);
  List.iter (fun (site, name) -> patch_jump site (List.assoc name !func_addrs)) !calls;
  assemble ()
