// Each window's ring holds jump origins, not destinations. Index == count is
// the live position. The first backward traversal remembers that position
// separately, so ordinary moves after a jump do not break Ctrl-I.
// Window slots hold seven metadata words (head, count, index, resume pair,
// context pair) followed by 100 pairs of byte offset and buffer number.
  llvm.mlir.global internal @g_window_jumps() : !llvm.array<64 x !llvm.array<207 x i64>>
  llvm.mlir.global internal @g_file_marks() : !llvm.array<416 x i8>
  llvm.mlir.global internal constant @m_mark_missing("Mark not set") : !llvm.array<12 x i8>
  llvm.mlir.global internal constant @m_oil_float_jump("Close floating Oil before jumping") : !llvm.array<33 x i8>
  llvm.mlir.global internal constant @m_oil_jump("Close Oil before jumping") : !llvm.array<24 x i8>
  llvm.mlir.global internal constant @m_oil_target_jump("Target is suspended in Oil") : !llvm.array<26 x i8>

  llvm.func internal @jump_window_state(%win: i64) -> !llvm.ptr {
    %base = llvm.mlir.addressof @g_window_jumps : !llvm.ptr
    %state = llvm.getelementptr %base[0, %win] : (!llvm.ptr, i64) -> !llvm.ptr, !llvm.array<64 x !llvm.array<207 x i64>>
    llvm.return %state : !llvm.ptr
  }

  llvm.func internal @jump_current_window_state() -> !llvm.ptr {
    %wp = llvm.mlir.addressof @g_cur_win : !llvm.ptr
    %win = llvm.load %wp : !llvm.ptr -> i64
    %state = llvm.call @jump_window_state(%win) : (i64) -> !llvm.ptr
    llvm.return %state : !llvm.ptr
  }

  llvm.func internal @jump_clear_current() {
    %zero = arith.constant 0 : i64
    %state = llvm.call @jump_current_window_state() : () -> !llvm.ptr
    %count = llvm.getelementptr %state[1] : (!llvm.ptr) -> !llvm.ptr, i64
    %index = llvm.getelementptr %state[2] : (!llvm.ptr) -> !llvm.ptr, i64
    // No entries are reachable after resetting the ring. The context mark
    // is independent, and the next backward traversal saves a new resume.
    llvm.store %zero, %state : i64, !llvm.ptr
    llvm.store %zero, %count : i64, !llvm.ptr
    llvm.store %zero, %index : i64, !llvm.ptr
    llvm.return
  }

  // A split (including a new tab) inherits only the source's occupied state.
  // Overwrite the metadata even for empty history so a reused slot is clean.
  llvm.func internal @jump_copy_to_window(%win: i64) {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %capacity = llvm.mlir.constant(100 : i64) : i64
    %stride = llvm.mlir.constant(16 : i64) : i64
    %metadata = llvm.mlir.constant(56 : i64) : i64
    %src = llvm.call @jump_current_window_state() : () -> !llvm.ptr
    %dst = llvm.call @jump_window_state(%win) : (i64) -> !llvm.ptr
    %src_addr = llvm.ptrtoint %src : !llvm.ptr to i64
    %dst_addr = llvm.ptrtoint %dst : !llvm.ptr to i64
    %state = llvm.call @memcpy(%dst_addr, %src_addr, %metadata) : (i64,i64,i64) -> i64
    %cp = llvm.getelementptr %src[1] : (!llvm.ptr) -> !llvm.ptr, i64
    %count = llvm.load %cp : !llvm.ptr -> i64
    %empty = arith.cmpi eq, %count, %zero : i64
    cf.cond_br %empty, ^out, ^entries
  ^entries:
    %head = llvm.load %src : !llvm.ptr -> i64
    %src_ring = arith.addi %src_addr, %metadata : i64
    %dst_ring = arith.addi %dst_addr, %metadata : i64
    %offset = arith.muli %head, %stride : i64
    %src_head = arith.addi %src_ring, %offset : i64
    %dst_head = arith.addi %dst_ring, %offset : i64
    %available = arith.subi %capacity, %head : i64
    %first_count = arith.minui %count, %available : i64
    %first_size = arith.muli %first_count, %stride : i64
    %first = llvm.call @memcpy(%dst_head, %src_head, %first_size) : (i64,i64,i64) -> i64
    %rest = arith.subi %count, %first_count : i64
    %wrapped = arith.cmpi ne, %rest, %zero : i64
    cf.cond_br %wrapped, ^wrap, ^out
  ^wrap:
    %size = arith.muli %rest, %stride : i64
    %second = llvm.call @memcpy(%dst_ring, %src_ring, %size) : (i64,i64,i64) -> i64
    cf.br ^out
  ^out:
    llvm.return
  }

  llvm.func internal @jump_buffer_number() -> i64 {
    %number_field = llvm.mlir.constant(16 : i64) : i64
    %cbp = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %cb = llvm.load %cbp : !llvm.ptr -> i64
    %nr = llvm.call @buf_get(%cb, %number_field) : (i64,i64) -> i64
    llvm.return %nr : i64
  }

  llvm.func internal @jump_target_buffer(%nr: i64, %known_nr: i64, %known_slot: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %missing = llvm.mlir.constant(-1 : i64) : i64
    %same = arith.cmpi eq, %nr, %known_nr : i64
    cf.cond_br %same, ^known, ^check
  ^known:
    llvm.return %known_slot : i64
  ^check:
    %unset = arith.cmpi eq, %nr, %zero : i64
    cf.cond_br %unset, ^not_set, ^lookup
  ^lookup:
    %target = llvm.call @buf_find_by_nr(%nr) : (i64) -> i64
    llvm.return %target : i64
  ^not_set:
    llvm.return %missing : i64
  }

  llvm.func internal @jump_remember_context(%state: !llvm.ptr, %pos: i64, %nr: i64) {
    %pp = llvm.getelementptr %state[5] : (!llvm.ptr) -> !llvm.ptr, i64
    %np = llvm.getelementptr %state[6] : (!llvm.ptr) -> !llvm.ptr, i64
    llvm.store %pos, %pp : i64, !llvm.ptr
    llvm.store %nr, %np : i64, !llvm.ptr
    llvm.return
  }

  llvm.func internal @jump_ring_address(%buf: i64, %head: i64, %i: i64) -> i64 {
    %max = llvm.mlir.constant(100 : i64) : i64
    %stride = llvm.mlir.constant(16 : i64) : i64
    %absolute = arith.addi %head, %i : i64
    %slot = arith.remui %absolute, %max : i64
    %off = arith.muli %slot, %stride : i64
    %addr = arith.addi %buf, %off : i64
    llvm.return %addr : i64
  }

  llvm.func internal @jump_record_origin(%from: i64, %nr: i64) {
    // Listing offsets must not enter the suspended document's history.
    %listing = llvm.call @jump_in_temporary_oil() : () -> i1
    cf.cond_br %listing, ^out, ^record
  ^record:
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %eight = llvm.mlir.constant(8 : i64) : i64
    %max = llvm.mlir.constant(100 : i64) : i64
    %state = llvm.call @jump_current_window_state() : () -> !llvm.ptr
    llvm.call @jump_remember_context(%state, %from, %nr) : (!llvm.ptr,i64,i64) -> ()
    %ring = llvm.getelementptr %state[7] : (!llvm.ptr) -> !llvm.ptr, i64
    %buf = llvm.ptrtoint %ring : !llvm.ptr to i64
    %cp = llvm.getelementptr %state[1] : (!llvm.ptr) -> !llvm.ptr, i64
    %count = llvm.load %cp : !llvm.ptr -> i64
    %ip = llvm.getelementptr %state[2] : (!llvm.ptr) -> !llvm.ptr, i64
    %idx = llvm.load %ip : !llvm.ptr -> i64
    %head = llvm.load %state : !llvm.ptr -> i64
    %after = arith.addi %idx, %one : i64
    %kept = arith.minui %after, %count : i64
    %none = arith.cmpi eq, %kept, %zero : i64
    cf.cond_br %none, ^append, ^deduplicate
  ^deduplicate:
    %last = arith.subi %kept, %one : i64
    %addr = llvm.call @jump_ring_address(%buf, %head, %last) : (i64,i64,i64) -> i64
    %prev_pos = llvm.call @ld64(%addr) : (i64) -> i64
    %idaddr = arith.addi %addr, %eight : i64
    %prev_nr = llvm.call @ld64(%idaddr) : (i64) -> i64
    %same_nr = arith.cmpi eq, %prev_nr, %nr : i64
    cf.cond_br %same_nr, ^compare_pos, ^append
  ^compare_pos:
    %same_pos = arith.cmpi eq, %prev_pos, %from : i64
    cf.cond_br %same_pos, ^publish(%kept : i64), ^check_stale
  ^check_stale:
    // Normalization can only move the last origin to an earlier byte.
    %may_match = arith.cmpi ugt, %prev_pos, %from : i64
    cf.cond_br %may_match, ^normalize, ^append
  ^normalize:
    %cbp = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %current_slot = llvm.load %cbp : !llvm.ptr -> i64
    %current_nr = llvm.call @jump_buffer_number() : () -> i64
    %origin = llvm.call @jump_target_buffer(%nr, %current_nr, %current_slot) : (i64,i64,i64) -> i64
    %normalized = llvm.call @jump_normalize_position(%origin, %current_slot, %prev_pos) : (i64,i64,i64) -> i64
    %duplicate = arith.cmpi eq, %normalized, %from : i64
    cf.cond_br %duplicate, ^refresh, ^append
  ^refresh:
    // Reuse the entry instead of evicting an older one. Keep the new
    // jump's actual origin, even if another edit later changes the clamp.
    %updated = llvm.call @st64(%addr, %from) : (i64,i64) -> i64
    cf.br ^publish(%kept : i64)
  ^append:
    %full = arith.cmpi eq, %kept, %max : i64
    cf.cond_br %full, ^evict, ^store(%head, %kept : i64,i64)
  ^evict:
    %advance = arith.addi %head, %one : i64
    %new_head = arith.remui %advance, %max : i64
    llvm.store %new_head, %state : i64, !llvm.ptr
    %last_slot = arith.subi %max, %one : i64
    cf.br ^store(%new_head, %last_slot : i64,i64)
  ^store(%front: i64, %slot: i64):
    %dst = llvm.call @jump_ring_address(%buf, %front, %slot) : (i64,i64,i64) -> i64
    %put_pos = llvm.call @st64(%dst, %from) : (i64,i64) -> i64
    %dst_nr = arith.addi %dst, %eight : i64
    %put_nr = llvm.call @st64(%dst_nr, %nr) : (i64,i64) -> i64
    %size = arith.addi %slot, %one : i64
    cf.br ^publish(%size : i64)
  ^publish(%new_count: i64):
    llvm.store %new_count, %cp : i64, !llvm.ptr
    llvm.store %new_count, %ip : i64, !llvm.ptr
    cf.br ^out
  ^out:
    llvm.return
  }

  llvm.func internal @jump_record_transition(%from: i64, %nr: i64) {
    %cp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %to = llvm.load %cp : !llvm.ptr -> i64
    %current = llvm.call @jump_buffer_number() : () -> i64
    %diff_pos = arith.cmpi ne, %from, %to : i64
    %diff_buf = arith.cmpi ne, %nr, %current : i64
    %moved = arith.ori %diff_pos, %diff_buf : i1
    cf.cond_br %moved, ^record, ^out
  ^record:
    llvm.call @jump_record_origin(%from, %nr) : (i64,i64) -> ()
    cf.br ^out
  ^out:
    llvm.return
  }

  llvm.func internal @jump_record_if_moved(%from: i64) {
    %cp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %to = llvm.load %cp : !llvm.ptr -> i64
    %moved = arith.cmpi ne, %from, %to : i64
    cf.cond_br %moved, ^record, ^out
  ^record:
    %nr = llvm.call @jump_buffer_number() : () -> i64
    llvm.call @jump_record_origin(%from, %nr) : (i64,i64) -> ()
    cf.br ^out
  ^out:
    llvm.return
  }

  // A temporary listing borrows the document's buffer number, unlike a
  // standalone directory buffer. Floating Oil also owns a live overlay.
  llvm.func internal @jump_in_temporary_oil() -> i1 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %fp = llvm.mlir.addressof @g_oil_float_active : !llvm.ptr
    %floating = llvm.load %fp : !llvm.ptr -> i64
    %is_float = arith.cmpi ne, %floating, %zero : i64
    cf.cond_br %is_float, ^out(%is_float : i1), ^check_return
  ^check_return:
    %rp = llvm.mlir.addressof @g_oil_return_valid : !llvm.ptr
    %saved = llvm.load %rp : !llvm.ptr -> i64
    %has_return = arith.cmpi ne, %saved, %zero : i64
    cf.cond_br %has_return, ^check_listing, ^out(%has_return : i1)
  ^check_listing:
    %op = llvm.mlir.addressof @g_oil_active : !llvm.ptr
    %oil = llvm.load %op : !llvm.ptr -> i64
    %listing = arith.cmpi ne, %oil, %zero : i64
    cf.br ^out(%listing : i1)
  ^out(%blocked: i1):
    llvm.return %blocked : i1
  }

  llvm.func internal @jump_saved_temporary_oil(%slot: i64) -> i1 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %return_field = llvm.mlir.constant(816 : i64) : i64
    %saved = llvm.call @buf_get(%slot, %return_field) : (i64,i64) -> i64
    %has_return = arith.cmpi ne, %saved, %zero : i64
    cf.cond_br %has_return, ^check_listing, ^out(%has_return : i1)
  ^check_listing:
    %oil_field = llvm.mlir.constant(360 : i64) : i64
    %oil = llvm.call @buf_get(%slot, %oil_field) : (i64,i64) -> i64
    %listing = arith.cmpi ne, %oil, %zero : i64
    cf.br ^out(%listing : i1)
  ^out(%blocked: i1):
    llvm.return %blocked : i1
  }

  llvm.func internal @jump_blocked_by_oil() -> i1 {
    %blocked = llvm.call @jump_in_temporary_oil() : () -> i1
    cf.cond_br %blocked, ^report, ^out
  ^report:
    %zero = llvm.mlir.constant(0 : i64) : i64
    %fp = llvm.mlir.addressof @g_oil_float_active : !llvm.ptr
    %floating = llvm.load %fp : !llvm.ptr -> i64
    %is_float = arith.cmpi ne, %floating, %zero : i64
    %float_msg = llvm.mlir.addressof @m_oil_float_jump : !llvm.ptr
    %float_len = llvm.mlir.constant(33 : i64) : i64
    %oil_msg = llvm.mlir.addressof @m_oil_jump : !llvm.ptr
    %oil_len = llvm.mlir.constant(24 : i64) : i64
    %msg = arith.select %is_float, %float_msg, %oil_msg : !llvm.ptr
    %len = arith.select %is_float, %float_len, %oil_len : i64
    %status = llvm.call @set_status_global(%msg, %len) : (!llvm.ptr,i64) -> i64
    cf.br ^out
  ^out:
    llvm.return %blocked : i1
  }

  llvm.func @jump_step(%dir: i64, %steps: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %blocked = llvm.call @jump_blocked_by_oil() : () -> i1
    cf.cond_br %blocked, ^oil_error, ^history
  ^oil_error:
    %error = llvm.mlir.constant(-1 : i64) : i64
    llvm.return %error : i64
  ^history:
    %one = llvm.mlir.constant(1 : i64) : i64
    %eight = llvm.mlir.constant(8 : i64) : i64
    %state = llvm.call @jump_current_window_state() : () -> !llvm.ptr
    %ip = llvm.getelementptr %state[2] : (!llvm.ptr) -> !llvm.ptr, i64
    %idx = llvm.load %ip : !llvm.ptr -> i64
    %cp = llvm.getelementptr %state[1] : (!llvm.ptr) -> !llvm.ptr, i64
    %count = llvm.load %cp : !llvm.ptr -> i64
    %live = arith.cmpi eq, %idx, %count : i64
    %requested = arith.maxui %steps, %one : i64
    %backward = arith.cmpi slt, %dir, %zero : i64
    %rp = llvm.getelementptr %state[3] : (!llvm.ptr) -> !llvm.ptr, i64
    %rn = llvm.getelementptr %state[4] : (!llvm.ptr) -> !llvm.ptr, i64
    %cursor = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %oldpos = llvm.load %cursor : !llvm.ptr -> i64
    %cbp = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %oldslot = llvm.load %cbp : !llvm.ptr -> i64
    %oldnr = llvm.call @jump_buffer_number() : () -> i64
    %head = llvm.load %state : !llvm.ptr -> i64
    %ring = llvm.getelementptr %state[7] : (!llvm.ptr) -> !llvm.ptr, i64
    %buf = llvm.ptrtoint %ring : !llvm.ptr to i64
    // Scan logical destinations before switching views. A count does not
    // open intermediate buffers or change their folds or alternate file.
    cf.br ^step(%idx, %idx, %oldslot, %oldnr, %oldpos, %requested : i64,i64,i64,i64,i64,i64)
  ^step(%previous: i64, %selected: i64, %last_slot: i64, %last_nr: i64, %last_pos: i64, %remaining: i64):
    %next = arith.addi %previous, %dir : i64
    %past = arith.cmpi ugt, %next, %count : i64
    cf.cond_br %past, ^finish(%selected, %last_slot, %last_pos : i64,i64,i64), ^dispatch
  ^dispatch:
    %to_live = arith.cmpi eq, %next, %count : i64
    cf.cond_br %to_live, ^resume, ^entry
  ^resume:
    %resume_pos = llvm.load %rp : !llvm.ptr -> i64
    %resume_nr = llvm.load %rn : !llvm.ptr -> i64
    cf.br ^candidate(%resume_pos, %resume_nr : i64,i64)
  ^entry:
    %addr = llvm.call @jump_ring_address(%buf, %head, %next) : (i64,i64,i64) -> i64
    %pos = llvm.call @ld64(%addr) : (i64) -> i64
    %nraddr = arith.addi %addr, %eight : i64
    %nr = llvm.call @ld64(%nraddr) : (i64) -> i64
    cf.br ^candidate(%pos, %nr : i64,i64)
  ^candidate(%target_pos: i64, %target_nr: i64):
    %target = llvm.call @jump_target_buffer(%target_nr, %last_nr, %last_slot) : (i64,i64,i64) -> i64
    %exists = arith.cmpi sge, %target, %zero : i64
    cf.cond_br %exists, ^check_target, ^skip
  ^check_target:
    %same_buf = arith.cmpi eq, %target, %last_slot : i64
    %active = arith.cmpi eq, %target, %oldslot : i64
    %checked = arith.ori %same_buf, %active : i1
    cf.cond_br %checked, ^normalize, ^check_saved
  ^check_saved:
    %listing = llvm.call @jump_saved_temporary_oil(%target) : (i64) -> i1
    cf.cond_br %listing, ^skip, ^normalize
  ^normalize:
    %position = llvm.call @jump_normalize_position(%target, %oldslot, %target_pos) : (i64,i64,i64) -> i64
    %same_pos = arith.cmpi eq, %position, %last_pos : i64
    %duplicate = arith.andi %same_buf, %same_pos : i1
    cf.cond_br %duplicate, ^skip, ^distinct
  ^skip:
    // An unavailable or duplicate resume adds no step. The last reachable
    // destination is already live when there is nowhere further to go.
    cf.cond_br %to_live, ^finish(%next, %last_slot, %last_pos : i64,i64,i64), ^step(%next, %selected, %last_slot, %last_nr, %last_pos, %remaining : i64,i64,i64,i64,i64,i64)
  ^distinct:
    // After the last requested forward step, look through duplicates and
    // deleted entries for the live endpoint, but don't take another step.
    %exhausted = arith.cmpi eq, %remaining, %zero : i64
    cf.cond_br %exhausted, ^finish(%selected, %last_slot, %last_pos : i64,i64,i64), ^accept
  ^accept:
    %left = arith.subi %remaining, %one : i64
    %completed = arith.cmpi eq, %left, %zero : i64
    %stop_backward = arith.andi %completed, %backward : i1
    %stop = arith.ori %stop_backward, %to_live : i1
    cf.cond_br %stop, ^finish(%next, %target, %position : i64,i64,i64), ^step(%next, %next, %target, %target_nr, %position, %left : i64,i64,i64,i64,i64,i64)
  ^finish(%index: i64, %slot: i64, %destination: i64):
    %progress = arith.cmpi ne, %index, %idx : i64
    cf.cond_br %progress, ^remember, ^out
  ^remember:
    // The only traversal that can progress from live is backward.
    cf.cond_br %live, ^save_return, ^publish
  ^save_return:
    llvm.store %oldpos, %rp : i64, !llvm.ptr
    llvm.store %oldnr, %rn : i64, !llvm.ptr
    cf.br ^publish
  ^publish:
    llvm.store %index, %ip : i64, !llvm.ptr
    %changed_buf = arith.cmpi ne, %slot, %oldslot : i64
    %changed_pos = arith.cmpi ne, %destination, %oldpos : i64
    %moved = arith.ori %changed_buf, %changed_pos : i1
    cf.cond_br %moved, ^go, ^out
  ^go:
    // History can leave a modified buffer parked by another kind of jump.
    %switched = llvm.call @buf_switch_in_win(%slot) : (i64) -> i64
    llvm.call @jump_remember_context(%state, %oldpos, %oldnr) : (!llvm.ptr,i64,i64) -> ()
    llvm.call @jump_place(%destination, %zero) : (i64,i64) -> ()
    %msg = llvm.mlir.addressof @m_jump : !llvm.ptr
    %size = llvm.mlir.constant(4 : i64) : i64
    %status = llvm.call @set_status_global(%msg, %size) : (!llvm.ptr,i64) -> i64
    cf.br ^out
  ^out:
    llvm.return %zero : i64
  }

  // Stored positions can outlive the text that originally occupied them.
  llvm.func internal @jump_normalize_position(%slot: i64, %live: i64, %pos: i64) -> i64 {
    %active = arith.cmpi eq, %slot, %live : i64
    cf.cond_br %active, ^current, ^saved
  ^current:
    %lp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %len = llvm.load %lp : !llvm.ptr -> i64
    %text = llvm.call @pt_borrow_text() : () -> i64
    cf.br ^clamp(%text, %len : i64,i64)
  ^saved:
    %length_field = llvm.mlir.constant(48 : i64) : i64
    %text_field = llvm.mlir.constant(56 : i64) : i64
    %saved_len = llvm.call @buf_get(%slot, %length_field) : (i64,i64) -> i64
    %saved_text = llvm.call @buf_get(%slot, %text_field) : (i64,i64) -> i64
    cf.br ^clamp(%saved_text, %saved_len : i64,i64)
  ^clamp(%base: i64, %length: i64):
    %position = llvm.call @normal_cursor_at(%base, %length, %pos) : (i64,i64,i64) -> i64
    llvm.return %position : i64
  }

  // Interpret a saved offset as a Normal-mode cursor in the current text.
  llvm.func internal @normal_cursor_at(%base: i64, %length: i64, %pos: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %lf = llvm.mlir.constant(10 : i64) : i64
    %bounded = arith.minui %pos, %length : i64
    %at_start = arith.cmpi eq, %bounded, %zero : i64
    cf.cond_br %at_start, ^out(%zero : i64), ^boundary
  ^boundary:
    %at_eof = arith.cmpi eq, %bounded, %length : i64
    cf.cond_br %at_eof, ^previous, ^cursor_byte
  ^cursor_byte:
    %byte = llvm.call @load_byte(%base, %bounded) : (i64,i64) -> i64
    %at_newline = arith.cmpi eq, %byte, %lf : i64
    cf.cond_br %at_newline, ^previous, ^scalar(%bounded : i64)
  ^previous:
    // LF and EOF are valid only on an empty row. At the end of a
    // nonempty row, land on its last scalar rather than past the text.
    %last = arith.subi %bounded, %one : i64
    %prev_byte = llvm.call @load_byte(%base, %last) : (i64,i64) -> i64
    %empty_row = arith.cmpi eq, %prev_byte, %lf : i64
    cf.cond_br %empty_row, ^out(%bounded : i64), ^scalar(%last : i64)
  ^scalar(%offset: i64):
    %safe = llvm.call @utf8_scalar_start(%base, %length, %offset) : (i64,i64,i64) -> i64
    cf.br ^out(%safe : i64)
  ^out(%position: i64):
    llvm.return %position : i64
  }

  llvm.func internal @jump_place(%pos: i64, %linewise: i64) {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    llvm.store %pos, %curp : i64, !llvm.ptr
    %by_line = arith.cmpi ne, %linewise, %zero : i64
    cf.cond_br %by_line, ^indent, ^exact
  ^indent:
    %indent_status = llvm.call @first_nonblank_core() : () -> i64
    cf.br ^done
  ^exact:
    llvm.call @vertical_goal_reset() : () -> ()
    cf.br ^done
  ^done:
    // A replayed motion can follow this jump without a render in between.
    %line = llvm.call @current_line(%pos) : (i64) -> i64
    llvm.call @fold_reveal(%line) : (i64) -> ()
    %invalidated = llvm.call @col_cache_invalidate() : () -> i64
    llvm.return
  }

  llvm.func internal @mark_index(%ch: i64, %start: i64) -> i64 {
    %count = llvm.mlir.constant(26 : i64) : i64
    %missing = llvm.mlir.constant(-1 : i64) : i64
    %index = arith.subi %ch, %start : i64
    %valid = arith.cmpi ult, %index, %count : i64
    %out = arith.select %valid, %index, %missing : i64
    llvm.return %out : i64
  }

  // Apostrophe and backtick are two names for the same context mark.
  llvm.func internal @mark_is_context(%ch: i64) -> i1 {
    %quote = llvm.mlir.constant(39 : i64) : i64
    %backtick = llvm.mlir.constant(96 : i64) : i64
    %is_quote = arith.cmpi eq, %ch, %quote : i64
    %is_tick = arith.cmpi eq, %ch, %backtick : i64
    %context = arith.ori %is_quote, %is_tick : i1
    llvm.return %context : i1
  }

  llvm.func internal @mark_reset_slots(%base: i64) {
    %unset = llvm.mlir.constant(-1 : i64) : i64
    %size = llvm.mlir.constant(208 : i64) : i64
    %fill = llvm.call @memset(%base, %unset, %size) : (i64,i64,i64) -> i64
    llvm.return
  }

  llvm.func @mark_set(%ch: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %eight = llvm.mlir.constant(8 : i64) : i64
    %sixteen = llvm.mlir.constant(16 : i64) : i64
    %a = llvm.mlir.constant(97 : i64) : i64
    %A = llvm.mlir.constant(65 : i64) : i64
    %cursor = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %pos = llvm.load %cursor : !llvm.ptr -> i64
    %local = llvm.call @mark_index(%ch, %a) : (i64,i64) -> i64
    %has_local = arith.cmpi sge, %local, %zero : i64
    cf.cond_br %has_local, ^local_mark, ^nonlocal
  ^nonlocal:
    %blocked = llvm.call @jump_blocked_by_oil() : () -> i1
    cf.cond_br %blocked, ^oil_error, ^context_check
  ^oil_error:
    %refused = llvm.mlir.constant(-1 : i64) : i64
    llvm.return %refused : i64
  ^context_check:
    %context = llvm.call @mark_is_context(%ch) : (i64) -> i1
    cf.cond_br %context, ^context_mark, ^global_mark
  ^context_mark:
    %current = llvm.call @jump_buffer_number() : () -> i64
    llvm.call @jump_record_origin(%pos, %current) : (i64,i64) -> ()
    cf.br ^out
  ^local_mark:
    %mp = llvm.mlir.addressof @g_marks : !llvm.ptr
    %buf = llvm.load %mp : !llvm.ptr -> i64
    %allocated = arith.cmpi ne, %buf, %zero : i64
    cf.cond_br %allocated, ^local_store(%buf : i64), ^alloc
  ^alloc:
    %size = llvm.mlir.constant(208 : i64) : i64
    %memory = llvm.call @sys_mmap(%size) : (i64) -> i64
    %failed = arith.cmpi slt, %memory, %zero : i64
    cf.cond_br %failed, ^oom, ^init
  ^oom:
    %error = llvm.call @edit_memory_error(%memory) : (i64) -> i64
    llvm.return %error : i64
  ^init:
    llvm.call @mark_reset_slots(%memory) : (i64) -> ()
    llvm.store %memory, %mp : i64, !llvm.ptr
    cf.br ^local_store(%memory : i64)
  ^local_store(%base: i64):
    %put = llvm.call @store_u64(%base, %local, %pos) : (i64,i64,i64) -> i64
    cf.br ^out
  ^global_mark:
    %global = llvm.call @mark_index(%ch, %A) : (i64,i64) -> i64
    %has_global = arith.cmpi sge, %global, %zero : i64
    cf.cond_br %has_global, ^global_store, ^out
  ^global_store:
    %gp = llvm.mlir.addressof @g_file_marks : !llvm.ptr
    %gbase = llvm.ptrtoint %gp : !llvm.ptr to i64
    %off = arith.muli %global, %sixteen : i64
    %at = arith.addi %gbase, %off : i64
    %idat = arith.addi %at, %eight : i64
    %nr = llvm.call @jump_buffer_number() : () -> i64
    %put_pos = llvm.call @st64(%at, %pos) : (i64,i64) -> i64
    %put_nr = llvm.call @st64(%idat, %nr) : (i64,i64) -> i64
    cf.br ^out
  ^out:
    llvm.return %zero : i64
  }

  // Look up a named mark without switching buffers or moving the cursor.
  llvm.func internal @mark_lookup(%ch: i64) -> !llvm.struct<(i64,i64)> {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %eight = llvm.mlir.constant(8 : i64) : i64
    %sixteen = llvm.mlir.constant(16 : i64) : i64
    %a = llvm.mlir.constant(97 : i64) : i64
    %A = llvm.mlir.constant(65 : i64) : i64
    %local = llvm.call @mark_index(%ch, %a) : (i64,i64) -> i64
    %has_local = arith.cmpi sge, %local, %zero : i64
    cf.cond_br %has_local, ^local_mark, ^nonlocal
  ^nonlocal:
    %listing = llvm.call @jump_in_temporary_oil() : () -> i1
    cf.cond_br %listing, ^missing, ^context_check
  ^context_check:
    %context = llvm.call @mark_is_context(%ch) : (i64) -> i1
    cf.cond_br %context, ^context_mark, ^global_mark
  ^context_mark:
    %state = llvm.call @jump_current_window_state() : () -> !llvm.ptr
    %pp = llvm.getelementptr %state[5] : (!llvm.ptr) -> !llvm.ptr, i64
    %np = llvm.getelementptr %state[6] : (!llvm.ptr) -> !llvm.ptr, i64
    %previous_pos = llvm.load %pp : !llvm.ptr -> i64
    %previous_nr = llvm.load %np : !llvm.ptr -> i64
    cf.br ^go(%previous_pos, %previous_nr : i64,i64)
  ^local_mark:
    %mp = llvm.mlir.addressof @g_marks : !llvm.ptr
    %base = llvm.load %mp : !llvm.ptr -> i64
    %allocated = arith.cmpi ne, %base, %zero : i64
    cf.cond_br %allocated, ^local_read, ^missing
  ^local_read:
    %local_pos = llvm.call @load_u64(%base, %local) : (i64,i64) -> i64
    %set = arith.cmpi sge, %local_pos, %zero : i64
    cf.cond_br %set, ^local_go, ^missing
  ^local_go:
    %nr = llvm.call @jump_buffer_number() : () -> i64
    cf.br ^go(%local_pos, %nr : i64,i64)
  ^global_mark:
    %global = llvm.call @mark_index(%ch, %A) : (i64,i64) -> i64
    %has_global = arith.cmpi sge, %global, %zero : i64
    cf.cond_br %has_global, ^global_read, ^missing
  ^global_read:
    %gp = llvm.mlir.addressof @g_file_marks : !llvm.ptr
    %gbase = llvm.ptrtoint %gp : !llvm.ptr to i64
    %off = arith.muli %global, %sixteen : i64
    %at = arith.addi %gbase, %off : i64
    %idat = arith.addi %at, %eight : i64
    %gpos = llvm.call @ld64(%at) : (i64) -> i64
    %gnr = llvm.call @ld64(%idat) : (i64) -> i64
    cf.br ^go(%gpos, %gnr : i64,i64)
  ^missing:
    cf.br ^go(%zero, %zero : i64,i64)
  ^go(%pos: i64, %target: i64):
    %undef = llvm.mlir.undef : !llvm.struct<(i64,i64)>
    %first = llvm.insertvalue %pos, %undef[0] : !llvm.struct<(i64,i64)>
    %pair = llvm.insertvalue %target, %first[1] : !llvm.struct<(i64,i64)>
    llvm.return %pair : !llvm.struct<(i64,i64)>
  }

  llvm.func @mark_jump(%ch: i64, %linewise: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %mark = llvm.call @mark_lookup(%ch) : (i64) -> !llvm.struct<(i64,i64)>
    %pos = llvm.extractvalue %mark[0] : !llvm.struct<(i64,i64)>
    %nr = llvm.extractvalue %mark[1] : !llvm.struct<(i64,i64)>
    %cbp = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %origin_slot = llvm.load %cbp : !llvm.ptr -> i64
    %origin_nr = llvm.call @jump_buffer_number() : () -> i64
    %target = llvm.call @jump_target_buffer(%nr, %origin_nr, %origin_slot) : (i64,i64,i64) -> i64
    %exists = arith.cmpi sge, %target, %zero : i64
    cf.cond_br %exists, ^check, ^missing
  ^check:
    %local = arith.cmpi eq, %origin_slot, %target : i64
    cf.cond_br %local, ^go, ^check_saved
  ^check_saved:
    %listing = llvm.call @jump_saved_temporary_oil(%target) : (i64) -> i1
    cf.cond_br %listing, ^suspended, ^check_leave
  ^check_leave:
    %can_leave = llvm.call @buf_can_abandon(%zero) : (i64) -> i64
    %allowed = arith.cmpi ne, %can_leave, %zero : i64
    cf.cond_br %allowed, ^go, ^dirty
  ^go:
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %from = llvm.load %curp : !llvm.ptr -> i64
    %switched = llvm.call @buf_switch_in_win(%target) : (i64) -> i64
    %destination = llvm.call @jump_normalize_position(%target, %target, %pos) : (i64,i64,i64) -> i64
    llvm.call @jump_place(%destination, %linewise) : (i64,i64) -> ()
    llvm.call @jump_record_transition(%from, %origin_nr) : (i64,i64) -> ()
    llvm.return %zero : i64
  ^suspended:
    %suspended_message = llvm.mlir.addressof @m_oil_target_jump : !llvm.ptr
    %suspended_size = llvm.mlir.constant(26 : i64) : i64
    cf.br ^report(%suspended_message, %suspended_size : !llvm.ptr,i64)
  ^dirty:
    %dirty_message = llvm.mlir.addressof @m_dirty : !llvm.ptr
    %dirty_size = llvm.mlir.constant(47 : i64) : i64
    cf.br ^report(%dirty_message, %dirty_size : !llvm.ptr,i64)
  ^missing:
    %a = llvm.mlir.constant(97 : i64) : i64
    %local_index = llvm.call @mark_index(%ch, %a) : (i64,i64) -> i64
    %local_name = arith.cmpi sge, %local_index, %zero : i64
    cf.cond_br %local_name, ^unset, ^check_oil
  ^check_oil:
    %blocked = llvm.call @jump_blocked_by_oil() : () -> i1
    cf.cond_br %blocked, ^error, ^unset
  ^unset:
    %missing_message = llvm.mlir.addressof @m_mark_missing : !llvm.ptr
    %missing_size = llvm.mlir.constant(12 : i64) : i64
    cf.br ^report(%missing_message, %missing_size : !llvm.ptr,i64)
  ^report(%message: !llvm.ptr, %size: i64):
    %status = llvm.call @set_status_global(%message, %size) : (!llvm.ptr,i64) -> i64
    cf.br ^error
  ^error:
    %error = llvm.mlir.constant(-1 : i64) : i64
    llvm.return %error : i64
  }
