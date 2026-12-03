// ---------------------------------------------------------------------------
// Row coordinates backed by the document's incrementally maintained LF index.
// ---------------------------------------------------------------------------
  llvm.func @load_u64(%addr: i64, %off: i64) -> i64 {
    %p = llvm.inttoptr %addr : i64 to !llvm.ptr
    %q = llvm.getelementptr %p[%off] : (!llvm.ptr, i64) -> !llvm.ptr, i64
    %v = llvm.load %q : !llvm.ptr -> i64
    llvm.return %v : i64
  }

  llvm.func @store_u64(%addr: i64, %off: i64, %value: i64) -> i64 {
    %p = llvm.inttoptr %addr : i64 to !llvm.ptr
    %q = llvm.getelementptr %p[%off] : (!llvm.ptr, i64) -> !llvm.ptr, i64
    llvm.store %value, %q : i64, !llvm.ptr
    llvm.return %value : i64
  }

  llvm.func @line_start(%idx: i64) -> i64 {
    %r = llvm.call @pt_line_start(%idx) : (i64) -> i64
    llvm.return %r : i64
  }

  // Includes the EOF sentinel when the document ends with an LF.
  llvm.func @line_count_now() -> i64 {
    %r = llvm.call @pt_line_count() : () -> i64
    llvm.return %r : i64
  }

  // Greatest line index whose start offset is <= off.
  llvm.func @current_line(%off: i64) -> i64 {
    %r = llvm.call @pt_line_of_offset(%off) : (i64) -> i64
    llvm.return %r : i64
  }

