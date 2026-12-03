// Each history keeps up to 64 independently sized entries, with its own
// count and write position. Only one prompt is active, so navigation and
// its saved draft are shared. An age of zero represents the live line.
  // A slot fits one cache line: overflow mapping, capacity, byte length,
  // and up to 40 inline bytes. Ordinary histories need only one page.
  llvm.func internal @hist_slot(%hist: i64, %position: i64) -> !llvm.ptr {
    %mask = llvm.mlir.constant(63 : i64) : i64
    %slot = arith.andi %position, %mask : i64
    %base = llvm.inttoptr %hist : i64 to !llvm.ptr
    %entry = llvm.getelementptr %base[%slot] : (!llvm.ptr,i64) -> !llvm.ptr, !llvm.struct<(i64,i64,i64,!llvm.array<40 x i8>)>
    llvm.return %entry : !llvm.ptr
  }

  llvm.func internal @hist_inline(%len: i64) -> i1 {
    %room = arith.constant 40 : i64
    %fits = arith.cmpi ule, %len, %room : i64
    llvm.return %fits : i1
  }

  llvm.func internal @hist_text(%entry: !llvm.ptr, %length: i64) -> i64 {
    %fits = llvm.call @hist_inline(%length) : (i64) -> i1
    cf.cond_br %fits, ^embedded, ^overflow
  ^embedded:
    %payload = llvm.getelementptr %entry[3] : (!llvm.ptr) -> !llvm.ptr, i64
    %address = llvm.ptrtoint %payload : !llvm.ptr to i64
    llvm.return %address : i64
  ^overflow:
    %mapped = llvm.load %entry : !llvm.ptr -> i64
    llvm.return %mapped : i64
  }

  // Editing a recalled line makes it the live draft of a new history walk.
  llvm.func internal @hist_reset_navigation() {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %age = llvm.mlir.addressof @g_hist_age : !llvm.ptr
    llvm.store %zero, %age : i64, !llvm.ptr
    llvm.return
  }

  // Magnitude two selects prefix matching. Ctrl-P/N and PageUp/Down walk
  // every entry, without restricting the walk to the current draft prefix.
  llvm.func internal @hist_key_direction(%key: i64) -> i64 {
    cf.switch %key : i64, [
      default: ^none,
      16: ^older,
      14: ^newer,
      246: ^older,
      247: ^newer,
      248: ^prefix_older,
      249: ^prefix_newer
    ]
  ^older:
    %previous = arith.constant -1 : i64
    llvm.return %previous : i64
  ^newer:
    %next = arith.constant 1 : i64
    llvm.return %next : i64
  ^prefix_older:
    %previous_match = arith.constant -2 : i64
    llvm.return %previous_match : i64
  ^prefix_newer:
    %next_match = arith.constant 2 : i64
    llvm.return %next_match : i64
  ^none:
    %zero = arith.constant 0 : i64
    llvm.return %zero : i64
  }

