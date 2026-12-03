// Active document: contiguous bytes and a sorted array of absolute LF offsets.
// An empty document needs neither mapping. Offsets and positions are bytes.

  llvm.func internal @pt_nl_lower(%arr: i64, %cnt: i64, %val: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %base = llvm.inttoptr %arr : i64 to !llvm.ptr
    %empty = arith.cmpi eq, %cnt, %zero : i64
    cf.cond_br %empty, ^done(%zero : i64), ^tail
  ^tail:
    // The final delimiter and the unterminated line after it need no search.
    %last = arith.subi %cnt, %one : i64
    %lastp = llvm.getelementptr %base[%last] : (!llvm.ptr, i64) -> !llvm.ptr, i64
    %last_lf = llvm.load %lastp : !llvm.ptr -> i64
    %before_last = arith.cmpi ult, %val, %last_lf : i64
    %past_last = arith.cmpi ult, %last_lf, %val : i64
    %tail_rank = arith.select %past_last, %cnt, %last : i64
    cf.cond_br %before_last, ^loop(%zero, %last : i64, i64), ^done(%tail_rank : i64)
  ^loop(%lo: i64, %hi: i64):
    %more = arith.cmpi ult, %lo, %hi : i64
    cf.cond_br %more, ^probe, ^done(%lo : i64)
  ^probe:
    %span = arith.subi %hi, %lo : i64
    %half = arith.shrui %span, %one : i64
    %mid = arith.addi %lo, %half : i64
    %p = llvm.getelementptr %base[%mid] : (!llvm.ptr, i64) -> !llvm.ptr, i64
    %lf = llvm.load %p : !llvm.ptr -> i64
    %earlier = arith.cmpi ult, %lf, %val : i64
    %next = arith.addi %mid, %one : i64
    cf.cond_br %earlier, ^loop(%next, %hi : i64, i64), ^loop(%lo, %mid : i64, i64)
  ^done(%rank: i64):
    llvm.return %rank : i64
  }

  // Count ahead when suffix entries must move or the worst case would not
  // fit. Otherwise return the old count and let the indexing pass count.
  llvm.func internal @pt_reserve_nl(%slot: !llvm.ptr, %cap: !llvm.ptr, %count: i64,
                                   %ptr: i64, %len: i64, %exact: i1) -> i64 {
    %zero = arith.constant 0 : i64
    %eight = llvm.mlir.constant(8 : i64) : i64
    %capacity = llvm.load %cap : !llvm.ptr -> i64
    %entries = arith.divui %capacity, %eight : i64
    %free = arith.subi %entries, %count : i64
    %enough = arith.cmpi ule, %len, %free : i64
    %true = arith.constant true
    %can_defer_count = arith.xori %exact, %true : i1
    %skip_scan = arith.andi %can_defer_count, %enough : i1
    cf.cond_br %skip_scan, ^done(%count : i64), ^reserve
  ^reserve:
    %added = llvm.call @count_lf(%ptr, %len) : (i64, i64) -> i64
    %total = arith.addi %count, %added : i64
    %need = arith.muli %total, %eight : i64
    %r = llvm.call @ensure_mapping(%slot, %cap, %need) : (!llvm.ptr, !llvm.ptr, i64) -> i64
    %failed = arith.cmpi slt, %r, %zero : i64
    %result_count = arith.select %failed, %r, %total : i64
    cf.br ^done(%result_count : i64)
  ^done(%result: i64):
    llvm.return %result : i64
  }

  llvm.func internal @pt_index_nl(%arr: i64, %cnt: i64, %ptr: i64, %base: i64, %len: i64) -> i64 {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %width = arith.constant 16 : i64
    %zero_bits = arith.constant 0 : i16
    %one_bit = arith.constant 1 : i16
    %needles = llvm.mlir.constant(dense<10> : vector<16xi8>) : vector<16xi8>
    cf.br ^block(%zero, %cnt : i64, i64)
  ^block(%offset: i64, %count: i64):
    %left = arith.subi %len, %offset : i64
    %full = arith.cmpi uge, %left, %width : i64
    cf.cond_br %full, ^load, ^tail(%offset, %count : i64, i64)
  ^load:
    %mask = llvm.call @byte_match_mask(%ptr, %offset, %needles) : (i64,i64,vector<16xi8>) -> i16
    %origin = arith.addi %base, %offset : i64
    %next_block = arith.addi %offset, %width : i64
    cf.br ^hits(%mask, %count : i16, i64)
  ^hits(%bits: i16, %slot: i64):
    %empty = arith.cmpi eq, %bits, %zero_bits : i16
    cf.cond_br %empty, ^block(%next_block, %slot : i64, i64), ^record
  ^record:
    %first = "llvm.intr.cttz"(%bits) <{is_zero_poison = true}> : (i16) -> i16
    %lane = arith.extui %first : i16 to i64
    %newline = arith.addi %origin, %lane : i64
    %written = llvm.call @store_u64(%arr, %slot, %newline) : (i64,i64,i64) -> i64
    %minus_one = arith.subi %bits, %one_bit : i16
    %rest = arith.andi %bits, %minus_one : i16
    %next_slot = arith.addi %slot, %one : i64
    cf.br ^hits(%rest, %next_slot : i16, i64)
  ^tail(%i: i64, %tail_count: i64):
    %remaining = arith.subi %len, %i : i64
    %start = arith.addi %ptr, %i : i64
    %lf = llvm.call @find_lf(%start, %remaining) : (i64, i64) -> i64
    %found = arith.cmpi ult, %lf, %remaining : i64
    cf.cond_br %found, ^tail_record, ^out
  ^tail_record:
    %local = arith.addi %i, %lf : i64
    %absolute = arith.addi %base, %local : i64
    %tail_store = llvm.call @store_u64(%arr, %tail_count, %absolute) : (i64,i64,i64) -> i64
    %after = arith.addi %local, %one : i64
    %tail_next = arith.addi %tail_count, %one : i64
    cf.br ^tail(%after, %tail_next : i64, i64)
  ^out:
    llvm.return %tail_count : i64
  }

  llvm.func internal @pt_publish_edit(%length: i64, %lines: i64) -> i64 {
    %lenp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %countp = llvm.mlir.addressof @g_doc_nl_count : !llvm.ptr
    llvm.store %length, %lenp : i64, !llvm.ptr
    llvm.store %lines, %countp : i64, !llvm.ptr
    %changed = llvm.call @doc_publish_change() : () -> i64
    llvm.return %changed : i64
  }

  // Shift only the affected tail of the sorted absolute newline offsets.
  // Copy backward when it moves to higher slots; otherwise copy forward.
  llvm.func internal @pt_shift_nl(%index: i64, %first: i64, %end: i64, %to: i64, %delta: i64) {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %minus_one = llvm.mlir.constant(-1 : i64) : i64
    %base = llvm.inttoptr %index : i64 to !llvm.ptr
    %remaining = arith.subi %end, %first : i64
    %backwards = arith.cmpi ugt, %to, %first : i64
    %step = arith.select %backwards, %minus_one, %one : i64
    %last = arith.subi %end, %one : i64
    %start = arith.select %backwards, %last, %first : i64
    %shift = arith.subi %to, %first : i64
    %same_slots = arith.cmpi eq, %shift, %zero : i64
    %same_offsets = arith.cmpi eq, %delta, %zero : i64
    %unchanged = arith.andi %same_slots, %same_offsets : i1
    cf.cond_br %unchanged, ^out, ^loop(%start, %remaining : i64, i64)
  ^loop(%i: i64, %left: i64):
    %done = arith.cmpi eq, %left, %zero : i64
    cf.cond_br %done, ^out, ^move
  ^move:
    %j = arith.addi %i, %shift : i64
    %src = llvm.getelementptr %base[%i] : (!llvm.ptr, i64) -> !llvm.ptr, i64
    %dst = llvm.getelementptr %base[%j] : (!llvm.ptr, i64) -> !llvm.ptr, i64
    %pos = llvm.load %src : !llvm.ptr -> i64
    %adjusted = arith.addi %pos, %delta : i64
    llvm.store %adjusted, %dst : i64, !llvm.ptr
    %next = arith.addi %i, %step : i64
    %rest = arith.subi %left, %one : i64
    cf.br ^loop(%next, %rest : i64, i64)
  ^out:
    llvm.return
  }

  llvm.func @doc_mark_changed() -> i64 {
    llvm.call @syntax_forget_document() : () -> ()
    %changed = llvm.call @doc_publish_change() : () -> i64
    llvm.return %changed : i64
  }

  llvm.func internal @doc_publish_change() -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %sd = llvm.mlir.addressof @g_syntax_dirty : !llvm.ptr
    llvm.store %one, %sd : i64, !llvm.ptr
    %lvp = llvm.mlir.addressof @g_lsp_version : !llvm.ptr
    %lv = llvm.load %lvp : !llvm.ptr -> i64
    %nlv = arith.addi %lv, %one : i64
    llvm.store %nlv, %lvp : i64, !llvm.ptr
    llvm.return %z : i64
  }

  llvm.func internal @pt_reserve_text(%len: i64) -> i64 {
    %data = llvm.mlir.addressof @g_doc_text : !llvm.ptr
    %cap = llvm.mlir.addressof @g_doc_text_cap : !llvm.ptr
    %result = llvm.call @ensure_mapping(%data, %cap, %len) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    llvm.return %result : i64
  }

  // Splice a clamped byte range. The source must not alias the live mappings.
  // Reserve both mappings before changing bytes, newline offsets, or counts.
  llvm.func @pt_replace_range(%off: i64, %removed: i64, %src: i64, %inserted: i64) -> i64 {
    %preserve_rows = arith.constant false
    %result = llvm.call @pt_splice(%off, %removed, %src, %inserted, %preserve_rows, %preserve_rows, %preserve_rows, %preserve_rows) : (i64,i64,i64,i64,i1,i1,i1,i1) -> i64
    llvm.return %result : i64
  }

  // A one-shot splice commits an undo point only once the edit can proceed.
  llvm.func internal @pt_replace_with_undo(%off: i64, %removed: i64, %src: i64, %inserted: i64, %preserve_rows: i1) -> i64 {
    %snapshot = arith.constant true
    %inline = arith.constant false
    %result = llvm.call @pt_splice(%off, %removed, %src, %inserted, %preserve_rows, %snapshot, %inline, %inline) : (i64,i64,i64,i64,i1,i1,i1,i1) -> i64
    llvm.return %result : i64
  }

  llvm.func internal @pt_replace_in_group(%off: i64, %removed: i64, %src: i64, %inserted: i64) -> i64 {
    %no = arith.constant false
    %grouped = arith.constant true
    %result = llvm.call @pt_splice(%off, %removed, %src, %inserted, %no, %grouped, %grouped, %no) : (i64,i64,i64,i64,i1,i1,i1,i1) -> i64
    llvm.return %result : i64
  }

  llvm.func internal @pt_splice(%off: i64, %removed: i64, %src: i64, %inserted: i64, %preserve_rows: i1, %snapshot: i1, %grouped: i1, %inline: i1) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %dlp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %doclen = llvm.load %dlp : !llvm.ptr -> i64
    %nonnegative = arith.maxsi %off, %zero : i64
    %start = arith.minui %nonnegative, %doclen : i64
    %available = arith.subi %doclen, %start : i64
    %cut = arith.minui %removed, %available : i64
    %either = arith.ori %cut, %inserted : i64
    %empty = arith.cmpi eq, %either, %zero : i64
    cf.cond_br %empty, ^done(%zero : i64), ^edit
  ^edit:
    %end = arith.addi %start, %cut : i64
    %nlp = llvm.mlir.addressof @g_doc_nl : !llvm.ptr
    %countp = llvm.mlir.addressof @g_doc_nl_count : !llvm.ptr
    %count = llvm.load %countp : !llvm.ptr -> i64
    %index = llvm.load %nlp : !llvm.ptr -> i64
    %append = arith.cmpi eq, %start, %doclen : i64
    cf.cond_br %append, ^space(%count, %count : i64, i64), ^find_first
  ^find_first:
    %first = llvm.call @pt_nl_lower(%index, %count, %start) : (i64, i64, i64) -> i64
    %tail = arith.cmpi eq, %end, %doclen : i64
    cf.cond_br %tail, ^space(%first, %count : i64, i64), ^check_cut
  ^check_cut:
    %no_cut = arith.cmpi eq, %cut, %zero : i64
    cf.cond_br %no_cut, ^space(%first, %first : i64, i64), ^find_end
  ^find_end:
    %after = llvm.call @pt_nl_lower(%index, %count, %end) : (i64, i64, i64) -> i64
    cf.br ^space(%first, %after : i64, i64)
  ^space(%first_nl: i64, %after_nl: i64):
    %tail_nl = arith.subi %count, %after_nl : i64
    %kept_nl = arith.addi %first_nl, %tail_nl : i64
    %pure_delete = arith.cmpi eq, %inserted, %zero : i64
    %has_tail_nl = arith.cmpi ne, %tail_nl, %zero : i64
    cf.cond_br %pure_delete, ^text_space(%kept_nl : i64), ^reserve_index
  ^reserve_index:
    %nlcap = llvm.mlir.addressof @g_doc_nl_cap : !llvm.ptr
    %nr = llvm.call @pt_reserve_nl(%nlp, %nlcap, %kept_nl, %src, %inserted, %has_tail_nl) : (!llvm.ptr, !llvm.ptr, i64, i64, i64, i1) -> i64
    %index_bad = arith.cmpi slt, %nr, %zero : i64
    cf.cond_br %index_bad, ^done(%nr : i64), ^text_space(%nr : i64)
  ^text_space(%reserved: i64):
    %datap = llvm.mlir.addressof @g_doc_text : !llvm.ptr
    %kept_bytes = arith.subi %doclen, %cut : i64
    %newlen = arith.addi %kept_bytes, %inserted : i64
    %grows = arith.cmpi ugt, %inserted, %cut : i64
    cf.cond_br %grows, ^reserve_data, ^ready
  ^reserve_data:
    %r = llvm.call @pt_reserve_text(%newlen) : (i64) -> i64
    %data_bad = arith.cmpi slt, %r, %zero : i64
    cf.cond_br %data_bad, ^done(%r : i64), ^ready
  ^ready:
    cf.cond_br %snapshot, ^check_group, ^shift
  ^check_group:
    %group = llvm.mlir.addressof @g_insert_group : !llvm.ptr
    %active = llvm.load %group : !llvm.ptr -> i64
    %started = arith.cmpi ne, %active, %zero : i64
    %skip_snapshot = arith.andi %grouped, %started : i1
    cf.cond_br %skip_snapshot, ^shift, ^reserve_history
  ^reserve_history:
    %undo_space = llvm.call @history_reserve() : () -> i64
    %undo_bad = arith.cmpi slt, %undo_space, %zero : i64
    cf.cond_br %undo_bad, ^done(%undo_space : i64), ^save_history
  ^save_history:
    llvm.call @history_capture_reserved() : () -> ()
    cf.cond_br %grouped, ^open_group, ^shift
  ^open_group:
    %one = llvm.mlir.constant(1 : i64) : i64
    llvm.store %one, %group : i64, !llvm.ptr
    cf.br ^shift
  ^shift:
    %touches_eof = arith.cmpi eq, %end, %doclen : i64
    cf.cond_br %touches_eof, ^capture_tail, ^write(%zero : i64)
  ^capture_tail:
    %old_count = llvm.call @real_line_count() : () -> i64
    cf.br ^write(%old_count : i64)
  ^write(%old_tail_count: i64):
    %data = llvm.load %datap : !llvm.ptr -> i64
    llvm.call @syntax_note_splice(%start, %end, %src, %inserted, %doclen, %newlen) : (i64,i64,i64,i64,i64,i64) -> ()
    %dst = arith.addi %data, %start : i64
    %delta = arith.subi %inserted, %cut : i64
    %same_size = arith.cmpi eq, %delta, %zero : i64
    %skip_move = arith.ori %same_size, %touches_eof : i1
    cf.cond_br %skip_move, ^rewrite, ^move_tail
  ^move_tail:
    %tail_src = arith.addi %data, %end : i64
    %tail_len = arith.subi %doclen, %end : i64
    %tail_dst = arith.addi %dst, %inserted : i64
    %moved = llvm.call @memmove(%tail_dst, %tail_src, %tail_len) : (i64, i64, i64) -> i64
    cf.br ^rewrite
  ^rewrite:
    %new_index = llvm.load %nlp : !llvm.ptr -> i64
    %reserved_newlines = arith.subi %reserved, %kept_nl : i64
    %to = arith.addi %first_nl, %reserved_newlines : i64
    llvm.call @pt_shift_nl(%new_index, %after_nl, %count, %to, %delta) : (i64, i64, i64, i64, i64) -> ()
    cf.cond_br %pure_delete, ^publish(%kept_nl : i64), ^copy
  ^copy:
    %copied = llvm.call @memcpy(%dst, %src, %inserted) : (i64, i64, i64) -> i64
    %no_newlines = arith.cmpi eq, %reserved_newlines, %zero : i64
    %skip_index = arith.andi %has_tail_nl, %no_newlines : i1
    cf.cond_br %skip_index, ^publish(%kept_nl : i64), ^index_new
  ^index_new:
    %after_inserted = llvm.call @pt_index_nl(%new_index, %first_nl, %src, %start, %inserted) : (i64, i64, i64, i64, i64) -> i64
    %new_count = arith.addi %after_inserted, %tail_nl : i64
    cf.br ^publish(%new_count : i64)
  ^publish(%lines: i64):
    %published = llvm.call @pt_publish_edit(%newlen, %lines) : (i64, i64) -> i64
    %after_added = arith.subi %lines, %tail_nl : i64
    %added = arith.subi %after_added, %first_nl : i64
    llvm.call @fold_splice(%first_nl, %after_nl, %added, %start, %inserted, %preserve_rows, %old_tail_count, %inline) : (i64, i64, i64, i64, i64, i1, i64, i1) -> ()
    cf.br ^done(%published : i64)
  ^done(%result: i64):
    llvm.return %result : i64
  }

  llvm.func @pt_delete(%off: i64, %len: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %result = llvm.call @pt_replace_range(%off, %len, %zero, %zero) : (i64, i64, i64, i64) -> i64
    llvm.return %result : i64
  }

  llvm.func @pt_insert(%off: i64, %src: i64, %len: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %result = llvm.call @pt_replace_range(%off, %zero, %src, %len) : (i64, i64, i64, i64) -> i64
    llvm.return %result : i64
  }

  llvm.func internal @pt_insert_byte(%off: i64, %ch: i64, %inline: i1) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %slot = llvm.alloca %one x i8 : (i64) -> !llvm.ptr
    %byte = llvm.trunc %ch : i64 to i8
    llvm.store %byte, %slot : i8, !llvm.ptr
    %src = llvm.ptrtoint %slot : !llvm.ptr to i64
    %zero = llvm.mlir.constant(0 : i64) : i64
    %no = arith.constant false
    %grouped = arith.constant true
    %r = llvm.call @pt_splice(%off, %zero, %src, %one, %no, %grouped, %grouped, %inline) : (i64,i64,i64,i64,i1,i1,i1,i1) -> i64
    llvm.return %r : i64
  }

  // Borrow the contiguous bytes until the next document mutation.
  llvm.func internal @pt_borrow_text() -> i64 {
    %p = llvm.mlir.addressof @g_doc_text : !llvm.ptr
    %base = llvm.load %p : !llvm.ptr -> i64
    llvm.return %base : i64
  }

  llvm.func @pt_byte_at(%off: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %dlp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %len = llvm.load %dlp : !llvm.ptr -> i64
    %in_bounds = arith.cmpi ult, %off, %len : i64
    cf.cond_br %in_bounds, ^read, ^out(%zero : i64)
  ^read:
    %base = llvm.call @pt_borrow_text() : () -> i64
    %byte = llvm.call @load_byte(%base, %off) : (i64, i64) -> i64
    cf.br ^out(%byte : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  llvm.func @pt_copy_range(%off: i64, %dst: i64, %len: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %dlp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %doclen = llvm.load %dlp : !llvm.ptr -> i64
    %in_bounds = arith.cmpi ult, %off, %doclen : i64
    cf.cond_br %in_bounds, ^limit, ^out
  ^limit:
    %available = arith.subi %doclen, %off : i64
    %take = arith.minui %len, %available : i64
    %nonempty = arith.cmpi ne, %take, %zero : i64
    cf.cond_br %nonempty, ^copy, ^out
  ^copy:
    %base = llvm.call @pt_borrow_text() : () -> i64
    %src = arith.addi %base, %off : i64
    %copied = llvm.call @memcpy(%dst, %src, %take) : (i64, i64, i64) -> i64
    cf.br ^out
  ^out:
    llvm.return %zero : i64
  }

  llvm.func @pt_line_start(%line: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %first = arith.cmpi eq, %line, %zero : i64
    cf.cond_br %first, ^done(%zero : i64), ^bound
  ^bound:
    %countp = llvm.mlir.addressof @g_doc_nl_count : !llvm.ptr
    %count = llvm.load %countp : !llvm.ptr -> i64
    %exists = arith.cmpi ule, %line, %count : i64
    cf.cond_br %exists, ^lookup, ^eof
  ^lookup:
    %nlp = llvm.mlir.addressof @g_doc_nl : !llvm.ptr
    %index = llvm.load %nlp : !llvm.ptr -> i64
    %array = llvm.inttoptr %index : i64 to !llvm.ptr
    %previous = arith.subi %line, %one : i64
    %slot = llvm.getelementptr %array[%previous] : (!llvm.ptr, i64) -> !llvm.ptr, i64
    %lf = llvm.load %slot : !llvm.ptr -> i64
    %start = arith.addi %lf, %one : i64
    cf.br ^done(%start : i64)
  ^eof:
    %dlp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %len = llvm.load %dlp : !llvm.ptr -> i64
    cf.br ^done(%len : i64)
  ^done(%offset: i64):
    llvm.return %offset : i64
  }

  llvm.func @pt_line_of_offset(%off: i64) -> i64 {
    %dlp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %len = llvm.load %dlp : !llvm.ptr -> i64
    %countp = llvm.mlir.addressof @g_doc_nl_count : !llvm.ptr
    %count = llvm.load %countp : !llvm.ptr -> i64
    %eof = arith.cmpi uge, %off, %len : i64
    cf.cond_br %eof, ^done(%count : i64), ^rank
  ^rank:
    %nlp = llvm.mlir.addressof @g_doc_nl : !llvm.ptr
    %index = llvm.load %nlp : !llvm.ptr -> i64
    %line = llvm.call @pt_nl_lower(%index, %count, %off) : (i64, i64, i64) -> i64
    cf.br ^done(%line : i64)
  ^done(%result: i64):
    llvm.return %result : i64
  }

  llvm.func @pt_line_count() -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %countp = llvm.mlir.addressof @g_doc_nl_count : !llvm.ptr
    %count = llvm.load %countp : !llvm.ptr -> i64
    %lines = arith.addi %count, %one : i64
    llvm.return %lines : i64
  }

  // LSP recognizes LF, CRLF, and bare CR, independently of editor rows.
  // Borrow the editor index unless bare CR actually adds logical lines.
  llvm.mlir.global internal @g_lsp_index_number(0 : i64) : i64
  llvm.mlir.global internal @g_lsp_index_version(0 : i64) : i64
  llvm.mlir.global internal @g_lsp_index_count(0 : i64) : i64
  llvm.mlir.global internal @g_lsp_index_data(0 : i64) : i64
  llvm.mlir.global internal @g_lsp_index_cap(0 : i64) : i64

  llvm.func internal @pt_bare_cr(%data: i64, %len: i64, %start: i64) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %cr = llvm.mlir.constant(13 : i64) : i64
    %lf = llvm.mlir.constant(10 : i64) : i64
    cf.br ^scan(%start : i64)
  ^scan(%p: i64):
    %found = llvm.call @scan_byte_to(%data, %p, %len, %cr) : (i64,i64,i64,i64) -> i64
    %next = arith.addi %found, %one : i64
    %inside = arith.cmpi ult, %next, %len : i64
    cf.cond_br %inside, ^check, ^out
  ^check:
    %byte = llvm.call @load_byte(%data, %next) : (i64,i64) -> i64
    %paired = arith.cmpi eq, %byte, %lf : i64
    %after = arith.addi %next, %one : i64
    cf.cond_br %paired, ^scan(%after : i64), ^out
  ^out:
    llvm.return %found : i64
  }

  // Geometry is (text length, delimiter index, delimiter count). A negative
  // count means indexing failed. The single scratch index holds no buffer data.
  llvm.func internal @pt_lsp_geometry(%slot: i64) -> !llvm.struct<(i64,i64,i64)> {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %eight = llvm.mlir.constant(8 : i64) : i64
    %c16 = llvm.mlir.constant(16 : i64) : i64
    %cbp = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %current = llvm.load %cbp : !llvm.ptr -> i64
    %active = arith.cmpi eq, %slot, %current : i64
    %number = llvm.call @buf_get(%slot, %c16) : (i64,i64) -> i64
    cf.cond_br %active, ^live, ^stored
  ^live:
    %lp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %dl = llvm.load %lp : !llvm.ptr -> i64
    %data = llvm.call @pt_borrow_text() : () -> i64
    %np = llvm.mlir.addressof @g_doc_nl : !llvm.ptr
    %nc = llvm.mlir.addressof @g_doc_nl_count : !llvm.ptr
    %index = llvm.load %np : !llvm.ptr -> i64
    %n = llvm.load %nc : !llvm.ptr -> i64
    %vp = llvm.mlir.addressof @g_lsp_version : !llvm.ptr
    %v = llvm.load %vp : !llvm.ptr -> i64
    cf.br ^select(%data, %dl, %index, %n, %v : i64,i64,i64,i64,i64)
  ^stored:
    %c48 = llvm.mlir.constant(48 : i64) : i64
    %c56 = llvm.mlir.constant(56 : i64) : i64
    %c72 = llvm.mlir.constant(72 : i64) : i64
    %c88 = llvm.mlir.constant(88 : i64) : i64
    %c440 = llvm.mlir.constant(440 : i64) : i64
    %stored_len = llvm.call @buf_get(%slot, %c48) : (i64,i64) -> i64
    %stored_text = llvm.call @buf_get(%slot, %c56) : (i64,i64) -> i64
    %stored_index = llvm.call @buf_get(%slot, %c72) : (i64,i64) -> i64
    %stored_count = llvm.call @buf_get(%slot, %c88) : (i64,i64) -> i64
    %stored_version = llvm.call @buf_get(%slot, %c440) : (i64,i64) -> i64
    cf.br ^select(%stored_text, %stored_len, %stored_index, %stored_count, %stored_version : i64,i64,i64,i64,i64)
  ^select(%text: i64, %len: i64, %lf_index: i64, %lf_count: i64, %version: i64):
    %keyp = llvm.mlir.addressof @g_lsp_index_number : !llvm.ptr
    %saved_key = llvm.load %keyp : !llvm.ptr -> i64
    %epochp = llvm.mlir.addressof @g_lsp_index_version : !llvm.ptr
    %saved_epoch = llvm.load %epochp : !llvm.ptr -> i64
    %countp = llvm.mlir.addressof @g_lsp_index_count : !llvm.ptr
    %scratchp = llvm.mlir.addressof @g_lsp_index_data : !llvm.ptr
    %same_key = arith.cmpi eq, %number, %saved_key : i64
    %same_epoch = arith.cmpi eq, %version, %saved_epoch : i64
    %fresh = arith.andi %same_key, %same_epoch : i1
    cf.cond_br %fresh, ^cached, ^first_cr
  ^first_cr:
    %first = llvm.call @pt_bare_cr(%text, %len, %zero) : (i64,i64,i64) -> i64
    %plain = arith.cmpi eq, %first, %len : i64
    cf.cond_br %plain, ^publish(%zero : i64), ^count(%first, %one : i64,i64)
  ^count(%cr: i64, %count: i64):
    %next = arith.addi %cr, %one : i64
    %after = llvm.call @pt_bare_cr(%text, %len, %next) : (i64,i64,i64) -> i64
    %last = arith.cmpi eq, %after, %len : i64
    %inc = arith.addi %count, %one : i64
    cf.cond_br %last, ^reserve, ^count(%after, %inc : i64,i64)
  ^reserve:
    %total = arith.addi %count, %lf_count : i64
    %bytes = arith.muli %total, %eight : i64
    %capp = llvm.mlir.addressof @g_lsp_index_cap : !llvm.ptr
    %reserved = llvm.call @ensure_mapping(%scratchp, %capp, %bytes) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %failed = arith.cmpi slt, %reserved, %zero : i64
    cf.cond_br %failed, ^out(%zero, %reserved : i64,i64), ^ready
  ^ready:
    %dest = llvm.load %scratchp : !llvm.ptr -> i64
    cf.br ^merge(%zero, %first, %zero : i64,i64,i64)
  ^merge(%lf_pos: i64, %cr_pos: i64, %out_pos: i64):
    %more_lf = arith.cmpi ult, %lf_pos, %lf_count : i64
    cf.cond_br %more_lf, ^compare, ^check_cr
  ^compare:
    %lf = llvm.call @load_u64(%lf_index, %lf_pos) : (i64,i64) -> i64
    %lf_first = arith.cmpi ult, %lf, %cr_pos : i64
    cf.cond_br %lf_first, ^take_lf, ^take_cr
  ^check_cr:
    %more_cr = arith.cmpi ult, %cr_pos, %len : i64
    cf.cond_br %more_cr, ^take_cr, ^publish(%total : i64)
  ^take_lf:
    %l = llvm.call @store_u64(%dest, %out_pos, %lf) : (i64,i64,i64) -> i64
    %lf_next = arith.addi %lf_pos, %one : i64
    %lout = arith.addi %out_pos, %one : i64
    cf.br ^merge(%lf_next, %cr_pos, %lout : i64,i64,i64)
  ^take_cr:
    %r = llvm.call @store_u64(%dest, %out_pos, %cr_pos) : (i64,i64,i64) -> i64
    %from = arith.addi %cr_pos, %one : i64
    %cr_next = llvm.call @pt_bare_cr(%text, %len, %from) : (i64,i64,i64) -> i64
    %rout = arith.addi %out_pos, %one : i64
    cf.br ^merge(%lf_pos, %cr_next, %rout : i64,i64,i64)
  ^publish(%new_count: i64):
    llvm.store %new_count, %countp : i64, !llvm.ptr
    llvm.store %number, %keyp : i64, !llvm.ptr
    llvm.store %version, %epochp : i64, !llvm.ptr
    cf.br ^cached
  ^cached:
    %extra = llvm.load %countp : !llvm.ptr -> i64
    %borrow = arith.cmpi eq, %extra, %zero : i64
    cf.cond_br %borrow, ^out(%lf_index, %lf_count : i64,i64), ^extended
  ^extended:
    %combined = llvm.load %scratchp : !llvm.ptr -> i64
    cf.br ^out(%combined, %extra : i64,i64)
  ^out(%array: i64, %length: i64):
    %undef = llvm.mlir.undef : !llvm.struct<(i64,i64,i64)>
    %p0 = llvm.insertvalue %len, %undef[0] : !llvm.struct<(i64,i64,i64)>
    %p1 = llvm.insertvalue %array, %p0[1] : !llvm.struct<(i64,i64,i64)>
    %p2 = llvm.insertvalue %length, %p1[2] : !llvm.struct<(i64,i64,i64)>
    llvm.return %p2 : !llvm.struct<(i64,i64,i64)>
  }

  llvm.func internal @pt_lsp_start(%index: i64, %line: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %first = arith.cmpi eq, %line, %zero : i64
    cf.cond_br %first, ^out(%zero : i64), ^lookup
  ^lookup:
    %prev = arith.subi %line, %one : i64
    %delimiter = llvm.call @load_u64(%index, %prev) : (i64,i64) -> i64
    %start = arith.addi %delimiter, %one : i64
    cf.br ^out(%start : i64)
  ^out(%offset: i64):
    llvm.return %offset : i64
  }

  llvm.func internal @pt_lsp_line_end(%index: i64, %count: i64, %len: i64, %line: i64, %start: i64) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %cr = llvm.mlir.constant(13 : i64) : i64
    %lf = llvm.mlir.constant(10 : i64) : i64
    %terminated = arith.cmpi ult, %line, %count : i64
    cf.cond_br %terminated, ^delimiter, ^out(%len : i64)
  ^delimiter:
    %at = llvm.call @load_u64(%index, %line) : (i64,i64) -> i64
    %byte = llvm.call @pt_byte_at(%at) : (i64) -> i64
    %is_lf = arith.cmpi eq, %byte, %lf : i64
    %has_prev = arith.cmpi ugt, %at, %start : i64
    %possible_pair = arith.andi %is_lf, %has_prev : i1
    cf.cond_br %possible_pair, ^check, ^out(%at : i64)
  ^check:
    %prev = arith.subi %at, %one : i64
    %prior = llvm.call @pt_byte_at(%prev) : (i64) -> i64
    %paired = arith.cmpi eq, %prior, %cr : i64
    %end = arith.select %paired, %prev, %at : i64
    cf.br ^out(%end : i64)
  ^out(%offset: i64):
    llvm.return %offset : i64
  }

  // Round down inside a scalar. The synchronized text replaces each malformed
  // source byte with U+FFFD, which takes three UTF-8 units or one UTF-16/32 unit.
  llvm.func internal @pt_lsp_scan(%start: i64, %end: i64, %byte_limit: i64, %unit_limit: i64, %encoding: i8) -> !llvm.struct<(i64,i64)> {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %three = llvm.mlir.constant(3 : i64) : i64
    %invalid = llvm.mlir.constant(-1 : i64) : i64
    %four = llvm.mlir.constant(4 : i64) : i64
    %unit8 = arith.constant 8 : i8
    %unit16 = arith.constant 16 : i8
    %utf8 = arith.cmpi eq, %encoding, %unit8 : i8
    %utf16 = arith.cmpi eq, %encoding, %unit16 : i8
    %base = llvm.call @pt_borrow_text() : () -> i64
    cf.br ^loop(%start, %zero : i64, i64)
  ^loop(%off: i64, %units: i64):
    %byte_more = arith.cmpi ult, %off, %byte_limit : i64
    %unit_more = arith.cmpi ult, %units, %unit_limit : i64
    %more = arith.andi %byte_more, %unit_more : i1
    cf.cond_br %more, ^ascii, ^done
  ^ascii:
    %left_bytes = arith.subi %byte_limit, %off : i64
    %left_units = arith.subi %unit_limit, %units : i64
    %left = arith.minui %left_bytes, %left_units : i64
    %bound = arith.addi %off, %left : i64
    %run = llvm.call @doc_ascii_run(%off, %bound) : (i64,i64) -> i64
    %has_run = arith.cmpi ne, %run, %zero : i64
    cf.cond_br %has_run, ^skip, ^decode
  ^skip:
    %ascii_end = arith.addi %off, %run : i64
    %ascii_units = arith.addi %units, %run : i64
    cf.br ^loop(%ascii_end, %ascii_units : i64,i64)
  ^decode:
    %ptr = arith.addi %base, %off : i64
    %available = arith.subi %end, %off : i64
    %scalar = llvm.call @utf8_decode(%ptr, %available) : (i64, i64) -> !llvm.struct<(i64,i64)>
    %bytes = llvm.extractvalue %scalar[1] : !llvm.struct<(i64,i64)>
    %pair = arith.cmpi eq, %bytes, %four : i64
    %surrogates = arith.andi %utf16, %pair : i1
    %utf16_or_32_width = arith.select %surrogates, %two, %one : i64
    %cp = llvm.extractvalue %scalar[0] : !llvm.struct<(i64,i64)>
    %malformed = arith.cmpi eq, %cp, %invalid : i64
    %utf8_width = arith.select %malformed, %three, %bytes : i64
    %width = arith.select %utf8, %utf8_width, %utf16_or_32_width : i64
    %after = arith.addi %off, %bytes : i64
    %total = arith.addi %units, %width : i64
    %fits_bytes = arith.cmpi ule, %after, %byte_limit : i64
    %fits_units = arith.cmpi ule, %total, %unit_limit : i64
    %fits = arith.andi %fits_bytes, %fits_units : i1
    cf.cond_br %fits, ^loop(%after, %total : i64, i64), ^done
  ^done:
    %empty = llvm.mlir.undef : !llvm.struct<(i64,i64)>
    %with_offset = llvm.insertvalue %off, %empty[0] : !llvm.struct<(i64,i64)>
    %result = llvm.insertvalue %units, %with_offset[1] : !llvm.struct<(i64,i64)>
    llvm.return %result : !llvm.struct<(i64,i64)>
  }

  llvm.func internal @pt_lsp_position(%off: i64, %encoding: i8) -> !llvm.struct<(i64,i64)> {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %unlimited = llvm.mlir.constant(-1 : i64) : i64
    %first = arith.cmpi eq, %off, %zero : i64
    cf.cond_br %first, ^out(%zero, %zero : i64,i64), ^geometry
  ^geometry:
    %cp = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %slot = llvm.load %cp : !llvm.ptr -> i64
    %geometry = llvm.call @pt_lsp_geometry(%slot) : (i64) -> !llvm.struct<(i64,i64,i64)>
    %count = llvm.extractvalue %geometry[2] : !llvm.struct<(i64,i64,i64)>
    %failed = arith.cmpi slt, %count, %zero : i64
    cf.cond_br %failed, ^out(%count, %zero : i64,i64), ^position
  ^position:
    %len = llvm.extractvalue %geometry[0] : !llvm.struct<(i64,i64,i64)>
    %index = llvm.extractvalue %geometry[1] : !llvm.struct<(i64,i64,i64)>
    %line = llvm.call @pt_nl_lower(%index, %count, %off) : (i64,i64,i64) -> i64
    %start = llvm.call @pt_lsp_start(%index, %line) : (i64,i64) -> i64
    %end = llvm.call @pt_lsp_line_end(%index, %count, %len, %line, %start) : (i64,i64,i64,i64,i64) -> i64
    %limit = arith.minui %off, %end : i64
    %result = llvm.call @pt_lsp_scan(%start, %end, %limit, %unlimited, %encoding) : (i64,i64,i64,i64,i8) -> !llvm.struct<(i64,i64)>
    %column = llvm.extractvalue %result[1] : !llvm.struct<(i64,i64)>
    cf.br ^out(%line, %column : i64,i64)
  ^out(%row: i64, %character: i64):
    %undef = llvm.mlir.undef : !llvm.struct<(i64,i64)>
    %r0 = llvm.insertvalue %row, %undef[0] : !llvm.struct<(i64,i64)>
    %r1 = llvm.insertvalue %character, %r0[1] : !llvm.struct<(i64,i64)>
    llvm.return %r1 : !llvm.struct<(i64,i64)>
  }

  llvm.func internal @pt_lsp_offset(%line: i64, %column: i64, %encoding: i8) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %cp = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %slot = llvm.load %cp : !llvm.ptr -> i64
    %geometry = llvm.call @pt_lsp_geometry(%slot) : (i64) -> !llvm.struct<(i64,i64,i64)>
    %count = llvm.extractvalue %geometry[2] : !llvm.struct<(i64,i64,i64)>
    %failed = arith.cmpi slt, %count, %zero : i64
    cf.cond_br %failed, ^out(%count : i64), ^position
  ^position:
    %len = llvm.extractvalue %geometry[0] : !llvm.struct<(i64,i64,i64)>
    %index = llvm.extractvalue %geometry[1] : !llvm.struct<(i64,i64,i64)>
    %row = arith.minui %line, %count : i64
    %start = llvm.call @pt_lsp_start(%index, %row) : (i64,i64) -> i64
    %end = llvm.call @pt_lsp_line_end(%index, %count, %len, %row, %start) : (i64,i64,i64,i64,i64) -> i64
    %result = llvm.call @pt_lsp_scan(%start, %end, %end, %column, %encoding) : (i64,i64,i64,i64,i8) -> !llvm.struct<(i64,i64)>
    %offset = llvm.extractvalue %result[0] : !llvm.struct<(i64,i64)>
    cf.br ^out(%offset : i64)
  ^out(%byte: i64):
    llvm.return %byte : i64
  }

  llvm.func internal @pt_lsp_display_row(%slot: i64, %line: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %invalid = llvm.mlir.constant(-1 : i64) : i64
    // The first logical line always belongs to the first editor row, even
    // with bare CRs. Avoid scanning a fresh document just to prove that.
    %first = arith.cmpi eq, %line, %zero : i64
    cf.cond_br %first, ^out(%zero : i64), ^geometry
  ^geometry:
    %geometry = llvm.call @pt_lsp_geometry(%slot) : (i64) -> !llvm.struct<(i64,i64,i64)>
    %count = llvm.extractvalue %geometry[2] : !llvm.struct<(i64,i64,i64)>
    %failed = arith.cmpi slt, %count, %zero : i64
    %outside = arith.cmpi ugt, %line, %count : i64
    %bad = arith.ori %failed, %outside : i1
    cf.cond_br %bad, ^out(%invalid : i64), ^valid
  ^valid:
    %index = llvm.extractvalue %geometry[1] : !llvm.struct<(i64,i64,i64)>
    %start = llvm.call @pt_lsp_start(%index, %line) : (i64,i64) -> i64
    %cp = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %current = llvm.load %cp : !llvm.ptr -> i64
    %active = arith.cmpi eq, %current, %slot : i64
    cf.cond_br %active, ^live, ^stored
  ^live:
    %live_row = llvm.call @pt_line_of_offset(%start) : (i64) -> i64
    cf.br ^out(%live_row : i64)
  ^stored:
    %c72 = llvm.mlir.constant(72 : i64) : i64
    %c88 = llvm.mlir.constant(88 : i64) : i64
    %lf_index = llvm.call @buf_get(%slot, %c72) : (i64,i64) -> i64
    %lf_count = llvm.call @buf_get(%slot, %c88) : (i64,i64) -> i64
    %row = llvm.call @pt_nl_lower(%lf_index, %lf_count, %start) : (i64,i64,i64) -> i64
    cf.br ^out(%row : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  // A line permutation conserves byte length and newline count. Only the
  // newline offsets within the rewritten span change.
  llvm.func internal @pt_publish_sorted_lines(%first: i64, %offset: i64, %src: i64, %len: i64) {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %lp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %doclen = llvm.load %lp : !llvm.ptr -> i64
    %end = arith.addi %offset, %len : i64
    %touches_eof = arith.cmpi eq, %end, %doclen : i64
    cf.cond_br %touches_eof, ^capture_tail, ^range
  ^capture_tail:
    %old_count = llvm.call @real_line_count() : () -> i64
    %old_last = arith.subi %old_count, %one : i64
    cf.br ^write(%old_last, %old_count : i64, i64)
  ^range:
    %last_byte = arith.subi %end, %one : i64
    %range_last = llvm.call @current_line(%last_byte) : (i64) -> i64
    cf.br ^write(%range_last, %zero : i64, i64)
  ^write(%last: i64, %old_tail_count: i64):
    %indexp = llvm.mlir.addressof @g_doc_nl : !llvm.ptr
    %index = llvm.load %indexp : !llvm.ptr -> i64
    %base = llvm.call @pt_borrow_text() : () -> i64
    llvm.call @syntax_note_splice(%offset, %end, %src, %len, %doclen, %doclen) : (i64,i64,i64,i64,i64,i64) -> ()
    %dst = arith.addi %base, %offset : i64
    %copied = llvm.call @memcpy(%dst, %src, %len) : (i64,i64,i64) -> i64
    %indexed = llvm.call @pt_index_nl(%index, %first, %src, %offset, %len) : (i64,i64,i64,i64,i64) -> i64
    llvm.call @fold_permute(%first, %last) : (i64, i64) -> ()
    cf.cond_br %touches_eof, ^clamp_tail, ^changed
  ^clamp_tail:
    // Sorting an empty row to the unterminated end makes it the EOF sentinel.
    %preserve_rows = arith.constant true
    %inline = arith.constant false
    llvm.call @fold_splice(%last, %last, %zero, %offset, %len, %preserve_rows, %old_tail_count, %inline) : (i64, i64, i64, i64, i64, i1, i64, i1) -> ()
    cf.br ^changed
  ^changed:
    %changed = llvm.call @doc_publish_change() : () -> i64
    llvm.return
  }

  llvm.func internal @pt_history_reserve() -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %len = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %nbytes = llvm.load %len : !llvm.ptr -> i64
    %saved_data = llvm.mlir.addressof @g_history_text : !llvm.ptr
    %saved_cap = llvm.mlir.addressof @g_history_text_cap : !llvm.ptr
    %text = llvm.call @ensure_mapping(%saved_data, %saved_cap, %nbytes) : (!llvm.ptr, !llvm.ptr, i64) -> i64
    %bad = arith.cmpi slt, %text, %zero : i64
    cf.cond_br %bad, ^done(%text : i64), ^reserve_index
  ^reserve_index:
    %eight = llvm.mlir.constant(8 : i64) : i64
    %count = llvm.mlir.addressof @g_doc_nl_count : !llvm.ptr
    %lines = llvm.load %count : !llvm.ptr -> i64
    %index_bytes = arith.muli %lines, %eight : i64
    %saved_nl = llvm.mlir.addressof @g_history_nl : !llvm.ptr
    %saved_nl_cap = llvm.mlir.addressof @g_history_nl_cap : !llvm.ptr
    %index = llvm.call @ensure_mapping(%saved_nl, %saved_nl_cap, %index_bytes) : (!llvm.ptr, !llvm.ptr, i64) -> i64
    cf.br ^done(%index : i64)
  ^done(%result: i64):
    llvm.return %result : i64
  }

  // Capture text and its index once, then exchange the mappings on undo/redo.
  llvm.func internal @pt_history(%exchange: i1) {
    %eight = llvm.mlir.constant(8 : i64) : i64
    %data = llvm.mlir.addressof @g_doc_text : !llvm.ptr
    %cap = llvm.mlir.addressof @g_doc_text_cap : !llvm.ptr
    %nl = llvm.mlir.addressof @g_doc_nl : !llvm.ptr
    %nl_cap = llvm.mlir.addressof @g_doc_nl_cap : !llvm.ptr
    %count = llvm.mlir.addressof @g_doc_nl_count : !llvm.ptr
    %len = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %saved_data = llvm.mlir.addressof @g_history_text : !llvm.ptr
    %saved_cap = llvm.mlir.addressof @g_history_text_cap : !llvm.ptr
    %saved_len = llvm.mlir.addressof @g_history_text_len : !llvm.ptr
    %saved_nl = llvm.mlir.addressof @g_history_nl : !llvm.ptr
    %saved_nl_cap = llvm.mlir.addressof @g_history_nl_cap : !llvm.ptr
    %saved_count = llvm.mlir.addressof @g_history_nl_count : !llvm.ptr
    cf.cond_br %exchange, ^swap, ^capture
  ^capture:
    %nbytes = llvm.load %len : !llvm.ptr -> i64
    %count_value = llvm.load %count : !llvm.ptr -> i64
    %index_bytes = arith.muli %count_value, %eight : i64
    %text_src = llvm.load %data : !llvm.ptr -> i64
    %text_dst = llvm.load %saved_data : !llvm.ptr -> i64
    %text_copy = llvm.call @memcpy(%text_dst, %text_src, %nbytes) : (i64, i64, i64) -> i64
    %nl_src = llvm.load %nl : !llvm.ptr -> i64
    %nl_dst = llvm.load %saved_nl : !llvm.ptr -> i64
    %index_copy = llvm.call @memcpy(%nl_dst, %nl_src, %index_bytes) : (i64, i64, i64) -> i64
    llvm.store %nbytes, %saved_len : i64, !llvm.ptr
    llvm.store %count_value, %saved_count : i64, !llvm.ptr
    llvm.return
  ^swap:
    %replacement = llvm.load %saved_data : !llvm.ptr -> i64
    %replacement_len = llvm.load %saved_len : !llvm.ptr -> i64
    llvm.call @syntax_note_snapshot(%replacement, %replacement_len) : (i64,i64) -> ()
    %new_data = llvm.call @history_swap_word(%data, %saved_data) : (!llvm.ptr, !llvm.ptr) -> i64
    %new_cap = llvm.call @history_swap_word(%cap, %saved_cap) : (!llvm.ptr, !llvm.ptr) -> i64
    %new_len = llvm.call @history_swap_word(%len, %saved_len) : (!llvm.ptr, !llvm.ptr) -> i64
    %new_index = llvm.call @history_swap_word(%nl, %saved_nl) : (!llvm.ptr, !llvm.ptr) -> i64
    %new_nl_cap = llvm.call @history_swap_word(%nl_cap, %saved_nl_cap) : (!llvm.ptr, !llvm.ptr) -> i64
    %new_lines = llvm.call @history_swap_word(%count, %saved_count) : (!llvm.ptr, !llvm.ptr) -> i64
    llvm.call @fold_history_restore() : () -> ()
    %notified = llvm.call @doc_publish_change() : () -> i64
    llvm.return
  }

  llvm.func @pt_load_text(%src: i64, %len: i64) -> i64 {
    %copy = arith.constant false
    %loaded = llvm.call @pt_install_text(%src, %len, %copy) : (i64, i64, i1) -> i64
    llvm.return %loaded : i64
  }

  // Install text, adopting g_pt_io when the caller staged text there.
  // Reserve the index before swapping mappings or copying live bytes.
  llvm.func internal @pt_install_text(%src: i64, %len: i64, %adopt: i1) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %empty = arith.cmpi eq, %len, %zero : i64
    cf.cond_br %empty, ^publish(%zero : i64), ^reserve_index
  ^reserve_index:
    %datap = llvm.mlir.addressof @g_doc_text : !llvm.ptr
    %cap = llvm.mlir.addressof @g_doc_text_cap : !llvm.ptr
    %nlp = llvm.mlir.addressof @g_doc_nl : !llvm.ptr
    %nlcap = llvm.mlir.addressof @g_doc_nl_cap : !llvm.ptr
    %no_exact_count = arith.constant false
    %nr = llvm.call @pt_reserve_nl(%nlp, %nlcap, %zero, %src, %len, %no_exact_count) : (!llvm.ptr, !llvm.ptr, i64, i64, i64, i1) -> i64
    %index_bad = arith.cmpi slt, %nr, %zero : i64
    cf.cond_br %index_bad, ^fail(%nr : i64), ^select
  ^select:
    cf.cond_br %adopt, ^adopt_io, ^reserve_text
  ^adopt_io:
    %iop = llvm.mlir.addressof @g_pt_io : !llvm.ptr
    %ioc = llvm.mlir.addressof @g_pt_io_cap : !llvm.ptr
    %new_data = llvm.call @history_swap_word(%datap, %iop) : (!llvm.ptr, !llvm.ptr) -> i64
    %new_cap = llvm.call @history_swap_word(%cap, %ioc) : (!llvm.ptr, !llvm.ptr) -> i64
    cf.br ^index(%new_data : i64)
  ^reserve_text:
    %map = llvm.call @pt_reserve_text(%len) : (i64) -> i64
    %text_bad = arith.cmpi slt, %map, %zero : i64
    cf.cond_br %text_bad, ^fail(%map : i64), ^install
  ^fail(%err: i64):
    llvm.return %err : i64
  ^install:
    %dst = llvm.load %datap : !llvm.ptr -> i64
    %in_place = arith.cmpi eq, %src, %dst : i64
    cf.cond_br %in_place, ^index(%dst : i64), ^copy
  ^copy:
    %copied = llvm.call @memcpy(%dst, %src, %len) : (i64, i64, i64) -> i64
    cf.br ^index(%dst : i64)
  ^index(%data: i64):
    %index = llvm.load %nlp : !llvm.ptr -> i64
    %newlines = llvm.call @pt_index_nl(%index, %zero, %data, %zero, %len) : (i64, i64, i64, i64, i64) -> i64
    cf.br ^publish(%newlines : i64)
  ^publish(%lines: i64):
    llvm.call @syntax_forget_document() : () -> ()
    llvm.call @fold_clear() : () -> ()
    %published = llvm.call @pt_publish_edit(%len, %lines) : (i64, i64) -> i64
    llvm.return %len : i64
  }

  llvm.func @pt_reset() -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    llvm.call @syntax_forget_document() : () -> ()
    %countp = llvm.mlir.addressof @g_doc_nl_count : !llvm.ptr
    llvm.store %zero, %countp : i64, !llvm.ptr
    %dlp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    llvm.store %zero, %dlp : i64, !llvm.ptr
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    llvm.store %zero, %curp : i64, !llvm.ptr
    llvm.call @fold_clear() : () -> ()
    %history = llvm.call @history_clear() : () -> i64
    llvm.return %zero : i64
  }
