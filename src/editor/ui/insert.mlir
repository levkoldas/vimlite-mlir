// ---------------------------------------------------------------------------
// Mode entry and key handlers
// ---------------------------------------------------------------------------
  // Each Replace entry stores a byte offset in the insert segment, the
  // written and displaced widths, and up to four displaced bytes. Literal
  // insertions (Enter, bracketed paste) appear as gaps between entries.
  llvm.mlir.global internal @g_replace_log(0 : i64) : i64
  llvm.mlir.global internal @g_replace_log_cap(0 : i64) : i64
  llvm.mlir.global internal @g_replace_log_count(0 : i64) : i64
  llvm.mlir.global internal @g_insert_reps(1 : i64) : i64
  llvm.mlir.global internal @g_insert_command(0 : i64) : i64
  llvm.mlir.global internal @g_dot_text_command(0 : i64) : i64

  llvm.func internal @replace_log_offset(%index: i64) -> i64 {
    %stride = llvm.mlir.constant(16 : i64) : i64
    %offset = arith.muli %index, %stride : i64
    llvm.return %offset : i64
  }

  // The active insert segment is pending (1), or stores its start plus 2.
  // Keep the previous repeat until an insert segment contributes text.
  llvm.func internal @dot_begin() {
    %one = llvm.mlir.constant(1 : i64) : i64
    %zero = llvm.mlir.constant(0 : i64) : i64
    %command = llvm.mlir.addressof @g_insert_command : !llvm.ptr
    llvm.store %zero, %command : i64, !llvm.ptr
    %reps = llvm.mlir.addressof @g_insert_reps : !llvm.ptr
    llvm.store %one, %reps : i64, !llvm.ptr
    %activep = llvm.mlir.addressof @g_dot_active : !llvm.ptr
    llvm.store %one, %activep : i64, !llvm.ptr
    llvm.return
  }

  llvm.func internal @insert_set_command(%command: i64, %count: i64) {
    %reps = llvm.call @clamp_count(%count) : (i64) -> i64
    %slot = llvm.mlir.addressof @g_insert_reps : !llvm.ptr
    llvm.store %reps, %slot : i64, !llvm.ptr
    %commandp = llvm.mlir.addressof @g_insert_command : !llvm.ptr
    llvm.store %command, %commandp : i64, !llvm.ptr
    llvm.return
  }

  // Record only after the splice succeeds. %start is its original cursor.
  llvm.func internal @dot_record_insert(%start: i64) {
    %one = llvm.mlir.constant(1 : i64) : i64
    %activep = llvm.mlir.addressof @g_dot_active : !llvm.ptr
    %active = llvm.load %activep : !llvm.ptr -> i64
    %pending = arith.cmpi eq, %active, %one : i64
    cf.cond_br %pending, ^record, ^done
  ^record:
    %two = llvm.mlir.constant(2 : i64) : i64
    %tag = arith.addi %start, %two : i64
    llvm.store %tag, %activep : i64, !llvm.ptr
    cf.br ^done
  ^done:
    llvm.return
  }

  llvm.func internal @dot_finish(%cur: i64, %reps: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %activep = llvm.mlir.addressof @g_dot_active : !llvm.ptr
    %active = llvm.load %activep : !llvm.ptr -> i64
    llvm.store %zero, %activep : i64, !llvm.ptr
    %countp = llvm.mlir.addressof @g_replace_log_count : !llvm.ptr
    %count = llvm.load %countp : !llvm.ptr -> i64
    llvm.store %zero, %countp : i64, !llvm.ptr
    %recording = arith.cmpi uge, %active, %two : i64
    cf.cond_br %recording, ^range, ^done(%zero : i64)
  ^range:
    %start = arith.subi %active, %two : i64
    %has_text = arith.cmpi ugt, %cur, %start : i64
    cf.cond_br %has_text, ^allocate, ^done(%zero : i64)
  ^allocate:
    %size = arith.subi %cur, %start : i64
    %bp = llvm.mlir.addressof @g_dot_text : !llvm.ptr
    %bc = llvm.mlir.addressof @g_dot_text_cap : !llvm.ptr
    %alloc = llvm.call @ensure_mapping(%bp, %bc, %size) : (!llvm.ptr, !llvm.ptr, i64) -> i64
    %failed = arith.cmpi slt, %alloc, %zero : i64
    cf.cond_br %failed, ^error, ^copy
  ^error:
    %reported = llvm.call @edit_memory_error(%alloc) : (i64) -> i64
    cf.br ^done(%reported : i64)
  ^copy:
    %buf = llvm.load %bp : !llvm.ptr -> i64
    %copied = llvm.call @doc_copy_range(%start, %buf, %size) : (i64, i64, i64) -> i64
    %lp = llvm.mlir.addressof @g_dot_text_len : !llvm.ptr
    llvm.store %size, %lp : i64, !llvm.ptr
    %dot_countp = llvm.mlir.addressof @g_dot_count : !llvm.ptr
    llvm.store %one, %dot_countp : i64, !llvm.ptr
    %kp = llvm.mlir.addressof @g_dot_kind : !llvm.ptr
    llvm.store %one, %kp : i64, !llvm.ptr
    %argp = llvm.mlir.addressof @g_dot_argument : !llvm.ptr
    // Text repeats store the number of source scalars consumed by one copy.
    llvm.store %count, %argp : i64, !llvm.ptr
    %commandp = llvm.mlir.addressof @g_insert_command : !llvm.ptr
    %command = llvm.load %commandp : !llvm.ptr -> i64
    %saved_command = llvm.mlir.addressof @g_dot_text_command : !llvm.ptr
    llvm.store %command, %saved_command : i64, !llvm.ptr
    %extra = arith.subi %reps, %one : i64
    %counted = arith.cmpi ne, %extra, %zero : i64
    cf.cond_br %counted, ^expand, ^done(%zero : i64)
  ^expand:
    %grouped = arith.constant true
    %result = llvm.call @dot_splice_text(%cur, %buf, %size, %count, %extra, %grouped) : (i64,i64,i64,i64,i64,i1) -> i64
    %expanded = arith.cmpi eq, %result, %zero : i64
    %used = arith.select %expanded, %reps, %one : i64
    llvm.store %used, %dot_countp : i64, !llvm.ptr
    cf.br ^done(%result : i64)
  ^done(%rc: i64):
    llvm.return %rc : i64
  }

  // A motion may change the cursor without changing the document or undo group.
  llvm.func internal @dot_insert_moved(%before: i64) {
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %after = llvm.load %curp : !llvm.ptr -> i64
    %moved = arith.cmpi ne, %after, %before : i64
    cf.cond_br %moved, ^split, ^done
  ^split:
    %one = llvm.mlir.constant(1 : i64) : i64
    %finished = llvm.call @dot_finish(%before, %one) : (i64,i64) -> i64
    llvm.call @dot_begin() : () -> ()
    cf.br ^done
  ^done:
    llvm.return
  }

  // Delete kinds: 2 = x, 3 = D, 4 = X, 5 = Visual bytes, 8 = Visual scalars.
  llvm.func internal @dot_delete(%kind: i64, %count: i64, %name: i64) {
    %kp = llvm.mlir.addressof @g_dot_kind : !llvm.ptr
    llvm.store %kind, %kp : i64, !llvm.ptr
    %cp = llvm.mlir.addressof @g_dot_count : !llvm.ptr
    llvm.store %count, %cp : i64, !llvm.ptr
    %register = llvm.mlir.addressof @g_dot_argument : !llvm.ptr
    llvm.store %name, %register : i64, !llvm.ptr
    llvm.return
  }

  llvm.func internal @insert_leading_lf(%buf: i64, %limit: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %lf = llvm.mlir.constant(10 : i64) : i64
    cf.br ^leading(%zero : i64)
  ^leading(%prefix: i64):
    %all = arith.cmpi eq, %prefix, %limit : i64
    cf.cond_br %all, ^done, ^scan
  ^scan:
    %byte = llvm.call @load_byte(%buf, %prefix) : (i64,i64) -> i64
    %newline = arith.cmpi eq, %byte, %lf : i64
    %next = arith.addi %prefix, %one : i64
    cf.cond_br %newline, ^leading(%next : i64), ^done
  ^done:
    llvm.return %prefix : i64
  }

  // The cut stays within one row. Oil tracks listing row identity separately
  // from the document, so reserve space and publish new rows after the splice.
  llvm.func internal @insert_span(%cur: i64, %cut: i64, %buf: i64, %len: i64, %grouped: i1) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %no = arith.constant false
    %inline = arith.constant true
    %fresh = llvm.mlir.constant(-1 : i64) : i64
    %ap = llvm.mlir.addressof @g_oil_active : !llvm.ptr
    %active = llvm.load %ap : !llvm.ptr -> i64
    %oil = arith.cmpi ne, %active, %zero : i64
    cf.cond_br %oil, ^count, ^snapshot(%zero, %zero, %zero : i64,i64,i64)
  ^count:
    %added = llvm.call @count_lf(%buf, %len) : (i64,i64) -> i64
    %single_line = arith.cmpi eq, %added, %zero : i64
    cf.cond_br %single_line, ^snapshot(%zero, %zero, %zero : i64,i64,i64), ^check_origins
  ^check_origins:
    %ocp = llvm.mlir.addressof @g_oil_line_origin_count : !llvm.ptr
    %count = llvm.load %ocp : !llvm.ptr -> i64
    %rows = llvm.call @line_count_now() : () -> i64
    %tracked = arith.cmpi eq, %count, %rows : i64
    cf.cond_br %tracked, ^reserve, ^bad_origins
  ^reserve:
    %new_count = arith.addi %count, %added : i64
    %last = arith.subi %new_count, %one : i64
    %space = llvm.call @oil_origin_ensure(%last) : (i64) -> i64
    %no_space = arith.cmpi slt, %space, %zero : i64
    cf.cond_br %no_space, ^memory(%space : i64), ^locate
  ^locate:
    %row = llvm.call @current_line(%cur) : (i64) -> i64
    %start = llvm.call @line_start(%row) : (i64) -> i64
    %at_start = arith.cmpi eq, %cur, %start : i64
    cf.cond_br %at_start, ^leading, ^snapshot(%row, %zero, %added : i64,i64,i64)
  ^leading:
    %prefix = llvm.call @insert_leading_lf(%buf, %added) : (i64,i64) -> i64
    cf.br ^snapshot(%row, %prefix, %added : i64,i64,i64)
  ^snapshot(%old_row: i64, %leading_lf: i64, %new_rows: i64):
    %snapshot_enabled = arith.constant true
    %ins = llvm.call @pt_splice(%cur, %cut, %buf, %len, %no, %snapshot_enabled, %grouped, %inline) : (i64,i64,i64,i64,i1,i1,i1,i1) -> i64
    %failed = arith.cmpi slt, %ins, %zero : i64
    cf.cond_br %failed, ^memory(%ins : i64), ^check_new_rows
  ^check_new_rows:
    %no_rows = arith.cmpi eq, %new_rows, %zero : i64
    cf.cond_br %no_rows, ^publish, ^origins
  ^origins:
    %after = arith.addi %old_row, %one : i64
    llvm.call @oil_origin_insert_reserved(%after, %new_rows, %fresh) : (i64,i64,i64) -> ()
    %move = arith.cmpi ne, %leading_lf, %zero : i64
    cf.cond_br %move, ^move_original, ^publish
  ^move_original:
    // A newline at the start of a row leaves its origin on the suffix.
    %op = llvm.mlir.addressof @g_oil_line_origin : !llvm.ptr
    %origins = llvm.load %op : !llvm.ptr -> i64
    %id = llvm.call @load_u64(%origins, %old_row) : (i64,i64) -> i64
    %row_after_leading = arith.addi %old_row, %leading_lf : i64
    %placed = llvm.call @store_u64(%origins, %row_after_leading, %id) : (i64,i64,i64) -> i64
    %cleared = llvm.call @store_u64(%origins, %old_row, %fresh) : (i64,i64,i64) -> i64
    cf.br ^publish
  ^bad_origins:
    %msg = llvm.mlir.addressof @m_oil_bad_origins : !llvm.ptr
    %size = llvm.mlir.constant(43 : i64) : i64
    %status = llvm.call @set_status_global(%msg, %size) : (!llvm.ptr,i64) -> i64
    llvm.return %fresh : i64
  ^memory(%err: i64):
    %reported = llvm.call @edit_memory_error(%err) : (i64) -> i64
    llvm.return %reported : i64
  ^publish:
    %cp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %next_cur = arith.addi %cur, %len : i64
    llvm.store %next_cur, %cp : i64, !llvm.ptr
    %dp = llvm.mlir.addressof @g_dirty : !llvm.ptr
    llvm.store %one, %dp : i64, !llvm.ptr
    %invalid = llvm.call @col_cache_invalidate() : () -> i64
    llvm.call @vertical_goal_reset() : () -> ()
    llvm.return %zero : i64
  }

  llvm.func internal @insert_paste(%buf: i64, %len: i64, %grouped: i1) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %empty = arith.cmpi eq, %len, %zero : i64
    cf.cond_br %empty, ^out(%zero : i64), ^insert
  ^insert:
    %cp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %cp : !llvm.ptr -> i64
    %result = llvm.call @insert_span(%cur, %zero, %buf, %len, %grouped) : (i64,i64,i64,i64,i1) -> i64
    %success = arith.cmpi eq, %result, %zero : i64
    %recording = arith.andi %grouped, %success : i1
    cf.cond_br %recording, ^record, ^out(%result : i64)
  ^record:
    llvm.call @dot_record_insert(%cur) : (i64) -> ()
    cf.br ^out(%result : i64)
  ^out(%rc: i64):
    llvm.return %rc : i64
  }


  // Land as Escape does: on the last inserted scalar, except when the
  // insertion ended in a line break and the cursor is on the following row.
  llvm.func internal @insert_exit_cursor() {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %lf = llvm.mlir.constant(10 : i64) : i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %at_start = arith.cmpi eq, %cur, %zero : i64
    cf.cond_br %at_start, ^done, ^check
  ^check:
    %prev = arith.subi %cur, %one : i64
    %byte = llvm.call @doc_byte_at(%prev) : (i64) -> i64
    %newline = arith.cmpi eq, %byte, %lf : i64
    cf.cond_br %newline, ^done, ^move
  ^move:
    %start = llvm.call @utf8_prev_at(%cur, %zero) : (i64,i64) -> i64
    llvm.store %start, %curp : i64, !llvm.ptr
    cf.br ^done
  ^done:
    llvm.return
  }

  // Compute the destination without moving the cursor before the undo snapshot.
  llvm.func internal @insert_position(%cur: i64, %command: i64) -> i64 {
    cf.switch %command : i64, [
      default: ^stay,
      65: ^end,
      73: ^indent,
      97: ^append
    ]
  ^stay:
    llvm.return %cur : i64
  ^end:
    %end_row = llvm.call @current_line(%cur) : (i64) -> i64
    %end = llvm.call @line_end_offset(%end_row) : (i64) -> i64
    llvm.return %end : i64
  ^indent:
    %indent_row = llvm.call @current_line(%cur) : (i64) -> i64
    %start = llvm.call @line_start(%indent_row) : (i64) -> i64
    %nonblank = llvm.call @indent_ws_end(%start) : (i64) -> i64
    llvm.return %nonblank : i64
  ^append:
    %lenp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %len = llvm.load %lenp : !llvm.ptr -> i64
    %eof = arith.cmpi uge, %cur, %len : i64
    cf.cond_br %eof, ^stay, ^check_append
  ^check_append:
    %lf = llvm.mlir.constant(10 : i64) : i64
    %byte = llvm.call @doc_byte_at(%cur) : (i64) -> i64
    %newline = arith.cmpi eq, %byte, %lf : i64
    cf.cond_br %newline, ^stay, ^advance
  ^advance:
    %next = llvm.call @word_next(%cur) : (i64) -> i64
    llvm.return %next : i64
  }

  // Typed replacements consume consecutive source scalars until EOL; literal
  // insertions consume none. Reuse the saved bytes and splice only once.
  llvm.func internal @dot_repeat_cut(%start: i64, %count: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    cf.br ^scan(%start, %count : i64,i64)
  ^scan(%pos: i64, %left: i64):
    %all = arith.cmpi eq, %left, %zero : i64
    cf.cond_br %all, ^done, ^measure
  ^measure:
    %width = llvm.call @replace_cut(%pos) : (i64) -> i64
    %eol = arith.cmpi eq, %width, %zero : i64
    %next = arith.addi %pos, %width : i64
    %remaining = arith.subi %left, %one : i64
    cf.cond_br %eol, ^done, ^scan(%next, %remaining : i64,i64)
  ^done:
    %cut = arith.subi %pos, %start : i64
    llvm.return %cut : i64
  }

  // Concatenating copies does not change which source scalars they consume:
  // even a literal LF pushes the unchanged suffix to the next row.
  llvm.func internal @dot_splice_text(%cur: i64, %src: i64, %len: i64, %count: i64,
                                      %reps: i64, %grouped: i1) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %single = arith.cmpi eq, %reps, %one : i64
    cf.cond_br %single, ^splice(%src, %len : i64,i64), ^check_size
  ^check_size:
    %max = llvm.mlir.constant(9223372036854775807 : i64) : i64
    %lenp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %doclen = llvm.load %lenp : !llvm.ptr -> i64
    %room = arith.subi %max, %doclen : i64
    %max_unit = arith.divui %room, %reps : i64
    %oversize = arith.cmpi ugt, %len, %max_unit : i64
    cf.cond_br %oversize, ^overflow, ^reserve
  ^overflow:
    %overflow_error = llvm.mlir.constant(-75 : i64) : i64
    cf.br ^error(%overflow_error : i64)
  ^reserve:
    %size = arith.muli %len, %reps : i64
    %scratch = llvm.mlir.addressof @g_pt_io : !llvm.ptr
    %cap = llvm.mlir.addressof @g_pt_io_cap : !llvm.ptr
    %allocated = llvm.call @ensure_mapping(%scratch, %cap, %size) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %failed = arith.cmpi slt, %allocated, %zero : i64
    cf.cond_br %failed, ^error(%allocated : i64), ^fill
  ^fill:
    %buf = llvm.load %scratch : !llvm.ptr -> i64
    %copied = llvm.call @memcpy(%buf, %src, %len) : (i64,i64,i64) -> i64
    llvm.call @copy_repeat(%buf, %len, %size) : (i64,i64,i64) -> ()
    cf.br ^splice(%buf, %size : i64,i64)
  ^splice(%payload: i64, %bytes: i64):
    %overwrite = arith.muli %count, %reps : i64
    %cut = llvm.call @dot_repeat_cut(%cur, %overwrite) : (i64,i64) -> i64
    %result = llvm.call @insert_span(%cur, %cut, %payload, %bytes, %grouped) : (i64,i64,i64,i64,i1) -> i64
    llvm.return %result : i64
  ^error(%err: i64):
    %reported = llvm.call @edit_memory_error(%err) : (i64) -> i64
    llvm.return %reported : i64
  }

  llvm.func @dot_repeat() -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %three = llvm.mlir.constant(3 : i64) : i64
    %seven = llvm.mlir.constant(7 : i64) : i64
    %standalone = arith.constant false
    %kp = llvm.mlir.addressof @g_dot_kind : !llvm.ptr
    %kind = llvm.load %kp : !llvm.ptr -> i64
    %cp = llvm.mlir.addressof @g_dot_count : !llvm.ptr
    %count = llvm.load %cp : !llvm.ptr -> i64
    %first_delete = llvm.mlir.constant(2 : i64) : i64
    %last_delete = llvm.mlir.constant(5 : i64) : i64
    %at_least = arith.cmpi uge, %kind, %first_delete : i64
    %at_most = arith.cmpi ule, %kind, %last_delete : i64
    %ordinary_delete = arith.andi %at_least, %at_most : i1
    %scalar_kind = llvm.mlir.constant(8 : i64) : i64
    %visual_scalars = arith.cmpi eq, %kind, %scalar_kind : i64
    %deleting = arith.ori %ordinary_delete, %visual_scalars : i1
    cf.cond_br %deleting, ^restore_register, ^dispatch
  ^restore_register:
    %register = llvm.mlir.addressof @g_dot_argument : !llvm.ptr
    %name = llvm.load %register : !llvm.ptr -> i64
    %namep = llvm.mlir.addressof @g_reg_name : !llvm.ptr
    llvm.store %name, %namep : i64, !llvm.ptr
    cf.br ^dispatch
  ^dispatch:
    cf.switch %kind : i64, [
      default: ^done,
      1: ^with_count,
      2: ^with_count,
      3: ^with_count,
      4: ^with_count,
      5: ^visual,
      6: ^with_count,
      7: ^with_count,
      8: ^with_count
    ]
  ^with_count:
    %count_slot = llvm.mlir.addressof @g_count : !llvm.ptr
    %raw_count = llvm.load %count_slot : !llvm.ptr -> i64
    %use_saved = arith.cmpi eq, %raw_count, %z : i64
    %requested = arith.select %use_saved, %count, %raw_count : i64
    %reps = llvm.call @clamp_count(%requested) : (i64) -> i64
    cf.switch %kind : i64, [
      default: ^argument,
      1: ^text,
      2: ^forward,
      3: ^eol,
      4: ^backward,
      8: ^visual_line
    ]
  ^argument:
    %slot = llvm.mlir.addressof @g_dot_argument : !llvm.ptr
    %arg = llvm.load %slot : !llvm.ptr -> i64
    %numeric = arith.cmpi eq, %kind, %seven : i64
    cf.cond_br %numeric, ^number, ^replace_once
  ^replace_once:
    %replaced = llvm.call @replace_char(%arg, %reps) : (i64,i64) -> i64
    cf.br ^edit_status(%replaced : i64)
  ^number:
    %adjusted = llvm.call @inc_dec_number(%arg, %reps) : (i64,i64) -> i64
    cf.br ^edit_status(%adjusted : i64)
  ^forward:
    %fw = llvm.call @delete_forward_chars(%reps, %standalone) : (i64, i1) -> i64
    cf.br ^edit_status(%fw : i64)
  ^eol:
    %eol = llvm.call @delete_to_eol(%reps, %standalone) : (i64,i1) -> i64
    cf.br ^edit_status(%eol : i64)
  ^backward:
    %bw = llvm.call @delete_backward_chars(%reps) : (i64) -> i64
    cf.br ^edit_status(%bw : i64)
  ^edit_status(%changed: i64):
    %edit_failed = arith.cmpi slt, %changed, %z : i64
    cf.cond_br %edit_failed, ^error(%changed : i64), ^changed_check
  ^changed_check:
    %deleted = arith.cmpi ne, %changed, %z : i64
    cf.cond_br %deleted, ^status, ^done
  ^text:
    %overwritesp = llvm.mlir.addressof @g_dot_argument : !llvm.ptr
    %overwrites = llvm.load %overwritesp : !llvm.ptr -> i64
    %lp = llvm.mlir.addressof @g_dot_text_len : !llvm.ptr
    %len = llvm.load %lp : !llvm.ptr -> i64
    %bp = llvm.mlir.addressof @g_dot_text : !llvm.ptr
    %buf = llvm.load %bp : !llvm.ptr -> i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %commandp = llvm.mlir.addressof @g_dot_text_command : !llvm.ptr
    %command = llvm.load %commandp : !llvm.ptr -> i64
    %dest = llvm.call @insert_position(%cur, %command) : (i64,i64) -> i64
    %ins = llvm.call @dot_splice_text(%dest, %buf, %len, %overwrites, %reps, %standalone) : (i64,i64,i64,i64,i64,i1) -> i64
    %failed = arith.cmpi slt, %ins, %z : i64
    cf.cond_br %failed, ^error(%ins : i64), ^land
  ^land:
    llvm.store %reps, %cp : i64, !llvm.ptr
    llvm.call @insert_exit_cursor() : () -> ()
    cf.br ^status
  ^error(%err: i64):
    llvm.return %err : i64
  ^visual_line:
    %cursorp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cursor = llvm.load %cursorp : !llvm.ptr -> i64
    %end = llvm.call @forward_delete_end(%cursor, %reps) : (i64,i64) -> i64
    %has_scalars = arith.cmpi ugt, %end, %cursor : i64
    cf.cond_br %has_scalars, ^delete(%cursor, %end, %reps : i64,i64,i64), ^done
  ^visual:
    %curp2 = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur2 = llvm.load %curp2 : !llvm.ptr -> i64
    %dlp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %dl = llvm.load %dlp : !llvm.ptr -> i64
    %has_text = arith.cmpi ult, %cur2, %dl : i64
    cf.cond_br %has_text, ^limit, ^done
  ^limit:
    %avail = arith.subi %dl, %cur2 : i64
    %take = arith.minui %count, %avail : i64
    %target = arith.addi %cur2, %take : i64
    // A scalar crossing the byte target can start at most three bytes earlier.
    %back = arith.minui %take, %three : i64
    %first = arith.subi %target, %back : i64
    cf.br ^scan(%first : i64)
  ^scan(%pos: i64):
    %reached = arith.cmpi uge, %pos, %target : i64
    cf.cond_br %reached, ^delete(%cur2, %pos, %count : i64,i64,i64), ^advance
  ^advance:
    %next = llvm.call @word_next(%pos) : (i64) -> i64
    cf.br ^scan(%next : i64)
  ^delete(%start: i64, %stop: i64, %next_count: i64):
    // Use the same deletion path as the original visual change, including Oil
    // row identities, register contents, and cursor placement.
    %removed = llvm.call @apply_operator(%one, %start, %stop) : (i64,i64,i64) -> i64
    %delete_failed = arith.cmpi slt, %removed, %z : i64
    cf.cond_br %delete_failed, ^error(%removed : i64), ^save_visual_count
  ^save_visual_count:
    llvm.store %next_count, %cp : i64, !llvm.ptr
    cf.br ^status
  ^status:
    %msg = llvm.mlir.addressof @m_repeat : !llvm.ptr
    %n6 = llvm.mlir.constant(6 : i64) : i64
    %st = llvm.call @set_status_global(%msg, %n6) : (!llvm.ptr,i64) -> i64
    cf.br ^done
  ^done:
    llvm.return %z : i64
  }

  llvm.func @enter_insert() -> i64 {
    llvm.call @vertical_goal_reset() : () -> ()
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %rp = llvm.mlir.addressof @g_replace : !llvm.ptr
    llvm.store %c0, %rp : i64, !llvm.ptr
    llvm.call @dot_begin() : () -> ()
    %mp = llvm.mlir.addressof @g_mode : !llvm.ptr
    llvm.store %c1, %mp : i64, !llvm.ptr
    %sp = llvm.mlir.addressof @m_insert : !llvm.ptr
    %c12 = llvm.mlir.constant(12 : i64) : i64
    %st = llvm.call @set_status_global(%sp, %c12) : (!llvm.ptr,i64) -> i64
    llvm.return %c0 : i64
  }

  llvm.func @enter_replace() -> i64 {
    llvm.call @vertical_goal_reset() : () -> ()
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %rp = llvm.mlir.addressof @g_replace : !llvm.ptr
    llvm.store %c1, %rp : i64, !llvm.ptr
    llvm.call @dot_begin() : () -> ()
    %mp = llvm.mlir.addressof @g_mode : !llvm.ptr
    llvm.store %c1, %mp : i64, !llvm.ptr
    %sp = llvm.mlir.addressof @m_replace : !llvm.ptr
    %c13 = llvm.mlir.constant(13 : i64) : i64
    %st = llvm.call @set_status_global(%sp, %c13) : (!llvm.ptr,i64) -> i64
    llvm.return %c0 : i64
  }

  llvm.func @leave_insert() -> i64 {
    llvm.call @vertical_goal_reset() : () -> ()
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %rp = llvm.mlir.addressof @g_replace : !llvm.ptr
    llvm.store %c0, %rp : i64, !llvm.ptr
    %mp = llvm.mlir.addressof @g_mode : !llvm.ptr
    %igp = llvm.mlir.addressof @g_insert_group : !llvm.ptr
    llvm.store %c0, %mp : i64, !llvm.ptr
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %repsp = llvm.mlir.addressof @g_insert_reps : !llvm.ptr
    %reps = llvm.load %repsp : !llvm.ptr -> i64
    %finished = llvm.call @dot_finish(%cur, %reps) : (i64,i64) -> i64
    llvm.store %c0, %igp : i64, !llvm.ptr
    llvm.call @insert_exit_cursor() : () -> ()
    llvm.return %finished : i64
  }

  // Insert-mode splice without a newline. The caller provides the number of
  // bytes in the replacement, not the number of source characters to remove.
  llvm.func internal @insert_splice(%cur: i64, %cut: i64, %src: i64, %len: i64, %ascii: i1) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %changed = llvm.call @pt_replace_in_group(%cur, %cut, %src, %len) : (i64,i64,i64,i64) -> i64
    %failed = arith.cmpi slt, %changed, %zero : i64
    cf.cond_br %failed, ^error, ^inserted
  ^error:
    %reported = llvm.call @edit_memory_error(%changed) : (i64) -> i64
    llvm.return %reported : i64
  ^inserted:
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %next = arith.addi %cur, %len : i64
    llvm.store %next, %curp : i64, !llvm.ptr
    %dirtyp = llvm.mlir.addressof @g_dirty : !llvm.ptr
    llvm.store %one, %dirtyp : i64, !llvm.ptr
    llvm.call @vertical_goal_reset() : () -> ()
    llvm.call @dot_record_insert(%cur) : (i64) -> ()
    cf.cond_br %ascii, ^check_cache, ^invalidate
  ^check_cache:
    %validp = llvm.mlir.addressof @g_col_cache_valid : !llvm.ptr
    %valid = llvm.load %validp : !llvm.ptr -> i64
    %warm = arith.cmpi ne, %valid, %zero : i64
    %cachedp = llvm.mlir.addressof @g_col_cache_cursor : !llvm.ptr
    %cached = llvm.load %cachedp : !llvm.ptr -> i64
    %same = arith.cmpi eq, %cached, %cur : i64
    %advance = arith.andi %warm, %same : i1
    cf.cond_br %advance, ^advance_cache, ^invalidate
  ^advance_cache:
    llvm.store %next, %cachedp : i64, !llvm.ptr
    %colp = llvm.mlir.addressof @g_col_cache_col : !llvm.ptr
    %col = llvm.load %colp : !llvm.ptr -> i64
    %new_col = arith.addi %col, %len : i64
    llvm.store %new_col, %colp : i64, !llvm.ptr
    llvm.return %zero : i64
  ^invalidate:
    %invalidated = llvm.call @col_cache_invalidate() : () -> i64
    llvm.return %zero : i64
  }

  // UTF-8 input is already text, including any malformed bytes the input
  // source chose to preserve. Never send it through synthetic key dispatch.
  llvm.func internal @insert_nonascii(%src: i64, %len: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %ascii = arith.constant false
    %cp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %cp : !llvm.ptr -> i64
    %result = llvm.call @insert_splice(%cur, %zero, %src, %len, %ascii) : (i64,i64,i64,i64,i1) -> i64
    llvm.return %result : i64
  }

  // Replacing at a line break or EOF extends the line instead.
  llvm.func internal @replace_cut(%cur: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %lf = llvm.mlir.constant(10 : i64) : i64
    %lp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %len = llvm.load %lp : !llvm.ptr -> i64
    %eof = arith.cmpi uge, %cur, %len : i64
    %byte = llvm.call @doc_byte_at(%cur) : (i64) -> i64
    %newline = arith.cmpi eq, %byte, %lf : i64
    %extend = arith.ori %eof, %newline : i1
    cf.cond_br %extend, ^done(%zero : i64), ^measure
  ^measure:
    %width = llvm.call @utf8_len_at(%cur) : (i64) -> i64
    cf.br ^done(%width : i64)
  ^done(%cut: i64):
    llvm.return %cut : i64
  }

  // Reserve a record before mutating; publish it only after the splice.
  llvm.func internal @insert_replace_scalar(%src: i64, %len: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %written_field = llvm.mlir.constant(8 : i64) : i64
    %cut_field = llvm.mlir.constant(9 : i64) : i64
    %bytes_field = llvm.mlir.constant(10 : i64) : i64
    %del = llvm.mlir.constant(127 : i64) : i64
    %countp = llvm.mlir.addressof @g_replace_log_count : !llvm.ptr
    %logp = llvm.mlir.addressof @g_replace_log : !llvm.ptr
    %capp = llvm.mlir.addressof @g_replace_log_cap : !llvm.ptr
    %i = llvm.load %countp : !llvm.ptr -> i64
    %next = arith.addi %i, %one : i64
    %need = llvm.call @replace_log_offset(%next) : (i64) -> i64
    %alloc = llvm.call @ensure_mapping(%logp, %capp, %need) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %alloc_failed = arith.cmpi slt, %alloc, %zero : i64
    cf.cond_br %alloc_failed, ^error, ^prepare
  ^error:
    %reported = llvm.call @edit_memory_error(%alloc) : (i64) -> i64
    llvm.return %reported : i64
  ^prepare:
    %base = llvm.load %logp : !llvm.ptr -> i64
    %offset = llvm.call @replace_log_offset(%i) : (i64) -> i64
    %entry = arith.addi %base, %offset : i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %cut = llvm.call @replace_cut(%cur) : (i64) -> i64
    %original = arith.addi %entry, %bytes_field : i64
    %copied = llvm.call @doc_copy_range(%cur, %original, %cut) : (i64,i64,i64) -> i64
    %lead = llvm.call @load_byte(%src, %zero) : (i64,i64) -> i64
    %ascii = arith.cmpi ult, %lead, %del : i64
    %result = llvm.call @insert_splice(%cur, %cut, %src, %len, %ascii) : (i64,i64,i64,i64,i1) -> i64
    %failed = arith.cmpi slt, %result, %zero : i64
    cf.cond_br %failed, ^out, ^record
  ^record:
    %activep = llvm.mlir.addressof @g_dot_active : !llvm.ptr
    %active = llvm.load %activep : !llvm.ptr -> i64
    %start = arith.subi %active, %two : i64
    %pos = arith.subi %cur, %start : i64
    %placed = llvm.call @store_u64(%entry, %zero, %pos) : (i64,i64,i64) -> i64
    %written = llvm.call @store_byte(%entry, %written_field, %len) : (i64,i64,i64) -> i64
    %removed = llvm.call @store_byte(%entry, %cut_field, %cut) : (i64,i64,i64) -> i64
    llvm.store %next, %countp : i64, !llvm.ptr
    cf.br ^out
  ^out:
    llvm.return %result : i64
  }

  llvm.func @insert_tab() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %col = llvm.call @column_at_cursor() : () -> i64
    %stop = llvm.call @get_tabstop() : () -> i64
    %mod = arith.remui %col, %stop : i64
    %n = arith.subi %stop, %mod : i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %spaces = llvm.alloca %n x i8 : (i64) -> !llvm.ptr
    %buf = llvm.ptrtoint %spaces : !llvm.ptr to i64
    %fill = llvm.call @memset(%buf, %c32, %n) : (i64,i64,i64) -> i64
    %rp = llvm.mlir.addressof @g_replace : !llvm.ptr
    %replace = llvm.load %rp : !llvm.ptr -> i64
    %replacing = arith.cmpi ne, %replace, %c0 : i64
    cf.cond_br %replacing, ^overwrite, ^insert
  ^overwrite:
    %replaced = llvm.call @insert_replace_scalar(%buf, %n) : (i64,i64) -> i64
    llvm.return %replaced : i64
  ^insert:
    %ascii = arith.constant true
    %result = llvm.call @insert_splice(%cur, %c0, %buf, %n, %ascii) : (i64,i64,i64,i64,i1) -> i64
    llvm.return %result : i64
  }

  llvm.func @backspace() -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %at_start = arith.cmpi eq, %cur, %zero : i64
    cf.cond_br %at_start, ^done, ^mode
  ^mode:
    %rp = llvm.mlir.addressof @g_replace : !llvm.ptr
    %replace = llvm.load %rp : !llvm.ptr -> i64
    %replacing = arith.cmpi ne, %replace, %zero : i64
    %activep = llvm.mlir.addressof @g_dot_active : !llvm.ptr
    %active = llvm.load %activep : !llvm.ptr -> i64
    cf.cond_br %replacing, ^check_replace, ^delete(%zero : i64)
  ^check_replace:
    %tag = arith.addi %cur, %two : i64
    %recording = arith.cmpi uge, %active, %two : i64
    %has_text = arith.cmpi ult, %active, %tag : i64
    %can_revert = arith.andi %recording, %has_text : i1
    cf.cond_br %can_revert, ^last, ^move_only
  ^move_only:
    %moved = llvm.call @move_left_insert() : () -> i64
    llvm.call @dot_insert_moved(%cur) : (i64) -> ()
    cf.br ^done
  ^last:
    %start = arith.subi %active, %two : i64
    %countp = llvm.mlir.addressof @g_replace_log_count : !llvm.ptr
    %count = llvm.load %countp : !llvm.ptr -> i64
    %empty = arith.cmpi eq, %count, %zero : i64
    cf.cond_br %empty, ^delete(%start : i64), ^check_tail
  ^check_tail:
    %width_field = llvm.mlir.constant(8 : i64) : i64
    %logp = llvm.mlir.addressof @g_replace_log : !llvm.ptr
    %base = llvm.load %logp : !llvm.ptr -> i64
    %i = arith.subi %count, %one : i64
    %off = llvm.call @replace_log_offset(%i) : (i64) -> i64
    %entry = arith.addi %base, %off : i64
    %pos = llvm.call @load_u64(%entry, %zero) : (i64,i64) -> i64
    %at = arith.addi %start, %pos : i64
    %written = llvm.call @load_byte(%entry, %width_field) : (i64,i64) -> i64
    %end = arith.addi %at, %written : i64
    %last_edit = arith.cmpi eq, %cur, %end : i64
    cf.cond_br %last_edit, ^restore, ^delete(%end : i64)
  ^restore:
    %cut_field = llvm.mlir.constant(9 : i64) : i64
    %bytes_field = llvm.mlir.constant(10 : i64) : i64
    %removed = llvm.call @load_byte(%entry, %cut_field) : (i64,i64) -> i64
    %bytes = arith.addi %entry, %bytes_field : i64
    %restored = llvm.call @pt_replace_range(%at, %written, %bytes, %removed) : (i64,i64,i64,i64) -> i64
    %restore_failed = arith.cmpi slt, %restored, %zero : i64
    cf.cond_br %restore_failed, ^error(%restored : i64), ^pop
  ^pop:
    llvm.store %i, %countp : i64, !llvm.ptr
    cf.br ^publish(%at : i64)
  ^delete(%floor: i64):
    %prev = llvm.call @utf8_prev_at(%cur, %floor) : (i64,i64) -> i64
    %len = arith.subi %cur, %prev : i64
    %lf = llvm.mlir.constant(10 : i64) : i64
    %byte = llvm.call @doc_byte_at(%prev) : (i64) -> i64
    %newline = arith.cmpi eq, %byte, %lf : i64
    cf.cond_br %newline, ^delete_line_break, ^delete_scalar
  ^delete_line_break:
    %joined = llvm.call @delete_core(%prev) : (i64) -> i64
    %join_failed = arith.cmpi slt, %joined, %zero : i64
    cf.cond_br %join_failed, ^error(%joined : i64), ^trim
  ^delete_scalar:
    // Delete the whole scalar in one splice, not one suffix shift per byte.
    %deleted = llvm.call @pt_replace_in_group(%prev, %len, %zero, %zero) : (i64,i64,i64,i64) -> i64
    %delete_failed = arith.cmpi slt, %deleted, %zero : i64
    cf.cond_br %delete_failed, ^error(%deleted : i64), ^trim
  ^trim:
    %boundary = arith.addi %prev, %two : i64
    %before_start = arith.cmpi ult, %boundary, %active : i64
    %kept = arith.select %before_start, %one, %active : i64
    llvm.store %kept, %activep : i64, !llvm.ptr
    cf.br ^publish(%prev : i64)
  ^publish(%cursor: i64):
    llvm.store %cursor, %curp : i64, !llvm.ptr
    %dirtyp = llvm.mlir.addressof @g_dirty : !llvm.ptr
    llvm.store %one, %dirtyp : i64, !llvm.ptr
    %invalidated = llvm.call @col_cache_invalidate() : () -> i64
    llvm.call @vertical_goal_reset() : () -> ()
    cf.br ^done
  ^error(%err: i64):
    %reported = llvm.call @edit_memory_error(%err) : (i64) -> i64
    llvm.return %reported : i64
  ^done:
    llvm.return %zero : i64
  }

  llvm.func internal @fill_replace_run(%dst: i64, %scalar: i64, %encoded: i64, %width: i64, %bytes: i64) {
    %one = llvm.mlir.constant(1 : i64) : i64
    %single_byte = arith.cmpi eq, %width, %one : i64
    cf.cond_br %single_byte, ^fill, ^copy
  ^fill:
    %filled = llvm.call @memset(%dst, %scalar, %bytes) : (i64,i64,i64) -> i64
    llvm.return
  ^copy:
    %first = llvm.call @memcpy(%dst, %encoded, %width) : (i64,i64,i64) -> i64
    llvm.call @copy_repeat(%dst, %width, %bytes) : (i64,i64,i64) -> ()
    llvm.return
  }

  llvm.mlir.global internal constant @s_replace_break("\0A\0A") : !llvm.array<2 x i8>

  // Validate the whole run before touching bytes or replacing the undo state.
  // Same-width replacements can overwrite in place: no LF moves or changes.
  llvm.func @replace_char(%scalar: i64, %count: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %four = llvm.mlir.constant(4 : i64) : i64
    %lf = arith.constant 10 : i64
    %cr = arith.constant 13 : i64
    %lf_key = arith.cmpi eq, %scalar, %lf : i64
    %cr_key = arith.cmpi eq, %scalar, %cr : i64
    %line_break = arith.ori %lf_key, %cr_key : i1
    %replacement = arith.select %line_break, %lf, %scalar : i64
    %space = llvm.mlir.constant(32 : i64) : i64
    %del = llvm.mlir.constant(127 : i64) : i64
    %same = arith.constant false
    %control = arith.cmpi slt, %scalar, %space : i64
    %delete = arith.cmpi eq, %scalar, %del : i64
    %invalid = arith.ori %control, %delete : i1
    cf.cond_br %line_break, ^range, ^check_scalar
  ^check_scalar:
    cf.cond_br %invalid, ^done(%zero : i64), ^range
  ^range:
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %row = llvm.call @current_line(%cur) : (i64) -> i64
    %end = llvm.call @line_end_offset(%row) : (i64) -> i64
    %available = arith.subi %end, %cur : i64
    %fits = arith.cmpi ule, %count, %available : i64
    cf.cond_br %fits, ^borrow, ^done(%zero : i64)
  ^borrow:
    %text = llvm.call @pt_borrow_text() : () -> i64
    cf.br ^scan(%cur, %count, %same : i64,i64,i1)
  ^scan(%pos: i64, %left: i64, %differs: i1):
    %complete = arith.cmpi eq, %left, %zero : i64
    cf.cond_br %complete, ^measured, ^check_end
  ^check_end:
    %past = arith.cmpi uge, %pos, %end : i64
    cf.cond_br %past, ^done(%zero : i64), ^decode
  ^decode:
    %addr = arith.addi %text, %pos : i64
    %limit = arith.subi %end, %pos : i64
    %decoded = llvm.call @utf8_decode(%addr, %limit) : (i64,i64) -> !llvm.struct<(i64,i64)>
    %old_scalar = llvm.extractvalue %decoded[0] : !llvm.struct<(i64,i64)>
    %consumed = llvm.extractvalue %decoded[1] : !llvm.struct<(i64,i64)>
    %different = arith.cmpi ne, %old_scalar, %replacement : i64
    %changed = arith.ori %differs, %different : i1
    %after = arith.addi %pos, %consumed : i64
    %remaining = arith.subi %left, %one : i64
    cf.br ^scan(%after, %remaining, %changed : i64,i64,i1)
  ^measured:
    %removed = arith.subi %pos, %cur : i64
    cf.cond_br %line_break, ^split_line, ^check_difference
  ^split_line:
    // Enter replaces the entire run with one line break. At an unterminated
    // EOF, a second LF keeps the newly empty row ahead of the EOF sentinel.
    %doclenp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %doclen = llvm.load %doclenp : !llvm.ptr -> i64
    %eof = arith.cmpi eq, %pos, %doclen : i64
    %extra = arith.extui %eof : i1 to i64
    %break_bytes = arith.addi %one, %extra : i64
    %break_literal = llvm.mlir.addressof @s_replace_break : !llvm.ptr
    %break_addr = llvm.ptrtoint %break_literal : !llvm.ptr to i64
    cf.br ^splice(%break_addr, %break_bytes, %one : i64,i64,i64)
  ^check_difference:
    cf.cond_br %differs, ^encode, ^unchanged
  ^unchanged:
    %last = llvm.call @utf8_prev_at(%pos, %cur) : (i64,i64) -> i64
    cf.br ^land(%last, %zero : i64,i64)
  ^encode:
    %unit = llvm.alloca %four x i8 : (i64) -> !llvm.ptr
    %encoded = llvm.ptrtoint %unit : !llvm.ptr to i64
    %width = llvm.call @key_utf8_encode(%scalar, %encoded) : (i64,i64) -> i64
    %bytes = arith.muli %width, %count : i64
    %last_delta = arith.subi %bytes, %width : i64
    %same_size = arith.cmpi eq, %removed, %bytes : i64
    cf.cond_br %same_size, ^snapshot, ^resize
  ^resize:
    %single = arith.cmpi eq, %count, %one : i64
    cf.cond_br %single, ^splice(%encoded, %bytes, %last_delta : i64,i64,i64), ^stage
  ^stage:
    %tmp = llvm.mlir.addressof @g_pt_io : !llvm.ptr
    %cap = llvm.mlir.addressof @g_pt_io_cap : !llvm.ptr
    %reserve = llvm.call @ensure_mapping(%tmp, %cap, %bytes) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %stage_failed = arith.cmpi slt, %reserve, %zero : i64
    cf.cond_br %stage_failed, ^memory(%reserve : i64), ^fill
  ^fill:
    %staged = llvm.load %tmp : !llvm.ptr -> i64
    llvm.call @fill_replace_run(%staged, %scalar, %encoded, %width, %bytes) : (i64,i64,i64,i64,i64) -> ()
    cf.br ^splice(%staged, %bytes, %last_delta : i64,i64,i64)
  ^snapshot:
    %saved = llvm.call @save_undo() : () -> i64
    %save_failed = arith.cmpi slt, %saved, %zero : i64
    cf.cond_br %save_failed, ^done(%saved : i64), ^overwrite
  ^overwrite:
    %dst = arith.addi %text, %cur : i64
    llvm.call @fill_replace_run(%dst, %scalar, %encoded, %width, %bytes) : (i64,i64,i64,i64,i64) -> ()
    %changed_doc = llvm.call @doc_mark_changed() : () -> i64
    cf.br ^record(%last_delta : i64)
  ^splice(%source: i64, %new_length: i64, %cursor_delta: i64):
    %preserve_rows = arith.constant false
    %result = llvm.call @pt_replace_with_undo(%cur, %removed, %source, %new_length, %preserve_rows) : (i64,i64,i64,i64,i1) -> i64
    %failed = arith.cmpi slt, %result, %zero : i64
    cf.cond_br %failed, ^memory(%result : i64), ^record(%cursor_delta : i64)
  ^record(%landing_delta: i64):
    %dirty = llvm.mlir.addressof @g_dirty : !llvm.ptr
    llvm.store %one, %dirty : i64, !llvm.ptr
    %kind = llvm.mlir.addressof @g_dot_kind : !llvm.ptr
    %replace_kind = llvm.mlir.constant(6 : i64) : i64
    llvm.store %replace_kind, %kind : i64, !llvm.ptr
    %countp = llvm.mlir.addressof @g_dot_count : !llvm.ptr
    llvm.store %count, %countp : i64, !llvm.ptr
    %scalarp = llvm.mlir.addressof @g_dot_argument : !llvm.ptr
    llvm.store %replacement, %scalarp : i64, !llvm.ptr
    %last_replaced = arith.addi %cur, %landing_delta : i64
    cf.br ^land(%last_replaced, %one : i64,i64)
  ^land(%cursor: i64, %edited: i64):
    llvm.store %cursor, %curp : i64, !llvm.ptr
    %cache = llvm.call @col_cache_invalidate() : () -> i64
    llvm.call @vertical_goal_reset() : () -> ()
    cf.br ^done(%edited : i64)
  ^memory(%error: i64):
    %reported = llvm.call @edit_memory_error(%error) : (i64) -> i64
    cf.br ^done(%reported : i64)
  ^done(%rc: i64):
    llvm.return %rc : i64
  }

  llvm.func @insert_key(%k: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c2 = llvm.mlir.constant(2 : i64) : i64
    %rowsp = llvm.mlir.addressof @g_rows : !llvm.ptr
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c9 = llvm.mlir.constant(9 : i64) : i64
    %c10 = llvm.mlir.constant(10 : i64) : i64
    %c13 = llvm.mlir.constant(13 : i64) : i64
    %c27 = llvm.mlir.constant(27 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %c127 = llvm.mlir.constant(127 : i64) : i64
    %k254 = llvm.mlir.constant(254 : i64) : i64
    %esc = arith.cmpi eq, %k, %c27 : i64
    cf.cond_br %esc, ^leave, ^check_motion
  ^check_motion:
    %first_motion = llvm.mlir.constant(246 : i64) : i64
    %motion_count = llvm.mlir.constant(8 : i64) : i64
    %motion_index = arith.subi %k, %first_motion : i64
    %motion = arith.cmpi ult, %motion_index, %motion_count : i64
    cf.cond_br %motion, ^move, ^n9
  ^n9:
    %del = arith.cmpi eq, %k, %k254 : i64
    cf.cond_br %del, ^delete, ^n10
  ^n10:
    %bs = arith.cmpi eq, %k, %c8 : i64
    %bs2 = arith.cmpi eq, %k, %c127 : i64
    %bsany = arith.ori %bs, %bs2 : i1
    cf.cond_br %bsany, ^back, ^n11
  ^n11:
    %tab = arith.cmpi eq, %k, %c9 : i64
    cf.cond_br %tab, ^tabb, ^n12
  ^n12:
    %nl = arith.cmpi eq, %k, %c13 : i64
    %nl2 = arith.cmpi eq, %k, %c10 : i64
    %nlany = arith.ori %nl, %nl2 : i1
    cf.cond_br %nlany, ^newline, ^n13
  ^n13:
    %printable = arith.cmpi uge, %k, %c32 : i64
    cf.cond_br %printable, ^text, ^done

  ^leave:
    %l = llvm.call @leave_insert() : () -> i64
    llvm.return %l : i64
  ^move:
    %motion_cp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %before = llvm.load %motion_cp : !llvm.ptr -> i64
    cf.switch %k : i64, [
      default: ^end,
      246: ^pageup,
      247: ^pagedown,
      248: ^upb,
      249: ^downb,
      250: ^rightb,
      251: ^leftb,
      252: ^home
    ]
  ^upb:
    %u = llvm.call @move_up() : () -> i64
    cf.br ^motion_done
  ^downb:
    %d = llvm.call @move_down() : () -> i64
    cf.br ^motion_done
  ^rightb:
    %r = llvm.call @move_right_insert() : () -> i64
    cf.br ^motion_done
  ^leftb:
    %l2 = llvm.call @move_left_insert() : () -> i64
    cf.br ^motion_done
  ^pageup:
    %rows = llvm.load %rowsp : !llvm.ptr -> i64
    %tr = arith.subi %rows, %c2 : i64
    %neg = arith.subi %c0, %tr : i64
    %pm = llvm.call @page_move(%neg) : (i64) -> i64
    cf.br ^motion_done
  ^pagedown:
    %rows2 = llvm.load %rowsp : !llvm.ptr -> i64
    %tr2 = arith.subi %rows2, %c2 : i64
    %pm2 = llvm.call @page_move(%tr2) : (i64) -> i64
    cf.br ^motion_done
  ^home:
    %h = llvm.call @line_start_core() : () -> i64
    cf.br ^motion_done
  ^end:
    %e = llvm.call @line_end_core() : () -> i64
    cf.br ^motion_done
  ^motion_done:
    llvm.call @dot_insert_moved(%before) : (i64) -> ()
    cf.br ^done
  ^delete:
    %dc = llvm.call @delete_char() : () -> i64
    llvm.return %dc : i64
  ^back:
    %bs3 = llvm.call @backspace() : () -> i64
    llvm.return %bs3 : i64
  ^tabb:
    %tb = llvm.call @insert_tab() : () -> i64
    llvm.return %tb : i64
  ^newline:
    cf.br ^text_ins(%c10 : i64)
  ^text:
    %rpp = llvm.mlir.addressof @g_replace : !llvm.ptr
    %rpv = llvm.load %rpp : !llvm.ptr -> i64
    %isrep = arith.cmpi ne, %rpv, %c0 : i64
    cf.cond_br %isrep, ^replace, ^text_ins(%k : i64)
  ^replace:
    %slot = llvm.alloca %c1 x i8 : (i64) -> !llvm.ptr
    %replacement = llvm.trunc %k : i64 to i8
    llvm.store %replacement, %slot : i8, !llvm.ptr
    %src = llvm.ptrtoint %slot : !llvm.ptr to i64
    %replaced = llvm.call @insert_replace_scalar(%src, %c1) : (i64,i64) -> i64
    llvm.return %replaced : i64
  ^text_ins(%byte: i64):
    %insert_cp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %start = llvm.load %insert_cp : !llvm.ptr -> i64
    %after = arith.constant false
    %inline = arith.constant true
    %ins = llvm.call @insert_byte(%start, %byte, %after, %inline) : (i64,i64,i1,i1) -> i64
    %failed = arith.cmpi slt, %ins, %c0 : i64
    cf.cond_br %failed, ^insert_error, ^record
  ^insert_error:
    llvm.return %ins : i64
  ^record:
    llvm.call @dot_record_insert(%start) : (i64) -> ()
    llvm.call @vertical_goal_reset() : () -> ()
    cf.br ^done
  ^done:
    llvm.return %c0 : i64
  }

