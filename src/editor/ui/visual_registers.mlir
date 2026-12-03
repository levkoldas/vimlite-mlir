  // Inclusive cursor/anchor positions otherwise cannot represent [n, n).
  llvm.mlir.global internal @g_visual_empty(false) : i1

  llvm.func @leave_visual() -> i64 {
    llvm.call @reg_clear_selection() : () -> ()
    %left = llvm.call @visual_reset() : () -> i64
    llvm.return %left : i64
  }

  llvm.func internal @visual_reset() -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %mp = llvm.mlir.addressof @g_mode : !llvm.ptr
    llvm.store %z, %mp : i64, !llvm.ptr
    %ap = llvm.mlir.addressof @g_visual_active : !llvm.ptr
    llvm.store %z, %ap : i64, !llvm.ptr
    %lp = llvm.mlir.addressof @g_visual_linewise : !llvm.ptr
    llvm.store %z, %lp : i64, !llvm.ptr
    %vblockp = llvm.mlir.addressof @g_visual_block : !llvm.ptr
    llvm.store %z, %vblockp : i64, !llvm.ptr
    llvm.call @visual_clear_empty() : () -> ()
    %prefix = llvm.mlir.addressof @g_prefix : !llvm.ptr
    %count = llvm.mlir.addressof @g_count : !llvm.ptr
    llvm.store %z, %prefix : i64, !llvm.ptr
    llvm.store %z, %count : i64, !llvm.ptr
    llvm.return %z : i64
  }

  llvm.func @enter_visual() -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %seven = llvm.mlir.constant(7 : i64) : i64
    %mp = llvm.mlir.addressof @g_mode : !llvm.ptr
    llvm.store %seven, %mp : i64, !llvm.ptr
    %ap = llvm.mlir.addressof @g_visual_active : !llvm.ptr
    llvm.store %one, %ap : i64, !llvm.ptr
    %lp = llvm.mlir.addressof @g_visual_linewise : !llvm.ptr
    llvm.store %z, %lp : i64, !llvm.ptr
    %blockp = llvm.mlir.addressof @g_visual_block : !llvm.ptr
    llvm.store %z, %blockp : i64, !llvm.ptr
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %anchor = llvm.mlir.addressof @g_visual_anchor : !llvm.ptr
    llvm.store %cur, %anchor : i64, !llvm.ptr
    llvm.call @visual_clear_empty() : () -> ()
    %msg = llvm.mlir.addressof @m_visual : !llvm.ptr
    %n = llvm.mlir.constant(12 : i64) : i64
    %st = llvm.call @set_status_global(%msg, %n) : (!llvm.ptr,i64) -> i64
    llvm.return %z : i64
  }

  llvm.func @enter_visual_linewise() -> i64 {
    %entered = llvm.call @enter_visual() : () -> i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %lp = llvm.mlir.addressof @g_visual_linewise : !llvm.ptr
    llvm.store %one, %lp : i64, !llvm.ptr
    llvm.return %entered : i64
  }

  llvm.func internal @visual_endpoints() -> !llvm.struct<(i64,i64)> {
    %ap = llvm.mlir.addressof @g_visual_anchor : !llvm.ptr
    %anchor = llvm.load %ap : !llvm.ptr -> i64
    %cp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cursor = llvm.load %cp : !llvm.ptr -> i64
    %start = arith.minui %anchor, %cursor : i64
    %end = arith.maxui %anchor, %cursor : i64
    %empty = llvm.mlir.undef : !llvm.struct<(i64,i64)>
    %lo = llvm.insertvalue %start, %empty[0] : !llvm.struct<(i64,i64)>
    %range = llvm.insertvalue %end, %lo[1] : !llvm.struct<(i64,i64)>
    llvm.return %range : !llvm.struct<(i64,i64)>
  }

  llvm.func internal @visual_clear_empty() {
    %slot = llvm.mlir.addressof @g_visual_empty : !llvm.ptr
    %false = arith.constant false
    llvm.store %false, %slot : i1, !llvm.ptr
    llvm.return
  }

  llvm.func internal @visual_empty_moved() {
    %slot = llvm.mlir.addressof @g_visual_empty : !llvm.ptr
    %empty = llvm.load %slot : !llvm.ptr -> i1
    cf.cond_br %empty, ^position, ^out
  ^position:
    %ap = llvm.mlir.addressof @g_visual_anchor : !llvm.ptr
    %anchor = llvm.load %ap : !llvm.ptr -> i64
    %cp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cursor = llvm.load %cp : !llvm.ptr -> i64
    %same = arith.cmpi eq, %cursor, %anchor : i64
    llvm.store %same, %slot : i1, !llvm.ptr
    cf.br ^out
  ^out:
    llvm.return
  }

  llvm.func internal @visual_char_end(%end: i64) -> i64 {
    %slot = llvm.mlir.addressof @g_visual_empty : !llvm.ptr
    %empty = llvm.load %slot : !llvm.ptr -> i1
    cf.cond_br %empty, ^out(%end : i64), ^next
  ^next:
    %following = llvm.call @word_next(%end) : (i64) -> i64
    cf.br ^out(%following : i64)
  ^out(%exclusive: i64):
    llvm.return %exclusive : i64
  }

  llvm.func internal @visual_join(%with_space: i64) -> i64 {
    %range = llvm.call @visual_endpoints() : () -> !llvm.struct<(i64,i64)>
    %a = llvm.extractvalue %range[0] : !llvm.struct<(i64,i64)>
    %b = llvm.extractvalue %range[1] : !llvm.struct<(i64,i64)>
    %first = llvm.call @current_line(%a) : (i64) -> i64
    %last = llvm.call @current_line(%b) : (i64) -> i64
    %end = llvm.call @fold_closed_end(%last) : (i64) -> i64
    %span = arith.subi %end, %first : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %rows = arith.addi %span, %one : i64
    %count = arith.maxui %rows, %two : i64
    %leave = llvm.call @leave_visual() : () -> i64
    %joined = llvm.call @join_line_range(%first, %count, %with_space) : (i64,i64,i64) -> i64
    llvm.return %joined : i64
  }

  llvm.func internal @visual_case(%kind: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %range = llvm.call @visual_endpoints() : () -> !llvm.struct<(i64,i64)>
    %a = llvm.extractvalue %range[0] : !llvm.struct<(i64,i64)>
    %b = llvm.extractvalue %range[1] : !llvm.struct<(i64,i64)>
    %lw = llvm.mlir.addressof @g_visual_linewise : !llvm.ptr
    %value = llvm.load %lw : !llvm.ptr -> i64
    %lines = arith.cmpi ne, %value, %zero : i64
    cf.cond_br %lines, ^line_span, ^char_span
  ^line_span:
    %first = llvm.call @current_line(%a) : (i64) -> i64
    %last = llvm.call @current_line(%b) : (i64) -> i64
    %fold_end = llvm.call @fold_closed_end(%last) : (i64) -> i64
    %start = llvm.call @line_start(%first) : (i64) -> i64
    %end = llvm.call @line_end_offset(%fold_end) : (i64) -> i64
    cf.br ^apply(%start, %end : i64,i64)
  ^char_span:
    %next = llvm.call @visual_char_end(%b) : (i64) -> i64
    cf.br ^apply(%a, %next : i64,i64)
  ^apply(%lo: i64, %hi: i64):
    %leave = llvm.call @leave_visual() : () -> i64
    %changed = llvm.call @case_transform(%lo, %hi, %kind) : (i64,i64,i64) -> i64
    %p = llvm.mlir.addressof @g_cursor : !llvm.ptr
    llvm.store %lo, %p : i64, !llvm.ptr
    %invalid = llvm.call @col_cache_invalidate() : () -> i64
    llvm.return %changed : i64
  }

  llvm.func internal @visual_apply(%operation: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %yank = arith.cmpi eq, %operation, %two : i64
    %range = llvm.call @visual_endpoints() : () -> !llvm.struct<(i64,i64)>
    %start = llvm.extractvalue %range[0] : !llvm.struct<(i64,i64)>
    %end = llvm.extractvalue %range[1] : !llvm.struct<(i64,i64)>
    %lwp = llvm.mlir.addressof @g_visual_linewise : !llvm.ptr
    %lw = llvm.load %lwp : !llvm.ptr -> i64
    %linewise = arith.cmpi ne, %lw, %zero : i64
    %namep = llvm.mlir.addressof @g_reg_name : !llvm.ptr
    %name = llvm.load %namep : !llvm.ptr -> i64
    cf.cond_br %linewise, ^lines, ^characters
  ^lines:
    %leave_lines = llvm.call @visual_reset() : () -> i64
    %first = llvm.call @current_line(%start) : (i64) -> i64
    %last_line = llvm.call @current_line(%end) : (i64) -> i64
    %last = llvm.call @fold_closed_end(%last_line) : (i64) -> i64
    %span = arith.subi %last, %first : i64
    %n = arith.addi %span, %one : i64
    %line_op = llvm.call @apply_line_operator(%operation, %first, %n) : (i64,i64,i64) -> i64
    %line_ok = arith.cmpi sge, %line_op, %zero : i64
    %land_line = arith.andi %yank, %line_ok : i1
    cf.cond_br %land_line, ^yank_line, ^out(%line_op : i64)
  ^yank_line:
    %bol = llvm.call @line_start(%first) : (i64) -> i64
    cf.br ^yank_cursor(%bol, %line_op : i64,i64)
  ^characters:
    %lp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %doclen = llvm.load %lp : !llvm.ptr -> i64
    %following = llvm.call @visual_char_end(%end) : (i64) -> i64
    %stop = arith.minui %following, %doclen : i64
    %leave_chars = llvm.call @visual_reset() : () -> i64
    %delete = arith.cmpi eq, %operation, %one : i64
    %bytes = arith.subi %stop, %start : i64
    %nonempty = arith.cmpi ne, %bytes, %zero : i64
    %record = arith.andi %delete, %nonempty : i1
    cf.cond_br %record, ^repeat_shape, ^apply(%zero, %zero : i64,i64)
  ^repeat_shape:
    %line = llvm.call @current_line(%start) : (i64) -> i64
    %eol = llvm.call @line_end_offset(%line) : (i64) -> i64
    %single_line = arith.cmpi ule, %stop, %eol : i64
    %multiline_kind = llvm.mlir.constant(5 : i64) : i64
    %scalar_kind = llvm.mlir.constant(8 : i64) : i64
    cf.cond_br %single_line, ^scan(%start, %zero : i64,i64), ^apply(%multiline_kind, %bytes : i64,i64)
  ^scan(%pos: i64, %chars: i64):
    %finished = arith.cmpi uge, %pos, %stop : i64
    cf.cond_br %finished, ^apply(%scalar_kind, %chars : i64,i64), ^ascii
  ^ascii:
    %run = llvm.call @doc_ascii_run(%pos, %stop) : (i64,i64) -> i64
    %fast = arith.cmpi ne, %run, %zero : i64
    cf.cond_br %fast, ^skip_ascii, ^scalar
  ^skip_ascii:
    %byte_after = arith.addi %pos, %run : i64
    %count_after = arith.addi %chars, %run : i64
    cf.br ^scan(%byte_after, %count_after : i64,i64)
  ^scalar:
    %next = llvm.call @word_next(%pos) : (i64) -> i64
    %nchars = arith.addi %chars, %one : i64
    cf.br ^scan(%next, %nchars : i64,i64)
  ^apply(%kind: i64, %repeat_count: i64):
    %char_op = llvm.call @apply_character_selection(%operation, %start, %stop) : (i64,i64,i64) -> i64
    %ok = arith.cmpi sge, %char_op, %zero : i64
    %changed = arith.andi %ok, %record : i1
    cf.cond_br %changed, ^dot, ^complete
  ^dot:
    llvm.call @dot_delete(%kind, %repeat_count, %name) : (i64,i64,i64) -> ()
    cf.br ^complete
  ^complete:
    %land_char = arith.andi %yank, %ok : i1
    cf.cond_br %land_char, ^yank_cursor(%start, %char_op : i64,i64), ^out(%char_op : i64)
  ^yank_cursor(%target: i64, %yank_result: i64):
    %cursorp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    llvm.store %target, %cursorp : i64, !llvm.ptr
    %invalid = llvm.call @col_cache_invalidate() : () -> i64
    llvm.call @vertical_goal_reset() : () -> ()
    cf.br ^out(%yank_result : i64)
  ^out(%result: i64):
    llvm.call @reg_clear_selection() : () -> ()
    llvm.return %result : i64
  }

  // Uppercase selectors use 27..52 and map back to slots 0..25.
  llvm.func internal @reg_resolve_slot(%name: i64, %fallback: i64, %append: i1) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %upper_base = llvm.mlir.constant(27 : i64) : i64
    %lower = arith.subi %name, %upper_base : i64
    %named = arith.select %append, %lower, %name : i64
    %unnamed = arith.cmpi slt, %name, %zero : i64
    %ordinary = arith.select %unnamed, %fallback, %named : i64
    %zero_selector = arith.constant -5 : i64
    %zero_slot = arith.constant 27 : i64
    %is_zero = arith.cmpi eq, %name, %zero_selector : i64
    %slot = arith.select %is_zero, %zero_slot, %ordinary : i64
    llvm.return %slot : i64
  }
  llvm.mlir.global internal @g_register_count(0 : i64) : i64

  // Digits on opposite sides of a register name are separate counts. Merge
  // them only when the next command sees a nondigit (or an uncounted '0').
  llvm.func internal @reg_finish_count(%countp: !llvm.ptr) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %savedp = llvm.mlir.addressof @g_register_count : !llvm.ptr
    %saved = llvm.load %savedp : !llvm.ptr -> i64
    %typed = llvm.load %countp : !llvm.ptr -> i64
    %plain = arith.cmpi eq, %saved, %zero : i64
    cf.cond_br %plain, ^out(%typed : i64), ^merge
  ^merge:
    llvm.store %zero, %savedp : i64, !llvm.ptr
    %no_tail = arith.cmpi eq, %typed, %zero : i64
    cf.cond_br %no_tail, ^store(%saved : i64), ^multiply
  ^multiply:
    %limit = llvm.mlir.constant(999999999999999999 : i128) : i128
    %lhs = arith.extui %saved : i64 to i128
    %rhs = arith.extui %typed : i64 to i128
    %product = arith.muli %lhs, %rhs : i128
    %bounded = arith.minui %product, %limit : i128
    %count = arith.trunci %bounded : i128 to i64
    cf.br ^store(%count : i64)
  ^store(%merged: i64):
    llvm.store %merged, %countp : i64, !llvm.ptr
    cf.br ^out(%merged : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  llvm.func internal @reg_set_name(%ch: i64) {
    %z = llvm.mlir.constant(0 : i64) : i64
    %invalid = llvm.mlir.constant(-4 : i64) : i64
    %a = llvm.mlir.constant(97 : i64) : i64
    %A = llvm.mlir.constant(65 : i64) : i64
    %last_letter = llvm.mlir.constant(25 : i64) : i64
    %upper_base = llvm.mlir.constant(27 : i64) : i64
    %lower = arith.subi %ch, %a : i64
    %upper = arith.subi %ch, %A : i64
    %is_lower = arith.cmpi ule, %lower, %last_letter : i64
    %is_upper = arith.cmpi ule, %upper, %last_letter : i64
    %encoded = arith.addi %upper, %upper_base : i64
    %upper_or_invalid = arith.select %is_upper, %encoded, %invalid : i64
    %ordinary = arith.select %is_lower, %lower, %upper_or_invalid : i64
    %underscore = llvm.mlir.constant(95 : i64) : i64
    %black_hole = llvm.mlir.constant(-2 : i64) : i64
    %discard = arith.cmpi eq, %ch, %underscore : i64
    %quote = llvm.mlir.constant(34 : i64) : i64
    %unnamed = llvm.mlir.constant(-3 : i64) : i64
    %explicit_unnamed = arith.cmpi eq, %ch, %quote : i64
    %selected = arith.select %discard, %black_hole, %ordinary : i64
    %non_numbered = arith.select %explicit_unnamed, %unnamed, %selected : i64
    %digit_zero = arith.constant 48 : i64
    %zero_selector = arith.constant -5 : i64
    %is_zero = arith.cmpi eq, %ch, %digit_zero : i64
    %name = arith.select %is_zero, %zero_selector, %non_numbered : i64
    %np = llvm.mlir.addressof @g_reg_name : !llvm.ptr
    llvm.store %name, %np : i64, !llvm.ptr
    %countp = llvm.mlir.addressof @g_count : !llvm.ptr
    %count = llvm.call @reg_finish_count(%countp) : (!llvm.ptr) -> i64
    %supported = arith.cmpi ne, %name, %invalid : i64
    %saved = arith.select %supported, %count, %z : i64
    %savedp = llvm.mlir.addressof @g_register_count : !llvm.ptr
    llvm.store %saved, %savedp : i64, !llvm.ptr
    llvm.store %z, %countp : i64, !llvm.ptr
    llvm.return
  }

  llvm.func internal @reg_clear_selection() {
    %none = llvm.mlir.constant(-1 : i64) : i64
    %p = llvm.mlir.addressof @g_reg_name : !llvm.ptr
    llvm.store %none, %p : i64, !llvm.ptr
    %zero = llvm.mlir.constant(0 : i64) : i64
    %savedp = llvm.mlir.addressof @g_register_count : !llvm.ptr
    llvm.store %zero, %savedp : i64, !llvm.ptr
    llvm.return
  }

  llvm.mlir.global internal constant @m_unsupported_register("Unsupported register") : !llvm.array<20 x i8>

  // A rejected explicit selector must not fall back to the unnamed register.
  // Return 1 for a usable register, 0 for "_, or a reported error.
  llvm.func internal @reg_selection_status(%name: i64) -> i64 {
    %invalid = llvm.mlir.constant(-4 : i64) : i64
    %bad = arith.cmpi eq, %name, %invalid : i64
    cf.cond_br %bad, ^unsupported, ^check_discard
  ^unsupported:
    %msg = llvm.mlir.addressof @m_unsupported_register : !llvm.ptr
    %len = llvm.mlir.constant(20 : i64) : i64
    %reported = llvm.call @set_status_global(%msg, %len) : (!llvm.ptr,i64) -> i64
    %error = llvm.mlir.constant(-22 : i64) : i64
    llvm.return %error : i64
  ^check_discard:
    %black_hole = llvm.mlir.constant(-2 : i64) : i64
    %kept = arith.cmpi ne, %name, %black_hole : i64
    %status = arith.extui %kept : i1 to i64
    llvm.return %status : i64
  }


  // Slots a..z, unnamed and zero hold a mapping, length and kind. An
  // unqualified yank writes zero directly, and unnamed aliases the last write.
  llvm.func @reg_save(%buf: i64, %len: i64, %linewise: i1, %yank: i1) -> i64 {
    %kind = arith.extui %linewise : i1 to i64
    %borrowed = arith.constant false
    %saved = llvm.call @reg_store(%buf, %len, %kind, %borrowed, %yank) : (i64,i64,i64,i1,i1) -> i64
    llvm.return %saved : i64
  }

  // kind: 0 characterwise, 1 linewise, 2 LF-terminated block rows.
  llvm.func internal @reg_store(%buf: i64, %len: i64, %type: i64, %staged: i1, %yank: i1) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %none = llvm.mlir.constant(-1 : i64) : i64
    %slots_bytes = llvm.mlir.constant(896 : i64) : i64
    %namep = llvm.mlir.addressof @g_reg_name : !llvm.ptr
    %name = llvm.load %namep : !llvm.ptr -> i64
    llvm.store %none, %namep : i64, !llvm.ptr
    %status = llvm.call @reg_selection_status(%name) : (i64) -> i64
    %keep = arith.cmpi sgt, %status, %zero : i64
    cf.cond_br %keep, ^select, ^discarded
  ^discarded:
    llvm.return %status : i64
  ^select:
    %upper_base = llvm.mlir.constant(27 : i64) : i64
    %append = arith.cmpi sge, %name, %upper_base : i64
    %anon = arith.constant 26 : i64
    %zero_slot = arith.constant 27 : i64
    %unnamed = arith.cmpi slt, %name, %zero : i64
    %default_yank = arith.andi %unnamed, %yank : i1
    %fallback = arith.select %default_yank, %zero_slot, %anon : i64
    %slot = llvm.call @reg_resolve_slot(%name, %fallback, %append) : (i64,i64,i1) -> i64
    %tablep = llvm.mlir.addressof @g_regs : !llvm.ptr
    %tablec = llvm.mlir.addressof @g_regs_cap : !llvm.ptr
    %table = llvm.call @ensure_mapping(%tablep, %tablec, %slots_bytes) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %table_bad = arith.cmpi slt, %table, %zero : i64
    cf.cond_br %table_bad, ^memory(%table : i64), ^entry
  ^entry:
    %eight = llvm.mlir.constant(8 : i64) : i64
    %sixteen = llvm.mlir.constant(16 : i64) : i64
    %twenty_four = llvm.mlir.constant(24 : i64) : i64
    %width = llvm.mlir.constant(32 : i64) : i64
    %base = llvm.load %tablep : !llvm.ptr -> i64
    %off = arith.muli %slot, %width : i64
    %addr = arith.addi %base, %off : i64
    %cap = arith.addi %addr, %eight : i64
    %data_slot = llvm.inttoptr %addr : i64 to !llvm.ptr
    %cap_slot = llvm.inttoptr %cap : i64 to !llvm.ptr
    %length = arith.addi %addr, %sixteen : i64
    %kind = arith.addi %addr, %twenty_four : i64
    cf.cond_br %append, ^append_info, ^overwrite
  ^overwrite:
    cf.cond_br %staged, ^exchange, ^reserve(%zero, %zero, %len, %zero, %type : i64,i64,i64,i64,i64)
  ^exchange:
    llvm.call @reg_exchange_capture(%data_slot, %cap_slot) : (!llvm.ptr,!llvm.ptr) -> ()
    cf.br ^publish(%len, %type : i64,i64)
  ^append_info:
    %old_len = llvm.call @ld64(%length) : (i64) -> i64
    %old_kind = llvm.call @ld64(%kind) : (i64) -> i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %has_data = arith.cmpi ne, %old_len, %zero : i64
    %has_kind = arith.cmpi ne, %old_kind, %zero : i64
    %has_old = arith.ori %has_data, %has_kind : i1
    cf.cond_br %has_old, ^join, ^overwrite
  ^join:
    // A new linewise capture makes the result linewise; otherwise keep
    // the original kind. Characterwise joins concatenate the boundary rows.
    %new_line = arith.cmpi eq, %type, %one : i64
    %new_block = arith.cmpi eq, %type, %two : i64
    %old_block = arith.cmpi eq, %old_kind, %two : i64
    %result_kind = arith.select %new_line, %one, %old_kind : i64
    %rowwise = arith.cmpi ne, %result_kind, %zero : i64
    %result_block = arith.cmpi eq, %result_kind, %two : i64
    %false = arith.constant false
    %need_seam = arith.select %old_block, %false, %rowwise : i1
    %keep_new_delimiter = arith.andi %new_block, %result_block : i1
    %trim_new = arith.xori %new_block, %keep_new_delimiter : i1
    %need_end = arith.xori %result_block, %keep_new_delimiter : i1
    %seam = arith.extui %need_seam : i1 to i64
    %trim = arith.extui %trim_new : i1 to i64
    %input_len = arith.subi %len, %trim : i64
    %end = arith.extui %need_end : i1 to i64
    cf.br ^reserve(%old_len, %seam, %input_len, %end, %result_kind : i64,i64,i64,i64,i64)
  ^reserve(%old_bytes: i64, %gap: i64, %copy_len: i64, %trailing: i64, %out_kind: i64):
    %in_start = arith.addi %old_bytes, %gap : i64
    %in_end = arith.addi %in_start, %copy_len : i64
    %total = arith.addi %in_end, %trailing : i64
    %negative = arith.cmpi slt, %total, %zero : i64
    %wrapped = arith.cmpi ult, %total, %old_bytes : i64
    %too_big = arith.ori %negative, %wrapped : i1
    cf.cond_br %too_big, ^overflow, ^allocate
  ^overflow:
    %overflow_error = llvm.mlir.constant(-75 : i64) : i64
    cf.br ^memory(%overflow_error : i64)
  ^allocate:
    %allocated = llvm.call @ensure_mapping(%data_slot, %cap_slot, %total) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %bad = arith.cmpi slt, %allocated, %zero : i64
    cf.cond_br %bad, ^memory(%allocated : i64), ^seam_check
  ^seam_check:
    %dst = llvm.load %data_slot : !llvm.ptr -> i64
    %lf = llvm.mlir.constant(10 : i64) : i64
    %has_gap = arith.cmpi ne, %gap, %zero : i64
    cf.cond_br %has_gap, ^seam_byte, ^copy
  ^seam_byte:
    %insert_lf = llvm.call @store_byte(%dst, %old_bytes, %lf) : (i64,i64,i64) -> i64
    cf.br ^copy
  ^copy:
    %dest = arith.addi %dst, %in_start : i64
    %copied = llvm.call @memcpy(%dest, %buf, %copy_len) : (i64,i64,i64) -> i64
    %has_trailing = arith.cmpi ne, %trailing, %zero : i64
    cf.cond_br %has_trailing, ^tail_byte, ^publish(%total, %out_kind : i64,i64)
  ^tail_byte:
    %finish_row = llvm.call @store_byte(%dst, %in_end, %lf) : (i64,i64,i64) -> i64
    cf.br ^publish(%total, %out_kind : i64,i64)
  ^publish(%published_len: i64, %published_kind: i64):
    %s1 = llvm.call @st64(%length, %published_len) : (i64,i64) -> i64
    %s2 = llvm.call @st64(%kind, %published_kind) : (i64,i64) -> i64
    %last = llvm.mlir.addressof @g_reg_last : !llvm.ptr
    llvm.store %slot, %last : i64, !llvm.ptr
    llvm.return %zero : i64
  ^memory(%reason: i64):
    %error = llvm.call @edit_memory_error(%reason) : (i64) -> i64
    llvm.return %error : i64
  }

  llvm.func internal @reg_prepare() -> !llvm.struct<(i64,i64,i64)> {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %none = llvm.mlir.constant(-1 : i64) : i64
    %np = llvm.mlir.addressof @g_reg_name : !llvm.ptr
    %name = llvm.load %np : !llvm.ptr -> i64
    llvm.store %none, %np : i64, !llvm.ptr
    %status = llvm.call @reg_selection_status(%name) : (i64) -> i64
    %keep = arith.cmpi sgt, %status, %zero : i64
    cf.cond_br %keep, ^table, ^finish(%status, %zero, %zero : i64,i64,i64)
  ^table:
    %tablep = llvm.mlir.addressof @g_regs : !llvm.ptr
    %base = llvm.load %tablep : !llvm.ptr -> i64
    %empty = arith.cmpi eq, %base, %zero : i64
    cf.cond_br %empty, ^finish(%zero, %zero, %zero : i64,i64,i64), ^lookup
  ^lookup:
    %lastp = llvm.mlir.addressof @g_reg_last : !llvm.ptr
    %last = llvm.load %lastp : !llvm.ptr -> i64
    %upper_base = llvm.mlir.constant(27 : i64) : i64
    %append = arith.cmpi sge, %name, %upper_base : i64
    %slot = llvm.call @reg_resolve_slot(%name, %last, %append) : (i64,i64,i1) -> i64
    %sixteen = llvm.mlir.constant(16 : i64) : i64
    %twenty_four = llvm.mlir.constant(24 : i64) : i64
    %width = llvm.mlir.constant(32 : i64) : i64
    %off = arith.muli %slot, %width : i64
    %entry = arith.addi %base, %off : i64
    %length = arith.addi %entry, %sixteen : i64
    %kind = arith.addi %entry, %twenty_four : i64
    %data = llvm.call @ld64(%entry) : (i64) -> i64
    %len = llvm.call @ld64(%length) : (i64) -> i64
    %flag = llvm.call @ld64(%kind) : (i64) -> i64
    cf.br ^finish(%data, %len, %flag : i64,i64,i64)
  ^finish(%src: i64, %size: i64, %kind_out: i64):
    %undef = llvm.mlir.undef : !llvm.struct<(i64,i64,i64)>
    %with_src = llvm.insertvalue %src, %undef[0] : !llvm.struct<(i64,i64,i64)>
    %with_len = llvm.insertvalue %size, %with_src[1] : !llvm.struct<(i64,i64,i64)>
    %result = llvm.insertvalue %kind_out, %with_len[2] : !llvm.struct<(i64,i64,i64)>
    llvm.return %result : !llvm.struct<(i64,i64,i64)>
  }

  llvm.func internal @reg_exchange_capture(%data: !llvm.ptr, %cap: !llvm.ptr) {
    %scratch = llvm.mlir.addressof @g_yank_tmp : !llvm.ptr
    %scratch_cap = llvm.mlir.addressof @g_yank_tmp_cap : !llvm.ptr
    %p = llvm.call @history_swap_word(%data, %scratch) : (!llvm.ptr,!llvm.ptr) -> i64
    %c = llvm.call @history_swap_word(%cap, %scratch_cap) : (!llvm.ptr,!llvm.ptr) -> i64
    llvm.return
  }

  // After an edit succeeds, exchange the staged capture with the unnamed
  // backing. No copy or allocation is needed, and named registers survive.
  llvm.func internal @reg_publish_capture(%len: i64, %kind: i64) {
    %tp = llvm.mlir.addressof @g_regs : !llvm.ptr
    %table = llvm.load %tp : !llvm.ptr -> i64
    %entry_size = llvm.mlir.constant(32 : i64) : i64
    %anon = llvm.mlir.constant(26 : i64) : i64
    %i1 = llvm.mlir.constant(1 : i64) : i64
    %i2 = llvm.mlir.constant(2 : i64) : i64
    %i3 = llvm.mlir.constant(3 : i64) : i64
    %anon_bytes = arith.muli %anon, %entry_size : i64
    %entry = arith.addi %table, %anon_bytes : i64
    %data = llvm.inttoptr %entry : i64 to !llvm.ptr
    %cap = llvm.getelementptr %data[%i1] : (!llvm.ptr,i64) -> !llvm.ptr, i64
    %length = llvm.getelementptr %data[%i2] : (!llvm.ptr,i64) -> !llvm.ptr, i64
    %type = llvm.getelementptr %data[%i3] : (!llvm.ptr,i64) -> !llvm.ptr, i64
    llvm.call @reg_exchange_capture(%data, %cap) : (!llvm.ptr,!llvm.ptr) -> ()
    llvm.store %len, %length : i64, !llvm.ptr
    llvm.store %kind, %type : i64, !llvm.ptr
    %last = llvm.mlir.addressof @g_reg_last : !llvm.ptr
    llvm.store %anon, %last : i64, !llvm.ptr
    llvm.return
  }

  // Extend an initialized prefix by repeatedly copying its bytes into an
  // adjacent non-overlapping span. This takes logarithmically many copies.
  llvm.func internal @copy_repeat(%dst: i64, %period: i64, %total: i64) {
    cf.br ^loop(%period : i64)
  ^loop(%used: i64):
    %done = arith.cmpi uge, %used, %total : i64
    cf.cond_br %done, ^out, ^extend
  ^extend:
    %available = arith.subi %total, %used : i64
    %take = arith.minui %available, %used : i64
    %tail = arith.addi %dst, %used : i64
    %copy = llvm.call @memcpy(%tail, %dst, %take) : (i64,i64,i64) -> i64
    %next = arith.addi %used, %take : i64
    cf.br ^loop(%next : i64)
  ^out:
    llvm.return
  }

  llvm.func internal @put_payload(%src: i64, %len: i64, %reps: i64, %start: i64, %prefix: i64, %between: i64, %suffix: i64, %at_eof: i1, %row_result: i1) -> !llvm.struct<(i64,i64)> {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %newline = llvm.mlir.constant(10 : i64) : i64
    %single = arith.cmpi eq, %reps, %one : i64
    // The final LF is not an editable row. Materialize the final empty
    // record of a put at EOF, unless it is the sole empty row.
    %linewise = arith.cmpi ne, %between, %zero : i64
    %has_bytes = arith.cmpi ne, %len, %zero : i64
    %has_record = arith.ori %row_result, %has_bytes : i1
    %unterminated = arith.cmpi eq, %suffix, %zero : i64
    %uncovered = arith.andi %at_eof, %unterminated : i1
    %check_tail = arith.andi %uncovered, %has_record : i1
    cf.cond_br %check_tail, ^tail, ^edges(%suffix : i64)
  ^tail:
    cf.cond_br %has_bytes, ^last_byte, ^empty_record
  ^empty_record:
    %leading_bytes = arith.ori %start, %prefix : i64
    %first_record = arith.cmpi eq, %leading_bytes, %zero : i64
    %sole_record = arith.andi %first_record, %single : i1
    %right_edge = arith.select %sole_record, %zero, %one : i64
    cf.br ^edges(%right_edge : i64)
  ^last_byte:
    %last = arith.subi %len, %one : i64
    %byte = llvm.call @load_byte(%src, %last) : (i64,i64) -> i64
    %last_empty = arith.cmpi eq, %byte, %newline : i64
    %terminator = arith.extui %last_empty : i1 to i64
    cf.br ^edges(%terminator : i64)
  ^edges(%trailer: i64):
    %edges = arith.ori %prefix, %trailer : i64
    %bare = arith.cmpi eq, %edges, %zero : i64
    %borrow = arith.andi %single, %bare : i1
    cf.cond_br %borrow, ^out(%src, %len : i64,i64), ^size
  ^size:
    %max = llvm.mlir.constant(9223372036854775805 : i64) : i64
    %max_payload = arith.divui %max, %reps : i64
    %period = arith.addi %len, %between : i64
    %too_big = arith.cmpi ugt, %period, %max_payload : i64
    cf.cond_br %too_big, ^overflow, ^reserve
  ^overflow:
    %error = llvm.mlir.constant(-75 : i64) : i64
    cf.br ^out(%error, %zero : i64,i64)
  ^reserve:
    %all = arith.muli %period, %reps : i64
    %body = arith.subi %all, %between : i64
    %end = arith.addi %prefix, %body : i64
    %size_out = arith.addi %end, %trailer : i64
    %op = llvm.mlir.addressof @g_pt_io : !llvm.ptr
    %oc = llvm.mlir.addressof @g_pt_io_cap : !llvm.ptr
    %allocated = llvm.call @ensure_mapping(%op, %oc, %size_out) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %bad = arith.cmpi slt, %allocated, %zero : i64
    cf.cond_br %bad, ^out(%allocated, %zero : i64,i64), ^write
  ^write:
    %buf = llvm.load %op : !llvm.ptr -> i64
    %leading = arith.cmpi ne, %prefix, %zero : i64
    cf.cond_br %leading, ^prepend, ^initial
  ^prepend:
    %p = llvm.call @store_byte(%buf, %zero, %newline) : (i64,i64,i64) -> i64
    cf.br ^initial
  ^initial:
    %dest = arith.addi %buf, %prefix : i64
    %copy = llvm.call @memcpy(%dest, %src, %len) : (i64,i64,i64) -> i64
    %grow = arith.cmpi ugt, %body, %len : i64
    cf.cond_br %grow, ^repeat_check, ^finish
  ^repeat_check:
    cf.cond_br %linewise, ^separator, ^repeat
  ^separator:
    %sep = llvm.call @store_byte(%dest, %len, %newline) : (i64,i64,i64) -> i64
    cf.br ^repeat
  ^repeat:
    llvm.call @copy_repeat(%dest, %period, %body) : (i64,i64,i64) -> ()
    cf.br ^finish
  ^finish:
    %trailing = arith.cmpi ne, %trailer, %zero : i64
    cf.cond_br %trailing, ^append, ^out(%buf, %size_out : i64,i64)
  ^append:
    %tail_addr = arith.addi %buf, %end : i64
    %filled = llvm.call @memset(%tail_addr, %newline, %trailer) : (i64,i64,i64) -> i64
    cf.br ^out(%buf, %size_out : i64,i64)
  ^out(%data: i64, %bytes: i64):
    %none = llvm.mlir.undef : !llvm.struct<(i64,i64)>
    %ptr = llvm.insertvalue %data, %none[0] : !llvm.struct<(i64,i64)>
    %result = llvm.insertvalue %bytes, %ptr[1] : !llvm.struct<(i64,i64)>
    llvm.return %result : !llvm.struct<(i64,i64)>
  }

  // A single-line characterwise put lands on its last scalar, while a
  // multiline put lands at its start. Inspect the live span when locating
  // the scalar: bytes across a splice can form a valid UTF-8 sequence.
  llvm.func internal @put_char_cursor(%pos: i64, %end: i64) {
    %one = llvm.mlir.constant(1 : i64) : i64
    %row = llvm.call @current_line(%pos) : (i64) -> i64
    %eol = llvm.call @line_end_offset(%row) : (i64) -> i64
    %multiline = arith.cmpi ugt, %end, %eol : i64
    %empty = arith.cmpi eq, %pos, %end : i64
    %at_start = arith.ori %multiline, %empty : i1
    %last = arith.subi %end, %one : i64
    %at = arith.select %at_start, %pos, %last : i64
    %doc = llvm.call @pt_borrow_text() : () -> i64
    %dlp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %len = llvm.load %dlp : !llvm.ptr -> i64
    %scalar = llvm.call @utf8_scalar_start(%doc, %len, %at) : (i64,i64,i64) -> i64
    %cp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    llvm.store %scalar, %cp : i64, !llvm.ptr
    %at_end = arith.cmpi eq, %scalar, %eol : i64
    cf.cond_br %at_end, ^last_char, ^done
  ^last_char:
    %moved = llvm.call @move_left_normal() : () -> i64
    cf.br ^done
  ^done:
    llvm.return
  }

  llvm.func internal @put_line_cursor(%pos: i64) {
    %cp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    llvm.store %pos, %cp : i64, !llvm.ptr
    %nonblank = llvm.call @first_nonblank_core() : () -> i64
    llvm.return
  }

  llvm.func internal @visual_put(%block_selection: i1, %line_selection: i1, %capture: i1) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %lf = llvm.mlir.constant(10 : i64) : i64
    %countp = llvm.mlir.addressof @g_count : !llvm.ptr
    %requested = llvm.call @reg_finish_count(%countp) : (!llvm.ptr) -> i64
    llvm.store %z, %countp : i64, !llvm.ptr
    %oilp = llvm.mlir.addressof @g_oil_active : !llvm.ptr
    %oil = llvm.load %oilp : !llvm.ptr -> i64
    %is_oil = arith.cmpi ne, %oil, %z : i64
    cf.cond_br %is_oil, ^oil_put, ^read_register
  ^oil_put:
    llvm.call @reg_clear_selection() : () -> ()
    %msg = llvm.mlir.addressof @m_oil_put_entries : !llvm.ptr
    %msglen = llvm.mlir.constant(26 : i64) : i64
    %status = llvm.call @set_status_global(%msg, %msglen) : (!llvm.ptr,i64) -> i64
    cf.br ^out(%z : i64)
  ^read_register:
    %reg = llvm.call @reg_prepare() : () -> !llvm.struct<(i64,i64,i64)>
    %src = llvm.extractvalue %reg[0] : !llvm.struct<(i64,i64,i64)>
    %unsupported = arith.cmpi slt, %src, %z : i64
    cf.cond_br %unsupported, ^out(%src : i64), ^register_kind
  ^register_kind:
    %size = llvm.extractvalue %reg[1] : !llvm.struct<(i64,i64,i64)>
    %kind = llvm.extractvalue %reg[2] : !llvm.struct<(i64,i64,i64)>
    %line_register = arith.cmpi eq, %kind, %one : i64
    %block_register = arith.cmpi eq, %kind, %two : i64
    %some_bytes = arith.cmpi ne, %size, %z : i64
    %present = arith.ori %line_register, %some_bytes : i1
    cf.cond_br %present, ^count, ^out(%z : i64)
  ^count:
    %reps = llvm.call @clamp_count(%requested) : (i64) -> i64
    cf.cond_br %block_selection, ^block, ^linear
  ^block:
    %replacement = llvm.call @block_visual_put(%src, %size, %reps, %kind, %capture) : (i64,i64,i64,i64,i1) -> i64
    cf.br ^finish(%replacement : i64)
  ^linear:
    %range = llvm.call @visual_endpoints() : () -> !llvm.struct<(i64,i64)>
    %a = llvm.extractvalue %range[0] : !llvm.struct<(i64,i64)>
    %b = llvm.extractvalue %range[1] : !llvm.struct<(i64,i64)>
    %lp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %doclen = llvm.load %lp : !llvm.ptr -> i64
    // A rectangular register is flattened to one string for a linear target.
    %trim = arith.extui %block_register : i1 to i64
    %len = arith.subi %size, %trim : i64
    %record_separator = arith.extui %line_register : i1 to i64
    cf.cond_br %line_selection, ^whole_lines, ^characters
  ^whole_lines:
    %first_row = llvm.call @current_line(%a) : (i64) -> i64
    %real = llvm.call @real_line_count() : () -> i64
    %sentinel = arith.cmpi uge, %first_row, %real : i64
    cf.cond_br %sentinel, ^finish(%z : i64), ^line_span
  ^line_span:
    %bol = llvm.call @line_start(%first_row) : (i64) -> i64
    %last = llvm.call @current_line(%b) : (i64) -> i64
    %closed_end = llvm.call @fold_closed_end(%last) : (i64) -> i64
    %after = arith.addi %closed_end, %one : i64
    %end = llvm.call @line_start(%after) : (i64) -> i64
    %prev = arith.subi %end, %one : i64
    %byte = llvm.call @doc_byte_at(%prev) : (i64) -> i64
    %ends_lf = arith.cmpi eq, %byte, %lf : i64
    %nonempty = arith.cmpi ugt, %end, %bol : i64
    %terminator = arith.andi %ends_lf, %nonempty : i1
    %trail = arith.extui %terminator : i1 to i64
    %payload_end = arith.subi %end, %trail : i64
    cf.br ^stage(%bol, %end, %payload_end, %z, %trail : i64,i64,i64,i64,i64)
  ^characters:
    %following = llvm.call @visual_char_end(%b) : (i64) -> i64
    %stop = arith.minui %following, %doclen : i64
    cf.cond_br %line_register, ^character_edges, ^stage(%a, %stop, %stop, %z, %z : i64,i64,i64,i64,i64)
  ^character_edges:
    %row = llvm.call @current_line(%a) : (i64) -> i64
    %row_start = llvm.call @line_start(%row) : (i64) -> i64
    %mid_line = arith.cmpi ne, %a, %row_start : i64
    %lead = arith.extui %mid_line : i1 to i64
    %right_byte = llvm.call @doc_byte_at(%stop) : (i64) -> i64
    %right_content = arith.cmpi ne, %right_byte, %lf : i64
    %have_suffix = arith.cmpi ult, %stop, %doclen : i64
    %split_suffix = arith.andi %right_content, %have_suffix : i1
    %before_stop = arith.subi %stop, %one : i64
    %last_byte = llvm.call @doc_byte_at(%before_stop) : (i64) -> i64
    %included_lf = arith.cmpi eq, %last_byte, %lf : i64
    %cut_content = arith.cmpi ugt, %stop, %a : i64
    %removed_lf = arith.andi %included_lf, %cut_content : i1
    %want_suffix = arith.ori %split_suffix, %removed_lf : i1
    %trail_chars = arith.extui %want_suffix : i1 to i64
    cf.br ^stage(%a, %stop, %stop, %lead, %trail_chars : i64,i64,i64,i64,i64)
  ^stage(%start: i64, %end_cut: i64, %end_capture: i64, %prefix: i64, %suffix: i64):
    %at_eof = arith.cmpi eq, %end_cut, %doclen : i64
    %line_anchor = arith.ori %line_selection, %line_register : i1
    %payload = llvm.call @put_payload(%src, %len, %reps, %start, %prefix, %record_separator, %suffix, %at_eof, %line_anchor) : (i64,i64,i64,i64,i64,i64,i64,i1,i1) -> !llvm.struct<(i64,i64)>
    %data = llvm.extractvalue %payload[0] : !llvm.struct<(i64,i64)>
    %bytes = llvm.extractvalue %payload[1] : !llvm.struct<(i64,i64)>
    %bad = arith.cmpi slt, %data, %z : i64
    cf.cond_br %bad, ^memory(%data : i64), ^check_edit
  ^check_edit:
    %cut = arith.subi %end_cut, %start : i64
    %edited_bytes = arith.ori %cut, %bytes : i64
    %empty_edit = arith.cmpi eq, %edited_bytes, %z : i64
    cf.cond_br %empty_edit, ^finish(%z : i64), ^prepare_capture
  ^prepare_capture:
    %captured = arith.subi %end_capture, %start : i64
    %has_capture = arith.cmpi ne, %captured, %z : i64
    %copy_old = arith.andi %capture, %has_capture : i1
    %has_selection = arith.ori %has_capture, %line_selection : i1
    %save_displaced = arith.andi %capture, %has_selection : i1
    cf.cond_br %copy_old, ^reserve_capture, ^apply
  ^reserve_capture:
    %yp = llvm.mlir.addressof @g_yank_tmp : !llvm.ptr
    %yc = llvm.mlir.addressof @g_yank_tmp_cap : !llvm.ptr
    %r = llvm.call @ensure_mapping(%yp, %yc, %captured) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %fail = arith.cmpi slt, %r, %z : i64
    cf.cond_br %fail, ^memory(%r : i64), ^copy_capture
  ^copy_capture:
    %buf = llvm.load %yp : !llvm.ptr -> i64
    %copied = llvm.call @pt_copy_range(%start, %buf, %captured) : (i64,i64,i64) -> i64
    cf.br ^apply
  ^apply:
    %no = arith.constant false
    %snapshot = arith.constant true
    cf.cond_br %line_anchor, ^splice(%no : i1), ^check_inline
  ^check_inline:
    // Replacing characters within a row is an inline edit. Folds must
    // track the fragments of that row just as they do for a Normal put.
    %edit_row = llvm.call @current_line(%start) : (i64) -> i64
    %eol = llvm.call @line_end_offset(%edit_row) : (i64) -> i64
    %inline = arith.cmpi ule, %end_cut, %eol : i64
    cf.br ^splice(%inline : i1)
  ^splice(%inline_edit: i1):
    %edited = llvm.call @pt_splice(%start, %cut, %data, %bytes, %no, %snapshot, %no, %inline_edit) : (i64,i64,i64,i64,i1,i1,i1,i1) -> i64
    %failed = arith.cmpi slt, %edited, %z : i64
    cf.cond_br %failed, ^memory(%edited : i64), ^publish
  ^publish:
    %dp = llvm.mlir.addressof @g_dirty : !llvm.ptr
    llvm.store %one, %dp : i64, !llvm.ptr
    %position = arith.addi %start, %prefix : i64
    cf.cond_br %line_anchor, ^line_cursor, ^char_cursor
  ^line_cursor:
    llvm.call @put_line_cursor(%position) : (i64) -> ()
    cf.br ^landed
  ^char_cursor:
    %put_end = arith.addi %position, %bytes : i64
    llvm.call @put_char_cursor(%position, %put_end) : (i64,i64) -> ()
    cf.br ^landed
  ^landed:
    %invalid = llvm.call @col_cache_invalidate() : () -> i64
    cf.cond_br %save_displaced, ^publish_capture, ^finish(%z : i64)
  ^publish_capture:
    %capture_kind = arith.extui %line_selection : i1 to i64
    llvm.call @reg_publish_capture(%captured, %capture_kind) : (i64,i64) -> ()
    cf.br ^finish(%z : i64)
  ^finish(%result: i64):
    %ok = arith.cmpi sge, %result, %z : i64
    cf.cond_br %ok, ^leave, ^out(%result : i64)
  ^leave:
    %left = llvm.call @leave_visual() : () -> i64
    %msgp = llvm.mlir.addressof @m_pasted : !llvm.ptr
    %six = llvm.mlir.constant(6 : i64) : i64
    %reported = llvm.call @set_status_global(%msgp, %six) : (!llvm.ptr,i64) -> i64
    cf.br ^out(%z : i64)
  ^memory(%reason: i64):
    %error = llvm.call @edit_memory_error(%reason) : (i64) -> i64
    cf.br ^out(%error : i64)
  ^out(%res: i64):
    llvm.return %res : i64
  }

  llvm.func @visual_key(%k: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %c27 = llvm.mlir.constant(27 : i64) : i64
    %c3 = llvm.mlir.constant(3 : i64) : i64
    %c100 = llvm.mlir.constant(100 : i64) : i64
    %c120 = llvm.mlir.constant(120 : i64) : i64
    %c121 = llvm.mlir.constant(121 : i64) : i64
    %c73 = llvm.mlir.constant(73 : i64) : i64
    %c65 = llvm.mlir.constant(65 : i64) : i64
    %c118 = llvm.mlir.constant(118 : i64) : i64
    %c105 = llvm.mlir.constant(105 : i64) : i64
    %c97 = llvm.mlir.constant(97 : i64) : i64
    %c111 = llvm.mlir.constant(111 : i64) : i64
    %c79 = llvm.mlir.constant(79 : i64) : i64
    %vblock_key = llvm.mlir.constant(22 : i64) : i64
    %line_mode_key = llvm.mlir.constant(86 : i64) : i64
    %join_key = llvm.mlir.constant(74 : i64) : i64
    %g_prefix = llvm.mlir.constant(103 : i64) : i64
    %true_mode = arith.constant true
    %lwslot = llvm.mlir.addressof @g_visual_linewise : !llvm.ptr
    %vbp = llvm.mlir.addressof @g_visual_block : !llvm.ptr
    %vbv = llvm.load %vbp : !llvm.ptr -> i64
    %vb = arith.cmpi ne, %vbv, %z : i64
    %vlv = llvm.load %lwslot : !llvm.ptr -> i64
    %vl = arith.cmpi ne, %vlv, %z : i64
    %esc1 = arith.cmpi eq, %k, %c27 : i64
    %esc2 = arith.cmpi eq, %k, %c3 : i64
    %esc = arith.ori %esc1, %esc2 : i1
    cf.cond_br %esc, ^cancel, ^prefix_check
  ^prefix_check:
    %prefixp = llvm.mlir.addressof @g_prefix : !llvm.ptr
    %prefix = llvm.load %prefixp : !llvm.ptr -> i64
    %quote = llvm.mlir.constant(34 : i64) : i64
    %register_pending = arith.cmpi eq, %prefix, %quote : i64
    cf.cond_br %register_pending, ^register_name, ^other_prefix
  ^other_prefix:
    %g_pending = arith.cmpi eq, %prefix, %g_prefix : i64
    cf.cond_br %g_pending, ^g_dispatch, ^pending_check
  ^g_dispatch:
    %gjoin = arith.cmpi eq, %k, %join_key : i64
    cf.cond_br %gjoin, ^join(%z : i64), ^casekeys
  ^pending_check:
    %pending = arith.cmpi ne, %prefix, %z : i64
    cf.cond_br %pending, ^motion, ^dispatch
  ^register_name:
    llvm.store %z, %prefixp : i64, !llvm.ptr
    llvm.call @reg_set_name(%k) : (i64) -> ()
    cf.br ^done
  ^dispatch:
    %join_plain = arith.cmpi eq, %k, %join_key : i64
    cf.cond_br %join_plain, ^join(%one : i64), ^put_check
  ^put_check:
    %p_key = llvm.mlir.constant(112 : i64) : i64
    %P_key = llvm.mlir.constant(80 : i64) : i64
    %capture = arith.cmpi eq, %k, %p_key : i64
    %keep_register = arith.cmpi eq, %k, %P_key : i64
    %put = arith.ori %capture, %keep_register : i1
    cf.cond_br %put, ^put_selection, ^mode_check
  ^put_selection:
    %put_status = llvm.call @visual_put(%vb, %vl, %capture) : (i1,i1,i1) -> i64
    llvm.return %put_status : i64
  ^join(%spacing: i64):
    %joined = llvm.call @visual_join(%spacing) : (i64) -> i64
    llvm.return %joined : i64
  ^mode_check:
    %char_key = arith.cmpi eq, %k, %c118 : i64
    %line_key = arith.cmpi eq, %k, %line_mode_key : i64
    %block_key = arith.cmpi eq, %k, %vblock_key : i64
    %linear_change = arith.ori %char_key, %line_key : i1
    %mode_change = arith.ori %linear_change, %block_key : i1
    cf.cond_br %mode_change, ^mode_toggle, ^vbcheck
  ^mode_toggle:
    %block_or_line = arith.ori %vb, %vl : i1
    %char_mode = arith.xori %block_or_line, %true_mode : i1
    %same_char = arith.andi %char_mode, %char_key : i1
    %same_block = arith.andi %vb, %block_key : i1
    %same_line = arith.andi %vl, %line_key : i1
    %same_linear = arith.ori %same_char, %same_line : i1
    %same_mode = arith.ori %same_linear, %same_block : i1
    cf.cond_br %same_mode, ^cancel, ^set_mode
  ^set_mode:
    llvm.call @visual_clear_empty() : () -> ()
    %lineflag = arith.extui %line_key : i1 to i64
    %blockflag = arith.extui %block_key : i1 to i64
    llvm.store %lineflag, %lwslot : i64, !llvm.ptr
    llvm.store %blockflag, %vbp : i64, !llvm.ptr
    cf.cond_br %block_key, ^block_anchor, ^done
  ^block_anchor:
    llvm.call @block_init_corners() : () -> ()
    cf.br ^done
  ^vbcheck:
    %vobj = arith.cmpi eq, %k, %c105 : i64
    %vobj2 = arith.cmpi eq, %k, %c97 : i64
    %vany = arith.ori %vobj, %vobj2 : i1
    cf.cond_br %vany, ^vobject, ^ordinary_visual
  ^ordinary_visual:
    cf.cond_br %vb, ^blockkeys, ^dkey
  ^blockkeys:
    %isd = arith.cmpi eq, %k, %c100 : i64
    %isx = arith.cmpi eq, %k, %c120 : i64
    %isy = arith.cmpi eq, %k, %c121 : i64
    %isi = arith.cmpi eq, %k, %c73 : i64
    %isa = arith.cmpi eq, %k, %c65 : i64
    %delx = arith.ori %isd, %isx : i1
    cf.cond_br %delx, ^blockdelete, ^blockyankcheck
  ^blockyankcheck:
    cf.cond_br %isy, ^blockyank, ^blockinsertcheck
  ^blockinsertcheck:
    cf.cond_br %isi, ^blockinsertbefore, ^blockinsertaftercheck
  ^blockinsertaftercheck:
    cf.cond_br %isa, ^blockinsertafter, ^block_other
  ^block_other:
    %block_o = arith.cmpi eq, %k, %c111 : i64
    %block_O = arith.cmpi eq, %k, %c79 : i64
    %block_swap = arith.ori %block_o, %block_O : i1
    cf.cond_br %block_swap, ^swap_block, ^casekeys
  ^swap_block:
    llvm.call @block_swap_corners(%block_O) : (i1) -> ()
    cf.br ^done
  ^blockinsertbefore:
    %bi = llvm.call @block_insert_begin(%z) : (i64) -> i64
    cf.br ^done
  ^blockinsertafter:
    %ba = llvm.call @block_insert_begin(%one) : (i64) -> i64
    cf.br ^done
  ^blockdelete:
    %remove = arith.constant true
    %bd = llvm.call @block_capture(%remove) : (i1) -> i64
    llvm.return %bd : i64
  ^blockyank:
    %keep = arith.constant false
    %by = llvm.call @block_capture(%keep) : (i1) -> i64
    llvm.return %by : i64
  ^dkey:
    %dkey = arith.cmpi eq, %k, %c100 : i64
    cf.cond_br %dkey, ^delete, ^xkey
  ^xkey:
    %xkey = arith.cmpi eq, %k, %c120 : i64
    cf.cond_br %xkey, ^delete, ^ykey
  ^ykey:
    %ykey = arith.cmpi eq, %k, %c121 : i64
    cf.cond_br %ykey, ^yank, ^ckey
  ^ckey:
    %c99v = llvm.mlir.constant(99 : i64) : i64
    %isck = arith.cmpi eq, %k, %c99v : i64
    cf.cond_br %isck, ^vchange, ^casekeys
  ^vchange:
    %dc = llvm.call @visual_apply(%c3) : (i64) -> i64
    llvm.return %dc : i64
  ^casekeys:
    %c126v = llvm.mlir.constant(126 : i64) : i64
    %c117v = llvm.mlir.constant(117 : i64) : i64
    %c85v = llvm.mlir.constant(85 : i64) : i64
    %c62v = llvm.mlir.constant(62 : i64) : i64
    %c60v = llvm.mlir.constant(60 : i64) : i64
    %c61v = llvm.mlir.constant(61 : i64) : i64
    %istil = arith.cmpi eq, %k, %c126v : i64
    %islow = arith.cmpi eq, %k, %c117v : i64
    %isup = arith.cmpi eq, %k, %c85v : i64
    %ca1 = arith.ori %istil, %islow : i1
    %ca2 = arith.ori %ca1, %isup : i1
    cf.cond_br %ca2, ^vcase(%islow, %isup : i1, i1), ^check_g_case
  ^check_g_case:
    %no_indent = arith.ori %g_pending, %vb : i1
    cf.cond_br %no_indent, ^motion, ^indkeys(%c62v, %c60v, %c61v : i64, i64, i64)
  ^vcase(%vlow: i1, %vup: i1):
    %c2v = llvm.mlir.constant(2 : i64) : i64
    %cm1 = arith.select %vlow, %one, %z : i64
    %cm2 = arith.select %vup, %c2v, %cm1 : i64
    cf.cond_br %vb, ^vblockcase, ^vlinearcase
  ^vblockcase:
    %block_case_result = llvm.call @block_case(%cm2) : (i64) -> i64
    llvm.call @reg_clear_selection() : () -> ()
    %case_leave = llvm.call @leave_visual() : () -> i64
    llvm.return %block_case_result : i64
  ^vlinearcase:
    %case_result = llvm.call @visual_case(%cm2) : (i64) -> i64
    llvm.return %case_result : i64
  ^indkeys(%kgtv: i64, %kltv: i64, %keqv: i64):
    %igtv = arith.cmpi eq, %k, %kgtv : i64
    %iltv = arith.cmpi eq, %k, %kltv : i64
    %ieqv = arith.cmpi eq, %k, %keqv : i64
    %ia1 = arith.ori %igtv, %iltv : i1
    %ia2 = arith.ori %ia1, %ieqv : i1
    cf.cond_br %ia2, ^vindent(%igtv, %iltv : i1, i1), ^swapcheck
  ^vindent(%vgt: i1, %vlt: i1):
    %m1v = llvm.mlir.constant(-1 : i64) : i64
    %vd1 = arith.select %vgt, %one, %z : i64
    %vdir = arith.select %vlt, %m1v, %vd1 : i64
    %anchp_i = llvm.mlir.addressof @g_visual_anchor : !llvm.ptr
    %curp_i = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %ai = llvm.load %anchp_i : !llvm.ptr -> i64
    %ci = llvm.load %curp_i : !llvm.ptr -> i64
    %alti = arith.cmpi ult, %ai, %ci : i64
    %sti = arith.select %alti, %ai, %ci : i64
    %eni = arith.select %alti, %ci, %ai : i64
    %fln = llvm.call @current_line(%sti) : (i64) -> i64
    %lln = llvm.call @current_line(%eni) : (i64) -> i64
    %irv = llvm.call @indent_line_range(%fln, %lln, %vdir) : (i64, i64, i64) -> i64
    %lvi = llvm.call @leave_visual() : () -> i64
    cf.br ^done
  ^swapcheck:
    %iso = arith.cmpi eq, %k, %c111 : i64
    %isoO = arith.cmpi eq, %k, %c79 : i64
    %swap = arith.ori %iso, %isoO : i1
    cf.cond_br %swap, ^swapends, ^motion
  ^swapends:
    %anchp2 = llvm.mlir.addressof @g_visual_anchor : !llvm.ptr
    %curp3 = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %anchor = llvm.load %anchp2 : !llvm.ptr -> i64
    %cursor = llvm.load %curp3 : !llvm.ptr -> i64
    llvm.store %cursor, %anchp2 : i64, !llvm.ptr
    llvm.store %anchor, %curp3 : i64, !llvm.ptr
    %iv2 = llvm.call @col_cache_invalidate() : () -> i64
    cf.br ^done
  ^vobject:
    %outer = arith.select %vobj2, %one, %z : i64
    %obj_ascii = arith.constant false
    %objch = llvm.call @read_command_arg(%obj_ascii) : (i1) -> i64
    %count_slot = llvm.mlir.addressof @g_count : !llvm.ptr
    %raw_count = llvm.call @reg_finish_count(%count_slot) : (!llvm.ptr) -> i64
    llvm.store %z, %count_slot : i64, !llvm.ptr
    %count = llvm.call @clamp_count(%raw_count) : (i64) -> i64
    %nonchar = arith.ori %vl, %vb : i1
    cf.cond_br %nonchar, ^resolve_object(%z, %z : i64,i64), ^visual_object_extent
  ^visual_object_extent:
    %selection = llvm.call @visual_endpoints() : () -> !llvm.struct<(i64,i64)>
    %selection_lo = llvm.extractvalue %selection[0] : !llvm.struct<(i64,i64)>
    %selection_last = llvm.extractvalue %selection[1] : !llvm.struct<(i64,i64)>
    %multiple = arith.cmpi ne, %selection_lo, %selection_last : i64
    %selection_empty_slot = llvm.mlir.addressof @g_visual_empty : !llvm.ptr
    %selection_empty = llvm.load %selection_empty_slot : !llvm.ptr -> i1
    %has_extent = arith.ori %multiple, %selection_empty : i1
    cf.cond_br %has_extent, ^visual_object_end, ^resolve_object(%z, %z : i64,i64)
  ^visual_object_end:
    %selection_hi = llvm.call @visual_char_end(%selection_last) : (i64) -> i64
    cf.br ^resolve_object(%selection_lo, %selection_hi : i64,i64)
  ^resolve_object(%prior_lo: i64, %prior_hi: i64):
    %ok = llvm.call @text_object(%objch, %outer, %count, %prior_lo, %prior_hi) : (i64,i64,i64,i64,i64) -> i64
    %found = arith.cmpi ne, %ok, %z : i64
    cf.cond_br %found, ^vobjectset, ^done
  ^vobjectset:
    %osp = llvm.mlir.addressof @g_op_start : !llvm.ptr
    %oep = llvm.mlir.addressof @g_op_end : !llvm.ptr
    %st = llvm.load %osp : !llvm.ptr -> i64
    %en = llvm.load %oep : !llvm.ptr -> i64
    %empty = arith.cmpi eq, %en, %st : i64
    %kp = llvm.mlir.addressof @g_op_kind : !llvm.ptr
    %kind = llvm.load %kp : !llvm.ptr -> i64
    %line_kind = llvm.mlir.constant(2 : i64) : i64
    %linewise = arith.cmpi eq, %kind, %line_kind : i64
    %empty_lines = arith.andi %empty, %linewise : i1
    cf.cond_br %empty_lines, ^done, ^object_positions
  ^object_positions:
    %emptyp = llvm.mlir.addressof @g_visual_empty : !llvm.ptr
    llvm.store %empty, %emptyp : i1, !llvm.ptr
    %lineflag_object = arith.extui %linewise : i1 to i64
    llvm.store %lineflag_object, %lwslot : i64, !llvm.ptr
    llvm.store %z, %vbp : i64, !llvm.ptr
    %last = llvm.call @utf8_prev_at(%en, %st) : (i64,i64) -> i64
    %anchp = llvm.mlir.addressof @g_visual_anchor : !llvm.ptr
    %curp2 = llvm.mlir.addressof @g_cursor : !llvm.ptr
    llvm.store %st, %anchp : i64, !llvm.ptr
    llvm.store %last, %curp2 : i64, !llvm.ptr
    %iv = llvm.call @col_cache_invalidate() : () -> i64
    llvm.call @vertical_goal_reset() : () -> ()
    cf.br ^done
  ^delete:
    %d = llvm.call @visual_apply(%one) : (i64) -> i64
    llvm.return %d : i64
  ^yank:
    %two = llvm.mlir.constant(2 : i64) : i64
    %y = llvm.call @visual_apply(%two) : (i64) -> i64
    llvm.return %y : i64
  ^motion:
    %m = llvm.call @normal_key(%k) : (i64) -> i64
    llvm.call @visual_empty_moved() : () -> ()
    llvm.return %m : i64
  ^cancel:
    %lv = llvm.call @leave_visual() : () -> i64
    cf.br ^done
  ^done:
    llvm.return %z : i64
  }

  llvm.func internal @paste_register(%before: i1) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %newline = llvm.mlir.constant(10 : i64) : i64
    %oilp = llvm.mlir.addressof @g_oil_active : !llvm.ptr
    %oil = llvm.load %oilp : !llvm.ptr -> i64
    %is_oil = arith.cmpi ne, %oil, %zero : i64
    cf.cond_br %is_oil, ^oil_put, ^register
  ^oil_put:
    %msg = llvm.mlir.addressof @m_oil_put_entries : !llvm.ptr
    %msglen = llvm.mlir.constant(26 : i64) : i64
    %status_oil = llvm.call @set_status_global(%msg, %msglen) : (!llvm.ptr,i64) -> i64
    cf.br ^out
  ^register:
    %two = llvm.mlir.constant(2 : i64) : i64
    %reg = llvm.call @reg_prepare() : () -> !llvm.struct<(i64,i64,i64)>
    %buf = llvm.extractvalue %reg[0] : !llvm.struct<(i64,i64,i64)>
    %unsupported = arith.cmpi slt, %buf, %zero : i64
    cf.cond_br %unsupported, ^return(%buf : i64), ^register_kind
  ^register_kind:
    %len = llvm.extractvalue %reg[1] : !llvm.struct<(i64,i64,i64)>
    %kind = llvm.extractvalue %reg[2] : !llvm.struct<(i64,i64,i64)>
    %linewise = arith.cmpi eq, %kind, %one : i64
    %blockwise = arith.cmpi eq, %kind, %two : i64
    %has_bytes = arith.cmpi ne, %len, %zero : i64
    %present = arith.ori %has_bytes, %linewise : i1
    cf.cond_br %present, ^prepare, ^out
  ^prepare:
    %cntp = llvm.mlir.addressof @g_count : !llvm.ptr
    %count = llvm.load %cntp : !llvm.ptr -> i64
    %reps = llvm.call @clamp_count(%count) : (i64) -> i64
    cf.cond_br %blockwise, ^block, ^ordinary
  ^block:
    %block_result = llvm.call @block_put(%buf, %len, %reps, %before) : (i64,i64,i64,i1) -> i64
    llvm.return %block_result : i64
  ^ordinary:
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %dlp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %doclen = llvm.load %dlp : !llvm.ptr -> i64
    cf.cond_br %linewise, ^lines, ^characters
  ^characters:
    %eof = arith.cmpi uge, %cur, %doclen : i64
    %keep_position = arith.ori %before, %eof : i1
    cf.cond_br %keep_position, ^stage(%cur, %zero, %zero, %zero : i64,i64,i64,i64), ^char_after
  ^char_after:
    %character = llvm.call @doc_byte_at(%cur) : (i64) -> i64
    %newline_cursor = arith.cmpi eq, %character, %newline : i64
    cf.cond_br %newline_cursor, ^stage(%cur, %zero, %zero, %zero : i64,i64,i64,i64), ^advance
  ^advance:
    %following = llvm.call @word_next(%cur) : (i64) -> i64
    cf.br ^stage(%following, %zero, %zero, %zero : i64,i64,i64,i64)
  ^lines:
    %cursor_row = llvm.call @current_line(%cur) : (i64) -> i64
    %real = llvm.call @real_line_count() : () -> i64
    %last = arith.subi %real, %one : i64
    %row = arith.minui %cursor_row, %last : i64
    cf.cond_br %before, ^line_edge(%row : i64), ^fold_end
  ^fold_end:
    %closed_end = llvm.call @fold_closed_end(%row) : (i64) -> i64
    %below = arith.addi %closed_end, %one : i64
    cf.br ^line_edge(%below : i64)
  ^line_edge(%target: i64):
    %offset = llvm.call @line_start(%target) : (i64) -> i64
    %display = llvm.call @line_count_now() : () -> i64
    %past = arith.cmpi uge, %target, %display : i64
    %prefix = arith.extui %past : i1 to i64
    %within = arith.cmpi ult, %target, %display : i64
    %separator = arith.extui %within : i1 to i64
    // Putting above the sole empty row needs a separator and that row's LF.
    %empty_doc = arith.cmpi eq, %doclen, %zero : i64
    %empty_below = arith.andi %within, %empty_doc : i1
    %row_lf = arith.extui %empty_below : i1 to i64
    %suffix = arith.addi %separator, %row_lf : i64
    cf.br ^stage(%offset, %prefix, %one, %suffix : i64, i64, i64, i64)
  ^stage(%dest: i64, %prefix_bytes: i64, %between: i64, %suffix_bytes: i64):
    %at_eof = arith.cmpi eq, %dest, %doclen : i64
    %payload = llvm.call @put_payload(%buf, %len, %reps, %dest, %prefix_bytes, %between, %suffix_bytes, %at_eof, %linewise) : (i64,i64,i64,i64,i64,i64,i64,i1,i1) -> !llvm.struct<(i64,i64)>
    %data = llvm.extractvalue %payload[0] : !llvm.struct<(i64,i64)>
    %total = llvm.extractvalue %payload[1] : !llvm.struct<(i64,i64)>
    %bad = arith.cmpi slt, %data, %zero : i64
    cf.cond_br %bad, ^memory(%data : i64), ^nonempty_payload
  ^nonempty_payload:
    %empty = arith.cmpi eq, %total, %zero : i64
    cf.cond_br %empty, ^out, ^apply(%dest, %data, %total, %prefix_bytes : i64,i64,i64,i64)
  ^apply(%pos: i64, %source: i64, %byte_count: i64, %lead: i64):
    %preserve_rows = arith.constant false
    %snapshot = arith.constant true
    %inline = arith.xori %linewise, %snapshot : i1
    %result = llvm.call @pt_splice(%pos, %zero, %source, %byte_count, %preserve_rows, %snapshot, %preserve_rows, %inline) : (i64,i64,i64,i64,i1,i1,i1,i1) -> i64
    %insert_failed = arith.cmpi slt, %result, %zero : i64
    cf.cond_br %insert_failed, ^memory(%result : i64), ^cursor
  ^cursor:
    %dirty = llvm.mlir.addressof @g_dirty : !llvm.ptr
    llvm.store %one, %dirty : i64, !llvm.ptr
    %invalidate = llvm.call @col_cache_invalidate() : () -> i64
    cf.cond_br %linewise, ^line_cursor, ^char_cursor
  ^line_cursor:
    %first = arith.addi %pos, %lead : i64
    llvm.call @put_line_cursor(%first) : (i64) -> ()
    cf.br ^report
  ^char_cursor:
    %end = arith.addi %pos, %byte_count : i64
    llvm.call @put_char_cursor(%pos, %end) : (i64,i64) -> ()
    cf.br ^report
  ^report:
    %message = llvm.mlir.addressof @m_pasted : !llvm.ptr
    %size = llvm.mlir.constant(6 : i64) : i64
    %status = llvm.call @set_status_global(%message, %size) : (!llvm.ptr,i64) -> i64
    cf.br ^out
  ^memory(%error: i64):
    %reported = llvm.call @edit_memory_error(%error) : (i64) -> i64
    cf.br ^return(%reported : i64)
  ^out:
    cf.br ^return(%zero : i64)
  ^return(%status_code: i64):
    llvm.return %status_code : i64
  }

  llvm.mlir.global internal constant @m_oil_put_entries("Use Oil p to paste entries") : !llvm.array<26 x i8>

  // Y: yank count lines
  llvm.func @yank_lines_counted() -> i64 {
    %two = llvm.mlir.constant(2 : i64) : i64
    %c121 = llvm.mlir.constant(121 : i64) : i64
    %opp = llvm.mlir.addressof @g_op : !llvm.ptr
    llvm.store %two, %opp : i64, !llvm.ptr
    %r = llvm.call @op_pending_key(%c121) : (i64) -> i64
    llvm.return %r : i64
  }

