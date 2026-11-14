open Ast

type target = Entry | Alloc | Function of string

type code =
  | Empty
  | Raw of int list
  | Seq of int * code * code
  | CallTo of target
  | JumpToBodyStart

type fn = { ctx : Check.context; self_name : string; self_param_disps : int list }

let word = 8
let bits_per_byte = 8
let opcode_size = 1
let imm32_size = 4
let call_size = opcode_size + imm32_size
let jump_size = opcode_size + imm32_size
let saved_words_above_frame_base = 2
let union_tag_words = 1
let record_tag_words = 0
let bytes_length_size = word
let bytes_terminator_size = 1

let size code =
  match code with
  | Empty -> 0
  | Raw bs -> List.length bs
  | Seq (total, _, _) -> total
  | CallTo _ -> call_size
  | JumpToBodyStart -> jump_size

let seq a b = Seq (size a + size b, a, b)
let seq3 a b c = seq a (seq b c)
let seq4 a b c d = seq a (seq3 b c d)
let seq5 a b c d e = seq a (seq4 b c d e)
let seq6 a b c d e f = seq a (seq5 b c d e f)
let seq7 a b c d e f g = seq a (seq6 b c d e f g)

let rec little_endian count (v : int64) =
  if count = 0 then []
  else
    Int64.to_int (Int64.logand v 0xFFL)
    :: little_endian (count - 1) (Int64.shift_right v bits_per_byte)

let imm8 v = [ v land 0xFF ]
let imm32 v = little_endian imm32_size (Int64.of_int v)
let imm64 v = little_endian word v

let push_rax = Raw [ 0x50 ]
let pop_rax = Raw [ 0x58 ]
let push_rcx = Raw [ 0x51 ]
let pop_rcx = Raw [ 0x59 ]
let pop_rdx = Raw [ 0x5A ]
let pop_rsi = Raw [ 0x5E ]
let pop_rdi = Raw [ 0x5F ]
let push_rbp = Raw [ 0x55 ]
let pop_rbp = Raw [ 0x5D ]
let ret = Raw [ 0xC3 ]
let syscall = Raw [ 0x0F; 0x05 ]

let mov_rax_imm64 v = Raw ([ 0x48; 0xB8 ] @ imm64 v)
let mov_eax_imm32 v = Raw (0xB8 :: imm32 v)
let mov_ecx_imm32 v = Raw (0xB9 :: imm32 v)
let xor_edi_edi = Raw [ 0x31; 0xFF ]

let mov_rbp_rsp = Raw [ 0x48; 0x89; 0xE5 ]
let mov_rsp_rbp = Raw [ 0x48; 0x89; 0xEC ]
let mov_rcx_rax = Raw [ 0x48; 0x89; 0xC1 ]
let mov_rax_rcx = Raw [ 0x48; 0x89; 0xC8 ]
let mov_rax_rdx = Raw [ 0x48; 0x89; 0xD0 ]
let mov_rdi_rax = Raw [ 0x48; 0x89; 0xC7 ]
let mov_rcx_r15 = Raw [ 0x4C; 0x89; 0xF9 ]
let mov_r15_rax = Raw [ 0x49; 0x89; 0xC7 ]
let mov_r14_rax = Raw [ 0x49; 0x89; 0xC6 ]
let mov_r13_rsp = Raw [ 0x49; 0x89; 0xE5 ]
let mov_rax_r13 = Raw [ 0x4C; 0x89; 0xE8 ]

let mov_rax_from_frame disp = Raw ([ 0x48; 0x8B; 0x85 ] @ imm32 disp)
let mov_frame_from_rax disp = Raw ([ 0x48; 0x89; 0x85 ] @ imm32 disp)
let mov_rax_from_rax_plus disp = Raw ([ 0x48; 0x8B; 0x80 ] @ imm32 disp)
let mov_rax_plus_from_rcx disp = Raw ([ 0x48; 0x89; 0x88 ] @ imm32 disp)
let movzx_eax_byte_at_rax = Raw [ 0x0F; 0xB6; 0x00 ]
let mov_byte_at_rcx_al = Raw [ 0x88; 0x01 ]
let lea_rax_rip_plus disp = Raw ([ 0x48; 0x8D; 0x05 ] @ imm32 disp)

