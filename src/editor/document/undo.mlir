// The single alternate snapshot is either undo or redo, never both.
  llvm.func internal @history_clear() -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %undo = llvm.mlir.addressof @g_undo_valid : !llvm.ptr
    %redo = llvm.mlir.addressof @g_redo_valid : !llvm.ptr
    %group = llvm.mlir.addressof @g_insert_group : !llvm.ptr
    llvm.store %zero, %undo : i64, !llvm.ptr
    llvm.store %zero, %redo : i64, !llvm.ptr
    llvm.store %zero, %group : i64, !llvm.ptr
    llvm.return %zero : i64
  }

  llvm.func internal @history_swap_word(%live: !llvm.ptr, %saved: !llvm.ptr) -> i64 {
    %old = llvm.load %live : !llvm.ptr -> i64
    %new = llvm.load %saved : !llvm.ptr -> i64
    llvm.store %new, %live : i64, !llvm.ptr
    llvm.store %old, %saved : i64, !llvm.ptr
    llvm.return %new : i64
  }

  // Saving a modified revision makes the alternate revision dirty, even when
  // it was the clean revision before the write. A write of the same clean
  // revision does not change the relationship.
  llvm.func internal @history_mark_saved(%was_dirty: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %saved = llvm.mlir.addressof @g_history_dirty : !llvm.ptr
    %old = llvm.load %saved : !llvm.ptr -> i64
    %dirty = arith.ori %old, %was_dirty : i64
    llvm.store %dirty, %saved : i64, !llvm.ptr
    llvm.return %zero : i64
  }

  // Reserve every component before overwriting any part of the previous
  // snapshot. Callers that can reject an edit leave that snapshot intact.
  llvm.func internal @history_reserve() -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %text = llvm.call @pt_history_reserve() : () -> i64
    %no_text = arith.cmpi slt, %text, %zero : i64
    cf.cond_br %no_text, ^out(%text : i64), ^folds
  ^folds:
    %fold = llvm.call @fold_history_reserve() : () -> i64
    %no_folds = arith.cmpi slt, %fold, %zero : i64
    cf.cond_br %no_folds, ^out(%fold : i64), ^origin
  ^origin:
    %rows = llvm.call @oil_origin_history_reserve() : () -> i64
    cf.br ^out(%rows : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  llvm.func internal @history_capture_reserved() {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %capture = arith.constant false
    llvm.call @pt_history(%capture) : (i1) -> ()
    llvm.call @fold_history_capture_reserved() : () -> ()
    llvm.call @oil_origin_history(%capture) : (i1) -> ()
    %cp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %cp : !llvm.ptr -> i64
    %sc = llvm.mlir.addressof @g_history_cursor : !llvm.ptr
    llvm.store %cur, %sc : i64, !llvm.ptr
    %dp = llvm.mlir.addressof @g_dirty : !llvm.ptr
    %dirty = llvm.load %dp : !llvm.ptr -> i64
    %sd = llvm.mlir.addressof @g_history_dirty : !llvm.ptr
    llvm.store %dirty, %sd : i64, !llvm.ptr
    %undo = llvm.mlir.addressof @g_undo_valid : !llvm.ptr
    %redo = llvm.mlir.addressof @g_redo_valid : !llvm.ptr
    llvm.store %one, %undo : i64, !llvm.ptr
    llvm.store %zero, %redo : i64, !llvm.ptr
    llvm.return
  }

  llvm.func @save_undo() -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %r = llvm.call @history_reserve() : () -> i64
    %bad = arith.cmpi slt, %r, %zero : i64
    cf.cond_br %bad, ^fail, ^capture
  ^capture:
    llvm.call @history_capture_reserved() : () -> ()
    llvm.return %zero : i64
  ^fail:
    %message = llvm.mlir.addressof @m_history_memory : !llvm.ptr
    %len = llvm.mlir.constant(29 : i64) : i64
    %status = llvm.call @set_status_global(%message, %len) : (!llvm.ptr, i64) -> i64
    llvm.return %r : i64
  }

  llvm.func internal @history_step(%srcvalid: !llvm.ptr, %dstvalid: !llvm.ptr,
                                   %empty: !llvm.ptr, %empty_len: i64,
                                   %message: !llvm.ptr) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %valid = llvm.load %srcvalid : !llvm.ptr -> i64
    %has = arith.cmpi ne, %valid, %zero : i64
    cf.cond_br %has, ^swap, ^none
  ^none:
    %absent = llvm.call @set_status_global(%empty, %empty_len) : (!llvm.ptr, i64) -> i64
    %missing = arith.constant -1 : i64
    llvm.return %missing : i64
  ^swap:
    %exchange = arith.constant true
    llvm.call @pt_history(%exchange) : (i1) -> ()
    llvm.call @oil_origin_history(%exchange) : (i1) -> ()
    %cp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %sc = llvm.mlir.addressof @g_history_cursor : !llvm.ptr
    %cur = llvm.call @history_swap_word(%cp, %sc) : (!llvm.ptr, !llvm.ptr) -> i64
    %dp = llvm.mlir.addressof @g_dirty : !llvm.ptr
    %sd = llvm.mlir.addressof @g_history_dirty : !llvm.ptr
    %dirty = llvm.call @history_swap_word(%dp, %sd) : (!llvm.ptr, !llvm.ptr) -> i64
    %group = llvm.mlir.addressof @g_insert_group : !llvm.ptr
    llvm.store %zero, %group : i64, !llvm.ptr
    llvm.store %zero, %srcvalid : i64, !llvm.ptr
    llvm.store %one, %dstvalid : i64, !llvm.ptr
    %invalidated = llvm.call @col_cache_invalidate() : () -> i64
    llvm.call @vertical_goal_reset() : () -> ()
    %text = llvm.call @pt_borrow_text() : () -> i64
    %lenp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %len = llvm.load %lenp : !llvm.ptr -> i64
    %position = llvm.call @normal_cursor_at(%text, %len, %cur) : (i64,i64,i64) -> i64
    llvm.store %position, %cp : i64, !llvm.ptr
    // A character edit may predate a fold closure over the saved cursor.
    // Land on that fold instead of letting redraw reopen it.
    %visible = llvm.call @fold_snap_cursor() : () -> i64
    %four = llvm.mlir.constant(4 : i64) : i64
    %status = llvm.call @set_status_global(%message, %four) : (!llvm.ptr, i64) -> i64
    llvm.return %zero : i64
  }

  llvm.func @undo_edit() -> i64 {
    %undo = llvm.mlir.addressof @g_undo_valid : !llvm.ptr
    %redo = llvm.mlir.addressof @g_redo_valid : !llvm.ptr
    %no_undo = llvm.mlir.addressof @m_no_undo : !llvm.ptr
    %len = llvm.mlir.constant(15 : i64) : i64
    %msg = llvm.mlir.addressof @m_undone : !llvm.ptr
    %r = llvm.call @history_step(%undo, %redo, %no_undo, %len, %msg) : (!llvm.ptr, !llvm.ptr, !llvm.ptr, i64, !llvm.ptr) -> i64
    llvm.return %r : i64
  }

  llvm.func @redo_edit() -> i64 {
    %undo = llvm.mlir.addressof @g_undo_valid : !llvm.ptr
    %redo = llvm.mlir.addressof @g_redo_valid : !llvm.ptr
    %no_redo = llvm.mlir.addressof @m_no_redo : !llvm.ptr
    %len = llvm.mlir.constant(17 : i64) : i64
    %msg = llvm.mlir.addressof @m_redone : !llvm.ptr
    %r = llvm.call @history_step(%redo, %undo, %no_redo, %len, %msg) : (!llvm.ptr, !llvm.ptr, !llvm.ptr, i64, !llvm.ptr) -> i64
    llvm.return %r : i64
  }
