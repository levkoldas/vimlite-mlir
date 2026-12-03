// ---------------------------------------------------------------------------
// Document editing wrappers
// ---------------------------------------------------------------------------
  llvm.func @doc_byte_at(%off: i64) -> i64 {
    %r = llvm.call @pt_byte_at(%off) : (i64) -> i64
    llvm.return %r : i64
  }



  llvm.func @doc_copy_range(%src: i64, %dst: i64, %len: i64) -> i64 {
    %r = llvm.call @pt_copy_range(%src, %dst, %len) : (i64,i64,i64) -> i64
    llvm.return %r : i64
  }

  // The insertion offset can differ from the cursor captured for undo.
  llvm.func @insert_byte(%off: i64, %ch: i64, %after: i1, %inline: i1) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c10 = llvm.mlir.constant(10 : i64) : i64
    %no_origin = llvm.mlir.constant(-1 : i64) : i64
    %isnl = arith.cmpi eq, %ch, %c10 : i64
    cf.cond_br %isnl, ^nlhook, ^proceed(%no_origin : i64)
  ^nlhook:
    %cp = llvm.mlir.addressof @g_oil_active : !llvm.ptr
    %a = llvm.load %cp : !llvm.ptr -> i64
    %on = arith.cmpi ne, %a, %c0 : i64
    cf.cond_br %on, ^nlon, ^proceed(%no_origin : i64)
  ^nlon:
    %oline = llvm.call @current_line(%off) : (i64) -> i64
    %ls = llvm.call @line_start(%oline) : (i64) -> i64
    %next_line = arith.addi %oline, %c1 : i64
    %not_at_start = arith.cmpi ne, %off, %ls : i64
    %new_origin_after = arith.ori %after, %not_at_start : i1
    %row = arith.select %new_origin_after, %next_line, %oline : i64
    %ocp = llvm.mlir.addressof @g_oil_line_origin_count : !llvm.ptr
    %count = llvm.load %ocp : !llvm.ptr -> i64
    %reserved = llvm.call @oil_origin_ensure(%count) : (i64) -> i64
    %origin_failed = arith.cmpi slt, %reserved, %c0 : i64
    cf.cond_br %origin_failed, ^error(%reserved : i64), ^proceed(%row : i64)
  ^proceed(%origin_row: i64):
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %c127 = llvm.mlir.constant(127 : i64) : i64
    %vp = llvm.mlir.addressof @g_col_cache_valid : !llvm.ptr
    %valid = llvm.load %vp : !llvm.ptr -> i64
    %warm = arith.cmpi ne, %valid, %c0 : i64
    %ccp = llvm.mlir.addressof @g_col_cache_cursor : !llvm.ptr
    %cached = llvm.load %ccp : !llvm.ptr -> i64
    %samecursor = arith.cmpi eq, %cached, %off : i64
    %eligible = arith.andi %warm, %samecursor : i1
    %lo = arith.cmpi uge, %ch, %c32 : i64
    %hi = arith.cmpi ult, %ch, %c127 : i64
    %printable = arith.andi %lo, %hi : i1
    %cacheupd = arith.andi %eligible, %printable : i1
    %ir = llvm.call @pt_insert_byte(%off, %ch, %inline) : (i64,i64,i1) -> i64
    %failed = arith.cmpi slt, %ir, %c0 : i64
    cf.cond_br %failed, ^error(%ir : i64), ^origin
  ^origin:
    %insert_origin = arith.cmpi sge, %origin_row, %c0 : i64
    cf.cond_br %insert_origin, ^publish_origin, ^inserted
  ^publish_origin:
    llvm.call @oil_origin_insert_reserved(%origin_row, %c1, %no_origin) : (i64,i64,i64) -> ()
    cf.br ^inserted
  ^error(%err: i64):
    %message = llvm.call @edit_memory_error(%err) : (i64) -> i64
    llvm.return %message : i64
  ^inserted:
    %cur2 = arith.addi %off, %c1 : i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    llvm.store %cur2, %curp : i64, !llvm.ptr
    %dirtyp = llvm.mlir.addressof @g_dirty : !llvm.ptr
    llvm.store %c1, %dirtyp : i64, !llvm.ptr
    cf.cond_br %cacheupd, ^cacheupd, ^cacheinv
  ^cacheupd:
    llvm.store %cur2, %ccp : i64, !llvm.ptr
    %colp = llvm.mlir.addressof @g_col_cache_col : !llvm.ptr
    %oldcol = llvm.load %colp : !llvm.ptr -> i64
    %newcol = arith.addi %oldcol, %c1 : i64
    llvm.store %newcol, %colp : i64, !llvm.ptr
    cf.br ^aftercache
  ^cacheinv:
    %inv = llvm.call @col_cache_invalidate() : () -> i64
    cf.br ^aftercache
  ^aftercache:
    llvm.return %c0 : i64
  }

  llvm.func @delete_core(%off: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %none = llvm.mlir.constant(-1 : i64) : i64
    %ap = llvm.mlir.addressof @g_oil_active : !llvm.ptr
    %a = llvm.load %ap : !llvm.ptr -> i64
    %on = arith.cmpi ne, %a, %zero : i64
    cf.cond_br %on, ^origin, ^delete(%none : i64)
  ^origin:
    %line = llvm.call @current_line(%off) : (i64) -> i64
    %start = llvm.call @line_start(%line) : (i64) -> i64
    %empty_left = arith.cmpi eq, %off, %start : i64
    %right = arith.addi %line, %one : i64
    %discard = arith.select %empty_left, %line, %right : i64
    cf.br ^delete(%discard : i64)
  ^delete(%row: i64):
    %result = llvm.call @pt_replace_in_group(%off, %one, %zero, %zero) : (i64,i64,i64,i64) -> i64
    %failed = arith.cmpi slt, %result, %zero : i64
    cf.cond_br %failed, ^out, ^check_origin
  ^check_origin:
    %has_origin = arith.cmpi sge, %row, %zero : i64
    cf.cond_br %has_origin, ^remove_origin, ^out
  ^remove_origin:
    %removed = llvm.call @oil_origin_delete(%row, %one) : (i64,i64) -> i64
    cf.br ^out
  ^out:
    llvm.return %result : i64
  }