let add_rax_rcx = Raw [ 0x48; 0x01; 0xC8 ]
let sub_rax_rcx = Raw [ 0x48; 0x29; 0xC8 ]
let imul_rax_rcx = Raw [ 0x48; 0x0F; 0xAF; 0xC1 ]
let cqo = Raw [ 0x48; 0x99 ]
let idiv_rcx = Raw [ 0x48; 0xF7; 0xF9 ]
let neg_rax = Raw [ 0x48; 0xF7; 0xD8 ]
let xor_rax_1 = Raw [ 0x48; 0x83; 0xF0; 0x01 ]
let add_rax_imm8 v = Raw ([ 0x48; 0x83; 0xC0 ] @ imm8 v)
let and_rax_imm8 v = Raw ([ 0x48; 0x83; 0xE0 ] @ imm8 v)
let add_rsp_imm32 v = Raw ([ 0x48; 0x81; 0xC4 ] @ imm32 v)
let add_r15_rax = Raw [ 0x49; 0x01; 0xC7 ]
let lea_rdi_r15_plus disp = Raw ([ 0x49; 0x8D; 0xBF ] @ imm32 disp)
let and_rdi_imm32 v = Raw ([ 0x48; 0x81; 0xE7 ] @ imm32 v)

let test_rax_rax = Raw [ 0x48; 0x85; 0xC0 ]
let cmp_rax_rcx = Raw [ 0x48; 0x39; 0xC8 ]
let cmp_rax_imm32 v = Raw ([ 0x48; 0x3D ] @ imm32 v)
let cmp_r15_r14 = Raw [ 0x4D; 0x39; 0xF7 ]
let movzx_rax_al = Raw [ 0x48; 0x0F; 0xB6; 0xC0 ]
let set_al condition = Raw [ 0x0F; condition; 0xC0 ]

let if_equal = 0x94
let if_not_equal = 0x95
let if_less = 0x9C
let if_less_or_equal = 0x9E
let if_greater = 0x9F
let if_greater_or_equal = 0x9D

let jz_over distance = Raw ([ 0x0F; 0x84 ] @ imm32 distance)
let jnz_over distance = Raw ([ 0x0F; 0x85 ] @ imm32 distance)
let jbe_over distance = Raw ([ 0x0F; 0x86 ] @ imm32 distance)
let jmp_over distance = Raw (0xE9 :: imm32 distance)

let compare condition = seq3 cmp_rax_rcx (set_al condition) movzx_rax_al

let local_disp depth = -word * (depth + 1)

let pop_words count = if count = 0 then Empty else add_rsp_imm32 (word * count)

let rec types env =
  match env with
  | [] -> []
  | (name, (_, t)) :: rest -> (name, t) :: types rest

let rec text_bytes text index =
  if index = String.length text then []
  else Char.code text.[index] :: text_bytes text (index + 1)

let gen_bytes_literal text =
  let data =
    Raw (imm64 (Int64.of_int (String.length text)) @ text_bytes text 0 @ [ 0 ])
  in
  let load_size = size (lea_rax_rip_plus 0) in
  seq3 (jmp_over (size data)) data (lea_rax_rip_plus (-(size data + load_size)))

let rec store_fields tag_words index =
  if index < 0 then Empty
  else
    seq3 pop_rcx
      (mov_rax_plus_from_rcx (word * (tag_words + index)))
      (store_fields tag_words (index - 1))

let store_tag tag =
  match tag with
  | None -> Empty
  | Some case_index -> seq (mov_ecx_imm32 case_index) (mov_rax_plus_from_rcx 0)

