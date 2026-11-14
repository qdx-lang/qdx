let file_header_size = 64
let program_header_size = 56
let section_header_size = 64
let headers_size = file_header_size + program_header_size

let magic = [ 0x7F; 0x45; 0x4C; 0x46 ]
let class_64_bit = 2
let data_little_endian = 1
let ident_version = 1
let abi_system_v = 0
let type_position_independent = 3
let machine_x86_64 = 0x3E
let format_version = 1
let segment_loadable = 1
let segment_read_execute = 5
let executable_mode = 0o755

let write (path : string) (code : Bytes.t) : unit =
  let size = headers_size + Bytes.length code in
  let b = Buffer.create size in
  let u8 v = Buffer.add_char b (Char.chr (v land 0xFF)) in
  let u16 v = u8 v; u8 (v lsr 8) in
  let u32 v = u16 v; u16 (v lsr 16) in
  let u64 v = u32 v; u32 (v lsr 32) in
  let ident_padding = 0 in
  let entry_point = headers_size in
  let program_headers_offset = file_header_size in
  let section_headers_offset = 0 in
  let flags = 0 in
  let program_header_count = 1 in
  let section_header_count = 0 in
  let section_names_index = 0 in
  let segment_file_offset = 0 in
  let segment_address = 0 in
  List.iter u8 magic;
  u8 class_64_bit;
  u8 data_little_endian;
  u8 ident_version;
  u8 abi_system_v;
  u64 ident_padding;
  u16 type_position_independent;
  u16 machine_x86_64;
  u32 format_version;
  u64 entry_point;
  u64 program_headers_offset;
  u64 section_headers_offset;
  u32 flags;
  u16 file_header_size;
  u16 program_header_size;
  u16 program_header_count;
  u16 section_header_size;
  u16 section_header_count;
  u16 section_names_index;
  u32 segment_loadable;
  u32 segment_read_execute;
  u64 segment_file_offset;
  u64 segment_address;
  u64 segment_address;
  u64 size;
  u64 size;
  u64 Linux.page_size;
  Buffer.add_bytes b code;
  if Sys.file_exists path then Sys.remove path;
  let out =
    open_out_gen [ Open_wronly; Open_creat; Open_excl; Open_binary ] executable_mode path
  in
  Buffer.output_buffer out b;
  close_out out
