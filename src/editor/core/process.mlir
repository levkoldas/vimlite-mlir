  llvm.mlir.global internal @g_key_source(0 : i64) : i64
  llvm.mlir.global internal constant @m_incomplete_replay("Incomplete command in replay") : !llvm.array<28 x i8>
  llvm.mlir.global internal @g_macro_steps_left(0 : i64) : i64
  llvm.mlir.global internal constant @m_macro_limit("macro replay limit reached") : !llvm.array<26 x i8>
  llvm.mlir.global internal constant @m_macro_empty("macro register is empty") : !llvm.array<23 x i8>

  llvm.func @main_loop() -> i64 {
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c3 = llvm.mlir.constant(3 : i64) : i64
    %c128 = llvm.mlir.constant(128 : i64) : i64
    cf.br ^loop

  ^loop:
    %sig = llvm.call @term_signal_pending() : () -> i64
    %sigon = arith.cmpi sgt, %sig, %c0 : i64
    cf.cond_br %sigon, ^signal, ^normal
  ^signal:
    %tr = llvm.call @term_restore() : () -> i64
    %status = arith.addi %c128, %sig : i64
    %ex = llvm.call @sys_exit(%status) : (i64) -> i64
    llvm.return %c0 : i64
  ^normal:
    %pending = llvm.call @input_pending() : () -> i64
    %idle = arith.cmpi eq, %pending, %c0 : i64
    %fp = llvm.mlir.addressof @g_focused : !llvm.ptr
    %focused = llvm.load %fp : !llvm.ptr -> i64
    %frcp = llvm.mlir.addressof @g_force_render : !llvm.ptr
    %force = llvm.load %frcp : !llvm.ptr -> i64
    %fok = arith.cmpi ne, %focused, %c0 : i64
    %forc = arith.cmpi ne, %force, %c0 : i64
    %visible = arith.ori %fok, %forc : i1
    %refresh = arith.andi %idle, %visible : i1
    cf.cond_br %refresh, ^draw, ^read
  ^draw:
    // Service background work once per drained input batch, before the frame.
    %sync_during_read = arith.constant false
    %background = llvm.call @bg_consume(%sync_during_read) : (i1) -> i64
    %r = llvm.call @render() : () -> i64
    llvm.store %c0, %frcp : i64, !llvm.ptr
    cf.br ^read
  ^read:
    %force_utf8 = arith.constant false
    %yield_ignored = arith.constant true
    %k = llvm.call @read_key(%force_utf8, %yield_ignored) : (i1, i1) -> i64
    %c256 = llvm.mlir.constant(256 : i64) : i64
    %c257 = llvm.mlir.constant(257 : i64) : i64
    %c258 = llvm.mlir.constant(258 : i64) : i64
    %c259 = llvm.mlir.constant(259 : i64) : i64
    %c261 = llvm.mlir.constant(261 : i64) : i64
    %c260 = llvm.mlir.constant(260 : i64) : i64
    %isevent = arith.cmpi uge, %k, %c256 : i64
    cf.cond_br %isevent, ^event(%k : i64), ^macro
  ^event(%ke: i64):
    %isfocus = arith.cmpi eq, %ke, %c258 : i64
    cf.cond_br %isfocus, ^loop, ^ev2
  ^ev2:
    %iscaps = arith.cmpi eq, %ke, %c261 : i64
    %ignored_key = llvm.mlir.constant(266 : i64) : i64
    %ignored = arith.cmpi eq, %ke, %ignored_key : i64
    %skip = arith.ori %iscaps, %ignored : i1
    cf.cond_br %skip, ^loop, ^ev3
  ^ev3:
    %ispaste = arith.cmpi eq, %ke, %c259 : i64
    cf.cond_br %ispaste, ^dopaste, ^pastesentinel
  ^dopaste:
    %pr = llvm.call @paste_collect() : () -> i64
    cf.br ^loop
  ^pastesentinel:
    %ispasteend = arith.cmpi eq, %ke, %c260 : i64
    cf.cond_br %ispasteend, ^loop, ^ev4
  ^ev4:
    %ismouse = arith.cmpi eq, %ke, %c257 : i64
    cf.cond_br %ismouse, ^domouse, ^dokey
  ^domouse:
    %mr = llvm.call @mouse_handle() : () -> i64
    cf.br ^loop
  ^dokey:
    %kr = llvm.call @key_text_dispatch() : () -> i64
    cf.br ^loop
  ^macro:
    %blocked = llvm.call @macro_input_blocked() : () -> i1
    cf.cond_br %blocked, ^loop, ^record
  ^record:
    %rec = llvm.call @macro_record(%k) : (i64) -> i64
    %consumed = arith.cmpi ne, %rec, %c0 : i64
    cf.cond_br %consumed, ^loop, ^norecord
  ^norecord:
    %ctrlc = arith.cmpi eq, %k, %c3 : i64
    cf.cond_br %ctrlc, ^interrupt, ^dispatch
  ^interrupt:
    %mp = llvm.mlir.addressof @g_mode : !llvm.ptr
    %mode = llvm.load %mp : !llvm.ptr -> i64
    %normal_mode = arith.cmpi eq, %mode, %c0 : i64
    %oac = llvm.mlir.addressof @g_oil_active : !llvm.ptr
    %oav = llvm.load %oac : !llvm.ptr -> i64
    %ordinary = arith.cmpi eq, %oav, %c0 : i64
    %can_exit = arith.andi %normal_mode, %ordinary : i1
    cf.cond_br %can_exit, ^idle_check, ^dispatch
  ^idle_check:
    %pp = llvm.mlir.addressof @g_prefix : !llvm.ptr
    %op = llvm.mlir.addressof @g_op : !llvm.ptr
    %cp = llvm.mlir.addressof @g_count : !llvm.ptr
    %map2 = llvm.mlir.addressof @g_macro_active : !llvm.ptr
    %prefix = llvm.load %pp : !llvm.ptr -> i64
    %operator = llvm.load %op : !llvm.ptr -> i64
    %count = llvm.load %cp : !llvm.ptr -> i64
    %recording = llvm.load %map2 : !llvm.ptr -> i64
    %waiting = arith.ori %prefix, %operator : i64
    %partial = arith.ori %waiting, %count : i64
    %busy = arith.ori %partial, %recording : i64
    %regp = llvm.mlir.addressof @g_reg_name : !llvm.ptr
    %reg = llvm.load %regp : !llvm.ptr -> i64
    %no_register = llvm.mlir.constant(-1 : i64) : i64
    %reg_idle = arith.cmpi eq, %reg, %no_register : i64
    %keys_idle = arith.cmpi eq, %busy, %c0 : i64
    %ready = arith.andi %keys_idle, %reg_idle : i1
    cf.cond_br %ready, ^guarded_exit, ^dispatch
  ^guarded_exit:
    %guarded = llvm.call @ex_qall(%c0) : (i64) -> i64
    cf.br ^check_quit
  ^dispatch:
    %dispatched = llvm.call @dispatch_key(%k) : (i64) -> i64
    cf.br ^check_quit
  ^check_quit:
    %qp = llvm.mlir.addressof @g_quit : !llvm.ptr
    %q = llvm.load %qp : !llvm.ptr -> i64
    %stop = arith.cmpi ne, %q, %c0 : i64
    cf.cond_br %stop, ^done, ^loop
  ^done:
    llvm.return %c0 : i64
  }


  llvm.func internal @macro_reg_slot(%ch: i64) -> i64 {
    %alphabet = llvm.mlir.constant(32 : i64) : i64
    %a = llvm.mlir.constant(97 : i64) : i64
    %size = llvm.mlir.constant(26 : i64) : i64
    %invalid = llvm.mlir.constant(-1 : i64) : i64
    %lower = arith.ori %ch, %alphabet : i64
    %slot = arith.subi %lower, %a : i64
    %valid = arith.cmpi ult, %slot, %size : i64
    %index = arith.select %valid, %slot, %invalid : i64
    llvm.return %index : i64
  }

  llvm.func internal @macro_entry(%slot: i64) -> !llvm.ptr {
    %base = llvm.mlir.addressof @g_macro_regs : !llvm.ptr
    %entry = llvm.getelementptr %base[%slot] : (!llvm.ptr,i64) -> !llvm.ptr, !llvm.struct<(i64,i64,i64)>
    llvm.return %entry : !llvm.ptr
  }

  llvm.func @macro_begin(%ch: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %slot = llvm.call @macro_reg_slot(%ch) : (i64) -> i64
    %valid = arith.cmpi sge, %slot, %zero : i64
    %sp = llvm.mlir.addressof @g_macro_suppress : !llvm.ptr
    %suppress = llvm.load %sp : !llvm.ptr -> i64
    %interactive = arith.cmpi eq, %suppress, %zero : i64
    %recordable = arith.andi %valid, %interactive : i1
    cf.cond_br %recordable, ^record, ^out
  ^record:
    %ap = llvm.mlir.addressof @g_macro_active : !llvm.ptr
    llvm.store %one, %ap : i64, !llvm.ptr
    %rp = llvm.mlir.addressof @g_macro_reg : !llvm.ptr
    llvm.store %ch, %rp : i64, !llvm.ptr
    %lp = llvm.mlir.addressof @g_macro_len : !llvm.ptr
    llvm.store %zero, %lp : i64, !llvm.ptr
    %msg = llvm.mlir.addressof @m_recording : !llvm.ptr
    %n = llvm.mlir.constant(9 : i64) : i64
    %st = llvm.call @set_status_global(%msg, %n) : (!llvm.ptr,i64) -> i64
    cf.br ^out
  ^out:
    llvm.return %zero : i64
  }

  llvm.func @macro_stop() -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %upper_z = llvm.mlir.constant(90 : i64) : i64
    %ap = llvm.mlir.addressof @g_macro_active : !llvm.ptr
    llvm.store %zero, %ap : i64, !llvm.ptr
    %lp = llvm.mlir.addressof @g_macro_len : !llvm.ptr
    %len = llvm.load %lp : !llvm.ptr -> i64
    %failed = arith.cmpi slt, %len, %zero : i64
    cf.cond_br %failed, ^memory(%len : i64), ^recorded
  ^recorded:
    %rp = llvm.mlir.addressof @g_macro_reg : !llvm.ptr
    %ch = llvm.load %rp : !llvm.ptr -> i64
    %slot = llvm.call @macro_reg_slot(%ch) : (i64) -> i64
    %entry = llvm.call @macro_entry(%slot) : (i64) -> !llvm.ptr
    %stored_cap = llvm.getelementptr %entry[1] : (!llvm.ptr) -> !llvm.ptr, i64
    %stored_len = llvm.getelementptr %entry[2] : (!llvm.ptr) -> !llvm.ptr, i64
    %mbp = llvm.mlir.addressof @g_macro_buf : !llvm.ptr
    %recording = llvm.load %mbp : !llvm.ptr -> i64
    %upper = arith.cmpi ule, %ch, %upper_z : i64
    %old_len = llvm.load %stored_len : !llvm.ptr -> i64
    %has_prefix = arith.cmpi ne, %old_len, %zero : i64
    %append = arith.andi %upper, %has_prefix : i1
    cf.cond_br %append, ^append_recording, ^swap
  ^append_recording:
    %has_suffix = arith.cmpi ne, %len, %zero : i64
    cf.cond_br %has_suffix, ^reserve, ^saved
  ^reserve:
    %total = arith.addi %old_len, %len : i64
    %reserved = llvm.call @ensure_mapping(%entry, %stored_cap, %total) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %no_room = arith.cmpi slt, %reserved, %zero : i64
    cf.cond_br %no_room, ^memory(%reserved : i64), ^copy
  ^copy:
    %base = llvm.load %entry : !llvm.ptr -> i64
    %start = arith.addi %base, %old_len : i64
    %copied = llvm.call @copy_bytes(%start, %recording, %len) : (i64,i64,i64) -> i64
    llvm.store %total, %stored_len : i64, !llvm.ptr
    cf.br ^saved
  ^swap:
    // Exchange mappings when replacing a register; no payload copy.
    %mbc = llvm.mlir.addressof @g_macro_cap : !llvm.ptr
    %recording_cap = llvm.load %mbc : !llvm.ptr -> i64
    %old_data = llvm.load %entry : !llvm.ptr -> i64
    %old_cap = llvm.load %stored_cap : !llvm.ptr -> i64
    llvm.store %recording, %entry : i64, !llvm.ptr
    llvm.store %recording_cap, %stored_cap : i64, !llvm.ptr
    llvm.store %len, %stored_len : i64, !llvm.ptr
    llvm.store %old_data, %mbp : i64, !llvm.ptr
    llvm.store %old_cap, %mbc : i64, !llvm.ptr
    cf.br ^saved
  ^saved:
    %lastp = llvm.mlir.addressof @g_macro_last_recorded : !llvm.ptr
    llvm.store %ch, %lastp : i64, !llvm.ptr
    %msg = llvm.mlir.addressof @m_macro_saved : !llvm.ptr
    %n = llvm.mlir.constant(11 : i64) : i64
    %st = llvm.call @set_status_global(%msg, %n) : (!llvm.ptr,i64) -> i64
    llvm.return %zero : i64
  ^memory(%err: i64):
    %reported = llvm.call @edit_memory_error(%err) : (i64) -> i64
    llvm.return %reported : i64
  }

  llvm.func internal @macro_input_blocked() -> i1 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %fp = llvm.mlir.addressof @g_focused : !llvm.ptr
    %focus = llvm.load %fp : !llvm.ptr -> i64
    %focused = arith.cmpi ne, %focus, %zero : i64
    cf.cond_br %focused, ^accept, ^unfocused
  ^unfocused:
    %ap = llvm.mlir.addressof @g_macro_active : !llvm.ptr
    %active = llvm.load %ap : !llvm.ptr -> i64
    %blocked = arith.cmpi ne, %active, %zero : i64
    llvm.return %blocked : i1
  ^accept:
    %no = arith.constant false
    llvm.return %no : i1
  }

  llvm.func @macro_record(%k: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %q = llvm.mlir.constant(113 : i64) : i64
    %ap = llvm.mlir.addressof @g_macro_active : !llvm.ptr
    %active = llvm.load %ap : !llvm.ptr -> i64
    %on = arith.cmpi ne, %active, %z : i64
    cf.cond_br %on, ^live, ^out
  ^live:
    %sp = llvm.mlir.addressof @g_macro_suppress : !llvm.ptr
    %sup = llvm.load %sp : !llvm.ptr -> i64
    %notsup = arith.cmpi eq, %sup, %z : i64
    cf.cond_br %notsup, ^check_q, ^out
  ^check_q:
    %isq = arith.cmpi eq, %k, %q : i64
    cf.cond_br %isq, ^checkstop, ^append
  ^checkstop:
    %mp = llvm.mlir.addressof @g_mode : !llvm.ptr
    %mv = llvm.load %mp : !llvm.ptr -> i64
    %isnorm = arith.cmpi eq, %mv, %z : i64
    %oil_mode = llvm.mlir.constant(4 : i64) : i64
    %isoil = arith.cmpi eq, %mv, %oil_mode : i64
    %can_stop = arith.ori %isnorm, %isoil : i1
    %pfp = llvm.mlir.addressof @g_prefix : !llvm.ptr
    %pfv = llvm.load %pfp : !llvm.ptr -> i64
    %nopfx = arith.cmpi eq, %pfv, %z : i64
    %opp = llvm.mlir.addressof @g_op : !llvm.ptr
    %opv = llvm.load %opp : !llvm.ptr -> i64
    %noop = arith.cmpi eq, %opv, %z : i64
    %s2 = arith.andi %nopfx, %noop : i1
    %stop = arith.andi %can_stop, %s2 : i1
    cf.cond_br %stop, ^check_pending, ^append
  ^check_pending:
    %countp = llvm.mlir.addressof @g_count : !llvm.ptr
    %count = llvm.load %countp : !llvm.ptr -> i64
    %regp = llvm.mlir.addressof @g_reg_name : !llvm.ptr
    %reg = llvm.load %regp : !llvm.ptr -> i64
    %no_register = llvm.mlir.constant(-1 : i64) : i64
    %selected = arith.cmpi ne, %reg, %no_register : i64
    %counted = arith.cmpi ne, %count, %z : i64
    %pending = arith.ori %counted, %selected : i1
    cf.cond_br %pending, ^cancel_pending, ^stop
  ^cancel_pending:
    // Record the cancellation so pending input cannot affect the next
    // repetition or the commands appended to this recording.
    %esc = llvm.mlir.constant(27 : i64) : i64
    llvm.call @macro_append(%esc, %z, %z, %z) : (i64,i64,i64,i64) -> ()
    llvm.store %z, %countp : i64, !llvm.ptr
    llvm.call @reg_clear_selection() : () -> ()
    cf.br ^stop
  ^stop:
    %s = llvm.call @macro_stop() : () -> i64
    %consumed = llvm.mlir.constant(1 : i64) : i64
    llvm.return %consumed : i64
  ^append:
    llvm.call @macro_append(%k, %z, %z, %z) : (i64,i64,i64,i64) -> ()
    cf.br ^out
  ^out:
    llvm.return %z : i64
  }

  // Capture applied text and operands of dispatched commands. An operand
  // cancellation still belongs to that command if focus changed during its read.
  llvm.func internal @macro_capture(%key: i64, %src: i64, %count: i64, %bracketed: i64) {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %ap = llvm.mlir.addressof @g_macro_active : !llvm.ptr
    %active = llvm.load %ap : !llvm.ptr -> i64
    %recording = arith.cmpi ne, %active, %zero : i64
    %sp = llvm.mlir.addressof @g_macro_suppress : !llvm.ptr
    %suppress = llvm.load %sp : !llvm.ptr -> i64
    %live = arith.cmpi eq, %suppress, %zero : i64
    %have_text = arith.cmpi ne, %count, %zero : i64
    %have_key = arith.cmpi ne, %key, %zero : i64
    %has_input = arith.ori %have_text, %have_key : i1
    %event = arith.andi %live, %has_input : i1
    %keep = arith.andi %recording, %event : i1
    cf.cond_br %keep, ^append, ^out
  ^append:
    llvm.call @macro_append(%key, %src, %count, %bracketed) : (i64,i64,i64,i64) -> ()
    cf.br ^out
  ^out:
    llvm.return
  }

  // Ordinary keys occupy one byte. FF introduces a word with the payload
  // length in the high bits and the bracketed-paste flag in bit zero.
  // A zero word represents the literal FF key.
  llvm.func internal @macro_append(%key: i64, %src: i64, %count: i64, %bracketed: i64) {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %header_size = llvm.mlir.constant(9 : i64) : i64
    %escape = llvm.mlir.constant(255 : i64) : i64
    %text = arith.cmpi ne, %count, %zero : i64
    %escaped = arith.cmpi eq, %key, %escape : i64
    %frame = arith.ori %text, %escaped : i1
    %framed_size = arith.addi %count, %header_size : i64
    %size = arith.select %frame, %framed_size, %one : i64
    %lp = llvm.mlir.addressof @g_macro_len : !llvm.ptr
    %len = llvm.load %lp : !llvm.ptr -> i64
    %intact = arith.cmpi sge, %len, %zero : i64
    cf.cond_br %intact, ^reserve, ^out
  ^reserve:
    %next = arith.addi %len, %size : i64
    %mbp = llvm.mlir.addressof @g_macro_buf : !llvm.ptr
    %mbc = llvm.mlir.addressof @g_macro_cap : !llvm.ptr
    %cap = llvm.load %mbc : !llvm.ptr -> i64
    %room = arith.cmpi ule, %next, %cap : i64
    cf.cond_br %room, ^put, ^grow
  ^grow:
    %reserved = llvm.call @ensure_mapping(%mbp, %mbc, %next) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %failed = arith.cmpi slt, %reserved, %zero : i64
    cf.cond_br %failed, ^memory, ^put
  ^memory:
    // Discard the incomplete recording and keep the previous register.
    llvm.store %reserved, %lp : i64, !llvm.ptr
    %reported = llvm.call @edit_memory_error(%reserved) : (i64) -> i64
    cf.br ^out
  ^put:
    %buf = llvm.load %mbp : !llvm.ptr -> i64
    %first = arith.select %frame, %escape, %key : i64
    %sw = llvm.call @store_byte(%buf, %len, %first) : (i64, i64, i64) -> i64
    cf.cond_br %frame, ^header, ^finish
  ^header:
    %offset = arith.addi %len, %one : i64
    %addr = arith.addi %buf, %offset : i64
    %ptr = llvm.inttoptr %addr : i64 to !llvm.ptr
    %shifted = arith.shli %count, %one : i64
    %word = arith.ori %shifted, %bracketed : i64
    llvm.store %word, %ptr {alignment = 1 : i64} : i64, !llvm.ptr
    cf.cond_br %text, ^payload, ^finish
  ^payload:
    %start = arith.addi %len, %header_size : i64
    %dst = arith.addi %buf, %start : i64
    %cp = llvm.call @copy_bytes(%dst, %src, %count) : (i64,i64,i64) -> i64
    cf.br ^finish
  ^finish:
    llvm.store %next, %lp : i64, !llvm.ptr
    cf.br ^out
  ^out:
    llvm.return
  }
  // Key streams are stack frames (data, offset, length, framed); the
  // current frame is also the source of synchronous command operands.
  llvm.func internal @key_source_next(%frame: !llvm.ptr, %operand: i1) -> !llvm.struct<(i64,i64,i64,i64)> {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %header_size = llvm.mlir.constant(9 : i64) : i64
    %escape = llvm.mlir.constant(255 : i64) : i64
    %text_key = llvm.mlir.constant(256 : i64) : i64
    %eof = llvm.mlir.constant(-1 : i64) : i64
    %unavailable = llvm.mlir.constant(-2 : i64) : i64
    %posp = llvm.getelementptr %frame[1] : (!llvm.ptr) -> !llvm.ptr, i64
    %lp = llvm.getelementptr %frame[2] : (!llvm.ptr) -> !llvm.ptr, i64
    %pos = llvm.load %posp : !llvm.ptr -> i64
    %len = llvm.load %lp : !llvm.ptr -> i64
    %failed = arith.cmpi slt, %pos, %zero : i64
    cf.cond_br %failed, ^unavailable, ^check
  ^check:
    %end_of_input = arith.cmpi uge, %pos, %len : i64
    cf.cond_br %end_of_input, ^out(%eof, %zero, %zero, %zero : i64,i64,i64,i64), ^read
  ^read:
    %data = llvm.load %frame : !llvm.ptr -> i64
    %key = llvm.call @load_byte(%data, %pos) : (i64,i64) -> i64
    %single_end = arith.addi %pos, %one : i64
    %ascii_end = llvm.mlir.constant(128 : i64) : i64
    %ascii = arith.cmpi ult, %key, %ascii_end : i64
    cf.cond_br %ascii, ^single, ^high_byte
  ^high_byte:
    %formatp = llvm.getelementptr %frame[3] : (!llvm.ptr) -> !llvm.ptr, i64
    %format = llvm.load %formatp : !llvm.ptr -> i64
    %tape = arith.cmpi ne, %format, %zero : i64
    cf.cond_br %tape, ^framed_byte, ^scalar
  ^framed_byte:
    %escape_byte = arith.cmpi eq, %key, %escape : i64
    cf.cond_br %escape_byte, ^header, ^single
  ^scalar:
    %start_addr = arith.addi %data, %pos : i64
    %room = arith.subi %len, %pos : i64
    %decoded = llvm.call @utf8_decode(%start_addr, %room) : (i64,i64) -> !llvm.struct<(i64,i64)>
    %width = llvm.extractvalue %decoded[1] : !llvm.struct<(i64,i64)>
    %last = arith.addi %pos, %width : i64
    cf.br ^advance(%last, %text_key, %start_addr, %width, %zero : i64,i64,i64,i64,i64)
  ^single:
    cf.br ^advance(%single_end, %key, %zero, %zero, %zero : i64,i64,i64,i64,i64)
  ^header:
    %addr = arith.addi %data, %single_end : i64
    %ptr = llvm.inttoptr %addr : i64 to !llvm.ptr
    %word = llvm.load %ptr {alignment = 1 : i64} : !llvm.ptr -> i64
    %count = arith.shrui %word, %one : i64
    %start = arith.addi %pos, %header_size : i64
    %text = arith.cmpi ne, %count, %zero : i64
    cf.cond_br %text, ^payload, ^advance(%start, %key, %zero, %zero, %zero : i64,i64,i64,i64,i64)
  ^payload:
    // Bracketed paste is an event, not a synchronous operand.
    %bracketed = arith.andi %word, %one : i64
    %is_paste = arith.cmpi ne, %bracketed, %zero : i64
    %defer = arith.andi %is_paste, %operand : i1
    cf.cond_br %defer, ^unavailable, ^text_event
  ^text_event:
    %src = arith.addi %data, %start : i64
    %end = arith.addi %start, %count : i64
    cf.br ^advance(%end, %text_key, %src, %count, %bracketed : i64,i64,i64,i64,i64)
  ^advance(%next: i64, %code: i64, %bytes: i64, %size: i64, %paste: i64):
    %mp = llvm.mlir.addressof @g_macro_playing : !llvm.ptr
    %playing = llvm.load %mp : !llvm.ptr -> i64
    %limited = arith.cmpi ne, %playing, %zero : i64
    cf.cond_br %limited, ^check_budget, ^commit
  ^check_budget:
    // Debit consumed events, including synchronous operands and nested :normal
    // streams. A paste payload is one event regardless of its byte length.
    %budget = llvm.mlir.addressof @g_macro_steps_left : !llvm.ptr
    %remaining = llvm.load %budget : !llvm.ptr -> i64
    %exhausted = arith.cmpi eq, %remaining, %zero : i64
    cf.cond_br %exhausted, ^limit_reached, ^debit
  ^debit:
    %remaining_next = arith.subi %remaining, %one : i64
    llvm.store %remaining_next, %budget : i64, !llvm.ptr
    cf.br ^commit
  ^limit_reached:
    %ip = llvm.mlir.addressof @g_macro_interrupted : !llvm.ptr
    %stop = arith.constant true
    llvm.store %stop, %ip : i1, !llvm.ptr
    %limit_msg = llvm.mlir.addressof @m_macro_limit : !llvm.ptr
    %limit_len = llvm.mlir.constant(26 : i64) : i64
    %limit_status = llvm.call @set_status_global(%limit_msg, %limit_len) : (!llvm.ptr,i64) -> i64
    cf.br ^unavailable
  ^unavailable:
    cf.br ^out(%unavailable, %zero, %zero, %zero : i64,i64,i64,i64)
  ^commit:
    llvm.store %next, %posp : i64, !llvm.ptr
    cf.br ^out(%code, %bytes, %size, %paste : i64,i64,i64,i64)
  ^out(%k: i64, %b: i64, %n: i64, %p: i64):
    %empty = llvm.mlir.undef : !llvm.struct<(i64,i64,i64,i64)>
    %a0 = llvm.insertvalue %k, %empty[0] : !llvm.struct<(i64,i64,i64,i64)>
    %a1 = llvm.insertvalue %b, %a0[1] : !llvm.struct<(i64,i64,i64,i64)>
    %a2 = llvm.insertvalue %n, %a1[2] : !llvm.struct<(i64,i64,i64,i64)>
    %event = llvm.insertvalue %p, %a2[3] : !llvm.struct<(i64,i64,i64,i64)>
    llvm.return %event : !llvm.struct<(i64,i64,i64,i64)>
  }

  llvm.func internal @replay_incomplete() -> i64 {
    %msg = llvm.mlir.addressof @m_incomplete_replay : !llvm.ptr
    %n = llvm.mlir.constant(28 : i64) : i64
    %status = llvm.call @set_status_global(%msg, %n) : (!llvm.ptr,i64) -> i64
    %error = llvm.mlir.constant(-1 : i64) : i64
    llvm.return %error : i64
  }

  llvm.func internal @key_stream_end(%result: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %modep = llvm.mlir.addressof @g_mode : !llvm.ptr
    %mode = llvm.load %modep : !llvm.ptr -> i64
    %command = llvm.mlir.constant(2 : i64) : i64
    %search = llvm.mlir.constant(3 : i64) : i64
    %is_command = arith.cmpi eq, %mode, %command : i64
    %is_search = arith.cmpi eq, %mode, %search : i64
    %prompt = arith.ori %is_command, %is_search : i1
    %prefixp = llvm.mlir.addressof @g_prefix : !llvm.ptr
    %opp = llvm.mlir.addressof @g_op : !llvm.ptr
    %countp = llvm.mlir.addressof @g_count : !llvm.ptr
    %regp = llvm.mlir.addressof @g_reg_name : !llvm.ptr
    %prefix = llvm.load %prefixp : !llvm.ptr -> i64
    %op = llvm.load %opp : !llvm.ptr -> i64
    %count = llvm.load %countp : !llvm.ptr -> i64
    %reg = llvm.load %regp : !llvm.ptr -> i64
    %partial = arith.ori %prefix, %op : i64
    %keys = arith.ori %partial, %count : i64
    %pending = arith.cmpi ne, %keys, %zero : i64
    %none = llvm.mlir.constant(-1 : i64) : i64
    %selected = arith.cmpi ne, %reg, %none : i64
    %unfinished = arith.ori %pending, %selected : i1
    %incomplete = arith.ori %unfinished, %prompt : i1
    cf.cond_br %incomplete, ^cancel, ^done
  ^cancel:
    // A frame cannot leave operands for the caller or the terminal to supply.
    // Insert, Replace and Visual are editing modes, not pending operands.
    llvm.store %zero, %prefixp : i64, !llvm.ptr
    llvm.store %zero, %opp : i64, !llvm.ptr
    llvm.store %zero, %countp : i64, !llvm.ptr
    %op_count = llvm.mlir.addressof @g_operator_count : !llvm.ptr
    %window_count = llvm.mlir.addressof @g_window_prefix_count : !llvm.ptr
    llvm.store %zero, %op_count : i64, !llvm.ptr
    llvm.store %zero, %window_count : i64, !llvm.ptr
    llvm.call @reg_clear_selection() : () -> ()
    cf.cond_br %prompt, ^close_prompt, ^report
  ^close_prompt:
    %escape = llvm.mlir.constant(27 : i64) : i64
    %closed = llvm.call @dispatch_key(%escape) : (i64) -> i64
    cf.br ^report
  ^report:
    %failed = arith.cmpi slt, %result, %zero : i64
    cf.cond_br %failed, ^done, ^report_incomplete
  ^report_incomplete:
    %error = llvm.call @replay_incomplete() : () -> i64
    llvm.return %error : i64
  ^done:
    llvm.return %result : i64
  }

  llvm.func internal @dispatch_key_stream(%data: i64, %len: i64, %framed: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %four = llvm.mlir.constant(4 : i64) : i64
    %text_key = llvm.mlir.constant(256 : i64) : i64
    %eof = llvm.mlir.constant(-1 : i64) : i64
    %frame = llvm.alloca %four x i64 : (i64) -> !llvm.ptr
    %posp = llvm.getelementptr %frame[1] : (!llvm.ptr) -> !llvm.ptr, i64
    %lp = llvm.getelementptr %frame[2] : (!llvm.ptr) -> !llvm.ptr, i64
    %fp = llvm.getelementptr %frame[3] : (!llvm.ptr) -> !llvm.ptr, i64
    llvm.store %data, %frame : i64, !llvm.ptr
    llvm.store %zero, %posp : i64, !llvm.ptr
    llvm.store %len, %lp : i64, !llvm.ptr
    llvm.store %framed, %fp : i64, !llvm.ptr
    %sp = llvm.mlir.addressof @g_key_source : !llvm.ptr
    %caller = llvm.load %sp : !llvm.ptr -> i64
    %address = llvm.ptrtoint %frame : !llvm.ptr to i64
    llvm.store %address, %sp : i64, !llvm.ptr
    %top_level = arith.constant false
    cf.br ^loop
  ^loop:
    %event = llvm.call @key_source_next(%frame, %top_level) : (!llvm.ptr, i1) -> !llvm.struct<(i64,i64,i64,i64)>
    %k = llvm.extractvalue %event[0] : !llvm.struct<(i64,i64,i64,i64)>
    %finished = arith.cmpi slt, %k, %zero : i64
    cf.cond_br %finished, ^end, ^dispatch
  ^end:
    %drained = arith.cmpi eq, %k, %eof : i64
    %end_status = arith.select %drained, %zero, %k : i64
    cf.br ^out(%end_status : i64)
  ^dispatch:
    %text = arith.cmpi eq, %k, %text_key : i64
    cf.cond_br %text, ^apply_text, ^apply_key
  ^apply_text:
    %src = llvm.extractvalue %event[1] : !llvm.struct<(i64,i64,i64,i64)>
    %n = llvm.extractvalue %event[2] : !llvm.struct<(i64,i64,i64,i64)>
    %paste = llvm.extractvalue %event[3] : !llvm.struct<(i64,i64,i64,i64)>
    %inserted = llvm.call @key_insert_bytes(%src, %n, %paste) : (i64,i64,i64) -> i64
    cf.br ^continue(%inserted : i64)
  ^apply_key:
    %r = llvm.call @dispatch_key(%k) : (i64) -> i64
    cf.br ^continue(%r : i64)
  ^continue(%result: i64):
    %failed = arith.cmpi slt, %result, %zero : i64
    %qp = llvm.mlir.addressof @g_quit : !llvm.ptr
    %quit = llvm.load %qp : !llvm.ptr -> i64
    %quitting = arith.cmpi ne, %quit, %zero : i64
    %mp = llvm.mlir.addressof @g_macro_playing : !llvm.ptr
    %m = llvm.load %mp : !llvm.ptr -> i64
    %playing = arith.cmpi ne, %m, %zero : i64
    %ip = llvm.mlir.addressof @g_macro_interrupted : !llvm.ptr
    %interrupted = llvm.load %ip : !llvm.ptr -> i1
    %stop_macro = arith.andi %playing, %interrupted : i1
    %leaving = arith.ori %quitting, %stop_macro : i1
    %done = arith.ori %failed, %leaving : i1
    %stopped = arith.select %stop_macro, %eof, %result : i64
    %status = arith.select %failed, %result, %stopped : i64
    cf.cond_br %done, ^out(%status : i64), ^loop
  ^out(%rc: i64):
    %final = llvm.call @key_stream_end(%rc) : (i64) -> i64
    llvm.store %caller, %sp : i64, !llvm.ptr
    llvm.return %final : i64
  }

  llvm.func internal @read_command_arg(%unicode: i1) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %none = llvm.mlir.constant(-1 : i64) : i64
    %escape = llvm.mlir.constant(27 : i64) : i64
    %ascii_end = llvm.mlir.constant(128 : i64) : i64
    %text_key = llvm.mlir.constant(256 : i64) : i64
    %sp = llvm.mlir.addressof @g_key_source : !llvm.ptr
    %source = llvm.load %sp : !llvm.ptr -> i64
    %scripted = arith.cmpi ne, %source, %zero : i64
    cf.cond_br %scripted, ^from_stream, ^from_terminal
  ^from_stream:
    %frame = llvm.inttoptr %source : i64 to !llvm.ptr
    %posp = llvm.getelementptr %frame[1] : (!llvm.ptr) -> !llvm.ptr, i64
    %operand = arith.constant true
    %event = llvm.call @key_source_next(%frame, %operand) : (!llvm.ptr, i1) -> !llvm.struct<(i64,i64,i64,i64)>
    %key = llvm.extractvalue %event[0] : !llvm.struct<(i64,i64,i64,i64)>
    %eof = arith.cmpi eq, %key, %none : i64
    cf.cond_br %eof, ^incomplete, ^script_event
  ^incomplete:
    llvm.store %none, %posp : i64, !llvm.ptr
    %error = llvm.call @replay_incomplete() : () -> i64
    llvm.return %error : i64
  ^script_event:
    %missing_arg = arith.cmpi slt, %key, %zero : i64
    cf.cond_br %missing_arg, ^out, ^script_key
  ^script_key:
    %text = arith.cmpi eq, %key, %text_key : i64
    cf.cond_br %text, ^decode_text, ^script_byte
  ^decode_text:
    %bytes = llvm.extractvalue %event[1] : !llvm.struct<(i64,i64,i64,i64)>
    %length = llvm.extractvalue %event[2] : !llvm.struct<(i64,i64,i64,i64)>
    cf.br ^decode(%bytes, %length : i64,i64)
  ^script_byte:
    %high = arith.cmpi uge, %key, %ascii_end : i64
    %wide = arith.andi %high, %unicode : i1
    %skey = arith.select %wide, %none, %key : i64
    %sarg = llvm.call @key_cancel_as_escape(%skey) : (i64) -> i64
    llvm.return %sarg : i64
  ^from_terminal:
    %keep_reading = arith.constant false
    %input = llvm.call @read_key(%unicode, %keep_reading) : (i1, i1) -> i64
    %has_text = arith.cmpi eq, %input, %text_key : i64
    cf.cond_br %has_text, ^live_text, ^check_live
  ^check_live:
    %is_event = arith.cmpi ugt, %input, %text_key : i64
    cf.cond_br %is_event, ^defer_event, ^record_key(%input : i64)
  ^defer_event:
    %pending = llvm.mlir.addressof @g_pending : !llvm.ptr
    %pending_key = llvm.mlir.addressof @g_pending_key : !llvm.ptr
    llvm.store %input, %pending_key : i64, !llvm.ptr
    llvm.store %one, %pending : i64, !llvm.ptr
    cf.br ^record_key(%escape : i64)
  ^record_key(%record: i64):
    %hi_key = arith.cmpi uge, %record, %ascii_end : i64
    %unusable = arith.andi %hi_key, %unicode : i1
    %missing = arith.cmpi eq, %record, %zero : i64
    %canceled = arith.ori %missing, %unusable : i1
    %k = arith.select %canceled, %escape, %record : i64
    %arg = llvm.call @key_cancel_as_escape(%k) : (i64) -> i64
    llvm.call @macro_capture(%arg, %zero, %zero, %zero) : (i64,i64,i64,i64) -> ()
    llvm.return %arg : i64
  ^live_text:
    %bp = llvm.mlir.addressof @g_key_buf : !llvm.ptr
    %buf = llvm.load %bp : !llvm.ptr -> i64
    %kp = llvm.mlir.addressof @g_key_text_len : !llvm.ptr
    %count = llvm.load %kp : !llvm.ptr -> i64
    llvm.call @macro_capture(%zero, %buf, %count, %zero) : (i64,i64,i64,i64) -> ()
    cf.br ^decode(%buf, %count : i64,i64)
  ^decode(%textbuf: i64, %textlen: i64):
    %nonempty = arith.cmpi ne, %textlen, %zero : i64
    %decode_ok = arith.andi %nonempty, %unicode : i1
    cf.cond_br %decode_ok, ^scalar, ^out
  ^scalar:
    %decoded_text = llvm.call @utf8_decode(%textbuf, %textlen) : (i64,i64) -> !llvm.struct<(i64,i64)>
    %cp = llvm.extractvalue %decoded_text[0] : !llvm.struct<(i64,i64)>
    llvm.return %cp : i64
  ^out:
    llvm.return %none : i64
  }

  llvm.func internal @key_cancel_as_escape(%key: i64) -> i64 {
    %ctrl_c = llvm.mlir.constant(3 : i64) : i64
    %escape = llvm.mlir.constant(27 : i64) : i64
    %is_interrupt = arith.cmpi eq, %key, %ctrl_c : i64
    %k = arith.select %is_interrupt, %escape, %key : i64
    llvm.return %k : i64
  }

  llvm.func internal @dispatch_key(%k: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %escape_key = llvm.call @key_cancel_as_escape(%k) : (i64) -> i64
    %mp = llvm.mlir.addressof @g_mode : !llvm.ptr
    %mode = llvm.load %mp : !llvm.ptr -> i64
    // BackTab is a logical command-line key, never a literal Insert byte.
    %backtab = llvm.mlir.constant(245 : i64) : i64
    %command_mode = llvm.mlir.constant(2 : i64) : i64
    %is_backtab = arith.cmpi eq, %k, %backtab : i64
    %outside_prompt = arith.cmpi ne, %mode, %command_mode : i64
    %ignore_backtab = arith.andi %is_backtab, %outside_prompt : i1
    cf.cond_br %ignore_backtab, ^ignore, ^mode_dispatch
  ^ignore:
    llvm.return %zero : i64
  ^mode_dispatch:
    %vp = llvm.mlir.addressof @g_lsp_version : !llvm.ptr
    %version = llvm.load %vp : !llvm.ptr -> i64
    cf.switch %mode : i64, [
      default: ^normal,
      0: ^check_oil,
      1: ^insert,
      2: ^command,
      3: ^search,
      4: ^oil,
      5: ^oil,
      6: ^oil,
      7: ^visual
    ]
  ^check_oil:
    %ap = llvm.mlir.addressof @g_oil_active : !llvm.ptr
    %active = llvm.load %ap : !llvm.ptr -> i64
    %in_oil = arith.cmpi ne, %active, %zero : i64
    cf.cond_br %in_oil, ^oil, ^normal
  ^normal:
    %n = llvm.call @normal_key(%escape_key) : (i64) -> i64
    cf.br ^check_edit(%n : i64)
  ^oil:
    %o = llvm.call @oil_key(%k) : (i64) -> i64
    cf.br ^check_edit(%o : i64)
  ^insert:
    %i = llvm.call @insert_key(%escape_key) : (i64) -> i64
    cf.br ^check_edit(%i : i64)
  ^command:
    %c = llvm.call @command_key(%escape_key) : (i64) -> i64
    cf.br ^check_edit(%c : i64)
  ^search:
    %s = llvm.call @search_key(%escape_key) : (i64) -> i64
    llvm.return %s : i64
  ^visual:
    %v = llvm.call @visual_key(%escape_key) : (i64) -> i64
    cf.br ^check_edit(%v : i64)
  ^check_edit(%status: i64):
    %after = llvm.load %vp : !llvm.ptr -> i64
    %changed = arith.cmpi ne, %version, %after : i64
    cf.cond_br %changed, ^repair, ^return
  ^repair:
    llvm.call @cursor_repair_edit_boundary() : () -> ()
    cf.br ^return
  ^return:
    llvm.return %status : i64
  }

  llvm.func internal @macro_replay_recorded() -> i64 {
    %lastp = llvm.mlir.addressof @g_macro_last_recorded : !llvm.ptr
    %last = llvm.load %lastp : !llvm.ptr -> i64
    %played = llvm.call @macro_play(%last) : (i64) -> i64
    llvm.return %played : i64
  }

  llvm.func @macro_play(%ch: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %error = llvm.mlir.constant(-1 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %c64 = llvm.mlir.constant(64 : i64) : i64
    %lrp = llvm.mlir.addressof @g_macro_last_reg : !llvm.ptr
    %isat = arith.cmpi eq, %ch, %c64 : i64
    %last = llvm.load %lrp : !llvm.ptr -> i64
    %regch = arith.select %isat, %last, %ch : i64
    %slot = llvm.call @macro_reg_slot(%regch) : (i64) -> i64
    %valid = arith.cmpi sge, %slot, %z : i64
    cf.cond_br %valid, ^checkactive, ^out
  ^checkactive:
    %playingp = llvm.mlir.addressof @g_macro_playing : !llvm.ptr
    %playing = llvm.load %playingp : !llvm.ptr -> i64
    %bit = arith.shli %one, %slot : i64
    %present = arith.andi %playing, %bit : i64
    %cycle = arith.cmpi ne, %present, %z : i64
    %cyclep = llvm.mlir.addressof @g_macro_interrupted : !llvm.ptr
    cf.cond_br %cycle, ^recursive, ^recording
  ^recursive:
    %yes = arith.constant true
    llvm.store %yes, %cyclep : i1, !llvm.ptr
    %recursive_msg = llvm.mlir.addressof @m_macro_cycle : !llvm.ptr
    %recursive_len = llvm.mlir.constant(23 : i64) : i64
    %reported = llvm.call @set_status_global(%recursive_msg, %recursive_len) : (!llvm.ptr,i64) -> i64
    llvm.return %error : i64
  ^recording:
    %ap = llvm.mlir.addressof @g_macro_active : !llvm.ptr
    %active = llvm.load %ap : !llvm.ptr -> i64
    %idle = arith.cmpi eq, %active, %z : i64
    cf.cond_br %idle, ^load, ^out
  ^load:
    %entry = llvm.call @macro_entry(%slot) : (i64) -> !llvm.ptr
    %lenp = llvm.getelementptr %entry[2] : (!llvm.ptr) -> !llvm.ptr, i64
    %len = llvm.load %lenp : !llvm.ptr -> i64
    %has = arith.cmpi sgt, %len, %z : i64
    cf.cond_br %has, ^checked, ^empty
  ^empty:
    %empty_msg = llvm.mlir.addressof @m_macro_empty : !llvm.ptr
    %empty_len = llvm.mlir.constant(23 : i64) : i64
    %empty_status = llvm.call @set_status_global(%empty_msg, %empty_len) : (!llvm.ptr,i64) -> i64
    llvm.return %error : i64
  ^checked:
    %budget = llvm.mlir.addressof @g_macro_steps_left : !llvm.ptr
    %outermost = arith.cmpi eq, %playing, %z : i64
    cf.cond_br %outermost, ^reset_replay, ^start
  ^reset_replay:
    %no = arith.constant false
    llvm.store %no, %cyclep : i1, !llvm.ptr
    // Active registers bound stack depth; the shared event budget bounds replay work.
    %limit = llvm.mlir.constant(100000 : i64) : i64
    llvm.store %limit, %budget : i64, !llvm.ptr
    cf.br ^start
  ^start:
    llvm.store %regch, %lrp : i64, !llvm.ptr
    %cntp = llvm.mlir.addressof @g_count : !llvm.ptr
    %cnt0 = llvm.load %cntp : !llvm.ptr -> i64
    %reps = llvm.call @clamp_count(%cnt0) : (i64) -> i64
    llvm.store %z, %cntp : i64, !llvm.ptr
    %sp = llvm.mlir.addressof @g_macro_suppress : !llvm.ptr
    %old_suppress = llvm.load %sp : !llvm.ptr -> i64
    %playing_next = arith.ori %playing, %bit : i64
    llvm.store %playing_next, %playingp : i64, !llvm.ptr
    llvm.store %one, %sp : i64, !llvm.ptr
    %data = llvm.load %entry : !llvm.ptr -> i64
    cf.br ^reploop(%z : i64)
  ^reploop(%r0: i64):
    %rdone = arith.cmpi uge, %r0, %reps : i64
    cf.cond_br %rdone, ^finish(%z : i64), ^replay(%r0 : i64)
  ^replay(%r2: i64):
    %result = llvm.call @dispatch_key_stream(%data, %len, %one) : (i64,i64,i64) -> i64
    %failed = arith.cmpi slt, %result, %z : i64
    cf.cond_br %failed, ^interrupt(%result : i64), ^continue
  ^interrupt(%rc: i64):
    %stop = arith.constant true
    llvm.store %stop, %cyclep : i1, !llvm.ptr
    cf.br ^finish(%rc : i64)
  ^continue:
    %interrupted = llvm.load %cyclep : !llvm.ptr -> i1
    %qp = llvm.mlir.addressof @g_quit : !llvm.ptr
    %q = llvm.load %qp : !llvm.ptr -> i64
    %quitting = arith.cmpi ne, %q, %z : i64
    %stopped = arith.ori %interrupted, %quitting : i1
    %nr = arith.addi %r2, %one : i64
    %status = arith.select %interrupted, %error, %z : i64
    cf.cond_br %stopped, ^finish(%status : i64), ^reploop(%nr : i64)
  ^finish(%outcome: i64):
    llvm.store %old_suppress, %sp : i64, !llvm.ptr
    llvm.store %playing, %playingp : i64, !llvm.ptr
    // @@ in the caller repeats this invocation, not its deepest child.
    llvm.store %regch, %lrp : i64, !llvm.ptr
    %aborted = arith.cmpi slt, %outcome, %z : i64
    cf.cond_br %aborted, ^return_error, ^success
  ^return_error:
    llvm.return %outcome : i64
  ^success:
    %msg = llvm.mlir.addressof @m_macro_played : !llvm.ptr
    %n = llvm.mlir.constant(12 : i64) : i64
    %st = llvm.call @set_status_global(%msg, %n) : (!llvm.ptr,i64) -> i64
    cf.br ^out
  ^out:
    llvm.return %z : i64
  }


  llvm.func @main(%argc: i32, %argv: !llvm.ptr, %environment: !llvm.ptr) -> i32 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %init = llvm.call @init_state() : () -> i64
    %bad = arith.cmpi slt, %init, %c0 : i64
    cf.cond_br %bad, ^exit1, ^have_state
  ^have_state:
    %blk = llvm.call @term_block_signals() : () -> i64
    %envp = llvm.ptrtoint %environment : !llvm.ptr to i64
    %ep = llvm.mlir.addressof @g_envp : !llvm.ptr
    llvm.store %envp, %ep : i64, !llvm.ptr
    %ifp = llvm.mlir.addressof @s_env_icon_font : !llvm.ptr
    %ifv = llvm.ptrtoint %ifp : !llvm.ptr to i64
    %c13e = llvm.mlir.constant(13 : i64) : i64
    %ifval = llvm.call @env_find(%ifv, %c13e) : (i64,i64) -> i64
    %ifhas = arith.cmpi ne, %ifval, %c0 : i64
    cf.cond_br %ifhas, ^nerdcheck(%ifval : i64), ^envdone
  ^nerdcheck(%v: i64):
    %np = llvm.mlir.addressof @s_nerd : !llvm.ptr
    %nv = llvm.ptrtoint %np : !llvm.ptr to i64
    %c4e = llvm.mlir.constant(4 : i64) : i64
    %eq = llvm.call @str_eq_n(%v, %nv, %c4e) : (i64,i64,i64) -> i64
    %isn = arith.cmpi ne, %eq, %c0 : i64
    cf.cond_br %isn, ^nerdset, ^envdone
  ^nerdset:
    %nfp = llvm.mlir.addressof @g_oil_nerd_font : !llvm.ptr
    llvm.store %c1, %nfp : i64, !llvm.ptr
    cf.br ^envdone
  ^envdone:
    %one_arg = arith.constant 1 : i32
    %hasarg = arith.cmpi sgt, %argc, %one_arg : i32
    cf.cond_br %hasarg, ^patharg, ^noraw
  ^patharg:
    %argv_base = llvm.ptrtoint %argv : !llvm.ptr to i64
    %argv1 = llvm.call @load_u64(%argv_base, %c1) : (i64,i64) -> i64
    %pp = llvm.mlir.addressof @g_path : !llvm.ptr
    %path = llvm.load %pp : !llvm.ptr -> i64
    %prepared = llvm.call @prepare_document_path(%argv1, %path) : (i64, i64) -> i64
    %arg_ok = arith.cmpi sge, %prepared, %c0 : i64
    %arg_named = arith.extui %arg_ok : i1 to i64
    %npn = llvm.mlir.addressof @g_path_nonempty : !llvm.ptr
    llvm.store %arg_named, %npn : i64, !llvm.ptr
    cf.cond_br %arg_ok, ^noraw, ^clear_path
  ^clear_path:
    %clear = llvm.call @store_byte(%path, %c0, %c0) : (i64, i64, i64) -> i64
    cf.br ^noraw
  ^noraw:
    %ro = llvm.call @raw_on() : () -> i64
    %ts = llvm.call @term_setup() : () -> i64
    %gs = llvm.call @get_terminal_size() : () -> i64
    %pnp = llvm.mlir.addressof @g_path_nonempty : !llvm.ptr
    %pn = llvm.load %pnp : !llvm.ptr -> i64
    %named = arith.cmpi ne, %pn, %c0 : i64
    cf.cond_br %named, ^load, ^chklsp
  ^load:
    %lf = llvm.call @load_file() : () -> i64
    %bsa = llvm.call @buf_save_active() : () -> i64
    cf.br ^chklsp
  ^chklsp:
    %elp = llvm.mlir.addressof @s_env_lsp : !llvm.ptr
    %elv = llvm.ptrtoint %elp : !llvm.ptr to i64
    %eln = llvm.mlir.constant(18 : i64) : i64
    %elget = llvm.call @env_find(%elv, %eln) : (i64, i64) -> i64
    %elhas = arith.cmpi ne, %elget, %c0 : i64
    cf.cond_br %elhas, ^startlsp, ^run
  ^startlsp:
    %ll = llvm.call @lsp_launch() : () -> i64
    cf.br ^run
  ^run:
    %ml = llvm.call @main_loop() : () -> i64
    %tr = llvm.call @term_restore() : () -> i64
    %r32 = llvm.mlir.constant(0 : i32) : i32
    llvm.return %r32 : i32
  ^exit1:
    %r32b = llvm.mlir.constant(1 : i32) : i32
    llvm.return %r32b : i32
  }