let tag_words tag =
  match tag with
  | None -> record_tag_words
  | Some _ -> union_tag_words

let rec pop_into disps =
  match disps with
  | [] -> Empty
  | disp :: rest -> seq3 pop_rax (mov_frame_from_rax disp) (pop_into rest)

let rec load_fields subject index count =
  if index = count then Empty
  else
    seq4 (mov_rax_from_frame subject)
      (mov_rax_from_rax_plus (word * (union_tag_words + index)))
      push_rax
      (load_fields subject (index + 1) count)

let rec bind_fields env depth binders fields =
  match (binders, fields) with
  | binder :: later_binders, f :: later_fields ->
    bind_fields ((binder, (local_disp depth, f.pty)) :: env) (depth + 1) later_binders
      later_fields
  | _ -> env

let rec init_values inits =
  match inits with
  | [] -> []
  | (_, value) :: rest -> value :: init_values rest

let gen_raw_alloc =
  let rounded_up = bytes_length_size + bytes_terminator_size + (word - 1) in
  seq7 pop_rax push_rax (add_rax_imm8 rounded_up) (and_rax_imm8 (-word)) (CallTo Alloc)
    pop_rcx (mov_rax_plus_from_rcx 0)

let gen_builtin_body builtin =
  match builtin with
  | Check.Halt -> seq3 pop_rdi (mov_eax_imm32 Linux.sys_exit) syscall
  | Check.Len -> seq pop_rax (mov_rax_from_rax_plus 0)
  | Check.RawAlloc -> gen_raw_alloc
  | Check.RawAddr -> seq pop_rax (add_rax_imm8 bytes_length_size)
  | Check.RawPeek -> seq pop_rax movzx_eax_byte_at_rax
  | Check.RawPoke -> seq3 pop_rax pop_rcx mov_byte_at_rcx_al
  | Check.RawWord -> seq pop_rax (mov_rax_from_rax_plus 0)
  | Check.RawSyscall -> seq5 pop_rdx pop_rsi pop_rdi pop_rax syscall
  | Check.RawArgs -> mov_rax_r13

let rec gen_expr fn env depth tail e =
  match e.kind with
  | Int n -> mov_rax_imm64 n
  | Bool b -> mov_rax_imm64 (if b then 1L else 0L)
  | Bytes text -> gen_bytes_literal text
  | Var x ->
    let disp, _ = List.assoc x env in
    mov_rax_from_frame disp
  | Unary (Neg, a) -> seq (gen_expr fn env depth false a) neg_rax
  | Unary (Not, a) -> seq (gen_expr fn env depth false a) xor_rax_1
  | Binary (op, a, b) -> gen_binary fn env depth op a b
  | If (c, t, f) -> gen_if fn env depth tail c t f
  | Call (name, args) -> gen_named_call fn env depth tail name args
  | Make (name, inits) ->
    let _, tag, _ = Check.make_target fn.ctx e.pos name in
    gen_make fn env depth tag (init_values inits)
  | Match (scrutinee, first, rest) -> gen_match fn env depth tail scrutinee (first :: rest)
  | Field (target, name) ->
    let index, _ = Check.resolve_field fn.ctx (types env) e.pos target name in
    seq (gen_expr fn env depth false target) (mov_rax_from_rax_plus (word * index))
  | Block b -> gen_block fn env depth tail b

and gen_binary fn env depth op a b =
  match op with
  | And -> gen_short_circuit fn env depth jz_over a b
  | Or -> gen_short_circuit fn env depth jnz_over a b
  | Add -> seq (gen_operands fn env depth a b) add_rax_rcx
  | Sub -> seq (gen_operands fn env depth a b) sub_rax_rcx
  | Mul -> seq (gen_operands fn env depth a b) imul_rax_rcx
  | Div -> seq3 (gen_operands fn env depth a b) cqo idiv_rcx
  | Mod -> seq4 (gen_operands fn env depth a b) cqo idiv_rcx mov_rax_rdx
  | Eq -> seq (gen_operands fn env depth a b) (compare if_equal)
  | Ne -> seq (gen_operands fn env depth a b) (compare if_not_equal)
  | Lt -> seq (gen_operands fn env depth a b) (compare if_less)
  | Le -> seq (gen_operands fn env depth a b) (compare if_less_or_equal)
  | Gt -> seq (gen_operands fn env depth a b) (compare if_greater)
  | Ge -> seq (gen_operands fn env depth a b) (compare if_greater_or_equal)

