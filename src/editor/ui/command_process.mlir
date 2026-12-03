// External commands (:grep, :make) and quickfix population.

  llvm.mlir.global internal constant @m_grep_usage("usage: grep PATTERN [PATH ...]") : !llvm.array<30 x i8>
  llvm.mlir.global internal constant @m_grep_failed("grep failed") : !llvm.array<11 x i8>
  llvm.mlir.global internal constant @m_make_usage("invalid make arguments") : !llvm.array<22 x i8>
  llvm.mlir.global internal constant @m_make_failed("make failed") : !llvm.array<11 x i8>
  llvm.mlir.global internal constant @m_cmd_output_large("command output too large") : !llvm.array<24 x i8>
  llvm.mlir.global internal constant @s_make_name("make") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @s_make_enter("Entering directory '") : !llvm.array<20 x i8>
  llvm.mlir.global internal constant @s_make_leave("Leaving directory '") : !llvm.array<19 x i8>
  llvm.mlir.global internal constant @arg_make_sync("--output-sync=recurse\00") : !llvm.array<22 x i8>

  llvm.func internal @cmd_set_argv(%idx: i64, %value: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %eight = llvm.mlir.constant(8 : i64) : i64
    %app = llvm.mlir.addressof @g_proc_argv : !llvm.ptr
    %cap = llvm.mlir.addressof @g_proc_argv_cap : !llvm.ptr
    %off = arith.muli %idx, %eight : i64
    %need = arith.addi %off, %eight : i64
    %r = llvm.call @ensure_mapping(%app, %cap, %need) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %failed = arith.cmpi slt, %r, %z : i64
    cf.cond_br %failed, ^out(%r : i64), ^store
  ^store:
    %av = llvm.load %app : !llvm.ptr -> i64
    %at = arith.addi %av, %off : i64
    %st = llvm.call @st64(%at, %value) : (i64,i64) -> i64
    %next = arith.addi %idx, %one : i64
    cf.br ^out(%next : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  // Decode words into a single scratch mapping. Quotes group a word without
  // expansion. Escapes preserve regex backslashes except where they quote
  // syntax. Return the index of the NULL argv entry.
  llvm.func internal @cmd_tokenize(%arg: i64, %first: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    %tab = llvm.mlir.constant(9 : i64) : i64
    %sp = llvm.mlir.constant(32 : i64) : i64
    %dq = llvm.mlir.constant(34 : i64) : i64
    %sq = llvm.mlir.constant(39 : i64) : i64
    %bs = llvm.mlir.constant(92 : i64) : i64
    %strp = llvm.mlir.addressof @g_cmd_argv_str : !llvm.ptr
    %strc = llvm.mlir.addressof @g_cmd_argv_str_cap : !llvm.ptr
    %len = llvm.call @strlen(%arg) : (i64) -> i64
    %need = arith.addi %len, %one : i64
    %r = llvm.call @ensure_mapping(%strp, %strc, %need) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %failed = arith.cmpi slt, %r, %z : i64
    cf.cond_br %failed, ^out(%r : i64), ^begin
  ^begin:
    %base = llvm.load %strp : !llvm.ptr -> i64
    cf.br ^word(%arg, %base, %first : i64, i64, i64)
  ^word(%start: i64, %word: i64, %idx: i64):
    %f = llvm.call @load_byte(%start, %z) : (i64,i64) -> i64
    %empty = arith.cmpi eq, %f, %z : i64
    cf.cond_br %empty, ^terminate, ^word_space
  ^word_space:
    %is_sp = arith.cmpi eq, %f, %sp : i64
    %is_tab = arith.cmpi eq, %f, %tab : i64
    %space = arith.ori %is_sp, %is_tab : i1
    %next_start = arith.addi %start, %one : i64
    cf.cond_br %space, ^word(%next_start, %word, %idx : i64, i64, i64), ^byte(%start, %word, %z : i64, i64, i64)
  ^byte(%p: i64, %dst: i64, %quote: i64):
    %b = llvm.call @load_byte(%p, %z) : (i64,i64) -> i64
    %n = arith.addi %p, %one : i64
    %eof = arith.cmpi eq, %b, %z : i64
    %unquoted = arith.cmpi eq, %quote, %z : i64
    cf.cond_br %eof, ^word_end_check, ^quote_check
  ^word_end_check:
    cf.cond_br %unquoted, ^word_end(%p : i64), ^out(%m1 : i64)
  ^quote_check:
    cf.cond_br %unquoted, ^plain, ^quoted
  ^quoted:
    %closes = arith.cmpi eq, %b, %quote : i64
    cf.cond_br %closes, ^byte(%n, %dst, %z : i64, i64, i64), ^quoted_escape
  ^quoted_escape:
    %double_quoted = arith.cmpi eq, %quote, %dq : i64
    %quoted_slash = arith.cmpi eq, %b, %bs : i64
    %may_escape = arith.andi %double_quoted, %quoted_slash : i1
    cf.cond_br %may_escape, ^escape, ^copy(%n, %b : i64, i64)
  ^plain:
    %double = arith.cmpi eq, %b, %dq : i64
    %single = arith.cmpi eq, %b, %sq : i64
    %opens = arith.ori %double, %single : i1
    cf.cond_br %opens, ^byte(%n, %dst, %b : i64, i64, i64), ^plain_space
  ^plain_space:
    %ps = arith.cmpi eq, %b, %sp : i64
    %pt = arith.cmpi eq, %b, %tab : i64
    %delim = arith.ori %ps, %pt : i1
    cf.cond_br %delim, ^word_end(%n : i64), ^plain_escape
  ^plain_escape:
    %slash = arith.cmpi eq, %b, %bs : i64
    cf.cond_br %slash, ^escape, ^copy(%n, %b : i64, i64)
  ^escape:
    %e = llvm.call @load_byte(%n, %z) : (i64,i64) -> i64
    %es = arith.cmpi eq, %e, %sp : i64
    %et = arith.cmpi eq, %e, %tab : i64
    %ed = arith.cmpi eq, %e, %dq : i64
    %eq = arith.cmpi eq, %e, %sq : i64
    %eb = arith.cmpi eq, %e, %bs : i64
    %ew = arith.ori %es, %et : i1
    %word_escape = arith.ori %ew, %eq : i1
    %context_escape = arith.select %unquoted, %word_escape, %eb : i1
    %escapes = arith.ori %ed, %context_escape : i1
    %after = arith.addi %n, %one : i64
    cf.cond_br %escapes, ^copy(%after, %e : i64, i64), ^copy(%n, %b : i64, i64)
  ^copy(%advance: i64, %ch: i64):
    %w = llvm.call @store_byte(%dst, %z, %ch) : (i64,i64,i64) -> i64
    %ptr = arith.addi %dst, %one : i64
    cf.br ^byte(%advance, %ptr, %quote : i64, i64, i64)
  ^word_end(%next_word: i64):
    %term = llvm.call @store_byte(%dst, %z, %z) : (i64,i64,i64) -> i64
    %next_dst = arith.addi %dst, %one : i64
    %next_idx = llvm.call @cmd_set_argv(%idx, %word) : (i64,i64) -> i64
    %argv_failed = arith.cmpi slt, %next_idx, %z : i64
    cf.cond_br %argv_failed, ^out(%next_idx : i64), ^word(%next_word, %next_dst, %next_idx : i64, i64, i64)
  ^terminate:
    %tr = llvm.call @cmd_set_argv(%idx, %z) : (i64,i64) -> i64
    %term_failed = arith.cmpi slt, %tr, %z : i64
    %count = arith.select %term_failed, %tr, %idx : i64
    cf.br ^out(%count : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  llvm.mlir.global internal @g_cmd_qf_paths(0 : i64) : i64
  llvm.mlir.global internal @g_cmd_qf_paths_cap(0 : i64) : i64
  llvm.mlir.global internal @g_cmd_qf_offsets(0 : i64) : i64
  llvm.mlir.global internal @g_cmd_qf_offsets_cap(0 : i64) : i64
  llvm.mlir.global internal @g_cmd_qf_positions(0 : i64) : i64
  llvm.mlir.global internal @g_cmd_qf_positions_cap(0 : i64) : i64

  // Stage replacements separately when a list must survive allocation failure.
  // Keep the backing stores for reuse between captures.
  llvm.func internal @cmd_qf_swap_storage() {
    %paths = llvm.mlir.addressof @g_qf_paths : !llvm.ptr
    %paths_cap = llvm.mlir.addressof @g_qf_paths_cap : !llvm.ptr
    %offsets = llvm.mlir.addressof @g_qf_offsets : !llvm.ptr
    %offsets_cap = llvm.mlir.addressof @g_qf_offsets_cap : !llvm.ptr
    %positions = llvm.mlir.addressof @g_qf_positions : !llvm.ptr
    %positions_cap = llvm.mlir.addressof @g_qf_positions_cap : !llvm.ptr
    %staged_paths = llvm.mlir.addressof @g_cmd_qf_paths : !llvm.ptr
    %staged_paths_cap = llvm.mlir.addressof @g_cmd_qf_paths_cap : !llvm.ptr
    %staged_offsets = llvm.mlir.addressof @g_cmd_qf_offsets : !llvm.ptr
    %staged_offsets_cap = llvm.mlir.addressof @g_cmd_qf_offsets_cap : !llvm.ptr
    %staged_positions = llvm.mlir.addressof @g_cmd_qf_positions : !llvm.ptr
    %staged_positions_cap = llvm.mlir.addressof @g_cmd_qf_positions_cap : !llvm.ptr
    %a = llvm.call @history_swap_word(%paths, %staged_paths) : (!llvm.ptr,!llvm.ptr) -> i64
    %b = llvm.call @history_swap_word(%paths_cap, %staged_paths_cap) : (!llvm.ptr,!llvm.ptr) -> i64
    %c = llvm.call @history_swap_word(%offsets, %staged_offsets) : (!llvm.ptr,!llvm.ptr) -> i64
    %d = llvm.call @history_swap_word(%offsets_cap, %staged_offsets_cap) : (!llvm.ptr,!llvm.ptr) -> i64
    %e = llvm.call @history_swap_word(%positions, %staged_positions) : (!llvm.ptr,!llvm.ptr) -> i64
    %f = llvm.call @history_swap_word(%positions_cap, %staged_positions_cap) : (!llvm.ptr,!llvm.ptr) -> i64
    llvm.return
  }

  llvm.func internal @cmd_qf_publish(%entries: i64, %bytes: i64) {
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    %count = llvm.mlir.addressof @g_qf_count : !llvm.ptr
    %used = llvm.mlir.addressof @g_qf_used : !llvm.ptr
    %index = llvm.mlir.addressof @g_qf_index : !llvm.ptr
    %positions = llvm.mlir.addressof @g_qf_positions_count : !llvm.ptr
    llvm.store %entries, %count : i64, !llvm.ptr
    llvm.store %bytes, %used : i64, !llvm.ptr
    llvm.store %m1, %index : i64, !llvm.ptr
    llvm.store %entries, %positions : i64, !llvm.ptr
    llvm.call @qf_follow_selection() : () -> ()
    llvm.return
  }

  // Return one for an entry, zero for an unusable path, or a negative error.
  llvm.func internal @cmd_qf_add(%path: i64, %len: i64, %line: i64, %column: i64, %cwd: i64, %cwdlen: i64, %stat: i64, %grep: i1) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %eight = llvm.mlir.constant(8 : i64) : i64
    %slash = llvm.mlir.constant(47 : i64) : i64
    %pathmax = llvm.mlir.constant(4096 : i64) : i64
    %first = llvm.call @load_byte(%path, %z) : (i64,i64) -> i64
    %abs = arith.cmpi eq, %first, %slash : i64
    cf.cond_br %abs, ^measure(%z : i64), ^check_cwd
  ^check_cwd:
    %cwd_failed = arith.cmpi slt, %cwdlen, %z : i64
    cf.cond_br %cwd_failed, ^out(%cwdlen : i64), ^prefix
  ^prefix:
    %last = arith.subi %cwdlen, %one : i64
    %trailing = llvm.call @load_byte(%cwd, %last) : (i64,i64) -> i64
    %has_slash = arith.cmpi eq, %trailing, %slash : i64
    %sep = arith.select %has_slash, %z, %one : i64
    %relative_prefix = arith.addi %cwdlen, %sep : i64
    cf.br ^measure(%relative_prefix : i64)
  ^measure(%prefix_len: i64):
    %full = arith.addi %prefix_len, %len : i64
    %fits = arith.cmpi ult, %full, %pathmax : i64
    cf.cond_br %fits, ^paths, ^out(%z : i64)
  ^paths:
    %up = llvm.mlir.addressof @g_qf_used : !llvm.ptr
    %used = llvm.load %up : !llvm.ptr -> i64
    %pp = llvm.mlir.addressof @g_qf_paths : !llvm.ptr
    %cp = llvm.mlir.addressof @g_qf_count : !llvm.ptr
    %cnt = llvm.load %cp : !llvm.ptr -> i64
    %op = llvm.mlir.addressof @g_qf_offsets : !llvm.ptr
    %empty = arith.cmpi eq, %cnt, %z : i64
    cf.cond_br %empty, ^reserve_path, ^previous
  ^previous:
    // The previous entry references the last stored path, even when several
    // consecutive diagnostics share it. Keep their positions independent.
    %prior_index = arith.subi %cnt, %one : i64
    %ob_prev = llvm.load %op : !llvm.ptr -> i64
    %prior_offset = llvm.call @load_u64(%ob_prev, %prior_index) : (i64,i64) -> i64
    %prior_bytes = arith.subi %used, %prior_offset : i64
    %prior_len = arith.subi %prior_bytes, %one : i64
    %same_length = arith.cmpi eq, %prior_len, %full : i64
    cf.cond_br %same_length, ^compare_name, ^reserve_path
  ^compare_name:
    %existing_paths = llvm.load %pp : !llvm.ptr -> i64
    %prior_path = arith.addi %existing_paths, %prior_offset : i64
    %prior_name = arith.addi %prior_path, %prefix_len : i64
    %name_eq = llvm.call @str_eq_n(%prior_name, %path, %len) : (i64,i64,i64) -> i64
    %same_name = arith.cmpi ne, %name_eq, %z : i64
    cf.cond_br %same_name, ^maybe_compare_prefix, ^reserve_path
  ^maybe_compare_prefix:
    cf.cond_br %abs, ^reuse, ^compare_prefix
  ^compare_prefix:
    %prefix_eq = llvm.call @str_eq_n(%prior_path, %cwd, %cwdlen) : (i64,i64,i64) -> i64
    %same_prefix = arith.cmpi ne, %prefix_eq, %z : i64
    %separator_index = arith.subi %prefix_len, %one : i64
    %old_separator = llvm.call @load_byte(%prior_path, %separator_index) : (i64,i64) -> i64
    %same_separator = arith.cmpi eq, %old_separator, %slash : i64
    %same_path = arith.andi %same_prefix, %same_separator : i1
    cf.cond_br %same_path, ^reuse, ^reserve_path
  ^reuse:
    cf.br ^offsets(%prior_offset, %used : i64,i64)
  ^reserve_path:
    %pc = llvm.mlir.addressof @g_qf_paths_cap : !llvm.ptr
    %end = arith.addi %used, %full : i64
    %need_path = arith.addi %end, %one : i64
    %ep = llvm.call @ensure_mapping(%pp, %pc, %need_path) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %ep_bad = arith.cmpi slt, %ep, %z : i64
    cf.cond_br %ep_bad, ^out(%ep : i64), ^prepare
  ^prepare:
    %pb = llvm.load %pp : !llvm.ptr -> i64
    %dst = arith.addi %pb, %used : i64
    cf.cond_br %abs, ^copy, ^copy_cwd
  ^copy_cwd:
    %c = llvm.call @memcpy(%dst, %cwd, %cwdlen) : (i64,i64,i64) -> i64
    %s = llvm.call @store_byte(%dst, %cwdlen, %slash) : (i64,i64,i64) -> i64
    cf.br ^copy
  ^copy:
    %dst_path = arith.addi %dst, %prefix_len : i64
    %c2 = llvm.call @memcpy(%dst_path, %path, %len) : (i64,i64,i64) -> i64
    %term = llvm.call @store_byte(%dst, %full, %z) : (i64,i64,i64) -> i64
    cf.cond_br %grep, ^offsets(%used, %need_path : i64,i64), ^check_path
  ^check_path:
    // Validate the same path that navigation will use.
    %regular = llvm.call @buf_stat_regular(%dst, %stat) : (i64,i64) -> i1
    cf.cond_br %regular, ^offsets(%used, %need_path : i64,i64), ^out(%z : i64)
  ^offsets(%path_offset: i64, %next_used: i64):
    %need_count = arith.addi %cnt, %one : i64
    %need_off = arith.muli %need_count, %eight : i64
    %oc = llvm.mlir.addressof @g_qf_offsets_cap : !llvm.ptr
    %eo = llvm.call @ensure_mapping(%op, %oc, %need_off) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %eo_bad = arith.cmpi slt, %eo, %z : i64
    cf.cond_br %eo_bad, ^out(%eo : i64), ^positions
  ^positions:
    %lp = llvm.mlir.addressof @g_qf_positions : !llvm.ptr
    %lc = llvm.mlir.addressof @g_qf_positions_cap : !llvm.ptr
    %need_pos = arith.addi %need_off, %need_off : i64
    %el = llvm.call @ensure_mapping(%lp, %lc, %need_pos) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %el_bad = arith.cmpi slt, %el, %z : i64
    cf.cond_br %el_bad, ^out(%el : i64), ^publish
  ^publish:
    %ob = llvm.load %op : !llvm.ptr -> i64
    %so = llvm.call @store_u64(%ob, %cnt, %path_offset) : (i64,i64,i64) -> i64
    %lb = llvm.load %lp : !llvm.ptr -> i64
    %line_slot = arith.addi %cnt, %cnt : i64
    %column_slot = arith.addi %line_slot, %one : i64
    %sl = llvm.call @store_u64(%lb, %line_slot, %line) : (i64,i64,i64) -> i64
    %sc = llvm.call @store_u64(%lb, %column_slot, %column) : (i64,i64,i64) -> i64
    llvm.store %next_used, %up : i64, !llvm.ptr
    llvm.store %need_count, %cp : i64, !llvm.ptr
    cf.br ^out(%one : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  // GNU make uses its invocation name and prefixes markers with "# " in
  // database mode (-p), including when a sub-make prints them.
  llvm.func internal @cmd_make_directory(%start: i64, %size: i64) -> !llvm.struct<(i64,i64,i1)> {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %four = llvm.mlir.constant(4 : i64) : i64
    %nine = llvm.mlir.constant(9 : i64) : i64
    %space = llvm.mlir.constant(32 : i64) : i64
    %hash = llvm.mlir.constant(35 : i64) : i64
    %quote = llvm.mlir.constant(39 : i64) : i64
    %slash = llvm.mlir.constant(47 : i64) : i64
    %zero_digit = llvm.mlir.constant(48 : i64) : i64
    %colon = llvm.mlir.constant(58 : i64) : i64
    %open = llvm.mlir.constant(91 : i64) : i64
    %close = llvm.mlir.constant(93 : i64) : i64
    %g = llvm.mlir.constant(103 : i64) : i64
    %enter_len = llvm.mlir.constant(20 : i64) : i64
    %leave_len = llvm.mlir.constant(19 : i64) : i64
    %min_len = llvm.mlir.constant(27 : i64) : i64
    %false = arith.constant false
    %long_enough = arith.cmpi uge, %size, %min_len : i64
    cf.cond_br %long_enough, ^prefix_name, ^no
  ^prefix_name:
    %first_byte = llvm.call @load_byte(%start, %z) : (i64,i64) -> i64
    %second_byte = llvm.call @load_byte(%start, %one) : (i64,i64) -> i64
    %hash_prefix = arith.cmpi eq, %first_byte, %hash : i64
    %space_prefix = arith.cmpi eq, %second_byte, %space : i64
    %database = arith.andi %hash_prefix, %space_prefix : i1
    %skip_comment = arith.select %database, %two, %z : i64
    %make_start = arith.addi %start, %skip_comment : i64
    %initial = llvm.call @load_byte(%make_start, %z) : (i64,i64) -> i64
    %gmake = arith.cmpi eq, %initial, %g : i64
    %skip_g = arith.extui %gmake : i1 to i64
    %text = arith.addi %make_start, %skip_g : i64
    %skipped = arith.addi %skip_comment, %skip_g : i64
    %len = arith.subi %size, %skipped : i64
    %name_fits = arith.cmpi uge, %len, %min_len : i64
    cf.cond_br %name_fits, ^name, ^no
  ^name:
    %np = llvm.mlir.addressof @s_make_name : !llvm.ptr
    %name = llvm.ptrtoint %np : !llvm.ptr to i64
    %eq = llvm.call @str_eq_n(%text, %name, %four) : (i64,i64,i64) -> i64
    %make = arith.cmpi ne, %eq, %z : i64
    cf.cond_br %make, ^suffix, ^no
  ^suffix:
    %b = llvm.call @load_byte(%text, %four) : (i64,i64) -> i64
    %plain = arith.cmpi eq, %b, %colon : i64
    cf.cond_br %plain, ^separator(%four : i64), ^level
  ^level:
    %bracket = arith.cmpi eq, %b, %open : i64
    %after_open = arith.addi %four, %one : i64
    cf.cond_br %bracket, ^depth(%after_open : i64), ^no
  ^depth(%at_depth: i64):
    %in_line = arith.cmpi ult, %at_depth, %len : i64
    cf.cond_br %in_line, ^depth_byte, ^no
  ^depth_byte:
    %ch = llvm.call @load_byte(%text, %at_depth) : (i64,i64) -> i64
    %digit = arith.subi %ch, %zero_digit : i64
    %is_digit = arith.cmpi ule, %digit, %nine : i64
    %next = arith.addi %at_depth, %one : i64
    cf.cond_br %is_digit, ^depth(%next : i64), ^end_depth
  ^end_depth:
    %nonempty = arith.cmpi ugt, %at_depth, %after_open : i64
    %closed = arith.cmpi eq, %ch, %close : i64
    %level_ok = arith.andi %nonempty, %closed : i1
    cf.cond_br %level_ok, ^separator(%next : i64), ^no
  ^separator(%at: i64):
    %payload = arith.addi %at, %two : i64
    %after_leave = arith.addi %payload, %leave_len : i64
    %last = arith.subi %len, %one : i64
    %room = arith.cmpi ult, %after_leave, %last : i64
    cf.cond_br %room, ^prefix, ^no
  ^prefix:
    %c = llvm.call @load_byte(%text, %at) : (i64,i64) -> i64
    %space_at = arith.addi %at, %one : i64
    %s = llvm.call @load_byte(%text, %space_at) : (i64,i64) -> i64
    %q = llvm.call @load_byte(%text, %last) : (i64,i64) -> i64
    %has_colon = arith.cmpi eq, %c, %colon : i64
    %has_space = arith.cmpi eq, %s, %space : i64
    %has_quote = arith.cmpi eq, %q, %quote : i64
    %delim = arith.andi %has_colon, %has_space : i1
    %quoted = arith.andi %delim, %has_quote : i1
    cf.cond_br %quoted, ^verb, ^no
  ^verb:
    %msg = arith.addi %text, %payload : i64
    %ep = llvm.mlir.addressof @s_make_enter : !llvm.ptr
    %e = llvm.ptrtoint %ep : !llvm.ptr to i64
    %enter_eq = llvm.call @str_eq_n(%msg, %e, %enter_len) : (i64,i64,i64) -> i64
    %enter = arith.cmpi ne, %enter_eq, %z : i64
    %after_enter = arith.addi %payload, %enter_len : i64
    cf.cond_br %enter, ^absolute(%after_enter : i64), ^leave
  ^leave:
    %lp = llvm.mlir.addressof @s_make_leave : !llvm.ptr
    %l = llvm.ptrtoint %lp : !llvm.ptr to i64
    %leave_eq = llvm.call @str_eq_n(%msg, %l, %leave_len) : (i64,i64,i64) -> i64
    %leaving = arith.cmpi ne, %leave_eq, %z : i64
    cf.cond_br %leaving, ^absolute(%after_leave : i64), ^no
  ^absolute(%start_path: i64):
    %first = llvm.call @load_byte(%text, %start_path) : (i64,i64) -> i64
    %abs = arith.cmpi eq, %first, %slash : i64
    %path = arith.addi %text, %start_path : i64
    %path_len = arith.subi %last, %start_path : i64
    cf.cond_br %abs, ^out(%path, %path_len, %enter : i64,i64,i1), ^no
  ^no:
    cf.br ^out(%z, %z, %false : i64,i64,i1)
  ^out(%p: i64, %n: i64, %is_enter: i1):
    %r0 = llvm.mlir.undef : !llvm.struct<(i64,i64,i1)>
    %r1 = llvm.insertvalue %p, %r0[0] : !llvm.struct<(i64,i64,i1)>
    %r2 = llvm.insertvalue %n, %r1[1] : !llvm.struct<(i64,i64,i1)>
    %r3 = llvm.insertvalue %is_enter, %r2[2] : !llvm.struct<(i64,i64,i1)>
    llvm.return %r3 : !llvm.struct<(i64,i64,i1)>
  }

  // Read a positive decimal from a bounded output record. Zero denotes a
  // missing, zero, or overflowing field; no byte at the limit is read.
  llvm.func internal @cmd_result_decimal(%buf: i64, %start: i64, %end: i64) -> !llvm.struct<(i64,i64)> {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %ten = llvm.mlir.constant(10 : i64) : i64
    %d0 = llvm.mlir.constant(48 : i64) : i64
    %max_before_mul = llvm.mlir.constant(922337203685477580 : i64) : i64
    cf.br ^digits(%start, %zero : i64,i64)
  ^digits(%p: i64, %value: i64):
    %past = arith.cmpi uge, %p, %end : i64
    cf.cond_br %past, ^result(%p, %value : i64,i64), ^read
  ^read:
    %b = llvm.call @load_byte(%buf, %p) : (i64,i64) -> i64
    %digit = arith.subi %b, %d0 : i64
    %numeric = arith.cmpi ult, %digit, %ten : i64
    cf.cond_br %numeric, ^accumulate, ^result(%p, %value : i64,i64)
  ^accumulate:
    %risk = arith.cmpi ugt, %value, %max_before_mul : i64
    %shift = arith.muli %value, %ten : i64
    %v = arith.addi %shift, %digit : i64
    %wrapped = arith.cmpi slt, %v, %zero : i64
    %overflow = arith.ori %risk, %wrapped : i1
    %next = arith.addi %p, %one : i64
    cf.cond_br %overflow, ^result(%p, %zero : i64,i64), ^digits(%next, %v : i64,i64)
  ^result(%stop: i64, %number: i64):
    %undef = llvm.mlir.undef : !llvm.struct<(i64,i64)>
    %with_stop = llvm.insertvalue %stop, %undef[0] : !llvm.struct<(i64,i64)>
    %pair = llvm.insertvalue %number, %with_stop[1] : !llvm.struct<(i64,i64)>
    llvm.return %pair : !llvm.struct<(i64,i64)>
  }

  // GCC and Clang prefix colored locations with SGR and (for GCC) EL.
  // Skip only complete leading sequences; the filename bytes are untouched.
  llvm.func internal @cmd_make_unstyled_start(%buf: i64, %start: i64, %end: i64) -> i64 {
    %one = arith.constant 1 : i64
    %esc = arith.constant 27 : i64
    %param_first = arith.constant 48 : i64
    %param_count = arith.constant 16 : i64
    %bracket = arith.constant 91 : i64
    %el = arith.constant 75 : i64
    %sgr = arith.constant 109 : i64
    cf.br ^sequence(%start : i64)
  ^sequence(%at: i64):
    %after_esc = arith.addi %at, %one : i64
    %fits = arith.cmpi ult, %after_esc, %end : i64
    cf.cond_br %fits, ^introducer, ^out
  ^introducer:
    %first = llvm.call @load_byte(%buf, %at) : (i64,i64) -> i64
    %second = llvm.call @load_byte(%buf, %after_esc) : (i64,i64) -> i64
    %starts_esc = arith.cmpi eq, %first, %esc : i64
    %starts_csi = arith.cmpi eq, %second, %bracket : i64
    %csi = arith.andi %starts_esc, %starts_csi : i1
    %after_csi = arith.addi %after_esc, %one : i64
    cf.cond_br %csi, ^scan(%after_csi : i64), ^out
  ^scan(%pos: i64):
    %in_path = arith.cmpi ult, %pos, %end : i64
    cf.cond_br %in_path, ^byte, ^out
  ^byte:
    %ch = llvm.call @load_byte(%buf, %pos) : (i64,i64) -> i64
    %slot = arith.subi %ch, %param_first : i64
    %parameter = arith.cmpi ult, %slot, %param_count : i64
    %next = arith.addi %pos, %one : i64
    cf.cond_br %parameter, ^scan(%next : i64), ^finish
  ^finish:
    %is_el = arith.cmpi eq, %ch, %el : i64
    %is_sgr = arith.cmpi eq, %ch, %sgr : i64
    %style = arith.ori %is_el, %is_sgr : i1
    cf.cond_br %style, ^sequence(%next : i64), ^out
  ^out:
    llvm.return %at : i64
  }

  llvm.func internal @cmd_parse_results(%buf: i64, %len: i64, %grep: i1) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %three = llvm.mlir.constant(3 : i64) : i64
    %carriage_return = llvm.mlir.constant(13 : i64) : i64
    %escape = llvm.mlir.constant(27 : i64) : i64
    %colon = llvm.mlir.constant(58 : i64) : i64
    %c4096 = llvm.mlir.constant(4096 : i64) : i64
    %empty = arith.cmpi eq, %len, %z : i64
    cf.cond_br %empty, ^clear, ^getcwd
  ^clear:
    llvm.call @cmd_qf_publish(%z, %z) : (i64,i64) -> ()
    llvm.return %z : i64
  ^getcwd:
    %scratch = llvm.alloca %c4096 x i8 : (i64) -> !llvm.ptr
    %cwd = llvm.ptrtoint %scratch : !llvm.ptr to i64
    %stat_size = llvm.mlir.constant(144 : i64) : i64
    %stat_slots = llvm.alloca %stat_size x i8 : (i64) -> !llvm.ptr
    %stat = llvm.ptrtoint %stat_slots : !llvm.ptr to i64
    %cr = llvm.call @sys_getcwd(%cwd, %c4096) : (i64,i64) -> i64
    %cwd_failed = arith.cmpi slt, %cr, %z : i64
    %len_without_nul = arith.subi %cr, %one : i64
    %cwdlen = arith.select %cwd_failed, %cr, %len_without_nul : i64
    %cp = llvm.mlir.addressof @g_qf_count : !llvm.ptr
    %up = llvm.mlir.addressof @g_qf_used : !llvm.ptr
    %old_count = llvm.load %cp : !llvm.ptr -> i64
    %old_used = llvm.load %up : !llvm.ptr -> i64
    %have_previous = arith.cmpi ne, %old_count, %z : i64
    cf.cond_br %have_previous, ^stage, ^begin
  ^stage:
    llvm.call @cmd_qf_swap_storage() : () -> ()
    cf.br ^begin
  ^begin:
    llvm.store %z, %cp : i64, !llvm.ptr
    llvm.store %z, %up : i64, !llvm.ptr
    cf.br ^record(%z, %z : i64,i64)
  ^record(%pos: i64, %dir_stack: i64):
    %done = arith.cmpi uge, %pos, %len : i64
    cf.cond_br %done, ^finish, ^record_type
  ^record_type:
    cf.cond_br %grep, ^grep_path, ^make_line
  ^grep_path:
    // grep -Z marks the filename boundary even if the name contains ':' or LF.
    %zero = llvm.call @scan_byte_to(%buf, %pos, %len, %z) : (i64,i64,i64,i64) -> i64
    %found = arith.cmpi ult, %zero, %len : i64
    cf.cond_br %found, ^grep_line, ^finish
  ^grep_line:
    %after_zero = arith.addi %zero, %one : i64
    %gl = llvm.call @line_end_at(%buf, %len, %after_zero) : (i64,i64,i64) -> i64
    cf.br ^line_field(%zero, %gl, %after_zero : i64,i64,i64)
  ^make_line:
    %ml = llvm.call @line_end_at(%buf, %len, %pos) : (i64,i64,i64) -> i64
    %nul = llvm.call @scan_byte_to(%buf, %pos, %ml, %z) : (i64,i64,i64,i64) -> i64
    %text = arith.cmpi eq, %nul, %ml : i64
    cf.cond_br %text, ^make_directory, ^next(%ml : i64)
  ^make_directory:
    %text_start = arith.addi %buf, %pos : i64
    %text_len = arith.subi %ml, %pos : i64
    %record_dir = llvm.call @cmd_make_directory(%text_start, %text_len) : (i64,i64) -> !llvm.struct<(i64,i64,i1)>
    %dir = llvm.extractvalue %record_dir[0] : !llvm.struct<(i64,i64,i1)>
    %dir_len = llvm.extractvalue %record_dir[1] : !llvm.struct<(i64,i64,i1)>
    %is_marker = arith.cmpi ne, %dir_len, %z : i64
    cf.cond_br %is_marker, ^make_marker, ^make_separator(%pos, %ml : i64,i64)
  ^make_marker:
    %entering = llvm.extractvalue %record_dir[2] : !llvm.struct<(i64,i64,i1)>
    cf.cond_br %entering, ^push, ^leave
  ^push:
    // Store slices of the capture buffer, not copies of directory paths.
    %slots = llvm.alloca %three x i64 : (i64) -> !llvm.ptr
    %frame = llvm.ptrtoint %slots : !llvm.ptr to i64
    %sp = llvm.call @store_u64(%frame, %z, %dir) : (i64,i64,i64) -> i64
    %sl = llvm.call @store_u64(%frame, %one, %dir_len) : (i64,i64,i64) -> i64
    %ss = llvm.call @store_u64(%frame, %two, %dir_stack) : (i64,i64,i64) -> i64
    cf.br ^advance(%ml, %frame : i64,i64)
  ^leave:
    %has_frame = arith.cmpi ne, %dir_stack, %z : i64
    cf.cond_br %has_frame, ^match_size, ^next(%ml : i64)
  ^match_size:
    %frame_len = llvm.call @load_u64(%dir_stack, %one) : (i64,i64) -> i64
    %same_size = arith.cmpi eq, %frame_len, %dir_len : i64
    cf.cond_br %same_size, ^match_dir, ^next(%ml : i64)
  ^match_dir:
    %frame_dir = llvm.call @load_u64(%dir_stack, %z) : (i64,i64) -> i64
    %same_dir = llvm.call @str_eq_n(%frame_dir, %dir, %dir_len) : (i64,i64,i64) -> i64
    %same = arith.cmpi ne, %same_dir, %z : i64
    cf.cond_br %same, ^pop, ^next(%ml : i64)
  ^pop:
    %parent = llvm.call @load_u64(%dir_stack, %two) : (i64,i64) -> i64
    cf.br ^advance(%ml, %parent : i64,i64)
  ^make_separator(%scan: i64, %line_end: i64):
    // A colon that is not followed by a line number can be part of the path.
    %c = llvm.call @scan_byte_to(%buf, %scan, %line_end, %colon) : (i64,i64,i64,i64) -> i64
    %has_colon = arith.cmpi ult, %c, %line_end : i64
    %after_colon = arith.addi %c, %one : i64
    cf.cond_br %has_colon, ^line_field(%c, %line_end, %after_colon : i64,i64,i64), ^next(%line_end : i64)
  ^line_field(%path_end: i64, %end: i64, %field: i64):
    %parsed = llvm.call @cmd_result_decimal(%buf, %field, %end) : (i64,i64,i64) -> !llvm.struct<(i64,i64)>
    %p = llvm.extractvalue %parsed[0] : !llvm.struct<(i64,i64)>
    %value = llvm.extractvalue %parsed[1] : !llvm.struct<(i64,i64)>
    %valid_ln = arith.cmpi ne, %value, %z : i64
    %valid_path = arith.cmpi ugt, %path_end, %pos : i64
    %valid = arith.andi %valid_ln, %valid_path : i1
    cf.cond_br %valid, ^line_delimiter, ^invalid_separator
  ^line_delimiter:
    %past = arith.cmpi uge, %p, %end : i64
    cf.cond_br %past, ^line_ended, ^line_separator
  ^line_separator:
    %b = llvm.call @load_byte(%buf, %p) : (i64,i64) -> i64
    %delim = arith.cmpi eq, %b, %colon : i64
    cf.cond_br %delim, ^maybe_column, ^check_cr
  ^maybe_column:
    cf.cond_br %grep, ^candidate(%z : i64), ^column_field
  ^column_field:
    %after_line = arith.addi %p, %one : i64
    %col_pair = llvm.call @cmd_result_decimal(%buf, %after_line, %end) : (i64,i64,i64) -> !llvm.struct<(i64,i64)>
    %col_end = llvm.extractvalue %col_pair[0] : !llvm.struct<(i64,i64)>
    %col = llvm.extractvalue %col_pair[1] : !llvm.struct<(i64,i64)>
    %has_column = arith.cmpi ne, %col, %z : i64
    %has_trailer = arith.cmpi ult, %col_end, %end : i64
    %maybe_delimited = arith.andi %has_column, %has_trailer : i1
    cf.cond_br %maybe_delimited, ^column_delimiter, ^candidate(%z : i64)
  ^column_delimiter:
    %trailer = llvm.call @load_byte(%buf, %col_end) : (i64,i64) -> i64
    %column_delimited = arith.cmpi eq, %trailer, %colon : i64
    %column = arith.select %column_delimited, %col, %z : i64
    cf.br ^candidate(%column : i64)
  ^check_cr:
    %is_cr = arith.cmpi eq, %b, %carriage_return : i64
    %after_cr = arith.addi %p, %one : i64
    %at_end = arith.cmpi eq, %after_cr, %end : i64
    %final_cr = arith.andi %is_cr, %at_end : i1
    cf.cond_br %final_cr, ^line_ended, ^invalid_separator
  ^line_ended:
    // make diagnostics may end at PATH:LINE, including CRLF records.
    // grep always emits the colon before the matching text.
    cf.cond_br %grep, ^next(%end : i64), ^candidate(%z : i64)
  ^invalid_separator:
    %resume = arith.addi %path_end, %one : i64
    cf.cond_br %grep, ^next(%end : i64), ^make_separator(%resume, %end : i64,i64)
  ^candidate(%candidate_column: i64):
    %path = arith.addi %buf, %pos : i64
    %plen = arith.subi %path_end, %pos : i64
    %in_make_dir = arith.cmpi ne, %dir_stack, %z : i64
    cf.cond_br %in_make_dir, ^make_path, ^add(%path, %plen, %cwd, %cwdlen : i64,i64,i64,i64)
  ^make_path:
    %base = llvm.call @load_u64(%dir_stack, %z) : (i64,i64) -> i64
    %base_len = llvm.call @load_u64(%dir_stack, %one) : (i64,i64) -> i64
    cf.br ^add(%path, %plen, %base, %base_len : i64,i64,i64,i64)
  ^add(%target: i64, %target_len: i64, %base_dir: i64, %base_dir_len: i64):
    %ar = llvm.call @cmd_qf_add(%target, %target_len, %value, %candidate_column, %base_dir, %base_dir_len, %stat, %grep) : (i64,i64,i64,i64,i64,i64,i64,i1) -> i64
    %failed = arith.cmpi slt, %ar, %z : i64
    cf.cond_br %failed, ^parse_error, ^added
  ^added:
    %accepted = arith.cmpi ne, %ar, %z : i64
    cf.cond_br %accepted, ^next(%end : i64), ^rejected
  ^rejected:
    cf.cond_br %grep, ^invalid_separator, ^check_style
  ^check_style:
    // Prefer the literal path if it exists. Do not interpret grep filenames
    // or sequences inside a filename as compiler decoration.
    %raw = arith.cmpi eq, %target, %path : i64
    cf.cond_br %raw, ^style_prefix, ^invalid_separator
  ^style_prefix:
    %first = llvm.call @load_byte(%path, %z) : (i64,i64) -> i64
    %starts_escape = arith.cmpi eq, %first, %escape : i64
    cf.cond_br %starts_escape, ^unstyled, ^invalid_separator
  ^unstyled:
    %plain = llvm.call @cmd_make_unstyled_start(%buf, %pos, %path_end) : (i64,i64,i64) -> i64
    %trimmed = arith.cmpi ugt, %plain, %pos : i64
    %nonempty = arith.cmpi ult, %plain, %path_end : i64
    %try_plain = arith.andi %trimmed, %nonempty : i1
    %plain_path = arith.addi %buf, %plain : i64
    %plain_len = arith.subi %path_end, %plain : i64
    cf.cond_br %try_plain, ^add(%plain_path, %plain_len, %base_dir, %base_dir_len : i64,i64,i64,i64), ^invalid_separator
  ^next(%endpos: i64):
    cf.br ^advance(%endpos, %dir_stack : i64,i64)
  ^advance(%last_byte: i64, %stack: i64):
    %next_pos = arith.addi %last_byte, %one : i64
    cf.br ^record(%next_pos, %stack : i64,i64)
  ^parse_error:
    cf.cond_br %have_previous, ^restore(%ar : i64), ^discard
  ^discard:
    llvm.store %z, %cp : i64, !llvm.ptr
    llvm.store %z, %up : i64, !llvm.ptr
    cf.br ^out(%ar : i64)
  ^restore(%result_code: i64):
    llvm.call @cmd_qf_swap_storage() : () -> ()
    llvm.store %old_count, %cp : i64, !llvm.ptr
    llvm.store %old_used, %up : i64, !llvm.ptr
    %cleared = arith.cmpi eq, %result_code, %z : i64
    cf.cond_br %cleared, ^clear, ^out(%result_code : i64)
  ^finish:
    %entries = llvm.load %cp : !llvm.ptr -> i64
    %bytes = llvm.load %up : !llvm.ptr -> i64
    %no_entries = arith.cmpi eq, %entries, %z : i64
    %reuse_previous_storage = arith.andi %have_previous, %no_entries : i1
    cf.cond_br %reuse_previous_storage, ^restore(%z : i64), ^publish
  ^publish:
    llvm.call @cmd_qf_publish(%entries, %bytes) : (i64,i64) -> ()
    cf.br ^out(%entries : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  llvm.func @cmd_run_filter(%arg: i64, %grep: i1) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %three = llvm.mlir.constant(3 : i64) : i64
    %four = llvm.mlir.constant(4 : i64) : i64
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    %c10 = llvm.mlir.constant(10 : i64) : i64
    %c11 = llvm.mlir.constant(11 : i64) : i64
    %c13 = llvm.mlir.constant(13 : i64) : i64
    %c19 = llvm.mlir.constant(19 : i64) : i64
    %c22 = llvm.mlir.constant(22 : i64) : i64
    %c24 = llvm.mlir.constant(24 : i64) : i64
    %c30 = llvm.mlir.constant(30 : i64) : i64
    %first = arith.select %grep, %three, %two : i64
    %argc = llvm.call @cmd_tokenize(%arg, %first) : (i64,i64) -> i64
    %bad_arg = arith.cmpi eq, %argc, %m1 : i64
    cf.cond_br %bad_arg, ^usage, ^arg_check
  ^arg_check:
    %arg_failed = arith.cmpi slt, %argc, %z : i64
    cf.cond_br %arg_failed, ^failed, ^prepare
  ^prepare:
    cf.cond_br %grep, ^prepare_grep, ^prepare_make
  ^prepare_grep:
    %missing = arith.cmpi eq, %argc, %first : i64
    cf.cond_br %missing, ^usage, ^grep_argv
  ^grep_argv:
    %gp = llvm.mlir.addressof @arg_grep_path : !llvm.ptr
    %exe = llvm.ptrtoint %gp : !llvm.ptr to i64
    %fp = llvm.mlir.addressof @arg_grep_flags : !llvm.ptr
    %flags = llvm.ptrtoint %fp : !llvm.ptr to i64
    %ddp = llvm.mlir.addressof @arg_dashdash : !llvm.ptr
    %dd = llvm.ptrtoint %ddp : !llvm.ptr to i64
    // These slots already fit because cmd_tokenize populated argv after them.
    %a0 = llvm.call @cmd_set_argv(%z, %exe) : (i64,i64) -> i64
    %a1 = llvm.call @cmd_set_argv(%one, %flags) : (i64,i64) -> i64
    %a2 = llvm.call @cmd_set_argv(%two, %dd) : (i64,i64) -> i64
    %default_path = arith.cmpi eq, %argc, %four : i64
    cf.cond_br %default_path, ^grep_default, ^run
  ^grep_default:
    %dotp = llvm.mlir.addressof @arg_dot : !llvm.ptr
    %dot = llvm.ptrtoint %dotp : !llvm.ptr to i64
    %a4 = llvm.call @cmd_set_argv(%argc, %dot) : (i64,i64) -> i64
    %term = llvm.call @cmd_set_argv(%a4, %z) : (i64,i64) -> i64
    %term_failed = arith.cmpi slt, %term, %z : i64
    cf.cond_br %term_failed, ^failed, ^run
  ^prepare_make:
    %mp = llvm.mlir.addressof @arg_make_path : !llvm.ptr
    %make = llvm.ptrtoint %mp : !llvm.ptr to i64
    %argv_make = llvm.call @cmd_set_argv(%z, %make) : (i64,i64) -> i64
    // Quickfix must see each recursive build's directory markers around its
    // own diagnostics. Group the output without serializing the build.
    %syncp = llvm.mlir.addressof @arg_make_sync : !llvm.ptr
    %sync = llvm.ptrtoint %syncp : !llvm.ptr to i64
    %argv_sync = llvm.call @cmd_set_argv(%one, %sync) : (i64,i64) -> i64
    cf.br ^run
  ^run:
    %outp = llvm.mlir.addressof @g_cmd_out : !llvm.ptr
    %outc = llvm.mlir.addressof @g_cmd_out_cap : !llvm.ptr
    %cap = llvm.mlir.constant(65536 : i64) : i64
    %er = llvm.call @ensure_mapping(%outp, %outc, %cap) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %no_mem = arith.cmpi slt, %er, %z : i64
    cf.cond_br %no_mem, ^failed, ^capture
  ^capture:
    %out = llvm.load %outp : !llvm.ptr -> i64
    %lp = llvm.alloca %one x i64 : (i64) -> !llvm.ptr
    %true = llvm.mlir.constant(true) : i1
    %make_mode = arith.xori %grep, %true : i1
    %result = llvm.call @proc_capture_status(%z, %z, %out, %cap, %lp, %make_mode) : (i64,i64,i64,i64,!llvm.ptr,i1) -> !llvm.struct<(i64,i1)>
    %rc = llvm.extractvalue %result[0] : !llvm.struct<(i64,i1)>
    %overflow = llvm.extractvalue %result[1] : !llvm.struct<(i64,i1)>
    cf.cond_br %overflow, ^too_large, ^check_status
  ^check_status:
    // GNU make uses 0, 1, and 2. A transport, exec, or signal failure
    // must not publish an empty or partial replacement list.
    %max_status = arith.select %grep, %one, %two : i64
    %process_failed = arith.cmpi ugt, %rc, %max_status : i64
    cf.cond_br %process_failed, ^failed, ^parse
  ^parse:
    %n = llvm.load %lp : !llvm.ptr -> i64
    %count = llvm.call @cmd_parse_results(%out, %n, %grep) : (i64,i64,i1) -> i64
    %parse_failed = arith.cmpi slt, %count, %z : i64
    cf.cond_br %parse_failed, ^parse_error, ^report
  ^parse_error:
    %enomem = llvm.mlir.constant(-12 : i64) : i64
    %memory = arith.cmpi eq, %count, %enomem : i64
    cf.cond_br %memory, ^parse_memory, ^failed
  ^parse_memory:
    %reported = llvm.call @edit_memory_error(%count) : (i64) -> i64
    llvm.return %z : i64
  ^report:
    cf.cond_br %grep, ^grep_result, ^make_result
  ^grep_result:
    %matches = arith.cmpi sgt, %count, %z : i64
    %gm = llvm.mlir.addressof @m_grep_done : !llvm.ptr
    %gn = llvm.mlir.addressof @m_grep_none : !llvm.ptr
    %g_msg = arith.select %matches, %gm, %gn : !llvm.ptr
    %g_len = arith.select %matches, %c19, %c10 : i64
    cf.br ^status(%g_msg, %g_len : !llvm.ptr, i64)
  ^make_result:
    %make_ok = arith.cmpi eq, %rc, %z : i64
    cf.cond_br %make_ok, ^make_done, ^failed
  ^make_done:
    %md = llvm.mlir.addressof @m_make_done : !llvm.ptr
    cf.br ^status(%md, %c13 : !llvm.ptr, i64)
  ^usage:
    %gu = llvm.mlir.addressof @m_grep_usage : !llvm.ptr
    %mu = llvm.mlir.addressof @m_make_usage : !llvm.ptr
    %u_msg = arith.select %grep, %gu, %mu : !llvm.ptr
    %u_len = arith.select %grep, %c30, %c22 : i64
    cf.br ^status(%u_msg, %u_len : !llvm.ptr, i64)
  ^failed:
    %gf = llvm.mlir.addressof @m_grep_failed : !llvm.ptr
    %mf = llvm.mlir.addressof @m_make_failed : !llvm.ptr
    %f_msg = arith.select %grep, %gf, %mf : !llvm.ptr
    cf.br ^status(%f_msg, %c11 : !llvm.ptr, i64)
  ^too_large:
    %large = llvm.mlir.addressof @m_cmd_output_large : !llvm.ptr
    cf.br ^status(%large, %c24 : !llvm.ptr, i64)
  ^status(%msg: !llvm.ptr, %len: i64):
    %st = llvm.call @set_status_global(%msg, %len) : (!llvm.ptr,i64) -> i64
    llvm.return %z : i64
  }
