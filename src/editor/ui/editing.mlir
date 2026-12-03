// ---------------------------------------------------------------------------
// Editing commands
// ---------------------------------------------------------------------------
  // The caller has already prepared history. Shrinking the document needs
  // no further allocation.
  llvm.func internal @delete_char_range(%start: i64, %len: i64) {
    %one = llvm.mlir.constant(1 : i64) : i64
    %iv = llvm.call @col_cache_invalidate() : () -> i64
    %d = llvm.call @pt_delete(%start, %len) : (i64, i64) -> i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    llvm.store %start, %curp : i64, !llvm.ptr
    %dp = llvm.mlir.addressof @g_dirty : !llvm.ptr
    llvm.store %one, %dp : i64, !llvm.ptr
    llvm.return
  }

  // Register storage can fail too, so reserve the old revision first,
  // publish the captured bytes, and only then commit undo and the deletion.
  llvm.func internal @delete_registered_range(%start: i64, %len: i64, %grouped: i1, %linewise: i1) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %empty = arith.cmpi eq, %len, %zero : i64
    cf.cond_br %empty, ^register, ^reserve_history
  ^reserve_history:
    %reserved = llvm.call @history_reserve() : () -> i64
    %bad = arith.cmpi slt, %reserved, %zero : i64
    cf.cond_br %bad, ^memory, ^register
  ^memory:
    %error = llvm.call @edit_memory_error(%reserved) : (i64) -> i64
    cf.br ^out(%error : i64)
  ^register:
    %doc = llvm.call @pt_borrow_text() : () -> i64
    %src = arith.addi %doc, %start : i64
    %yank = arith.constant false
    %stored = llvm.call @reg_save(%src, %len, %linewise, %yank) : (i64,i64,i1,i1) -> i64
    %failed = arith.cmpi slt, %stored, %zero : i64
    %unchanged = arith.ori %empty, %failed : i1
    cf.cond_br %unchanged, ^out(%stored : i64), ^delete
  ^delete:
    llvm.call @history_capture_reserved() : () -> ()
    llvm.call @delete_char_range(%start, %len) : (i64,i64) -> ()
    %group = arith.extui %grouped : i1 to i64
    %gp = llvm.mlir.addressof @g_insert_group : !llvm.ptr
    llvm.store %group, %gp : i64, !llvm.ptr
    cf.br ^out(%zero : i64)
  ^out(%status: i64):
    llvm.return %status : i64
  }

  llvm.func internal @forward_delete_end(%cur: i64, %count: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %line = llvm.call @current_line(%cur) : (i64) -> i64
    %limit = llvm.call @line_end_offset(%line) : (i64) -> i64
    cf.br ^scan(%cur, %count : i64,i64)
  ^scan(%pos: i64, %left: i64):
    %atend = arith.cmpi uge, %pos, %limit : i64
    %none = arith.cmpi eq, %left, %zero : i64
    %stop = arith.ori %atend, %none : i1
    cf.cond_br %stop, ^range, ^step
  ^step:
    %next_char = llvm.call @word_next(%pos) : (i64) -> i64
    %end = arith.minui %next_char, %limit : i64
    %rest = arith.subi %left, %one : i64
    cf.br ^scan(%end, %rest : i64, i64)
  ^range:
    llvm.return %pos : i64
  }

  llvm.func @delete_forward_chars(%count: i64, %grouped: i1) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %end = llvm.call @forward_delete_end(%cur, %count) : (i64,i64) -> i64
    %changed = arith.cmpi ugt, %end, %cur : i64
    cf.cond_br %changed, ^del, ^done
  ^del:
    %len = arith.subi %end, %cur : i64
    %linewise = arith.constant false
    %namep = llvm.mlir.addressof @g_reg_name : !llvm.ptr
    %name = llvm.load %namep : !llvm.ptr -> i64
    %d = llvm.call @delete_registered_range(%cur, %len, %grouped, %linewise) : (i64,i64,i1,i1) -> i64
    %failed = arith.cmpi slt, %d, %z : i64
    %no_record = arith.ori %failed, %grouped : i1
    cf.cond_br %no_record, ^out(%d : i64), ^record
  ^record:
    %kind = llvm.mlir.constant(2 : i64) : i64
    llvm.call @dot_delete(%kind, %count, %name) : (i64,i64,i64) -> ()
    llvm.return %one : i64
  ^done:
    llvm.return %z : i64
  ^out(%status: i64):
    llvm.return %status : i64
  }

  // Insert-mode Delete is part of the current insert edit.
  llvm.func @delete_char() -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %end = llvm.call @forward_delete_end(%cur, %one) : (i64,i64) -> i64
    %changed = arith.cmpi ugt, %end, %cur : i64
    cf.cond_br %changed, ^delete, ^out
  ^delete:
    %len = arith.subi %end, %cur : i64
    %result = llvm.call @pt_replace_in_group(%cur, %len, %zero, %zero) : (i64,i64,i64,i64) -> i64
    %failed = arith.cmpi slt, %result, %zero : i64
    cf.cond_br %failed, ^memory, ^publish
  ^memory:
    %error = llvm.call @edit_memory_error(%result) : (i64) -> i64
    llvm.return %error : i64
  ^publish:
    %dp = llvm.mlir.addressof @g_dirty : !llvm.ptr
    llvm.store %one, %dp : i64, !llvm.ptr
    %invalid = llvm.call @col_cache_invalidate() : () -> i64
    cf.br ^out
  ^out:
    llvm.return %zero : i64
  }

  llvm.func @delete_to_eol(%count: i64, %grouped: i1) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %line = llvm.call @current_line(%cur) : (i64) -> i64
    %last = llvm.call @counted_eol_row(%line, %count) : (i64,i64) -> i64
    %end = llvm.call @line_end_offset(%last) : (i64) -> i64
    %n = arith.subi %end, %cur : i64
    %has = arith.cmpi ugt, %end, %cur : i64
    cf.cond_br %has, ^del, ^done
  ^del:
    %linewise = arith.constant false
    %namep = llvm.mlir.addressof @g_reg_name : !llvm.ptr
    %name = llvm.load %namep : !llvm.ptr -> i64
    %d = llvm.call @delete_registered_range(%cur, %n, %grouped, %linewise) : (i64,i64,i1,i1) -> i64
    %failed = arith.cmpi slt, %d, %zero : i64
    cf.cond_br %failed, ^out(%d : i64), ^reindex
  ^reindex:
    %rows = arith.subi %last, %line : i64
    %next = arith.addi %line, %one : i64
    %updated = llvm.call @oil_origin_delete(%next, %rows) : (i64,i64) -> i64
    cf.cond_br %grouped, ^out(%d : i64), ^record
  ^record:
    %kind = llvm.mlir.constant(3 : i64) : i64
    %landed = llvm.call @move_left_normal() : () -> i64
    llvm.call @dot_delete(%kind, %count, %name) : (i64,i64,i64) -> ()
    llvm.return %one : i64
  ^done:
    llvm.return %zero : i64
  ^out(%status: i64):
    llvm.return %status : i64
  }

  llvm.func @join_line() -> i64 {
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %cntp = llvm.mlir.addressof @g_count : !llvm.ptr
    %cnt = llvm.load %cntp : !llvm.ptr -> i64
    %r = llvm.call @join_lines(%cnt, %c1) : (i64, i64) -> i64
    llvm.return %r : i64
  }

  // A trailing newline does not count as an additional editable row.
  llvm.func internal @real_line_count() -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %newline = llvm.mlir.constant(10 : i64) : i64
    %lp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %length = llvm.load %lp : !llvm.ptr -> i64
    %last = arith.subi %length, %one : i64
    %byte = llvm.call @doc_byte_at(%last) : (i64) -> i64
    %lf = arith.cmpi eq, %byte, %newline : i64
    %sentinel = arith.extui %lf : i1 to i64
    %count = llvm.call @line_count_now() : () -> i64
    %real = arith.subi %count, %sentinel : i64
    llvm.return %real : i64
  }

  // Normal-mode J and gJ join at least two rows.
  llvm.func @join_lines(%count: i64, %with_space: i64) -> i64 {
    %two = llvm.mlir.constant(2 : i64) : i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %first = llvm.call @current_line(%cur) : (i64) -> i64
    %want = arith.maxui %count, %two : i64
    %r = llvm.call @join_line_range(%first, %want, %with_space) : (i64,i64,i64) -> i64
    llvm.return %r : i64
  }

  // Stage only the bytes before the final row's surviving suffix, then
  // splice once. The final row's text and terminator need no staging copy.
  llvm.func internal @join_line_range(%first: i64, %requested: i64, %with_space: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %space = llvm.mlir.constant(32 : i64) : i64
    %tab = llvm.mlir.constant(9 : i64) : i64
    %close_paren = llvm.mlir.constant(41 : i64) : i64
    %real = llvm.call @real_line_count() : () -> i64
    %next = arith.addi %first, %one : i64
    %have_next = arith.cmpi ult, %next, %real : i64
    %several = arith.cmpi ugt, %requested, %one : i64
    %can_join = arith.andi %have_next, %several : i1
    cf.cond_br %can_join, ^reserve, ^out
  ^reserve:
    %left = arith.subi %real, %first : i64
    %count = arith.minui %left, %requested : i64
    %last = arith.addi %first, %count : i64
    %last_row = arith.subi %last, %one : i64
    %next_start = llvm.call @line_start(%next) : (i64) -> i64
    %seam = arith.subi %next_start, %one : i64
    %file_count = llvm.call @line_count_now() : () -> i64
    %end = llvm.call @line_start(%last) : (i64) -> i64
    %has_final_lf = arith.cmpi ult, %last, %file_count : i64
    %trim = arith.extui %has_final_lf : i1 to i64
    %payload_end = arith.subi %end, %trim : i64
    %one_seam = arith.cmpi eq, %next, %last_row : i64
    cf.cond_br %one_seam, ^inline, ^reserve_scratch
  ^inline:
    %slot = llvm.alloca %one x i8 : (i64) -> !llvm.ptr
    %inline_output = llvm.ptrtoint %slot : !llvm.ptr to i64
    cf.br ^prepare(%inline_output : i64)
  ^reserve_scratch:
    %final_start = llvm.call @line_start(%last_row) : (i64) -> i64
    %capacity = arith.subi %final_start, %seam : i64
    %op = llvm.mlir.addressof @g_pt_io : !llvm.ptr
    %oc = llvm.mlir.addressof @g_pt_io_cap : !llvm.ptr
    %map = llvm.call @ensure_mapping(%op, %oc, %capacity) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %no_space = arith.cmpi slt, %map, %zero : i64
    cf.cond_br %no_space, ^memory(%map : i64), ^load_scratch
  ^load_scratch:
    %scratch = llvm.load %op : !llvm.ptr -> i64
    cf.br ^prepare(%scratch : i64)
  ^prepare(%output: i64):
    %base = llvm.call @pt_borrow_text() : () -> i64
    %first_start = llvm.call @line_start(%first) : (i64) -> i64
    %prev_offset = arith.subi %seam, %one : i64
    %previous = llvm.call @doc_byte_at(%prev_offset) : (i64) -> i64
    %spaced = arith.cmpi ne, %with_space, %zero : i64
    cf.br ^row(%next, %next_start, %zero, %previous : i64, i64, i64, i64)
  ^row(%line: i64, %start: i64, %written: i64, %last_byte: i64):
    %next_line = arith.addi %line, %one : i64
    %row_after = llvm.call @line_start(%next_line) : (i64) -> i64
    %is_last = arith.cmpi eq, %next_line, %last : i64
    %mid_end = arith.subi %row_after, %one : i64
    %row_end = arith.select %is_last, %payload_end, %mid_end : i64
    cf.cond_br %spaced, ^skip_indent, ^copy(%start, %written : i64, i64)
  ^skip_indent:
    %content = llvm.call @indent_ws_end(%start) : (i64) -> i64
    %nonempty = arith.cmpi ult, %content, %row_end : i64
    cf.cond_br %nonempty, ^spacing, ^empty_row
  ^empty_row:
    cf.cond_br %is_last, ^snapshot(%row_end, %written : i64,i64), ^row(%next_line, %row_after, %written, %last_byte : i64,i64,i64,i64)
  ^spacing:
    %first_byte = llvm.call @load_byte(%base, %content) : (i64,i64) -> i64
    %is_paren = arith.cmpi eq, %first_byte, %close_paren : i64
    %ends_space = arith.cmpi eq, %last_byte, %space : i64
    %ends_tab = arith.cmpi eq, %last_byte, %tab : i64
    %ends_ws = arith.ori %ends_space, %ends_tab : i1
    %omit = arith.ori %ends_ws, %is_paren : i1
    %empty_output = arith.cmpi eq, %written, %zero : i64
    %empty_first = arith.cmpi eq, %first_start, %seam : i64
    %empty_prefix = arith.andi %empty_output, %empty_first : i1
    %no_join_space = arith.ori %omit, %empty_prefix : i1
    cf.cond_br %no_join_space, ^copy(%content, %written : i64, i64), ^separator
  ^separator:
    %put = llvm.call @store_byte(%output, %written, %space) : (i64,i64,i64) -> i64
    %after_space = arith.addi %written, %one : i64
    cf.br ^copy(%content, %after_space : i64, i64)
  ^copy(%from: i64, %to: i64):
    cf.cond_br %is_last, ^snapshot(%from, %to : i64,i64), ^copy_intermediate
  ^copy_intermediate:
    %len = arith.subi %row_end, %from : i64
    %src = arith.addi %base, %from : i64
    %dst = arith.addi %output, %to : i64
    %copied = llvm.call @memcpy(%dst, %src, %len) : (i64,i64,i64) -> i64
    %new_last_off = arith.subi %row_end, %one : i64
    %new_last = llvm.call @doc_byte_at(%new_last_off) : (i64) -> i64
    %is_empty = arith.cmpi eq, %len, %zero : i64
    %tail = arith.select %is_empty, %last_byte, %new_last : i64
    %following = arith.addi %to, %len : i64
    cf.br ^row(%next_line, %row_after, %following, %tail : i64, i64, i64, i64)
  ^snapshot(%suffix: i64, %size: i64):
    %removed = arith.subi %suffix, %seam : i64
    %preserve_rows = arith.constant false
    %changed = llvm.call @pt_replace_with_undo(%seam, %removed, %output, %size, %preserve_rows) : (i64,i64,i64,i64,i1) -> i64
    %replace_failed = arith.cmpi slt, %changed, %zero : i64
    cf.cond_br %replace_failed, ^memory(%changed : i64), ^publish
  ^publish:
    %joins = arith.subi %count, %one : i64
    %orig = llvm.call @oil_origin_delete(%next, %joins) : (i64,i64) -> i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %join_point = arith.addi %seam, %written : i64
    %dlp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %doclen = llvm.load %dlp : !llvm.ptr -> i64
    %text = llvm.call @pt_borrow_text() : () -> i64
    %landing = llvm.call @normal_cursor_at(%text, %doclen, %join_point) : (i64,i64,i64) -> i64
    llvm.store %landing, %curp : i64, !llvm.ptr
    %iv = llvm.call @col_cache_invalidate() : () -> i64
    %dp = llvm.mlir.addressof @g_dirty : !llvm.ptr
    llvm.store %one, %dp : i64, !llvm.ptr
    cf.br ^out
  ^memory(%error: i64):
    %status = llvm.call @edit_memory_error(%error) : (i64) -> i64
    llvm.return %status : i64
  ^out:
    llvm.return %zero : i64
  }

  llvm.mlir.global internal constant @m_edit_memory("Not enough memory") : !llvm.array<17 x i8>

  llvm.func internal @edit_memory_error(%error: i64) -> i64 {
    %message = llvm.mlir.addressof @m_edit_memory : !llvm.ptr
    %size = llvm.mlir.constant(17 : i64) : i64
    %status = llvm.call @set_status_global(%message, %size) : (!llvm.ptr,i64) -> i64
    llvm.return %error : i64
  }

  // Delete count characters at cursor (x)
  llvm.func @delete_char_counted() -> i64 {
    %grouped = llvm.mlir.constant(0 : i1) : i1
    %cntp = llvm.mlir.addressof @g_count : !llvm.ptr
    %cnt0 = llvm.load %cntp : !llvm.ptr -> i64
    %cnt = llvm.call @clamp_count(%cnt0) : (i64) -> i64
    %d = llvm.call @delete_forward_chars(%cnt, %grouped) : (i64, i1) -> i64
    llvm.return %d : i64
  }

  // Delete count characters before cursor on current line (X)
  llvm.func @delete_char_before() -> i64 {
    %cntp = llvm.mlir.addressof @g_count : !llvm.ptr
    %cnt0 = llvm.load %cntp : !llvm.ptr -> i64
    %cnt = llvm.call @clamp_count(%cnt0) : (i64) -> i64
    %deleted = llvm.call @delete_backward_chars(%cnt) : (i64) -> i64
    llvm.return %deleted : i64
  }

  llvm.func internal @delete_backward_chars(%cnt: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur0 = llvm.load %curp : !llvm.ptr -> i64
    %ln = llvm.call @current_line(%cur0) : (i64) -> i64
    %floor = llvm.call @line_start(%ln) : (i64) -> i64
    cf.br ^scan(%cur0, %cnt : i64, i64)
  ^scan(%pos: i64, %left: i64):
    %atfloor = arith.cmpi ule, %pos, %floor : i64
    %none = arith.cmpi eq, %left, %z : i64
    %stop = arith.ori %atfloor, %none : i1
    cf.cond_br %stop, ^range, ^step
  ^step:
    %prev = llvm.call @word_prev(%pos) : (i64) -> i64
    %start = arith.maxui %prev, %floor : i64
    %rest = arith.subi %left, %one : i64
    cf.br ^scan(%start, %rest : i64, i64)
  ^range:
    %changed = arith.cmpi ult, %pos, %cur0 : i64
    cf.cond_br %changed, ^del, ^out
  ^del:
    %len = arith.subi %cur0, %pos : i64
    %grouped = llvm.mlir.constant(0 : i1) : i1
    %namep = llvm.mlir.addressof @g_reg_name : !llvm.ptr
    %name = llvm.load %namep : !llvm.ptr -> i64
    %d = llvm.call @delete_registered_range(%pos, %len, %grouped, %grouped) : (i64,i64,i1,i1) -> i64
    %failed = arith.cmpi slt, %d, %z : i64
    cf.cond_br %failed, ^error, ^record
  ^record:
    %kind = llvm.mlir.constant(4 : i64) : i64
    llvm.call @dot_delete(%kind, %cnt, %name) : (i64,i64,i64) -> ()
    llvm.return %one : i64
  ^out:
    llvm.return %z : i64
  ^error:
    llvm.return %d : i64
  }

  // s: delete count chars and enter insert mode
  llvm.func @sub_chars() -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %grouped = llvm.mlir.constant(1 : i1) : i1
    %cntp = llvm.mlir.addressof @g_count : !llvm.ptr
    %cnt0 = llvm.load %cntp : !llvm.ptr -> i64
    %cnt = llvm.call @clamp_count(%cnt0) : (i64) -> i64
    %d = llvm.call @delete_forward_chars(%cnt, %grouped) : (i64, i1) -> i64
    %failed = arith.cmpi slt, %d, %zero : i64
    cf.cond_br %failed, ^out(%d : i64), ^insert
  ^insert:
    %e = llvm.call @enter_insert() : () -> i64
    cf.br ^out(%e : i64)
  ^out(%status: i64):
    llvm.return %status : i64
  }

  // S: clear count lines and enter insert mode
  llvm.func @sub_lines() -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %cntp = llvm.mlir.addressof @g_count : !llvm.ptr
    %cnt0 = llvm.load %cntp : !llvm.ptr -> i64
    %cnt = llvm.call @clamp_count(%cnt0) : (i64) -> i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %ln = llvm.call @current_line(%cur) : (i64) -> i64
    %st = llvm.call @line_start(%ln) : (i64) -> i64
    %real = llvm.call @real_line_count() : () -> i64
    %sentinel = arith.cmpi uge, %ln, %real : i64
    cf.cond_br %sentinel, ^insert, ^range
  ^range:
    %available = arith.subi %real, %ln : i64
    %lines = arith.minui %cnt, %available : i64
    %next = arith.addi %ln, %one : i64
    %removed_rows = arith.subi %lines, %one : i64
    %last = arith.addi %ln, %removed_rows : i64
    %end = llvm.call @line_end_offset(%last) : (i64) -> i64
    %len = arith.subi %end, %st : i64
    %grouped = arith.constant true
    %d = llvm.call @delete_registered_range(%st, %len, %grouped, %grouped) : (i64,i64,i1,i1) -> i64
    %failed = arith.cmpi slt, %d, %z : i64
    cf.cond_br %failed, ^out(%d : i64), ^origins
  ^origins:
    %reindexed = llvm.call @oil_origin_delete(%next, %removed_rows) : (i64,i64) -> i64
    cf.br ^insert
  ^insert:
    llvm.store %st, %curp : i64, !llvm.ptr
    %ei = llvm.call @enter_insert() : () -> i64
    cf.br ^out(%ei : i64)
  ^out(%status: i64):
    llvm.return %status : i64
  }

  // C: delete to end of line and enter insert mode
  llvm.func @change_to_eol() -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %grouped = arith.constant true
    %countp = llvm.mlir.addressof @g_count : !llvm.ptr
    %raw = llvm.load %countp : !llvm.ptr -> i64
    %count = llvm.call @clamp_count(%raw) : (i64) -> i64
    %d = llvm.call @delete_to_eol(%count, %grouped) : (i64,i1) -> i64
    %failed = arith.cmpi slt, %d, %zero : i64
    cf.cond_br %failed, ^out(%d : i64), ^insert
  ^insert:
    %e = llvm.call @enter_insert() : () -> i64
    cf.br ^out(%e : i64)
  ^out(%status: i64):
    llvm.return %status : i64
  }

  // Map ASCII case from src to dst, which may be the same span.
  // Mode 0 swaps case, 1 lowercases, and 2 uppercases.
  llvm.func internal @case_copy(%src: i64, %dst: i64, %len: i64, %mode: i64) -> i1 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %same = arith.constant false
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %c65 = llvm.mlir.constant(65 : i64) : i64
    %c90 = llvm.mlir.constant(90 : i64) : i64
    %c97 = llvm.mlir.constant(97 : i64) : i64
    %c122 = llvm.mlir.constant(122 : i64) : i64
    %is_low = arith.cmpi eq, %mode, %one : i64
    %is_up = arith.cmpi eq, %mode, %two : i64
    cf.br ^loop(%z, %same : i64,i1)
  ^loop(%i: i64, %changed: i1):
    %fin = arith.cmpi uge, %i, %len : i64
    cf.cond_br %fin, ^out, ^step
  ^step:
    %b = llvm.call @load_byte(%src, %i) : (i64, i64) -> i64
    %u1 = arith.cmpi uge, %b, %c65 : i64
    %u2 = arith.cmpi ule, %b, %c90 : i64
    %isupper = arith.andi %u1, %u2 : i1
    %l1 = arith.cmpi uge, %b, %c97 : i64
    %l2 = arith.cmpi ule, %b, %c122 : i64
    %islower = arith.andi %l1, %l2 : i1
    %to_low = arith.addi %b, %c32 : i64
    %to_up = arith.subi %b, %c32 : i64
    // Swap case: upper -> lower, lower -> upper
    %sw1 = arith.select %isupper, %to_low, %b : i64
    %sw2 = arith.select %islower, %to_up, %sw1 : i64
    // Lowercase: upper -> lower
    %lw = arith.select %isupper, %to_low, %b : i64
    // Uppercase: lower -> upper
    %up = arith.select %islower, %to_up, %b : i64
    %r1 = arith.select %is_low, %lw, %sw2 : i64
    %r2 = arith.select %is_up, %up, %r1 : i64
    %st = llvm.call @store_byte(%dst, %i, %r2) : (i64, i64, i64) -> i64
    %diff = arith.cmpi ne, %b, %r2 : i64
    %modified = arith.ori %changed, %diff : i1
    %ni = arith.addi %i, %one : i64
    cf.br ^loop(%ni, %modified : i64,i1)
  ^out:
    llvm.return %changed : i1
  }

  // Case conversion never changes byte widths or newline offsets.
  llvm.func internal @case_commit(%start: i64, %src: i64, %len: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %undo = llvm.call @save_undo() : () -> i64
    %failed = arith.cmpi slt, %undo, %zero : i64
    cf.cond_br %failed, ^out(%undo : i64), ^commit
  ^commit:
    %base = llvm.call @pt_borrow_text() : () -> i64
    %dest = arith.addi %base, %start : i64
    %copied = llvm.call @memcpy(%dest, %src, %len) : (i64,i64,i64) -> i64
    %marked = llvm.call @doc_mark_changed() : () -> i64
    %dp = llvm.mlir.addressof @g_dirty : !llvm.ptr
    llvm.store %one, %dp : i64, !llvm.ptr
    cf.br ^out(%zero : i64)
  ^out(%res: i64):
    llvm.return %res : i64
  }

  llvm.func @case_transform(%start: i64, %end: i64, %mode: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %dlp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %dl = llvm.load %dlp : !llvm.ptr -> i64
    %en = arith.minui %end, %dl : i64
    %len = arith.subi %en, %start : i64
    %valid = arith.cmpi sgt, %len, %zero : i64
    cf.cond_br %valid, ^reserve, ^out(%zero : i64)
  ^reserve:
    %tp = llvm.mlir.addressof @g_pt_io : !llvm.ptr
    %tc = llvm.mlir.addressof @g_pt_io_cap : !llvm.ptr
    %mk = llvm.call @ensure_mapping(%tp, %tc, %len) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %bad = arith.cmpi slt, %mk, %zero : i64
    cf.cond_br %bad, ^memory, ^map
  ^memory:
    %reported = llvm.call @edit_memory_error(%mk) : (i64) -> i64
    cf.br ^out(%reported : i64)
  ^map:
    %buf = llvm.load %tp : !llvm.ptr -> i64
    %base = llvm.call @pt_borrow_text() : () -> i64
    %src = arith.addi %base, %start : i64
    %changed = llvm.call @case_copy(%src, %buf, %len, %mode) : (i64,i64,i64,i64) -> i1
    cf.cond_br %changed, ^commit, ^out(%zero : i64)
  ^commit:
    %saved = llvm.call @case_commit(%start, %buf, %len) : (i64,i64,i64) -> i64
    cf.br ^out(%saved : i64)
  ^out(%res: i64):
    llvm.return %res : i64
  }

  // ~ in normal mode: toggle case of count chars on current line and advance
  llvm.func @toggle_case_chars() -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %nl = llvm.mlir.constant(10 : i64) : i64
    %cntp = llvm.mlir.addressof @g_count : !llvm.ptr
    %cnt0 = llvm.load %cntp : !llvm.ptr -> i64
    %cnt = llvm.call @clamp_count(%cnt0) : (i64) -> i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %dlp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %dl = llvm.load %dlp : !llvm.ptr -> i64
    cf.br ^scan(%cur, %z : i64, i64)
  ^scan(%p: i64, %k: i64):
    %done1 = arith.cmpi uge, %k, %cnt : i64
    %done2 = arith.cmpi uge, %p, %dl : i64
    %stop = arith.ori %done1, %done2 : i1
    cf.cond_br %stop, ^apply(%p : i64), ^chk(%p, %k : i64, i64)
  ^chk(%p2: i64, %k2: i64):
    %b = llvm.call @doc_byte_at(%p2) : (i64) -> i64
    %isnl = arith.cmpi eq, %b, %nl : i64
    cf.cond_br %isnl, ^apply(%p2 : i64), ^adv(%p2, %k2 : i64, i64)
  ^adv(%p3: i64, %k3: i64):
    %np = llvm.call @word_next(%p3) : (i64) -> i64
    %nk = arith.addi %k3, %one : i64
    cf.br ^scan(%np, %nk : i64, i64)
  ^apply(%end: i64):
    %r = llvm.call @case_transform(%cur, %end, %z) : (i64, i64, i64) -> i64
    %failed = arith.cmpi slt, %r, %z : i64
    cf.cond_br %failed, ^error, ^land
  ^error:
    llvm.return %r : i64
  ^land:
    %atend = arith.cmpi uge, %end, %dl : i64
    cf.cond_br %atend, ^back1(%end : i64), ^chknl(%end : i64)
  ^chknl(%e2: i64):
    %eb = llvm.call @doc_byte_at(%e2) : (i64) -> i64
    %enl = arith.cmpi eq, %eb, %nl : i64
    cf.cond_br %enl, ^back1(%e2 : i64), ^store(%e2 : i64)
  ^back1(%e3: i64):
    %last_scalar = llvm.call @utf8_prev_at(%e3, %cur) : (i64,i64) -> i64
    cf.br ^store(%last_scalar : i64)
  ^store(%pos: i64):
    llvm.store %pos, %curp : i64, !llvm.ptr
    llvm.call @vertical_goal_reset() : () -> ()
    llvm.return %z : i64
  }

  // Add to a decimal number without narrowing it to a machine integer.
  // For a large magnitude, the bounded count can only change the suffix via
  // carry or borrow. Small values use the existing integer formatter.
  llvm.func @inc_dec_number(%sign: i64, %count: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %ten = llvm.mlir.constant(10 : i64) : i64
    %minus = llvm.mlir.constant(45 : i64) : i64
    %digit0 = llvm.mlir.constant(48 : i64) : i64
    %small_limit = llvm.mlir.constant(1000000 : i64) : i64
    %stack_size = llvm.mlir.constant(64 : i64) : i64
    %cursor = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %cursor : !llvm.ptr -> i64
    %line = llvm.call @current_line(%cur) : (i64) -> i64
    %bol = llvm.call @line_start(%line) : (i64) -> i64
    %eol = llvm.call @line_end_offset(%line) : (i64) -> i64
    %text = llvm.call @pt_borrow_text() : () -> i64
    cf.br ^find(%cur : i64)
  ^find(%at: i64):
    %past = arith.cmpi uge, %at, %eol : i64
    cf.cond_br %past, ^out(%zero : i64), ^look
  ^look:
    %byte = llvm.call @load_byte(%text, %at) : (i64,i64) -> i64
    %find_digit = arith.subi %byte, %digit0 : i64
    %numeric = arith.cmpi ult, %find_digit, %ten : i64
    %advance = arith.addi %at, %one : i64
    cf.cond_br %numeric, ^left(%at : i64), ^find(%advance : i64)
  ^left(%edge: i64):
    %at_start = arith.cmpi eq, %edge, %bol : i64
    cf.cond_br %at_start, ^digits(%edge, %edge : i64,i64), ^previous
  ^previous:
    %prev = arith.subi %edge, %one : i64
    %prior = llvm.call @load_byte(%text, %prev) : (i64,i64) -> i64
    %prior_digit = arith.subi %prior, %digit0 : i64
    %more_digits = arith.cmpi ult, %prior_digit, %ten : i64
    %negative = arith.cmpi eq, %prior, %minus : i64
    %off = arith.select %negative, %prev, %edge : i64
    cf.cond_br %more_digits, ^left(%prev : i64), ^digits(%edge, %off : i64,i64)
  ^digits(%start: i64, %number: i64):
    cf.br ^scan(%start, %zero : i64,i64)
  ^scan(%right: i64, %magnitude: i64):
    %end = arith.cmpi eq, %right, %eol : i64
    cf.cond_br %end, ^layout, ^digit
  ^digit:
    %ch = llvm.call @load_byte(%text, %right) : (i64,i64) -> i64
    %digit_value = arith.subi %ch, %digit0 : i64
    %is_digit = arith.cmpi ult, %digit_value, %ten : i64
    %times_ten = arith.muli %magnitude, %ten : i64
    %accumulated = arith.addi %times_ten, %digit_value : i64
    %bounded = arith.minui %accumulated, %small_limit : i64
    %next = arith.addi %right, %one : i64
    cf.cond_br %is_digit, ^scan(%next, %bounded : i64,i64), ^layout
  ^layout:
    %width = arith.subi %right, %start : i64
    %old_size = arith.subi %right, %number : i64
    %old_negative = arith.cmpi ne, %start, %number : i64
    %first_digit = llvm.call @load_byte(%text, %start) : (i64,i64) -> i64
    %leading_zero = arith.cmpi eq, %first_digit, %digit0 : i64
    %keep_width = arith.select %leading_zero, %width, %zero : i64
    %capacity = arith.addi %width, %two : i64
    %on_stack = arith.cmpi ule, %capacity, %stack_size : i64
    cf.cond_br %on_stack, ^stack, ^map
  ^stack:
    %local = llvm.alloca %stack_size x i8 : (i64) -> !llvm.ptr
    %scratch = llvm.ptrtoint %local : !llvm.ptr to i64
    cf.br ^format(%scratch : i64)
  ^map:
    %tmp = llvm.mlir.addressof @g_pt_io : !llvm.ptr
    %cap = llvm.mlir.addressof @g_pt_io_cap : !llvm.ptr
    %reserved = llvm.call @ensure_mapping(%tmp, %cap, %capacity) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %failed = arith.cmpi slt, %reserved, %zero : i64
    cf.cond_br %failed, ^memory(%reserved : i64), ^mapped
  ^mapped:
    %mapping = llvm.load %tmp : !llvm.ptr -> i64
    cf.br ^format(%mapping : i64)
  ^format(%buf: i64):
    %delta = arith.muli %sign, %count : i64
    %small = arith.cmpi ult, %magnitude, %small_limit : i64
    cf.cond_br %small, ^small_number, ^large_number
  ^small_number:
    %negated = arith.subi %zero, %magnitude : i64
    %original = arith.select %old_negative, %negated, %magnitude : i64
    %value = arith.addi %original, %delta : i64
    %neg = arith.cmpi slt, %value, %zero : i64
    %sub = arith.subi %zero, %value : i64
    %abs = arith.select %neg, %sub, %value : i64
    %ascii = arith.addi %buf, %one : i64
    %len = llvm.call @u64str(%abs, %ascii) : (i64,i64) -> i64
    %out_width = arith.maxui %keep_width, %len : i64
    %pad_size = arith.subi %out_width, %len : i64
    %has_pad = arith.cmpi ne, %pad_size, %zero : i64
    cf.cond_br %has_pad, ^pad, ^signed(%ascii, %len, %neg : i64,i64,i1)
  ^pad:
    %padded = arith.addi %ascii, %pad_size : i64
    %moved = llvm.call @memmove(%padded, %ascii, %len) : (i64,i64,i64) -> i64
    %cleared = llvm.call @memset(%ascii, %digit0, %pad_size) : (i64,i64,i64) -> i64
    cf.br ^signed(%ascii, %out_width, %neg : i64,i64,i1)
  ^large_number:
    %old_digits = arith.addi %text, %start : i64
    %digits_out = arith.addi %buf, %two : i64
    %copy = llvm.call @memcpy(%digits_out, %old_digits, %width) : (i64,i64,i64) -> i64
    %neg_delta = arith.subi %zero, %delta : i64
    %step = arith.select %old_negative, %neg_delta, %delta : i64
    cf.br ^carry(%width, %step : i64,i64)
  ^carry(%index: i64, %pending: i64):
    %settled = arith.cmpi eq, %pending, %zero : i64
    cf.cond_br %settled, ^trim, ^remaining
  ^remaining:
    %no_more = arith.cmpi eq, %index, %zero : i64
    cf.cond_br %no_more, ^prepend, ^carry_digit
  ^prepend:
    // For a large magnitude the only possible remaining carry is one.
    %leading = arith.subi %digits_out, %one : i64
    %plus_one = arith.addi %digit0, %one : i64
    %saved_digit = llvm.call @store_byte(%leading, %zero, %plus_one) : (i64,i64,i64) -> i64
    %wide = arith.addi %width, %one : i64
    cf.br ^signed(%leading, %wide, %old_negative : i64,i64,i1)
  ^carry_digit:
    %i = arith.subi %index, %one : i64
    %old = llvm.call @load_byte(%digits_out, %i) : (i64,i64) -> i64
    %d = arith.subi %old, %digit0 : i64
    %sum = arith.addi %d, %pending : i64
    %rem = arith.remsi %sum, %ten : i64
    %borrowed = arith.cmpi slt, %rem, %zero : i64
    %positive = arith.addi %rem, %ten : i64
    %new_digit = arith.select %borrowed, %positive, %rem : i64
    %written = arith.addi %new_digit, %digit0 : i64
    %stored = llvm.call @store_byte(%digits_out, %i, %written) : (i64,i64,i64) -> i64
    %rest = arith.subi %sum, %new_digit : i64
    %carry_next = arith.divsi %rest, %ten : i64
    cf.br ^carry(%i, %carry_next : i64,i64)
  ^trim:
    %first = llvm.call @load_byte(%digits_out, %zero) : (i64,i64) -> i64
    %zero_first = arith.cmpi eq, %first, %digit0 : i64
    %no_pad = arith.cmpi eq, %keep_width, %zero : i64
    %drop = arith.andi %zero_first, %no_pad : i1
    %skip = arith.extui %drop : i1 to i64
    %trimmed = arith.addi %digits_out, %skip : i64
    %trimmed_width = arith.subi %width, %skip : i64
    cf.br ^signed(%trimmed, %trimmed_width, %old_negative : i64,i64,i1)
  ^signed(%digits_ptr: i64, %new_width: i64, %is_negative: i1):
    cf.cond_br %is_negative, ^write_sign, ^replace(%digits_ptr, %new_width : i64,i64)
  ^write_sign:
    %signed_ptr = arith.subi %digits_ptr, %one : i64
    %sign_written = llvm.call @store_byte(%signed_ptr, %zero, %minus) : (i64,i64,i64) -> i64
    %signed_size = arith.addi %new_width, %one : i64
    cf.br ^replace(%signed_ptr, %signed_size : i64,i64)
  ^replace(%payload: i64, %size: i64):
    %preserve_rows = arith.constant false
    %edited = llvm.call @pt_replace_with_undo(%number, %old_size, %payload, %size, %preserve_rows) : (i64,i64,i64,i64,i1) -> i64
    %edit_failed = arith.cmpi slt, %edited, %zero : i64
    cf.cond_br %edit_failed, ^memory(%edited : i64), ^publish
  ^publish:
    %last_offset = arith.subi %size, %one : i64
    %last = arith.addi %number, %last_offset : i64
    llvm.store %last, %cursor : i64, !llvm.ptr
    %dirty = llvm.mlir.addressof @g_dirty : !llvm.ptr
    llvm.store %one, %dirty : i64, !llvm.ptr
    %kind = llvm.mlir.addressof @g_dot_kind : !llvm.ptr
    %numeric_kind = llvm.mlir.constant(7 : i64) : i64
    llvm.store %numeric_kind, %kind : i64, !llvm.ptr
    %count_slot = llvm.mlir.addressof @g_dot_count : !llvm.ptr
    llvm.store %count, %count_slot : i64, !llvm.ptr
    %arg = llvm.mlir.addressof @g_dot_argument : !llvm.ptr
    llvm.store %sign, %arg : i64, !llvm.ptr
    %cache = llvm.call @col_cache_invalidate() : () -> i64
    llvm.call @vertical_goal_reset() : () -> ()
    cf.br ^out(%one : i64)
  ^memory(%error: i64):
    %reported = llvm.call @edit_memory_error(%error) : (i64) -> i64
    cf.br ^out(%reported : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

