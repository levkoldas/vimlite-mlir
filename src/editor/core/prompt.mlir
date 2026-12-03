// Editing primitives for the line-oriented prompts (search and command line).
// The length slot is authoritative; the buffer always keeps a NUL at that
// offset so it can be read as a C string at any time.

  // Return whether a character was removed, not whether the result is empty.
  llvm.func @prompt_backspace(%bufp: !llvm.ptr, %lenp: !llvm.ptr) -> i1 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %len = llvm.load %lenp : !llvm.ptr -> i64
    %empty = arith.cmpi eq, %len, %c0 : i64
    cf.cond_br %empty, ^unchanged, ^dec
  ^dec:
    %buf = llvm.load %bufp : !llvm.ptr -> i64
    %last = arith.subi %len, %c1 : i64
    %n = llvm.call @utf8_scalar_start(%buf, %len, %last) : (i64,i64,i64) -> i64
    llvm.call @prompt_truncate(%bufp, %lenp, %n) : (!llvm.ptr,!llvm.ptr,i64) -> ()
    %removed = arith.constant true
    llvm.return %removed : i1
  ^unchanged:
    %nothing = arith.constant false
    llvm.return %nothing : i1
  }

  llvm.func internal @prompt_truncate(%bufp: !llvm.ptr, %lenp: !llvm.ptr, %n: i64) {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %buf = llvm.load %bufp : !llvm.ptr -> i64
    %term = llvm.call @store_byte(%buf, %n, %zero) : (i64,i64,i64) -> i64
    llvm.store %n, %lenp : i64, !llvm.ptr
    llvm.call @hist_reset_navigation() : () -> ()
    llvm.return
  }

  llvm.func internal @prompt_delete_word(%bufp: !llvm.ptr, %lenp: !llvm.ptr) {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %small = arith.constant false
    %len = llvm.load %lenp : !llvm.ptr -> i64
    %text = llvm.load %bufp : !llvm.ptr -> i64
    cf.br ^scan(%len, %zero : i64,i64)
  ^scan(%end: i64, %wanted: i64):
    %empty = arith.cmpi eq, %end, %zero : i64
    cf.cond_br %empty, ^truncate, ^previous
  ^previous:
    %prev = arith.subi %end, %one : i64
    %byte = llvm.call @load_byte(%text, %prev) : (i64,i64) -> i64
    %class = llvm.call @word_byte_class(%byte, %small) : (i64,i1) -> i64
    %same = arith.cmpi eq, %class, %wanted : i64
    %in_space = arith.cmpi eq, %wanted, %zero : i64
    %take = arith.ori %same, %in_space : i1
    cf.cond_br %take, ^scan(%prev, %class : i64,i64), ^truncate
  ^truncate:
    llvm.call @prompt_truncate(%bufp, %lenp, %end) : (!llvm.ptr,!llvm.ptr,i64) -> ()
    llvm.return
  }

  // Bounded appends return whether any bytes were inserted.
  llvm.func @prompt_append_bounded(%bufp: !llvm.ptr, %lenp: !llvm.ptr,
                                   %ch: i64, %max: i64) -> i1 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %len = llvm.load %lenp : !llvm.ptr -> i64
    %full = arith.cmpi uge, %len, %max : i64
    cf.cond_br %full, ^done, ^put
  ^put:
    %buf = llvm.load %bufp : !llvm.ptr -> i64
    %st = llvm.call @store_byte(%buf, %len, %ch) : (i64,i64,i64) -> i64
    %n = arith.addi %len, %c1 : i64
    llvm.store %n, %lenp : i64, !llvm.ptr
    %zt = llvm.call @store_byte(%buf, %n, %c0) : (i64,i64,i64) -> i64
    llvm.call @hist_reset_navigation() : () -> ()
    %inserted = arith.constant true
    llvm.return %inserted : i1
  ^done:
    %unchanged = arith.constant false
    llvm.return %unchanged : i1
  }

  // Clip a text insertion to the remaining room, not through a UTF-8 scalar.
  llvm.func internal @prompt_append_bounded_text(%bufp: !llvm.ptr, %lenp: !llvm.ptr,
                                                 %src: i64, %size: i64, %max: i64) -> i1 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %len = llvm.load %lenp : !llvm.ptr -> i64
    %room = arith.subi %max, %len : i64
    %limit = arith.minui %room, %size : i64
    %empty = arith.cmpi eq, %limit, %zero : i64
    cf.cond_br %empty, ^done, ^clipped
  ^clipped:
    %all = arith.cmpi eq, %limit, %size : i64
    cf.cond_br %all, ^append(%limit : i64), ^boundary
  ^boundary:
    %take = llvm.call @utf8_scalar_start(%src, %size, %limit) : (i64,i64,i64) -> i64
    %none = arith.cmpi eq, %take, %zero : i64
    cf.cond_br %none, ^done, ^append(%take : i64)
  ^append(%n: i64):
    %buf = llvm.load %bufp : !llvm.ptr -> i64
    %dst = arith.addi %buf, %len : i64
    %copy = llvm.call @memcpy(%dst, %src, %n) : (i64,i64,i64) -> i64
    %next = arith.addi %len, %n : i64
    %term = llvm.call @store_byte(%buf, %next, %zero) : (i64,i64,i64) -> i64
    llvm.store %next, %lenp : i64, !llvm.ptr
    llvm.call @hist_reset_navigation() : () -> ()
    %inserted = arith.constant true
    llvm.return %inserted : i1
  ^done:
    %unchanged = arith.constant false
    llvm.return %unchanged : i1
  }
