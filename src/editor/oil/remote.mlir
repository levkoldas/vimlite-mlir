  llvm.func @line_end_at(%buf: i64, %len: i64, %pos: i64) -> i64 {
    %nl = llvm.mlir.constant(10 : i64) : i64
    %at = llvm.call @scan_byte_to(%buf, %pos, %len, %nl) : (i64,i64,i64,i64) -> i64
    llvm.return %at : i64
  }

  llvm.func @remote_is(%path: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c9 = llvm.mlir.constant(9 : i64) : i64
    %c10 = llvm.mlir.constant(10 : i64) : i64
    %sp = llvm.mlir.addressof @s_ssh_prefix : !llvm.ptr
    %spi = llvm.ptrtoint %sp : !llvm.ptr to i64
    %e1 = llvm.call @str_eq_n(%path, %spi, %c10) : (i64,i64,i64) -> i64
    %is1 = arith.cmpi ne, %e1, %c0 : i64
    cf.cond_br %is1, ^ssh, ^chks3
  ^ssh:
    llvm.return %c10 : i64
  ^chks3:
    %s3p = llvm.mlir.addressof @s_s3_prefix : !llvm.ptr
    %s3i = llvm.ptrtoint %s3p : !llvm.ptr to i64
    %e2 = llvm.call @str_eq_n(%path, %s3i, %c9) : (i64,i64,i64) -> i64
    %is2 = arith.cmpi ne, %e2, %c0 : i64
    cf.cond_br %is2, ^s3, ^no
  ^s3:
    llvm.return %c9 : i64
  ^no:
    llvm.return %c0 : i64
  }

  llvm.func @remote_capture(%op: i64, %url: i64, %arg: i64, %out: i64, %cap: i64, %lenp: !llvm.ptr) -> i64 {
    %zero = arith.constant 0 : i64
    %ssh = arith.constant 10 : i64
    llvm.store %zero, %lenp : i64, !llvm.ptr
    %mv = llvm.mlir.addressof @s_op_mv : !llvm.ptr
    %cp = llvm.mlir.addressof @s_op_copy : !llvm.ptr
    %mv_id = llvm.ptrtoint %mv : !llvm.ptr to i64
    %cp_id = llvm.ptrtoint %cp : !llvm.ptr to i64
    %move = arith.cmpi eq, %op, %mv_id : i64
    %copy = arith.cmpi eq, %op, %cp_id : i64
    %transfer = arith.ori %move, %copy : i1
    cf.cond_br %transfer, ^schemes, ^direct
  ^schemes:
    %source_scheme = llvm.call @remote_is(%url) : (i64) -> i64
    %dest_scheme = llvm.call @remote_is(%arg) : (i64) -> i64
    %same_scheme = arith.cmpi eq, %source_scheme, %dest_scheme : i64
    cf.cond_br %same_scheme, ^endpoint, ^staged
  ^endpoint:
    %is_ssh = arith.cmpi eq, %source_scheme, %ssh : i64
    cf.cond_br %is_ssh, ^ssh_endpoint, ^direct
  ^ssh_endpoint:
    %same_ssh = llvm.call @oil_ssh_same_endpoint(%url, %arg) : (i64,i64) -> i1
    cf.cond_br %same_ssh, ^direct, ^staged
  ^staged:
    %status = llvm.call @oil_transfer_between(%url, %arg, %source_scheme, %dest_scheme, %move) : (i64,i64,i64,i64,i1) -> i64
    llvm.return %status : i64
  ^direct:
    %result = llvm.call @oil_transport(%op, %url, %arg, %zero, %zero, %out, %cap, %lenp) : (i64,i64,i64,i64,i64,i64,i64,!llvm.ptr) -> i64
    llvm.return %result : i64
  }

  // Parse a magnitude bounded by the signed range (the negative endpoint
  // permits a final digit of eight). Return -1 only for invalid input.
  llvm.func internal @oil_record_uint(%buf: i64, %start: i64, %end: i64, %negative: i1) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %seven = llvm.mlir.constant(7 : i64) : i64
    %eight = llvm.mlir.constant(8 : i64) : i64
    %nine = llvm.mlir.constant(9 : i64) : i64
    %ten = llvm.mlir.constant(10 : i64) : i64
    %nineteen = llvm.mlir.constant(19 : i64) : i64
    %ascii0 = llvm.mlir.constant(48 : i64) : i64
    %limit = llvm.mlir.constant(922337203685477580 : i64) : i64
    %last_digit = arith.select %negative, %eight, %seven : i64
    %len = arith.subi %end, %start : i64
    %empty = arith.cmpi eq, %len, %zero : i64
    %long = arith.cmpi ugt, %len, %nineteen : i64
    %bad = arith.ori %empty, %long : i1
    cf.cond_br %bad, ^fail, ^loop(%start, %zero : i64, i64)
  ^loop(%i: i64, %value: i64):
    %b = llvm.call @load_byte(%buf, %i) : (i64,i64) -> i64
    %digit = arith.subi %b, %ascii0 : i64
    %nondigit = arith.cmpi ugt, %digit, %nine : i64
    %past_limit = arith.cmpi ugt, %value, %limit : i64
    %at_limit = arith.cmpi eq, %value, %limit : i64
    %digit_past = arith.cmpi ugt, %digit, %last_digit : i64
    %over_limit = arith.andi %at_limit, %digit_past : i1
    %overflow = arith.ori %past_limit, %over_limit : i1
    %invalid = arith.ori %nondigit, %overflow : i1
    cf.cond_br %invalid, ^fail, ^accumulate
  ^accumulate:
    %base = arith.muli %value, %ten : i64
    %next_value = arith.addi %base, %digit : i64
    %next = arith.addi %i, %one : i64
    %done = arith.cmpi eq, %next, %end : i64
    cf.cond_br %done, ^ok, ^loop(%next, %next_value : i64, i64)
  ^ok:
    llvm.return %next_value : i64
  ^fail:
    %invalid_value = llvm.mlir.constant(-1 : i64) : i64
    llvm.return %invalid_value : i64
  }

  llvm.mlir.global internal constant @s_oil_record_types("-fdlbcpsD?") : !llvm.array<10 x i8>

  // Parse the common prefix of list and Trash records. A single dash
  // denotes absent metadata, distinct from a numeric zero.
  llvm.func @oil_record_header(%buf: i64, %start: i64, %end: i64, %tmp: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %eight = llvm.mlir.constant(8 : i64) : i64
    %tab = llvm.mlir.constant(9 : i64) : i64
    %types_len = llvm.mlir.constant(10 : i64) : i64
    %size_off = llvm.mlir.constant(24 : i64) : i64
    %minus = llvm.mlir.constant(45 : i64) : i64
    %validity_off = llvm.mlir.constant(96 : i64) : i64
    %statx_size = llvm.mlir.constant(512 : i64) : i64
    %dir = llvm.mlir.constant(100 : i64) : i64
    %link = llvm.mlir.constant(108 : i64) : i64
    %size_start = arith.addi %start, %two : i64
    %short = arith.cmpi uge, %size_start, %end : i64
    cf.cond_br %short, ^fail, ^prefix
  ^prefix:
    %sep = arith.addi %start, %one : i64
    %b = llvm.call @load_byte(%buf, %sep) : (i64,i64) -> i64
    %is_tab = arith.cmpi eq, %b, %tab : i64
    cf.cond_br %is_tab, ^kind, ^fail
  ^kind:
    %type = llvm.call @load_byte(%buf, %start) : (i64,i64) -> i64
    %type_p = llvm.mlir.addressof @s_oil_record_types : !llvm.ptr
    %types = llvm.ptrtoint %type_p : !llvm.ptr to i64
    %match = llvm.call @scan_byte_to(%types, %zero, %types_len, %type) : (i64,i64,i64,i64) -> i64
    %unknown = arith.cmpi eq, %match, %types_len : i64
    cf.cond_br %unknown, ^fail, ^size
  ^size:
    %size_end = llvm.call @find_tab(%buf, %size_start, %end) : (i64,i64,i64) -> i64
    %missing = arith.cmpi eq, %size_end, %end : i64
    cf.cond_br %missing, ^fail, ^check_size
  ^check_size:
    %size_first = llvm.call @load_byte(%buf, %size_start) : (i64,i64) -> i64
    %dash = arith.cmpi eq, %size_first, %minus : i64
    %after_first = arith.addi %size_start, %one : i64
    %single_byte = arith.cmpi eq, %after_first, %size_end : i64
    %absent = arith.andi %dash, %single_byte : i1
    cf.cond_br %absent, ^store(%zero, %zero : i64,i64), ^parse
  ^parse:
    %positive = arith.constant false
    %value = llvm.call @oil_record_uint(%buf, %size_start, %size_end, %positive) : (i64,i64,i64,i1) -> i64
    %bad = arith.cmpi slt, %value, %zero : i64
    cf.cond_br %bad, ^fail, ^store(%value, %statx_size : i64,i64)
  ^store(%size_value: i64, %mask: i64):
    %isd = arith.cmpi eq, %type, %dir : i64
    %isl = arith.cmpi eq, %type, %link : i64
    %regular_or_dir = arith.select %isd, %one, %zero : i64
    %entry_kind = arith.select %isl, %two, %regular_or_dir : i64
    %kind_at = arith.addi %tmp, %eight : i64
    %size_at = arith.addi %tmp, %size_off : i64
    %k = llvm.call @st64(%kind_at, %entry_kind) : (i64,i64) -> i64
    %s = llvm.call @st64(%size_at, %size_value) : (i64,i64) -> i64
    %validity_at = arith.addi %tmp, %validity_off : i64
    %known = llvm.call @st64(%validity_at, %mask) : (i64,i64) -> i64
    %next = arith.addi %size_end, %one : i64
    llvm.return %next : i64
  ^fail:
    %invalid = llvm.mlir.constant(-1 : i64) : i64
    llvm.return %invalid : i64
  }

  llvm.func @oil_record_name(%buf: i64, %start: i64, %end: i64, %name: i64, %alias: i64, %source: i64) -> i64 {
    %hex_limit = llvm.mlir.constant(510 : i64) : i64
    %size = llvm.call @oil_decode_record_name(%buf, %start, %end, %name, %alias, %source, %hex_limit) : (i64,i64,i64,i64,i64,i64,i64) -> i64
    llvm.return %size : i64
  }

  // Decode one complete name and, for Trash records, its two metadata fields.
  // A missing original source is represented by an empty final field.
  llvm.func internal @oil_decode_record_name(%buf: i64, %start: i64, %end: i64, %name: i64, %alias: i64, %source: i64, %hex_limit: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %slash = llvm.mlir.constant(47 : i64) : i64
    %meta_max = llvm.mlir.constant(8190 : i64) : i64
    %trash = arith.cmpi ne, %alias, %zero : i64
    cf.cond_br %trash, ^trash_name, ^decode_name(%end : i64)
  ^trash_name:
    %ne = llvm.call @find_tab(%buf, %start, %end) : (i64,i64,i64) -> i64
    %missing = arith.cmpi eq, %ne, %end : i64
    cf.cond_br %missing, ^fail, ^decode_name(%ne : i64)
  ^decode_name(%name_end: i64):
    %hlen = arith.subi %name_end, %start : i64
    %empty = arith.cmpi eq, %hlen, %zero : i64
    %long = arith.cmpi ugt, %hlen, %hex_limit : i64
    %bad = arith.ori %empty, %long : i1
    cf.cond_br %bad, ^fail, ^decode
  ^decode:
    %name_at = arith.addi %buf, %start : i64
    %nl = llvm.call @decode_hex_pairs(%name_at, %hlen, %name, %zero) : (i64,i64,i64,i64) -> i64
    %invalid = arith.cmpi slt, %nl, %zero : i64
    cf.cond_br %invalid, ^fail, ^basename
  ^basename:
    %sep = llvm.call @scan_byte_to(%name, %zero, %nl, %slash) : (i64,i64,i64,i64) -> i64
    %component = arith.cmpi eq, %sep, %nl : i64
    cf.cond_br %component, ^tail, ^fail
  ^tail:
    cf.cond_br %trash, ^trash_tail, ^ok
  ^trash_tail:
    %as = arith.addi %name_end, %one : i64
    %ae = llvm.call @find_tab(%buf, %as, %end) : (i64,i64,i64) -> i64
    %missing_tail = arith.cmpi eq, %ae, %end : i64
    cf.cond_br %missing_tail, ^fail, ^tail_lengths
  ^tail_lengths:
    %alen = arith.subi %ae, %as : i64
    %ss = arith.addi %ae, %one : i64
    %slen = arith.subi %end, %ss : i64
    %empty_alias = arith.cmpi eq, %alen, %zero : i64
    %long_alias = arith.cmpi ugt, %alen, %meta_max : i64
    %long_source = arith.cmpi ugt, %slen, %meta_max : i64
    %long_meta = arith.ori %long_alias, %long_source : i1
    %bad_meta = arith.ori %empty_alias, %long_meta : i1
    cf.cond_br %bad_meta, ^fail, ^decode_alias
  ^decode_alias:
    %alias_at = arith.addi %buf, %as : i64
    %ad = llvm.call @decode_hex_pairs(%alias_at, %alen, %alias, %zero) : (i64,i64,i64,i64) -> i64
    %alias_bad = arith.cmpi slt, %ad, %zero : i64
    cf.cond_br %alias_bad, ^fail, ^decode_source
  ^decode_source:
    %source_at = arith.addi %buf, %ss : i64
    %sd = llvm.call @decode_hex_pairs(%source_at, %slen, %source, %zero) : (i64,i64,i64,i64) -> i64
    %source_bad = arith.cmpi slt, %sd, %zero : i64
    cf.cond_br %source_bad, ^fail, ^ok
  ^ok:
    llvm.return %nl : i64
  ^fail:
    %bad_result = llvm.mlir.constant(-1 : i64) : i64
    llvm.return %bad_result : i64
  }

  llvm.func internal @oil_remote_name_hex_limit(%scheme: i64, %trash: i1) -> i64 {
    %s3 = llvm.mlir.constant(9 : i64) : i64
    %is_s3 = arith.cmpi eq, %scheme, %s3 : i64
    %true = arith.constant true
    %not_trash = arith.xori %trash, %true : i1
    %long_names = arith.andi %is_s3, %not_trash : i1
    // S3's 1024-byte object key can be a single listing component.
    %s3_hex_limit = llvm.mlir.constant(2048 : i64) : i64
    %posix_hex_limit = llvm.mlir.constant(510 : i64) : i64
    %hex_limit = arith.select %long_names, %s3_hex_limit, %posix_hex_limit : i64
    llvm.return %hex_limit : i64
  }

  // The wire timestamp is signed seconds plus unsigned nanoseconds, not
  // a decimal magnitude with a sign on the full timestamp.
  llvm.func internal @oil_parse_remote_record(%buf: i64, %start: i64, %end: i64, %name: i64, %tmp: i64, %trash_scratch: i64, %hex_limit: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %nine = llvm.mlir.constant(9 : i64) : i64
    %ten = llvm.mlir.constant(10 : i64) : i64
    %invalid = llvm.mlir.constant(-1 : i64) : i64
    %sec_off = llvm.mlir.constant(32 : i64) : i64
    %nsec_off = llvm.mlir.constant(40 : i64) : i64
    %minus = llvm.mlir.constant(45 : i64) : i64
    %dot = llvm.mlir.constant(46 : i64) : i64
    %ms = llvm.call @oil_record_header(%buf, %start, %end, %tmp) : (i64,i64,i64,i64) -> i64
    %bad_head = arith.cmpi slt, %ms, %zero : i64
    cf.cond_br %bad_head, ^fail, ^find_time
  ^find_time:
    %me = llvm.call @find_tab(%buf, %ms, %end) : (i64,i64,i64) -> i64
    %empty = arith.cmpi eq, %me, %ms : i64
    %missing = arith.cmpi eq, %me, %end : i64
    %bad_time = arith.ori %empty, %missing : i1
    cf.cond_br %bad_time, ^fail, ^check_time
  ^check_time:
    %first = llvm.call @load_byte(%buf, %ms) : (i64,i64) -> i64
    %pre_epoch = arith.cmpi eq, %first, %minus : i64
    %after_minus = arith.addi %ms, %one : i64
    %single_byte = arith.cmpi eq, %after_minus, %me : i64
    %absent = arith.andi %pre_epoch, %single_byte : i1
    cf.cond_br %absent, ^name, ^seconds
  ^seconds:
    %secs_start = arith.select %pre_epoch, %after_minus, %ms : i64
    %de = llvm.call @scan_byte_to(%buf, %secs_start, %me, %dot) : (i64,i64,i64,i64) -> i64
    %sec = llvm.call @oil_record_uint(%buf, %secs_start, %de, %pre_epoch) : (i64,i64,i64,i1) -> i64
    %bad_sec = arith.cmpi eq, %sec, %invalid : i64
    cf.cond_br %bad_sec, ^fail, ^fraction
  ^fraction:
    %whole = arith.cmpi eq, %de, %me : i64
    cf.cond_br %whole, ^store(%zero : i64), ^fractional
  ^fractional:
    %fs = arith.addi %de, %one : i64
    %flen = arith.subi %me, %fs : i64
    %long = arith.cmpi ugt, %flen, %nine : i64
    cf.cond_br %long, ^fail, ^parse_fraction
  ^parse_fraction:
    %positive = arith.constant false
    %frac = llvm.call @oil_record_uint(%buf, %fs, %me, %positive) : (i64,i64,i64,i1) -> i64
    %bad_frac = arith.cmpi slt, %frac, %zero : i64
    cf.cond_br %bad_frac, ^fail, ^pad(%frac, %flen : i64, i64)
  ^pad(%value: i64, %digits: i64):
    %done = arith.cmpi eq, %digits, %nine : i64
    cf.cond_br %done, ^store(%value : i64), ^scale
  ^scale:
    %scaled = arith.muli %value, %ten : i64
    %next = arith.addi %digits, %one : i64
    cf.br ^pad(%scaled, %next : i64, i64)
  ^store(%nsec: i64):
    %sec_at = arith.addi %tmp, %sec_off : i64
    %ns_at = arith.addi %tmp, %nsec_off : i64
    %negative_sec = arith.subi %zero, %sec : i64
    %secs = arith.select %pre_epoch, %negative_sec, %sec : i64
    %s = llvm.call @st64(%sec_at, %secs) : (i64,i64) -> i64
    %ns = llvm.call @st64(%ns_at, %nsec) : (i64,i64) -> i64
    %validity_off = llvm.mlir.constant(96 : i64) : i64
    %statx_mtime = llvm.mlir.constant(64 : i64) : i64
    %validity_at = arith.addi %tmp, %validity_off : i64
    %old_mask = llvm.call @ld64(%validity_at) : (i64) -> i64
    %mask = arith.ori %old_mask, %statx_mtime : i64
    %validity = llvm.call @st64(%validity_at, %mask) : (i64,i64) -> i64
    cf.br ^name
  ^name:
    %hs = arith.addi %me, %one : i64
    %nl = llvm.call @oil_decode_record_name(%buf, %hs, %end, %name, %trash_scratch, %trash_scratch, %hex_limit) : (i64,i64,i64,i64,i64,i64,i64) -> i64
    llvm.return %nl : i64
  ^fail:
    llvm.return %invalid : i64
  }

  llvm.func internal @remote_load_entries(%cwd: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %dot = llvm.mlir.constant(46 : i64) : i64
    %record_bytes = llvm.mlir.constant(128 : i64) : i64
    %list_op = llvm.mlir.addressof @s_op_list : !llvm.ptr
    %trash_op = llvm.mlir.addressof @s_op_trash_list_remote : !llvm.ptr
    %trashp = llvm.mlir.addressof @g_trash_view : !llvm.ptr
    %trash = llvm.load %trashp : !llvm.ptr -> i64
    %trash_on = arith.cmpi ne, %trash, %zero : i64
    %outp = llvm.mlir.addressof @g_remote_out : !llvm.ptr
    %out = llvm.load %outp : !llvm.ptr -> i64
    %capp = llvm.mlir.addressof @g_remote_out_cap : !llvm.ptr
    %cap = llvm.load %capp : !llvm.ptr -> i64
    %lenp = llvm.mlir.addressof @g_remote_out_len : !llvm.ptr
    cf.cond_br %trash_on, ^list_trash, ^list_directory
  ^list_trash:
    %trash_id = llvm.ptrtoint %trash_op : !llvm.ptr to i64
    %trashed = llvm.call @oil_trash_remote_capture(%trash_id, %cwd, %zero, %out, %cap, %lenp) : (i64,i64,i64,i64,i64,!llvm.ptr) -> i64
    cf.br ^list_result(%trashed : i64)
  ^list_directory:
    %list_id = llvm.ptrtoint %list_op : !llvm.ptr to i64
    %listed = llvm.call @oil_transport(%list_id, %cwd, %zero, %zero, %zero, %out, %cap, %lenp) : (i64,i64,i64,i64,i64,i64,i64,!llvm.ptr) -> i64
    cf.br ^list_result(%listed : i64)
  ^list_result(%rc: i64):
    %bad = arith.cmpi slt, %rc, %zero : i64
    cf.cond_br %bad, ^list_failed, ^init
  ^list_failed:
    %error = llvm.mlir.addressof @m_open_error : !llvm.ptr
    %error_len = llvm.mlir.constant(19 : i64) : i64
    %status = llvm.call @set_status_global(%error, %error_len) : (!llvm.ptr,i64) -> i64
    cf.br ^return(%rc : i64)
  ^init:
    %cp = llvm.mlir.addressof @g_oil_count : !llvm.ptr
    %nlp = llvm.mlir.addressof @g_oil_names_len : !llvm.ptr
    llvm.store %zero, %cp : i64, !llvm.ptr
    llvm.store %zero, %nlp : i64, !llvm.ptr
    %len = llvm.load %lenp : !llvm.ptr -> i64
    %namep = llvm.mlir.addressof @g_oil_name : !llvm.ptr
    %name = llvm.load %namep : !llvm.ptr -> i64
    %tmpp = llvm.mlir.addressof @g_oil_tmp : !llvm.ptr
    %tmp = llvm.load %tmpp : !llvm.ptr -> i64
    %scratchp = llvm.mlir.addressof @g_oil_dirbuf : !llvm.ptr
    %scratch = llvm.load %scratchp : !llvm.ptr -> i64
    %metadata = arith.select %trash_on, %scratch, %zero : i64
    %clear = llvm.call @memset(%tmp, %zero, %record_bytes) : (i64,i64,i64) -> i64
    %hiddenp = llvm.mlir.addressof @g_oil_show_hidden : !llvm.ptr
    %hidden = llvm.load %hiddenp : !llvm.ptr -> i64
    %hide = arith.cmpi eq, %hidden, %zero : i64
    %scheme = llvm.call @remote_is(%cwd) : (i64) -> i64
    %hex_limit = llvm.call @oil_remote_name_hex_limit(%scheme, %trash_on) : (i64,i1) -> i64
    cf.br ^loop(%zero : i64)
  ^loop(%start: i64):
    %done = arith.cmpi uge, %start, %len : i64
    cf.cond_br %done, ^return(%zero : i64), ^line
  ^line:
    %end = llvm.call @line_end_at(%out, %len, %start) : (i64,i64,i64) -> i64
    %incomplete = arith.cmpi eq, %end, %len : i64
    cf.cond_br %incomplete, ^return(%zero : i64), ^record
  ^record:
    %nl = llvm.call @oil_parse_remote_record(%out, %start, %end, %name, %tmp, %metadata, %hex_limit) : (i64,i64,i64,i64,i64,i64,i64) -> i64
    %invalid = arith.cmpi slt, %nl, %zero : i64
    cf.cond_br %invalid, ^next, ^visible
  ^visible:
    %first = llvm.call @load_byte(%name, %zero) : (i64,i64) -> i64
    %isdot = arith.cmpi eq, %first, %dot : i64
    %skip = arith.andi %isdot, %hide : i1
    cf.cond_br %skip, ^next, ^add
  ^add:
    %id = llvm.call @oil_add_entry(%name, %nl) : (i64,i64) -> i64
    %failed = arith.cmpi slt, %id, %zero : i64
    cf.cond_br %failed, ^return(%id : i64), ^next
  ^next:
    %following = arith.addi %end, %one : i64
    cf.br ^loop(%following : i64)
  ^return(%result: i64):
    llvm.return %result : i64
  }

  llvm.func @remote_source_base(%url: i64, %dst: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c5 = llvm.mlir.constant(5 : i64) : i64
    %c9 = llvm.mlir.constant(9 : i64) : i64
    %c10 = llvm.mlir.constant(10 : i64) : i64
    %c47 = llvm.mlir.constant(47 : i64) : i64
    %scheme = llvm.call @remote_is(%url) : (i64) -> i64
    %iss3 = arith.cmpi eq, %scheme, %c9 : i64
    cf.cond_br %iss3, ^s3, ^ssh
  ^ssh:
    %isssh = arith.cmpi eq, %scheme, %c10 : i64
    cf.cond_br %isssh, ^find(%c10 : i64), ^copyall
  ^find(%i: i64):
    %p = arith.addi %url, %i : i64
    %b = llvm.call @load_byte(%p, %c0) : (i64,i64) -> i64
    %z = arith.cmpi eq, %b, %c0 : i64
    cf.cond_br %z, ^copyall, ^peek(%i, %b : i64, i64)
  ^peek(%i2: i64, %b2: i64):
    %is = arith.cmpi eq, %b2, %c47 : i64
    cf.cond_br %is, ^copyfrom(%i2 : i64), ^next(%i2 : i64)
  ^next(%i3: i64):
    %n = arith.addi %i3, %c1 : i64
    cf.br ^find(%n : i64)
  ^copyfrom(%start: i64):
    %src = arith.addi %url, %start : i64
    %cp = llvm.call @copy_cstr(%src, %dst) : (i64,i64) -> i64
    llvm.return %dst : i64
  ^s3:
    %sp = llvm.mlir.addressof @s_s3_scheme : !llvm.ptr
    %spi = llvm.ptrtoint %sp : !llvm.ptr to i64
    %cp2 = llvm.call @copy_bytes(%dst, %spi, %c5) : (i64,i64,i64) -> i64
    %src2 = arith.addi %url, %c9 : i64
    %at = arith.addi %dst, %c5 : i64
    %cp3 = llvm.call @copy_cstr(%src2, %at) : (i64,i64) -> i64
    llvm.return %dst : i64
  ^copyall:
    %cp4 = llvm.call @copy_cstr(%url, %dst) : (i64,i64) -> i64
    llvm.return %dst : i64
  }

  llvm.func @oil_current_entry_path() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c4095 = llvm.mlir.constant(4095 : i64) : i64
    %c4096 = llvm.mlir.constant(4096 : i64) : i64
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %line = llvm.call @current_line(%cur) : (i64) -> i64
    %start = llvm.call @line_start(%line) : (i64) -> i64
    %cnt = llvm.call @line_count_now() : () -> i64
    %next = arith.addi %line, %c1 : i64
    %has = arith.cmpi ult, %next, %cnt : i64
    cf.cond_br %has, ^mid(%start, %next : i64, i64), ^last(%start : i64)
  ^mid(%st: i64, %nx: i64):
    %ns = llvm.call @line_start(%nx) : (i64) -> i64
    %len0 = arith.subi %ns, %st : i64
    %len = arith.subi %len0, %c1 : i64
    cf.br ^have(%st, %len : i64, i64)
  ^last(%st2: i64):
    %dlp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %dl = llvm.load %dlp : !llvm.ptr -> i64
    %len2 = arith.subi %dl, %st2 : i64
    cf.br ^have(%st2, %len2 : i64, i64)
  ^have(%st3: i64, %len3: i64):
    %z = arith.cmpi eq, %len3, %c0 : i64
    %big = arith.cmpi uge, %len3, %c4095 : i64
    %bad = arith.ori %z, %big : i1
    cf.cond_br %bad, ^invalid, ^copy
  ^copy:
    %fp = llvm.mlir.addressof @g_oil_fullpath : !llvm.ptr
    %fb = llvm.load %fp : !llvm.ptr -> i64
    %cp = llvm.call @doc_copy_range(%st3, %fb, %len3) : (i64,i64,i64) -> i64
    %za = arith.addi %fb, %len3 : i64
    %z2 = llvm.call @store_byte(%za, %c0, %c0) : (i64,i64,i64) -> i64
    %p2p = llvm.mlir.addressof @g_oil_path2 : !llvm.ptr
    %p2 = llvm.load %p2p : !llvm.ptr -> i64
    %ocp = llvm.mlir.addressof @g_oil_cwd : !llvm.ptr
    %cwd = llvm.load %ocp : !llvm.ptr -> i64
    %pj = llvm.call @path_join(%p2, %cwd, %fb) : (i64,i64,i64) -> i64
    llvm.return %p2 : i64
  ^invalid:
    llvm.return %m1 : i64
  }

  llvm.func @oil_open_external() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c16 = llvm.mlir.constant(16 : i64) : i64
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    %path = llvm.call @oil_current_entry_path() : () -> i64
    %bad = arith.cmpi slt, %path, %c0 : i64
    cf.cond_br %bad, ^error, ^run(%path : i64)
  ^run(%p: i64):
    %ts = llvm.call @term_suspend() : () -> i64
    %ro = llvm.call @raw_off() : () -> i64
    %pid = llvm.call @sys_fork() : () -> i64
    %isch = arith.cmpi eq, %pid, %c0 : i64
    cf.cond_br %isch, ^child(%p : i64), ^parent(%pid : i64)
  ^child(%p2: i64):
    %csig = llvm.call @term_child_signals() : () -> i64
    %ap = llvm.mlir.addressof @g_proc_argv : !llvm.ptr
    %av = llvm.load %ap : !llvm.ptr -> i64
    %xp = llvm.mlir.addressof @s_xdg_open : !llvm.ptr
    %xi = llvm.ptrtoint %xp : !llvm.ptr to i64
    %s0 = llvm.call @st64(%av, %xi) : (i64,i64) -> i64
    %a1 = arith.addi %av, %c8 : i64
    %s1 = llvm.call @st64(%a1, %p2) : (i64,i64) -> i64
    %a2 = arith.addi %av, %c16 : i64
    %s2 = llvm.call @st64(%a2, %c0) : (i64,i64) -> i64
    %ep = llvm.mlir.addressof @g_envp : !llvm.ptr
    %env = llvm.load %ep : !llvm.ptr -> i64
    %ex = llvm.call @sys_execve(%xi, %av, %env) : (i64,i64,i64) -> i64
    %ef = llvm.call @sys_exit(%c1) : (i64) -> i64
    llvm.return %c0 : i64
  ^parent(%child: i64):
    %stp = llvm.mlir.addressof @g_proc_status : !llvm.ptr
    %sti = llvm.ptrtoint %stp : !llvm.ptr to i64
    %wt = llvm.call @sys_wait4(%child, %sti, %c0, %c0) : (i64,i64,i64,i64) -> i64
    %ron = llvm.call @raw_on() : () -> i64
    %tr = llvm.call @term_resume() : () -> i64
    %st = llvm.call @ld32(%sti) : (i64) -> i64
    %ok = arith.cmpi eq, %st, %c0 : i64
    cf.cond_br %ok, ^success, ^error
  ^success:
    %sm = llvm.mlir.addressof @m_oil_external_open : !llvm.ptr
    %c23 = llvm.mlir.constant(23 : i64) : i64
    %ss = llvm.call @set_status_global(%sm, %c23) : (!llvm.ptr,i64) -> i64
    llvm.return %c0 : i64
  ^error:
    %em = llvm.mlir.addressof @m_oil_external_error : !llvm.ptr
    %c42 = llvm.mlir.constant(42 : i64) : i64
    %es = llvm.call @set_status_global(%em, %c42) : (!llvm.ptr,i64) -> i64
    llvm.return %c0 : i64
  }

  llvm.func @oil_open_shell() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c9 = llvm.mlir.constant(9 : i64) : i64
    %c10 = llvm.mlir.constant(10 : i64) : i64
    %ocp = llvm.mlir.addressof @g_oil_cwd : !llvm.ptr
    %cwd = llvm.load %ocp : !llvm.ptr -> i64
    %rm = llvm.call @remote_is(%cwd) : (i64) -> i64
    %iss3 = arith.cmpi eq, %rm, %c9 : i64
    cf.cond_br %iss3, ^unavail, ^go
  ^unavail:
    %mu = llvm.mlir.addressof @m_shell_unavailable : !llvm.ptr
    %c44 = llvm.mlir.constant(44 : i64) : i64
    %su = llvm.call @set_status_global(%mu, %c44) : (!llvm.ptr,i64) -> i64
    llvm.return %c0 : i64
  ^go:
    %ts2 = llvm.call @term_suspend() : () -> i64
    %ro2 = llvm.call @raw_off() : () -> i64
    %pid = llvm.call @sys_fork() : () -> i64
    %isch = arith.cmpi eq, %pid, %c0 : i64
    cf.cond_br %isch, ^child(%rm : i64), ^parent
  ^child(%rt: i64):
    %csig2 = llvm.call @term_child_signals() : () -> i64
    %signals_failed = arith.cmpi slt, %csig2, %c0 : i64
    cf.cond_br %signals_failed, ^child_failed, ^child_ready
  ^child_ready:
    %isssh = arith.cmpi eq, %rt, %c10 : i64
    cf.cond_br %isssh, ^csh, ^cloc
  ^csh:
    %ex = llvm.call @oil_ssh_terminal(%cwd) : (i64) -> i64
    cf.br ^child_failed
  ^cloc:
    %ch = llvm.call @sys_chdir(%cwd) : (i64) -> i64
    %cd_failed = arith.cmpi slt, %ch, %c0 : i64
    cf.cond_br %cd_failed, ^child_failed, ^local_exec
  ^local_exec:
    %ap2 = llvm.mlir.addressof @g_proc_argv : !llvm.ptr
    %av2 = llvm.load %ap2 : !llvm.ptr -> i64
    %shp = llvm.mlir.addressof @s_bin_sh : !llvm.ptr
    %shi = llvm.ptrtoint %shp : !llvm.ptr to i64
    %s4 = llvm.call @st64(%av2, %shi) : (i64,i64) -> i64
    %a5 = arith.addi %av2, %c8 : i64
    %s5 = llvm.call @st64(%a5, %c0) : (i64,i64) -> i64
    %ep2 = llvm.mlir.addressof @g_envp : !llvm.ptr
    %env2 = llvm.load %ep2 : !llvm.ptr -> i64
    %ex2 = llvm.call @sys_execve(%shi, %av2, %env2) : (i64,i64,i64) -> i64
    cf.br ^child_failed
  ^child_failed:
    %exit_failed = llvm.call @sys_exit(%c1) : (i64) -> i64
    llvm.unreachable
  ^parent:
    %started = arith.cmpi sgt, %pid, %c0 : i64
    %not_reaped = arith.constant false
    cf.cond_br %started, ^wait_setup, ^resume(%not_reaped : i1)
  ^wait_setup:
    %storage = llvm.alloca %c1 x i32 : (i64) -> !llvm.ptr
    %status = llvm.ptrtoint %storage : !llvm.ptr to i64
    %eintr = arith.constant -4 : i64
    cf.br ^wait
  ^wait:
    %waited = llvm.call @sys_wait4(%pid, %status, %c0, %c0) : (i64,i64,i64,i64) -> i64
    %interrupted = arith.cmpi eq, %waited, %eintr : i64
    cf.cond_br %interrupted, ^wait, ^wait_done
  ^wait_done:
    %reaped = arith.cmpi eq, %waited, %pid : i64
    cf.cond_br %reaped, ^exit_code, ^resume(%not_reaped : i1)
  ^exit_code:
    %st = llvm.call @ld32(%status) : (i64) -> i64
    %ok = arith.cmpi eq, %st, %c0 : i64
    cf.br ^resume(%ok : i1)
  ^resume(%succeeded: i1):
    %rton = llvm.call @raw_on() : () -> i64
    %tron = llvm.call @term_resume() : () -> i64
    cf.cond_br %succeeded, ^ret, ^failed
  ^ret:
    %mr = llvm.mlir.addressof @m_shell_returned : !llvm.ptr
    %c19 = llvm.mlir.constant(19 : i64) : i64
    %sr = llvm.call @set_status_global(%mr, %c19) : (!llvm.ptr,i64) -> i64
    llvm.return %c0 : i64
  ^failed:
    %mf = llvm.mlir.addressof @m_shell_failed : !llvm.ptr
    %c21 = llvm.mlir.constant(21 : i64) : i64
    %sf = llvm.call @set_status_global(%mf, %c21) : (!llvm.ptr,i64) -> i64
    llvm.return %c0 : i64
  }

  llvm.func internal @load_remote_document(%url: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %op = llvm.mlir.addressof @s_op_get : !llvm.ptr
    %opi = llvm.ptrtoint %op : !llvm.ptr to i64
    %orp = llvm.mlir.addressof @g_remote_out : !llvm.ptr
    %out = llvm.load %orp : !llvm.ptr -> i64
    %orc = llvm.mlir.addressof @g_remote_out_cap : !llvm.ptr
    %cap = llvm.load %orc : !llvm.ptr -> i64
    %lp = llvm.mlir.addressof @g_remote_out_len : !llvm.ptr
    %rc = llvm.call @remote_capture(%opi, %url, %c0, %out, %cap, %lp) : (i64,i64,i64,i64,i64,!llvm.ptr) -> i64
    %bad = arith.cmpi slt, %rc, %c0 : i64
    cf.cond_br %bad, ^rerr(%rc : i64), ^load
  ^load:
    %len = llvm.load %lp : !llvm.ptr -> i64
    %installed = llvm.call @pt_load_text(%out, %len) : (i64,i64) -> i64
    %install_failed = arith.cmpi slt, %installed, %c0 : i64
    cf.cond_br %install_failed, ^rerr(%installed : i64), ^finish
  ^finish:
    %reset = llvm.call @document_finish_load() : () -> i64
    llvm.return %reset : i64
  ^rerr(%error: i64):
    %me = llvm.mlir.addressof @m_remote_read_error : !llvm.ptr
    %length = arith.constant 26 : i64
    %st = llvm.call @set_status_global(%me, %length) : (!llvm.ptr,i64) -> i64
    llvm.return %error : i64
  }

  llvm.func @oil_remote_save_file(%url: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %dlp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %dl = llvm.load %dlp : !llvm.ptr -> i64
    %buf = llvm.call @pt_borrow_text() : () -> i64
    %op = llvm.mlir.addressof @s_op_put : !llvm.ptr
    %opi = llvm.ptrtoint %op : !llvm.ptr to i64
    %len = llvm.alloca %c1 x i64 : (i64) -> !llvm.ptr
    %rc = llvm.call @oil_transport(%opi, %url, %c0, %buf, %dl, %c0, %c0, %len) : (i64,i64,i64,i64,i64,i64,i64,!llvm.ptr) -> i64
    %bad = arith.cmpi ne, %rc, %c0 : i64
    cf.cond_br %bad, ^fail, ^done
  ^done:
    llvm.return %c1 : i64
  ^fail:
    %mp = llvm.mlir.addressof @m_remote_write_error : !llvm.ptr
    %length = arith.constant 27 : i64
    %st = llvm.call @set_status_global(%mp, %length) : (!llvm.ptr,i64) -> i64
    llvm.return %c0 : i64
  }