and gen_operands fn env depth a b =
  seq5 (gen_expr fn env depth false a) push_rax
    (gen_expr fn env (depth + 1) false b)
    mov_rcx_rax pop_rax

and gen_short_circuit fn env depth jump_over a b =
  let right = gen_expr fn env depth false b in
  seq4 (gen_expr fn env depth false a) test_rax_rax (jump_over (size right)) right

and gen_if fn env depth tail c t f =
  let else_code = gen_block fn env depth tail f in
  let then_code = seq (gen_block fn env depth tail t) (jmp_over (size else_code)) in
  seq5 (gen_expr fn env depth false c) test_rax_rax (jz_over (size then_code)) then_code
    else_code

and gen_named_call fn env depth tail name args =
  match Check.constructor fn.ctx name with
  | Some (_, tag, _) -> gen_make fn env depth tag []
  | None -> (
    match List.assoc_opt name Check.builtins with
    | Some (builtin, _, _) ->
      seq (gen_pushed fn env depth args) (gen_builtin_body builtin)
    | None ->
      if tail && name = fn.self_name then gen_self_tail_call fn env depth args
      else gen_call fn env depth name args)

and gen_pushed fn env depth values =
  match values with
  | [] -> Empty
  | value :: rest ->
    seq3 (gen_expr fn env depth false value) push_rax (gen_pushed fn env (depth + 1) rest)

and gen_call fn env depth name args =
  seq3 (gen_pushed fn env depth args) (CallTo (Function name))
    (pop_words (List.length args))

and gen_self_tail_call fn env depth args =
  seq4 (gen_pushed fn env depth args)
    (pop_into (List.rev fn.self_param_disps))
    mov_rsp_rbp JumpToBodyStart

and gen_make fn env depth tag values =
  let count = List.length values in
  seq5 (gen_pushed fn env depth values)
    (mov_eax_imm32 (word * (tag_words tag + count)))
    (CallTo Alloc)
    (store_fields (tag_words tag) (count - 1))
    (store_tag tag)

and gen_match fn env depth tail scrutinee arms =
  let union_name, cases = Check.matched_union fn.ctx (types env) scrutinee in
  let subject = local_disp depth in
  seq4 (gen_expr fn env depth false scrutinee) push_rax
    (gen_arms fn env (depth + 1) tail union_name cases subject arms)
    (pop_words 1)

and gen_arms fn env depth tail union_name cases subject arms =
  match arms with
  | [] -> Empty
  | [ last ] -> gen_arm fn env depth tail union_name cases subject last
  | arm :: later ->
    let case_index, _ = Check.arm_case union_name cases arm in
    let later_code = gen_arms fn env depth tail union_name cases subject later in
    let arm_code =
      seq (gen_arm fn env depth tail union_name cases subject arm)
        (jmp_over (size later_code))
    in
    seq6 (mov_rax_from_frame subject) (mov_rax_from_rax_plus 0)
      (cmp_rax_imm32 case_index)
      (jnz_over (size arm_code))
      arm_code later_code

and gen_arm fn env depth tail union_name cases subject arm =
  let _, fields = Check.arm_case union_name cases arm in
  let count = List.length arm.binders in
  seq3 (load_fields subject 0 count)
    (gen_expr fn (bind_fields env depth arm.binders fields) (depth + count) tail arm.body)
    (pop_words count)

and gen_block fn env depth tail b = gen_stmts fn env depth depth tail b.stmts b.result