// Keep nonempty entries unique and ordered by most recent use. A duplicate
// rotates only the fixed-size slots; out-of-line text never moves.
  llvm.func @hist_push(%bufp: !llvm.ptr, %lenp: !llvm.ptr,
                       %histp: !llvm.ptr, %hcap: !llvm.ptr,
                       %countp: !llvm.ptr, %nextp: !llvm.ptr) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %max = llvm.mlir.constant(64 : i64) : i64
    %len = llvm.load %lenp : !llvm.ptr -> i64
    %empty = arith.cmpi eq, %len, %z : i64
    cf.cond_br %empty, ^out(%z : i64), ^prepare
  ^prepare:
    %buf = llvm.load %bufp : !llvm.ptr -> i64
    %next = llvm.load %nextp : !llvm.ptr -> i64
    %count = llvm.load %countp : !llvm.ptr -> i64
    %hist = llvm.load %histp : !llvm.ptr -> i64
    %unallocated = arith.cmpi eq, %hist, %z : i64
    cf.cond_br %unallocated, ^init, ^find_recent
  ^init:
    %metadata_bytes = arith.constant 4096 : i64
    %meta = llvm.call @ensure_mapping(%histp, %hcap, %metadata_bytes) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %meta_failed = arith.cmpi slt, %meta, %z : i64
    cf.cond_br %meta_failed, ^out(%meta : i64), ^initialized
  ^initialized:
    %new_hist = llvm.load %histp : !llvm.ptr -> i64
    cf.br ^allocate(%new_hist : i64)
  ^find_recent:
    %oldest = arith.subi %next, %count : i64
    cf.br ^scan(%next : i64)
  ^scan(%after: i64):
    %finished = arith.cmpi eq, %after, %oldest : i64
    cf.cond_br %finished, ^allocate(%hist : i64), ^candidate
  ^candidate:
    %previous = arith.subi %after, %one : i64
    %slot = llvm.call @hist_slot(%hist, %previous) : (i64,i64) -> !llvm.ptr
    %candidate_lenp = llvm.getelementptr %slot[2] : (!llvm.ptr) -> !llvm.ptr, i64
    %candidate_len = llvm.load %candidate_lenp : !llvm.ptr -> i64
    %equal_len = arith.cmpi eq, %candidate_len, %len : i64
    cf.cond_br %equal_len, ^compare, ^scan(%previous : i64)
  ^compare:
    %candidate_text = llvm.call @hist_text(%slot, %candidate_len) : (!llvm.ptr,i64) -> i64
    %duplicate = llvm.call @bytes_equal(%buf, %candidate_text, %len) : (i64,i64,i64) -> i1
    cf.cond_br %duplicate, ^found_duplicate, ^scan(%previous : i64)
  ^found_duplicate:
    %already_latest = arith.cmpi eq, %after, %next : i64
    cf.cond_br %already_latest, ^out(%z : i64), ^save_descriptor
  ^save_descriptor:
    %record = llvm.load %slot : !llvm.ptr -> !llvm.struct<(i64,i64,i64,!llvm.array<40 x i8>)>
    cf.br ^rotate(%slot, %after : !llvm.ptr,i64)
  ^rotate(%destination: !llvm.ptr, %index: i64):
    %end = arith.cmpi eq, %index, %next : i64
    cf.cond_br %end, ^promote, ^shift
  ^shift:
    %source = llvm.call @hist_slot(%hist, %index) : (i64,i64) -> !llvm.ptr
    %moved = llvm.load %source : !llvm.ptr -> !llvm.struct<(i64,i64,i64,!llvm.array<40 x i8>)>
    llvm.store %moved, %destination : !llvm.struct<(i64,i64,i64,!llvm.array<40 x i8>)>, !llvm.ptr
    %following = arith.addi %index, %one : i64
    cf.br ^rotate(%source, %following : !llvm.ptr,i64)
  ^promote:
    llvm.store %record, %destination : !llvm.struct<(i64,i64,i64,!llvm.array<40 x i8>)>, !llvm.ptr
    cf.br ^out(%z : i64)
  ^allocate(%ring: i64):
    %entry = llvm.call @hist_slot(%ring, %next) : (i64,i64) -> !llvm.ptr
    %inline = llvm.call @hist_inline(%len) : (i64) -> i1
    %cap = llvm.getelementptr %entry[1] : (!llvm.ptr) -> !llvm.ptr, i64
    cf.cond_br %inline, ^inline_entry, ^reserve_overflow
  ^inline_entry:
    %overflow = llvm.load %entry : !llvm.ptr -> i64
    %mapped = arith.cmpi ne, %overflow, %z : i64
    cf.cond_br %mapped, ^release_overflow, ^store
  ^release_overflow:
    %capacity = llvm.load %cap : !llvm.ptr -> i64
    %released = llvm.call @buf_unmap(%overflow, %capacity) : (i64,i64) -> i64
    %release_failed = arith.cmpi slt, %released, %z : i64
    cf.cond_br %release_failed, ^out(%released : i64), ^clear_overflow
  ^clear_overflow:
    llvm.store %z, %entry : i64, !llvm.ptr
    llvm.store %z, %cap : i64, !llvm.ptr
    cf.br ^store
  ^reserve_overflow:
    %err = llvm.call @ensure_mapping_exact(%entry, %cap, %len) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %failed = arith.cmpi slt, %err, %z : i64
    cf.cond_br %failed, ^out(%err : i64), ^store
  ^store:
    %dst = llvm.call @hist_text(%entry, %len) : (!llvm.ptr,i64) -> i64
    %cp = llvm.call @memcpy(%dst, %buf, %len) : (i64,i64,i64) -> i64
    %entry_lenp = llvm.getelementptr %entry[2] : (!llvm.ptr) -> !llvm.ptr, i64
    llvm.store %len, %entry_lenp : i64, !llvm.ptr
    %advanced = arith.addi %next, %one : i64
    %full = arith.cmpi eq, %count, %max : i64
    %inc = arith.addi %count, %one : i64
    %nc = arith.select %full, %count, %inc : i64
    llvm.store %nc, %countp : i64, !llvm.ptr
    llvm.store %advanced, %nextp : i64, !llvm.ptr
    cf.br ^out(%z : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

// Return 1 on recall, 0 on a miss, or a negative allocation error. The live
// buffer is fixed or grow-only, so any text previously saved from it fits.
  llvm.func @hist_recall(%dir: i64, %bufp: !llvm.ptr, %lenp: !llvm.ptr,
                         %histp: !llvm.ptr, %countp: !llvm.ptr,
                         %nextp: !llvm.ptr) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %minus_one = llvm.mlir.constant(-1 : i64) : i64
    %ap = llvm.mlir.addressof @g_hist_age : !llvm.ptr
    %age = llvm.load %ap : !llvm.ptr -> i64
    %buf = llvm.load %bufp : !llvm.ptr -> i64
    %dp = llvm.mlir.addressof @g_hist_draft : !llvm.ptr
    %dlp = llvm.mlir.addressof @g_hist_draft_len : !llvm.ptr
    %atdraft = arith.cmpi eq, %age, %z : i64
    %older = arith.cmpi slt, %dir, %z : i64
    %step = arith.select %older, %one, %minus_one : i64
    %newer = arith.cmpi sgt, %dir, %z : i64
    %no_more = arith.andi %atdraft, %newer : i1
    cf.cond_br %no_more, ^unchanged, ^prepare
  ^prepare:
    %plain_dir = arith.subi %z, %step : i64
    %all = arith.cmpi eq, %dir, %plain_dir : i64
    %live_len = llvm.load %lenp : !llvm.ptr -> i64
    %saved_len = llvm.load %dlp : !llvm.ptr -> i64
    %saved = llvm.load %dp : !llvm.ptr -> i64
    %draft_len = arith.select %atdraft, %live_len, %saved_len : i64
    %draft = arith.select %atdraft, %buf, %saved : i64
    %prefix_len = arith.select %all, %z, %draft_len : i64
    %count = llvm.load %countp : !llvm.ptr -> i64
    %nextpos = llvm.load %nextp : !llvm.ptr -> i64
    %hist = llvm.load %histp : !llvm.ptr -> i64
    cf.br ^move(%age : i64)
  ^move(%from_age: i64):
    %entry_age = arith.addi %from_age, %step : i64
    %too_old = arith.cmpi ugt, %entry_age, %count : i64
    cf.cond_br %too_old, ^unchanged, ^choose
  ^choose:
    %restore = arith.cmpi eq, %entry_age, %z : i64
    cf.cond_br %restore, ^copy(%draft, %draft_len, %z : i64,i64,i64), ^entry
  ^entry:
    %position = arith.subi %nextpos, %entry_age : i64
    %entry = llvm.call @hist_slot(%hist, %position) : (i64,i64) -> !llvm.ptr
    %entry_lenp = llvm.getelementptr %entry[2] : (!llvm.ptr) -> !llvm.ptr, i64
    %entry_len = llvm.load %entry_lenp : !llvm.ptr -> i64
    %long_enough = arith.cmpi uge, %entry_len, %prefix_len : i64
    cf.cond_br %long_enough, ^match, ^move(%entry_age : i64)
  ^match:
    %text = llvm.call @hist_text(%entry, %entry_len) : (!llvm.ptr,i64) -> i64
    %no_prefix = arith.cmpi eq, %prefix_len, %z : i64
    cf.cond_br %no_prefix, ^found, ^compare
  ^compare:
    %matches = llvm.call @bytes_equal(%draft, %text, %prefix_len) : (i64,i64,i64) -> i1
    cf.cond_br %matches, ^found, ^move(%entry_age : i64)
  ^found:
    cf.cond_br %atdraft, ^save, ^copy(%text, %entry_len, %entry_age : i64,i64,i64)
  ^save:
    %empty = arith.cmpi eq, %live_len, %z : i64
    cf.cond_br %empty, ^saved_draft, ^allocate_draft
  ^allocate_draft:
    %dcp = llvm.mlir.addressof @g_hist_draft_cap : !llvm.ptr
    %err = llvm.call @ensure_mapping(%dp, %dcp, %live_len) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %failed = arith.cmpi slt, %err, %z : i64
    cf.cond_br %failed, ^fail, ^copy_draft
  ^copy_draft:
    %draft_dst = llvm.load %dp : !llvm.ptr -> i64
    %saved_bytes = llvm.call @memcpy(%draft_dst, %buf, %live_len) : (i64,i64,i64) -> i64
    cf.br ^saved_draft
  ^saved_draft:
    llvm.store %live_len, %dlp : i64, !llvm.ptr
    cf.br ^copy(%text, %entry_len, %entry_age : i64,i64,i64)
  ^copy(%from: i64, %len: i64, %newage: i64):
    %blank = arith.cmpi eq, %len, %z : i64
    cf.cond_br %blank, ^apply(%len, %newage : i64,i64), ^write
  ^write:
    %cp = llvm.call @memcpy(%buf, %from, %len) : (i64,i64,i64) -> i64
    cf.br ^apply(%len, %newage : i64,i64)
  ^apply(%nbytes: i64, %updated: i64):
    %term = llvm.call @store_byte(%buf, %nbytes, %z) : (i64,i64,i64) -> i64
    llvm.store %nbytes, %lenp : i64, !llvm.ptr
    llvm.store %updated, %ap : i64, !llvm.ptr
    llvm.return %one : i64
  ^unchanged:
    llvm.return %z : i64
  ^fail:
    llvm.return %err : i64
  }

  llvm.func @hist_report_error(%result: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %bad = arith.cmpi slt, %result, %z : i64
    cf.cond_br %bad, ^report, ^out
  ^report:
    %msg = llvm.mlir.addressof @m_prompt_history_memory : !llvm.ptr
    %len = llvm.mlir.constant(33 : i64) : i64
    %st = llvm.call @set_status_global(%msg, %len) : (!llvm.ptr,i64) -> i64
    cf.br ^out
  ^out:
    llvm.return %z : i64
  }
