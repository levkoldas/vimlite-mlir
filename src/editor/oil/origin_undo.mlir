  llvm.func @oil_origin_ensure(%count: i64) -> i64 {
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %need0 = arith.addi %count, %c1 : i64
    %need = arith.muli %need0, %c8 : i64
    %op = llvm.mlir.addressof @g_oil_line_origin : !llvm.ptr
    %oc = llvm.mlir.addressof @g_oil_line_origin_cap : !llvm.ptr
    %r = llvm.call @ensure_mapping(%op, %oc, %need) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    llvm.return %r : i64
  }

  llvm.func internal @oil_origin_insert(%row: i64, %value: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %invalid = llvm.mlir.constant(-22 : i64) : i64
    %cp = llvm.mlir.addressof @g_oil_line_origin_count : !llvm.ptr
    %count = llvm.load %cp : !llvm.ptr -> i64
    %in_range = arith.cmpi ule, %row, %count : i64
    cf.cond_br %in_range, ^reserve, ^out(%invalid : i64)
  ^reserve:
    %r = llvm.call @oil_origin_ensure(%count) : (i64) -> i64
    %failed = arith.cmpi slt, %r, %zero : i64
    cf.cond_br %failed, ^out(%r : i64), ^insert
  ^insert:
    llvm.call @oil_origin_insert_reserved(%row, %one, %value) : (i64,i64,i64) -> ()
    cf.br ^out(%row : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  llvm.func internal @oil_origin_insert_reserved(%row: i64, %n: i64, %value: i64) {
    %one = llvm.mlir.constant(1 : i64) : i64
    %eight = llvm.mlir.constant(8 : i64) : i64
    %cp = llvm.mlir.addressof @g_oil_line_origin_count : !llvm.ptr
    %count = llvm.load %cp : !llvm.ptr -> i64
    %op = llvm.mlir.addressof @g_oil_line_origin : !llvm.ptr
    %base = llvm.load %op : !llvm.ptr -> i64
    %off = arith.muli %row, %eight : i64
    %src = arith.addi %base, %off : i64
    %inserted = arith.muli %n, %eight : i64
    %dst = arith.addi %src, %inserted : i64
    %tail = arith.subi %count, %row : i64
    %bytes = arith.muli %tail, %eight : i64
    %moved = llvm.call @memmove(%dst, %src, %bytes) : (i64,i64,i64) -> i64
    cf.br ^fill(%row : i64)
  ^fill(%at: i64):
    %written = llvm.call @store_u64(%base, %at, %value) : (i64,i64,i64) -> i64
    %end = arith.addi %row, %n : i64
    %next = arith.addi %at, %one : i64
    %done = arith.cmpi eq, %next, %end : i64
    cf.cond_br %done, ^publish, ^fill(%next : i64)
  ^publish:
    %new_count = arith.addi %count, %n : i64
    llvm.store %new_count, %cp : i64, !llvm.ptr
    llvm.return
  }

  llvm.func @oil_origin_delete(%row: i64, %n: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %eight = llvm.mlir.constant(8 : i64) : i64
    %activep = llvm.mlir.addressof @g_oil_active : !llvm.ptr
    %active = llvm.load %activep : !llvm.ptr -> i64
    %cp = llvm.mlir.addressof @g_oil_line_origin_count : !llvm.ptr
    %count = llvm.load %cp : !llvm.ptr -> i64
    %on = arith.cmpi ne, %active, %z : i64
    %in_range = arith.cmpi ult, %row, %count : i64
    %nonzero = arith.cmpi ne, %n, %z : i64
    %valid = arith.andi %on, %in_range : i1
    %needed = arith.andi %valid, %nonzero : i1
    cf.cond_br %needed, ^remove, ^done
  ^remove:
    %capacity = arith.subi %count, %row : i64
    %take = arith.minui %n, %capacity : i64
    %start = arith.addi %row, %take : i64
    %remain = arith.subi %count, %start : i64
    %op = llvm.mlir.addressof @g_oil_line_origin : !llvm.ptr
    %base = llvm.load %op : !llvm.ptr -> i64
    %dstoff = arith.muli %row, %eight : i64
    %srcoff = arith.muli %start, %eight : i64
    %nbytes = arith.muli %remain, %eight : i64
    %dst = arith.addi %base, %dstoff : i64
    %src = arith.addi %base, %srcoff : i64
    %move = llvm.call @memmove(%dst, %src, %nbytes) : (i64, i64, i64) -> i64
    %left = arith.subi %count, %take : i64
    %empty = arith.cmpi eq, %left, %z : i64
    cf.cond_br %empty, ^blank, ^record(%left : i64)
  ^blank:
    %fresh = llvm.mlir.constant(-1 : i64) : i64
    %s = llvm.call @st64(%base, %fresh) : (i64, i64) -> i64
    cf.br ^record(%one : i64)
  ^record(%rows: i64):
    llvm.store %rows, %cp : i64, !llvm.ptr
    cf.br ^done
  ^done:
    llvm.return %z : i64
  }

  // Oil row identities travel with the text snapshot.
  llvm.func internal @oil_origin_history_reserve() -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %activep = llvm.mlir.addressof @g_oil_active : !llvm.ptr
    %active = llvm.load %activep : !llvm.ptr -> i64
    %on = arith.cmpi ne, %active, %zero : i64
    cf.cond_br %on, ^reserve, ^done(%zero : i64)
  ^reserve:
    %eight = llvm.mlir.constant(8 : i64) : i64
    %count = llvm.mlir.addressof @g_oil_line_origin_count : !llvm.ptr
    %rows = llvm.load %count : !llvm.ptr -> i64
    %bytes = arith.muli %rows, %eight : i64
    %saved = llvm.mlir.addressof @g_oil_origin_undo : !llvm.ptr
    %saved_cap = llvm.mlir.addressof @g_oil_origin_undo_cap : !llvm.ptr
    %r = llvm.call @ensure_mapping(%saved, %saved_cap, %bytes) : (!llvm.ptr, !llvm.ptr, i64) -> i64
    cf.br ^done(%r : i64)
  ^done(%result: i64):
    llvm.return %result : i64
  }

  llvm.func internal @oil_origin_history(%exchange: i1) {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %activep = llvm.mlir.addressof @g_oil_active : !llvm.ptr
    %active = llvm.load %activep : !llvm.ptr -> i64
    %on = arith.cmpi ne, %active, %zero : i64
    cf.cond_br %on, ^slots, ^done
  ^slots:
    %live = llvm.mlir.addressof @g_oil_line_origin : !llvm.ptr
    %cap = llvm.mlir.addressof @g_oil_line_origin_cap : !llvm.ptr
    %count = llvm.mlir.addressof @g_oil_line_origin_count : !llvm.ptr
    %saved = llvm.mlir.addressof @g_oil_origin_undo : !llvm.ptr
    %saved_cap = llvm.mlir.addressof @g_oil_origin_undo_cap : !llvm.ptr
    %saved_count = llvm.mlir.addressof @g_oil_origin_undo_count : !llvm.ptr
    cf.cond_br %exchange, ^swap, ^capture
  ^swap:
    %sp = llvm.call @history_swap_word(%live, %saved) : (!llvm.ptr, !llvm.ptr) -> i64
    %sc = llvm.call @history_swap_word(%cap, %saved_cap) : (!llvm.ptr, !llvm.ptr) -> i64
    %sn = llvm.call @history_swap_word(%count, %saved_count) : (!llvm.ptr, !llvm.ptr) -> i64
    cf.br ^done
  ^capture:
    %eight = llvm.mlir.constant(8 : i64) : i64
    %rows = llvm.load %count : !llvm.ptr -> i64
    %bytes = arith.muli %rows, %eight : i64
    %src = llvm.load %live : !llvm.ptr -> i64
    %dst = llvm.load %saved : !llvm.ptr -> i64
    %copied = llvm.call @memcpy(%dst, %src, %bytes) : (i64, i64, i64) -> i64
    llvm.store %rows, %saved_count : i64, !llvm.ptr
    cf.br ^done
  ^done:
    llvm.return
  }

  // A borrowed Oil listing stores the complete original buffer payload.
  // Once the listing has its own number the record keeps only a reference
  // to the original number and its view. The active flag distinguishes
  // no return (0), borrowed (1), and independent (2).
  llvm.func internal @oil_alloc_return(%source: i64) -> i64 {
    %zero = arith.constant 0 : i64
    %size = arith.constant 4096 : i64
    %state = llvm.call @sys_mmap(%size) : (i64) -> i64
    %failed = arith.cmpi slt, %state, %zero : i64
    cf.cond_br %failed, ^error, ^capture
  ^error:
    %reported = llvm.call @edit_memory_error(%state) : (i64) -> i64
    llvm.return %reported : i64
  ^capture:
    %nr_field = arith.constant 16 : i64
    %alt_field = arith.constant 88 : i64
    %source_word = arith.constant 112 : i64
    %alternate_word = arith.constant 113 : i64
    %number = llvm.call @buf_get(%source, %nr_field) : (i64,i64) -> i64
    %windowp = llvm.mlir.addressof @g_cur_win : !llvm.ptr
    %window = llvm.load %windowp : !llvm.ptr -> i64
    %alternate = llvm.call @win_get(%window, %alt_field) : (i64,i64) -> i64
    %saved_nr = llvm.call @store_u64(%state, %source_word, %number) : (i64,i64,i64) -> i64
    %saved_alt = llvm.call @store_u64(%state, %alternate_word, %alternate) : (i64,i64,i64) -> i64
    llvm.return %state : i64
  }

  llvm.func internal @oil_unmap_return(%state: i64) -> i64 {
    %size = arith.constant 4096 : i64
    %released = llvm.call @buf_unmap(%state, %size) : (i64,i64) -> i64
    llvm.return %released : i64
  }

  llvm.func internal @oil_dispose_return(%state: i64) -> i64 {
    %zero = arith.constant 0 : i64
    %absent = arith.cmpi eq, %state, %zero : i64
    cf.cond_br %absent, ^out(%zero : i64), ^release
  ^release:
    %payload = llvm.call @buf_dispose_payload(%state) : (i64) -> i64
    %mapping = llvm.call @oil_unmap_return(%state) : (i64) -> i64
    %status = arith.minsi %payload, %mapping : i64
    cf.br ^out(%status : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  llvm.func internal @oil_return_source(%state: i64) -> i64 {
    %source_word = arith.constant 112 : i64
    %number = llvm.call @load_u64(%state, %source_word) : (i64,i64) -> i64
    %source = llvm.call @buf_find_by_nr(%number) : (i64) -> i64
    llvm.return %source : i64
  }

  llvm.func internal @oil_set_return(%state: i64, %kind: i64) {
    %statep = llvm.mlir.addressof @g_oil_return : !llvm.ptr
    %kindp = llvm.mlir.addressof @g_oil_return_valid : !llvm.ptr
    llvm.store %state, %statep : i64, !llvm.ptr
    llvm.store %kind, %kindp : i64, !llvm.ptr
    llvm.return
  }

  llvm.func internal @oil_store_return_view(%state: i64, %slot: i64) {
    %cursor_field = arith.constant 392 : i64
    %row_field = arith.constant 400 : i64
    %col_field = arith.constant 408 : i64
    %cursor = llvm.call @buf_get(%slot, %cursor_field) : (i64,i64) -> i64
    %rowoff = llvm.call @buf_get(%slot, %row_field) : (i64,i64) -> i64
    %coloff = llvm.call @buf_get(%slot, %col_field) : (i64,i64) -> i64
    %a = arith.addi %state, %cursor_field : i64
    %b = arith.addi %state, %row_field : i64
    %c = arith.addi %state, %col_field : i64
    %saved_cursor = llvm.call @st64(%a, %cursor) : (i64,i64) -> i64
    %saved_row = llvm.call @st64(%b, %rowoff) : (i64,i64) -> i64
    %saved_col = llvm.call @st64(%c, %coloff) : (i64,i64) -> i64
    llvm.return
  }

  llvm.func internal @oil_load_saved_buffer(%slot: i64) {
    %loaded = llvm.call @buf_load_slot(%slot) : (i64) -> i64
    %cursor_field = arith.constant 392 : i64
    %row_field = arith.constant 400 : i64
    %col_field = arith.constant 408 : i64
    %cursor = llvm.call @buf_get(%slot, %cursor_field) : (i64,i64) -> i64
    %rowoff = llvm.call @buf_get(%slot, %row_field) : (i64,i64) -> i64
    %coloff = llvm.call @buf_get(%slot, %col_field) : (i64,i64) -> i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %rowp = llvm.mlir.addressof @g_rowoff : !llvm.ptr
    %colp = llvm.mlir.addressof @g_coloff : !llvm.ptr
    llvm.store %cursor, %curp : i64, !llvm.ptr
    llvm.store %rowoff, %rowp : i64, !llvm.ptr
    llvm.store %coloff, %colp : i64, !llvm.ptr
    llvm.return
  }

  llvm.func internal @oil_return_background() -> !llvm.struct<(i64,i64)> {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %kindp = llvm.mlir.addressof @g_oil_return_valid : !llvm.ptr
    %kind = llvm.load %kindp : !llvm.ptr -> i64
    %statep = llvm.mlir.addressof @g_oil_return : !llvm.ptr
    %state = llvm.load %statep : !llvm.ptr -> i64
    %borrowed = arith.cmpi eq, %kind, %one : i64
    cf.cond_br %borrowed, ^read(%state : i64), ^lookup
  ^lookup:
    %source = llvm.call @oil_return_source(%state) : (i64) -> i64
    %found = arith.cmpi sge, %source, %zero : i64
    cf.cond_br %found, ^slot, ^out(%zero, %zero : i64,i64)
  ^slot:
    %addr = llvm.call @buf_addr(%source) : (i64) -> i64
    cf.br ^read(%addr : i64)
  ^read(%base: i64):
    %text_word = arith.constant 7 : i64
    %len_word = arith.constant 6 : i64
    %text = llvm.call @load_u64(%base, %text_word) : (i64,i64) -> i64
    %len = llvm.call @load_u64(%base, %len_word) : (i64,i64) -> i64
    cf.br ^out(%text, %len : i64,i64)
  ^out(%buf: i64, %length: i64):
    %empty = llvm.mlir.undef : !llvm.struct<(i64,i64)>
    %with_text = llvm.insertvalue %buf, %empty[0] : !llvm.struct<(i64,i64)>
    %span = llvm.insertvalue %length, %with_text[1] : !llvm.struct<(i64,i64)>
    llvm.return %span : !llvm.struct<(i64,i64)>
  }

  // Swap back to the document, releasing only the abandoned listing.
  // Also used on failure before a borrowed listing was published.
  llvm.func internal @oil_discard_borrowed(%slot: i64, %state: i64) -> i64 {
    %size = arith.constant 896 : i64
    %scratch = llvm.alloca %size x i8 : (i64) -> !llvm.ptr
    %discarded = llvm.ptrtoint %scratch : !llvm.ptr to i64
    %addr = llvm.call @buf_addr(%slot) : (i64) -> i64
    llvm.call @buf_copy_payload(%addr, %discarded) : (i64,i64) -> ()
    llvm.call @buf_copy_payload(%state, %addr) : (i64,i64) -> ()
    llvm.call @oil_load_saved_buffer(%slot) : (i64) -> ()
    %payload = llvm.call @buf_dispose_payload(%discarded) : (i64) -> i64
    %mapping = llvm.call @oil_unmap_return(%state) : (i64) -> i64
    %status = arith.minsi %payload, %mapping : i64
    llvm.return %status : i64
  }

  llvm.func internal @oil_restore_return(%state: i64, %kind: i64) -> i64 {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %alt_field = arith.constant 88 : i64
    %alternate_word = arith.constant 113 : i64
    %alt = llvm.call @load_u64(%state, %alternate_word) : (i64,i64) -> i64
    %windowp = llvm.mlir.addressof @g_cur_win : !llvm.ptr
    %window = llvm.load %windowp : !llvm.ptr -> i64
    %curp = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %current = llvm.load %curp : !llvm.ptr -> i64
    %saved = llvm.call @buf_save_active() : () -> i64
    %borrowed = arith.cmpi eq, %kind, %one : i64
    cf.cond_br %borrowed, ^discard, ^lookup
  ^discard:
    %released = llvm.call @oil_discard_borrowed(%current, %state) : (i64,i64) -> i64
    cf.br ^finish(%released : i64)
  ^lookup:
    %source = llvm.call @oil_return_source(%state) : (i64) -> i64
    %found = arith.cmpi sge, %source, %zero : i64
    cf.cond_br %found, ^rebind, ^missing
  ^missing:
    %not_found = arith.constant -1 : i64
    llvm.return %not_found : i64
  ^rebind:
    %bound = llvm.call @win_init_buffer_view(%window, %source) : (i64,i64) -> i64
    %cursor_word = arith.constant 49 : i64
    %row_word = arith.constant 50 : i64
    %col_word = arith.constant 51 : i64
    %cursor = llvm.call @load_u64(%state, %cursor_word) : (i64,i64) -> i64
    %rowoff = llvm.call @load_u64(%state, %row_word) : (i64,i64) -> i64
    %coloff = llvm.call @load_u64(%state, %col_word) : (i64,i64) -> i64
    %cursor_field = arith.constant 16 : i64
    %row_field = arith.constant 24 : i64
    %col_field = arith.constant 32 : i64
    %c = llvm.call @win_set(%window, %cursor_field, %cursor) : (i64,i64,i64) -> i64
    %r = llvm.call @win_set(%window, %row_field, %rowoff) : (i64,i64,i64) -> i64
    %o = llvm.call @win_set(%window, %col_field, %coloff) : (i64,i64,i64) -> i64
    %loaded = llvm.call @win_load_view(%window) : (i64) -> i64
    %views = llvm.call @buf_window_count(%current) : (i64) -> i64
    %unused = arith.cmpi eq, %views, %zero : i64
    cf.cond_br %unused, ^dispose, ^finish(%zero : i64)
  ^dispose:
    %disposed = llvm.call @buf_dispose(%current) : (i64) -> i64
    cf.br ^finish(%disposed : i64)
  ^finish(%status: i64):
    %saved_alt = llvm.call @win_set(%window, %alt_field, %alt) : (i64,i64,i64) -> i64
    %mode = llvm.call @buf_enter_mode() : () -> i64
    llvm.return %status : i64
  }