and gen_stmts fn env block_depth depth tail stmts result =
  match stmts with
  | [] -> seq (gen_expr fn env depth tail result) (pop_words (depth - block_depth))
  | Let (_, name, _, e) :: rest ->
    let t = Check.check_expr fn.ctx (types env) e in
    let env_with_local = (name, (local_disp depth, t)) :: env in
    seq3 (gen_expr fn env depth false e) push_rax
      (gen_stmts fn env_with_local block_depth (depth + 1) tail rest result)
  | Expr e :: rest ->
    seq (gen_expr fn env depth false e)
      (gen_stmts fn env block_depth depth tail rest result)

let prologue = seq push_rbp mov_rbp_rsp

let epilogue = seq3 mov_rsp_rbp pop_rbp ret

let rec param_disps count index =
  if index = count then []
  else
    (word * (saved_words_above_frame_base + (count - 1 - index)))
    :: param_disps count (index + 1)

let rec param_env params disps =
  match (params, disps) with
  | p :: later_params, disp :: later_disps ->
    (p.pname, (disp, p.pty)) :: param_env later_params later_disps
  | _ -> []

let gen_func ctx f =
  let disps = param_disps (List.length f.params) 0 in
  let fn = { ctx; self_name = f.name; self_param_disps = disps } in
  let body = gen_block fn (param_env f.params disps) 0 true f.body in
  (Function f.name, seq3 prologue body epilogue)

let rec gen_funcs ctx funcs =
  match funcs with
  | [] -> []
  | f :: rest -> gen_func ctx f :: gen_funcs ctx rest

let entry_code =
  seq4 mov_r13_rsp
    (seq5 xor_edi_edi (mov_eax_imm32 Linux.sys_brk) syscall mov_r15_rax mov_r14_rax)
    (CallTo (Function "main"))
    (seq3 mov_rdi_rax (mov_eax_imm32 Linux.sys_exit) syscall)

let alloc_code =
  let grow =
    seq7
      (lea_rdi_r15_plus (Linux.page_size - 1))
      (and_rdi_imm32 (-Linux.page_size))
      (mov_eax_imm32 Linux.sys_brk)
      push_rcx syscall pop_rcx mov_r14_rax
  in
  seq7 mov_rcx_r15 add_r15_rax cmp_r15_r14 (jbe_over (size grow)) grow mov_rax_rcx ret

let rec addresses parts addr =
  match parts with
  | [] -> []
  | (target, code) :: rest -> (target, addr) :: addresses rest (addr + size code)

let rec total_size parts =
  match parts with
  | [] -> 0
  | (_, code) :: rest -> size code + total_size rest

let rec write_bytes buf addr values =
  match values with
  | [] -> ()
  | value :: rest ->
    Bytes.set buf addr (Char.chr value);
    write_bytes buf (addr + 1) rest

let rec write buf table body_start addr code =
  match code with
  | Empty -> ()
  | Raw values -> write_bytes buf addr values
  | Seq (_, a, b) ->
    write buf table body_start addr a;
    write buf table body_start (addr + size a) b
  | CallTo target ->
    let distance = List.assoc target table - (addr + call_size) in
    write_bytes buf addr (0xE8 :: imm32 distance)
  | JumpToBodyStart ->
    let distance = body_start - (addr + jump_size) in
    write_bytes buf addr (0xE9 :: imm32 distance)

let rec write_parts buf table parts addr =
  match parts with
  | [] -> ()
  | (_, code) :: rest ->
    write buf table (addr + size prologue) addr code;
    write_parts buf table rest (addr + size code)

let gen_program (ctx : Check.context) (prog : program) : Bytes.t =
  let parts = (Entry, entry_code) :: (Alloc, alloc_code) :: gen_funcs ctx prog.funcs in
  let buf = Bytes.create (total_size parts) in
  write_parts buf (addresses parts 0) parts 0;
  buf
