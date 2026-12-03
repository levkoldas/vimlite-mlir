  llvm.func internal @oil_load_listing(%requested: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c4 = llvm.mlir.constant(4 : i64) : i64
    %cap = llvm.mlir.constant(4096 : i64) : i64
    %scratch = llvm.alloca %cap x i8 : (i64) -> !llvm.ptr
    %cwd = llvm.ptrtoint %scratch : !llvm.ptr to i64
    %resolved = llvm.call @prepare_document_path(%requested, %cwd) : (i64,i64) -> i64
    %invalid = arith.cmpi slt, %resolved, %c0 : i64
    cf.cond_br %invalid, ^return_error(%resolved : i64), ^length
  ^length:
    %len = llvm.call @strlen(%cwd) : (i64) -> i64
    %last = arith.subi %len, %c1 : i64
    %last_byte = llvm.call @load_byte(%cwd, %last) : (i64,i64) -> i64
    %separator = llvm.mlir.constant(47 : i64) : i64
    %already = arith.cmpi eq, %last_byte, %separator : i64
    %limit = arith.subi %cap, %c1 : i64
    %room = arith.cmpi ult, %len, %limit : i64
    %fits = arith.ori %already, %room : i1
    cf.cond_br %fits, ^begin, ^long
  ^long:
    %msg = llvm.mlir.addressof @m_path_unavailable : !llvm.ptr
    %size = llvm.mlir.constant(27 : i64) : i64
    %warn = llvm.call @set_status_global(%msg, %size) : (!llvm.ptr,i64) -> i64
    %too_long = llvm.mlir.constant(-36 : i64) : i64
    cf.br ^return_error(%too_long : i64)
  ^begin:
    %sl = llvm.call @ensure_trailing_slash(%cwd) : (i64) -> i64
    %clen = llvm.call @strlen(%cwd) : (i64) -> i64
    %countp = llvm.mlir.addressof @g_oil_count : !llvm.ptr
    %old_count = llvm.load %countp : !llvm.ptr -> i64
    %nlp = llvm.mlir.addressof @g_oil_names_len : !llvm.ptr
    %old_names = llvm.load %nlp : !llvm.ptr -> i64
    %hp = llvm.mlir.addressof @g_oil_has_parent : !llvm.ptr
    %old_parent = llvm.load %hp : !llvm.ptr -> i64
    llvm.call @oil_swap_entry_storage() : () -> ()
    %rm = llvm.call @remote_is(%cwd) : (i64) -> i64
    %isrem = arith.cmpi ne, %rm, %c0 : i64
    cf.cond_br %isrem, ^remoteprep(%rm : i64), ^localscan
  ^localscan:
    %haspar = arith.cmpi ugt, %clen, %c1 : i64
    %hpv = arith.select %haspar, %c1, %c0 : i64
    llvm.store %hpv, %hp : i64, !llvm.ptr
    %cnt = llvm.call @oil_scan_local(%cwd) : (i64) -> i64
    %bad = arith.cmpi slt, %cnt, %c0 : i64
    cf.cond_br %bad, ^local_failure, ^build
  ^local_failure:
    %msg_open = llvm.mlir.addressof @m_open_error : !llvm.ptr
    %open_size = llvm.mlir.constant(19 : i64) : i64
    %open_status = llvm.call @set_status_global(%msg_open, %open_size) : (!llvm.ptr,i64) -> i64
    cf.br ^rollback(%cnt : i64)
  ^remoteprep(%scheme: i64):
    %c47r = llvm.mlir.constant(47 : i64) : i64
    %c9r = llvm.mlir.constant(9 : i64) : i64
    %iss3 = arith.cmpi eq, %scheme, %c9r : i64
    cf.cond_br %iss3, ^s3root, ^rscan(%scheme : i64)
  ^s3root:
    %sl9 = arith.addi %cwd, %c9r : i64
    %b9 = llvm.call @load_byte(%sl9, %c0) : (i64,i64) -> i64
    %is9 = arith.cmpi eq, %b9, %c47r : i64
    cf.cond_br %is9, ^s3root2, ^rscan(%scheme : i64)
  ^s3root2:
    %c10r = llvm.mlir.constant(10 : i64) : i64
    %a10r = arith.addi %cwd, %c10r : i64
    %b10 = llvm.call @load_byte(%a10r, %c0) : (i64,i64) -> i64
    %z10 = arith.cmpi eq, %b10, %c0 : i64
    cf.cond_br %z10, ^s3trim, ^rscan(%scheme : i64)
  ^s3trim:
    %st0 = llvm.call @store_byte(%cwd, %c9r, %c0) : (i64,i64,i64) -> i64
    %hp3 = llvm.mlir.addressof @g_oil_has_parent : !llvm.ptr
    llvm.store %c0, %hp3 : i64, !llvm.ptr
    cf.br ^rload
  ^rscan(%i: i64):
    %past = arith.cmpi uge, %i, %clen : i64
    cf.cond_br %past, ^rnoauth, ^rpeek(%i : i64)
  ^rpeek(%i2: i64):
    %a = arith.addi %cwd, %i2 : i64
    %b = llvm.call @load_byte(%a, %c0) : (i64,i64) -> i64
    %issl = arith.cmpi eq, %b, %c47r : i64
    cf.cond_br %issl, ^rslash(%i2 : i64), ^rnext(%i2 : i64)
  ^rnext(%i3: i64):
    %n = arith.addi %i3, %c1 : i64
    cf.br ^rscan(%n : i64)
  ^rnoauth:
    %hp0 = llvm.mlir.addressof @g_oil_has_parent : !llvm.ptr
    llvm.store %c0, %hp0 : i64, !llvm.ptr
    cf.br ^rload
  ^rslash(%slash: i64):
    %ps = arith.addi %slash, %c1 : i64
    cf.br ^rtrim(%clen, %ps : i64, i64)
  ^rtrim(%end: i64, %start: i64):
    %z = arith.cmpi ule, %end, %start : i64
    cf.cond_br %z, ^rnopar(%start : i64), ^rtrimchk(%end, %start : i64, i64)
  ^rtrimchk(%end2: i64, %start2: i64):
    %li = arith.subi %end2, %c1 : i64
    %la = arith.addi %cwd, %li : i64
    %lb = llvm.call @load_byte(%la, %c0) : (i64,i64) -> i64
    %issl2 = arith.cmpi eq, %lb, %c47r : i64
    cf.cond_br %issl2, ^rtrim(%li, %start2 : i64, i64), ^rhaspar(%start2 : i64)
  ^rhaspar(%start3: i64):
    %hp1 = llvm.mlir.addressof @g_oil_has_parent : !llvm.ptr
    llvm.store %c1, %hp1 : i64, !llvm.ptr
    cf.br ^rload
  ^rnopar(%start4: i64):
    %hp2 = llvm.mlir.addressof @g_oil_has_parent : !llvm.ptr
    llvm.store %c0, %hp2 : i64, !llvm.ptr
    cf.br ^rload
  ^rload:
    %rrc = llvm.call @remote_load_entries(%cwd) : (i64) -> i64
    %rbad = arith.cmpi slt, %rrc, %c0 : i64
    cf.cond_br %rbad, ^rollback(%rrc : i64), ^build
  ^build:
    %bl = llvm.call @oil_build_listing() : () -> i64
    %build_bad = arith.cmpi slt, %bl, %c0 : i64
    cf.cond_br %build_bad, ^memory(%bl : i64), ^publish
  ^publish:
    %cwdp = llvm.mlir.addressof @g_oil_cwd : !llvm.ptr
    %live_cwd = llvm.load %cwdp : !llvm.ptr -> i64
    %cwd_copy = llvm.call @copy_cstr(%cwd, %live_cwd) : (i64,i64) -> i64
    %pathp = llvm.mlir.addressof @g_path : !llvm.ptr
    %path = llvm.load %pathp : !llvm.ptr -> i64
    %path_copy = llvm.call @copy_cstr(%cwd, %path) : (i64,i64) -> i64
    %ap = llvm.mlir.addressof @g_oil_active : !llvm.ptr
    llvm.store %c1, %ap : i64, !llvm.ptr
    %mp = llvm.mlir.addressof @g_mode : !llvm.ptr
    llvm.store %c4, %mp : i64, !llvm.ptr
    %ffp = llvm.mlir.addressof @g_oil_file_from_oil : !llvm.ptr
    llvm.store %c0, %ffp : i64, !llvm.ptr
    %rop = llvm.mlir.addressof @g_rowoff : !llvm.ptr
    %cop = llvm.mlir.addressof @g_coloff : !llvm.ptr
    llvm.store %c0, %rop : i64, !llvm.ptr
    llvm.store %c0, %cop : i64, !llvm.ptr
    %pnp = llvm.mlir.addressof @g_path_nonempty : !llvm.ptr
    llvm.store %c1, %pnp : i64, !llvm.ptr
    %sp = llvm.mlir.addressof @m_oil_ready : !llvm.ptr
    %c54 = llvm.mlir.constant(54 : i64) : i64
    %st = llvm.call @set_status_global(%sp, %c54) : (!llvm.ptr,i64) -> i64
    %mpp2 = llvm.mlir.addressof @g_oil_mem_path : !llvm.ptr
    %mem2 = llvm.load %mpp2 : !llvm.ptr -> i64
    %m0 = llvm.call @load_byte(%mem2, %c0) : (i64,i64) -> i64
    %mz = arith.cmpi eq, %m0, %c0 : i64
    cf.cond_br %mz, ^retok, ^memcmp
  ^memcmp:
    %ml = llvm.call @strlen(%mem2) : (i64) -> i64
    %cl = llvm.call @strlen(%cwd) : (i64) -> i64
    %same = arith.cmpi eq, %ml, %cl : i64
    cf.cond_br %same, ^memval, ^retok
  ^memval:
    %meq = llvm.call @str_eq_n(%mem2, %cwd, %ml) : (i64,i64,i64) -> i64
    %mon = arith.cmpi ne, %meq, %c0 : i64
    cf.cond_br %mon, ^restore_name, ^retok
  ^restore_name:
    %name_off = arith.addi %ml, %c1 : i64
    %mem_name = arith.addi %mem2, %name_off : i64
    %name_len = llvm.call @strlen(%mem_name) : (i64) -> i64
    %has_name = arith.cmpi ne, %name_len, %c0 : i64
    cf.cond_br %has_name, ^find_name, ^restore_row
  ^find_name:
    %any_kind = arith.constant -1 : i64
    %chosen = llvm.call @oil_select_name(%mem_name, %name_len, %any_kind) : (i64,i64,i64) -> i64
    %found = arith.cmpi ne, %chosen, %c0 : i64
    cf.cond_br %found, ^memclear, ^restore_row
  ^restore_row:
    %msp2 = llvm.mlir.addressof @g_oil_mem_sel : !llvm.ptr
    %sel = llvm.load %msp2 : !llvm.ptr -> i64
    %lncnt = llvm.call @line_count_now() : () -> i64
    %ce = arith.cmpi eq, %lncnt, %c0 : i64
    cf.cond_br %ce, ^memclear, ^mclamp
  ^mclamp:
    %lastl = arith.subi %lncnt, %c1 : i64
    %hi = arith.cmpi ugt, %sel, %lastl : i64
    %idx = arith.select %hi, %lastl, %sel : i64
    %off = llvm.call @line_start(%idx) : (i64) -> i64
    %curp3 = llvm.mlir.addressof @g_cursor : !llvm.ptr
    llvm.store %off, %curp3 : i64, !llvm.ptr
    cf.br ^memclear
  ^memclear:
    %stz = llvm.call @store_byte(%mem2, %c0, %c0) : (i64,i64,i64) -> i64
    cf.br ^retok
  ^retok:
    llvm.return %c0 : i64
  ^memory(%error: i64):
    %reported = llvm.call @edit_memory_error(%error) : (i64) -> i64
    cf.br ^rollback(%reported : i64)
  ^rollback(%failure: i64):
    llvm.call @oil_swap_entry_storage() : () -> ()
    llvm.store %old_count, %countp : i64, !llvm.ptr
    llvm.store %old_names, %nlp : i64, !llvm.ptr
    llvm.store %old_parent, %hp : i64, !llvm.ptr
    cf.br ^return_error(%failure : i64)
  ^return_error(%errno: i64):
    llvm.return %errno : i64
  }

  // Keep the legacy temporary Oil view on an unshared document until
  // navigation requires two real buffers. Never suspend a document another
  // pane is already displaying.
  llvm.func @oil_open_listing(%patharg: i64, %save: i64) -> i64 {
    %zero = arith.constant 0 : i64
    %activep = llvm.mlir.addressof @g_oil_active : !llvm.ptr
    %active = llvm.load %activep : !llvm.ptr -> i64
    %from_file = arith.cmpi eq, %active, %zero : i64
    %saveon = arith.cmpi ne, %save, %zero : i64
    %temporary = arith.andi %from_file, %saveon : i1
    cf.cond_br %temporary, ^suspend, ^load
  ^suspend:
    %staged = llvm.call @oil_open_temporary(%patharg) : (i64) -> i64
    llvm.return %staged : i64
  ^load:
    %loaded = llvm.call @oil_load_listing(%patharg) : (i64) -> i64
    llvm.return %loaded : i64
  }

  llvm.func internal @oil_open_temporary(%path: i64) -> i64 {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %two = arith.constant 2 : i64
    %curp = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %source = llvm.load %curp : !llvm.ptr -> i64
    %state = llvm.call @oil_alloc_return(%source) : (i64) -> i64
    %failed = arith.cmpi slt, %state, %zero : i64
    cf.cond_br %failed, ^out(%state : i64), ^choose
  ^choose:
    %modep = llvm.mlir.addressof @g_mode : !llvm.ptr
    %old_mode = llvm.load %modep : !llvm.ptr -> i64
    %saved = llvm.call @buf_save_active() : () -> i64
    %views = llvm.call @buf_window_count(%source) : (i64) -> i64
    %shared = arith.cmpi ugt, %views, %one : i64
    cf.cond_br %shared, ^new_listing, ^new_payload
  ^new_listing:
    %new = llvm.call @buf_alloc_empty() : () -> i64
    %bad = arith.cmpi slt, %new, %zero : i64
    cf.cond_br %bad, ^release_state(%new : i64), ^refer
  ^refer:
    llvm.call @oil_store_return_view(%state, %source) : (i64,i64) -> ()
    cf.br ^stage(%new : i64)
  ^new_payload:
    %storage = llvm.call @buf_alloc_path() : () -> i64
    %no_storage = arith.cmpi slt, %storage, %zero : i64
    cf.cond_br %no_storage, ^release_state(%storage : i64), ^borrow
  ^borrow:
    %addr = llvm.call @buf_addr(%source) : (i64) -> i64
    %path_field = arith.constant 24 : i64
    llvm.call @buf_copy_payload(%addr, %state) : (i64,i64) -> ()
    llvm.call @buf_clear_payload(%addr) : (i64) -> ()
    %stored_path = llvm.call @buf_set(%source, %path_field, %storage) : (i64,i64,i64) -> i64
    cf.br ^stage(%source : i64)
  ^stage(%listing: i64):
    llvm.call @oil_load_saved_buffer(%listing) : (i64) -> ()
    %loaded = llvm.call @oil_load_listing(%path) : (i64) -> i64
    %bad_listing = arith.cmpi slt, %loaded, %zero : i64
    cf.cond_br %bad_listing, ^rollback, ^publish
  ^rollback:
    %save_failed = llvm.call @buf_save_active() : () -> i64
    cf.cond_br %shared, ^discard_slot, ^discard_payload
  ^discard_slot:
    llvm.call @oil_load_saved_buffer(%source) : (i64) -> ()
    %disposed = llvm.call @buf_dispose(%listing) : (i64) -> i64
    %failure = arith.minsi %loaded, %disposed : i64
    llvm.store %old_mode, %modep : i64, !llvm.ptr
    cf.br ^release_state(%failure : i64)
  ^discard_payload:
    %discarded = llvm.call @oil_discard_borrowed(%source, %state) : (i64,i64) -> i64
    %reason = arith.minsi %loaded, %discarded : i64
    llvm.store %old_mode, %modep : i64, !llvm.ptr
    cf.br ^out(%reason : i64)
  ^release_state(%error: i64):
    %released = llvm.call @oil_unmap_return(%state) : (i64) -> i64
    %err = arith.minsi %error, %released : i64
    cf.br ^out(%err : i64)
  ^publish:
    %kind = arith.select %shared, %two, %one : i64
    llvm.call @oil_set_return(%state, %kind) : (i64,i64) -> ()
    cf.cond_br %shared, ^bind, ^out(%zero : i64)
  ^bind:
    %save_listing = llvm.call @buf_save_active() : () -> i64
    %windowp = llvm.mlir.addressof @g_cur_win : !llvm.ptr
    %window = llvm.load %windowp : !llvm.ptr -> i64
    %view = llvm.call @win_init_buffer_view(%window, %listing) : (i64,i64) -> i64
    cf.br ^out(%zero : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  llvm.func internal @oil_disable_float() {
    %zero = arith.constant 0 : i64
    %active = llvm.mlir.addressof @g_oil_float_active : !llvm.ptr
    %fullscreen = llvm.mlir.addressof @g_oil_float_fullscreen : !llvm.ptr
    llvm.store %zero, %active : i64, !llvm.ptr
    llvm.store %zero, %fullscreen : i64, !llvm.ptr
    llvm.return
  }

  llvm.func @oil_close() -> i64 {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %two = arith.constant 2 : i64
    %missing = arith.constant -1 : i64
    %kindp = llvm.mlir.addressof @g_oil_return_valid : !llvm.ptr
    %kind = llvm.load %kindp : !llvm.ptr -> i64
    %has_return = arith.cmpi ne, %kind, %zero : i64
    cf.cond_br %has_return, ^return_to_buffer, ^closed(%missing : i64)
  ^return_to_buffer:
    %slotp = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %slot = llvm.load %slotp : !llvm.ptr -> i64
    %statep = llvm.mlir.addressof @g_oil_return : !llvm.ptr
    %state = llvm.load %statep : !llvm.ptr -> i64
    %borrowed = arith.cmpi eq, %kind, %one : i64
    cf.cond_br %borrowed, ^check_shared, ^restore(%kind : i64)
  ^check_shared:
    %views = llvm.call @buf_window_count(%slot) : (i64) -> i64
    %shared = arith.cmpi ugt, %views, %one : i64
    cf.cond_br %shared, ^prepare, ^restore(%kind : i64)
  ^prepare:
    %listing = llvm.call @oil_prepare_promotion(%slot, %state) : (i64,i64) -> i64
    %failed = arith.cmpi slt, %listing, %zero : i64
    cf.cond_br %failed, ^out(%listing : i64), ^promote
  ^promote:
    llvm.call @oil_commit_promotion(%slot, %listing, %state) : (i64,i64,i64) -> ()
    cf.br ^restore(%two : i64)
  ^restore(%return_kind: i64):
    %status = llvm.call @oil_restore_return(%state, %return_kind) : (i64,i64) -> i64
    cf.br ^closed(%status : i64)
  ^closed(%result: i64):
    %floatp = llvm.mlir.addressof @g_oil_float_active : !llvm.ptr
    %floating = llvm.load %floatp : !llvm.ptr -> i64
    %dock = arith.cmpi ne, %floating, %zero : i64
    cf.cond_br %dock, ^close_float, ^check_quit
  ^close_float:
    llvm.call @oil_disable_float() : () -> ()
    cf.br ^out(%zero : i64)
  ^check_quit:
    %no_origin = arith.cmpi eq, %result, %missing : i64
    cf.cond_br %no_origin, ^quit, ^out(%result : i64)
  ^quit:
    %qp = llvm.mlir.addressof @g_quit : !llvm.ptr
    %ap = llvm.mlir.addressof @g_oil_active : !llvm.ptr
    llvm.store %one, %qp : i64, !llvm.ptr
    llvm.store %zero, %ap : i64, !llvm.ptr
    cf.br ^out(%zero : i64)
  ^out(%error: i64):
    llvm.return %error : i64
  }

  // Stage the original document in its old slot so lookup can reuse it even
  // when the selected entry is that dirty document (or one of its aliases).
  // Until commit, no window has been rebound and the listing can be put back.
  llvm.func internal @oil_prepare_promotion(%source: i64, %state: i64) -> i64 {
    %zero = arith.constant 0 : i64
    %move_path = arith.constant false
    %listing = llvm.call @buf_alloc_slot(%move_path) : (i1) -> i64
    %failed = arith.cmpi slt, %listing, %zero : i64
    cf.cond_br %failed, ^out, ^stage
  ^stage:
    %saved = llvm.call @buf_save_active() : () -> i64
    %view = llvm.call @win_save_active() : () -> i64
    %src = llvm.call @buf_addr(%source) : (i64) -> i64
    %dst = llvm.call @buf_addr(%listing) : (i64) -> i64
    llvm.call @buf_copy_payload(%src, %dst) : (i64,i64) -> ()
    llvm.call @buf_copy_payload(%state, %src) : (i64,i64) -> ()
    llvm.call @oil_load_saved_buffer(%source) : (i64) -> ()
    cf.br ^out
  ^out:
    llvm.return %listing : i64
  }

  llvm.func internal @oil_commit_promotion(%source: i64, %listing: i64, %state: i64) {
    %two = arith.constant 2 : i64
    llvm.call @buf_clear_payload(%state) : (i64) -> ()
    llvm.call @oil_store_return_view(%state, %source) : (i64,i64) -> ()
    llvm.call @buf_rebind_views(%source, %listing) : (i64,i64) -> ()
    llvm.call @oil_load_saved_buffer(%listing) : (i64) -> ()
    llvm.call @oil_set_return(%state, %two) : (i64,i64) -> ()
    llvm.return
  }

  llvm.func internal @oil_cancel_promotion(%source: i64, %listing: i64) -> i64 {
    %src = llvm.call @buf_addr(%source) : (i64) -> i64
    %dst = llvm.call @buf_addr(%listing) : (i64) -> i64
    llvm.call @buf_copy_payload(%dst, %src) : (i64,i64) -> ()
    llvm.call @buf_clear_payload(%dst) : (i64) -> ()
    llvm.call @oil_load_saved_buffer(%source) : (i64) -> ()
    %released = llvm.call @buf_dispose(%listing) : (i64) -> i64
    llvm.return %released : i64
  }

  llvm.func internal @oil_enter_entry(%path: i64) -> i64 {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %stage = arith.constant false
    %required = arith.constant true
    %scheme = llvm.call @remote_is(%path) : (i64) -> i64
    %local_only = arith.cmpi eq, %scheme, %zero : i64
    %curp = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %current = llvm.load %curp : !llvm.ptr -> i64
    %kindp = llvm.mlir.addressof @g_oil_return_valid : !llvm.ptr
    %kind = llvm.load %kindp : !llvm.ptr -> i64
    %borrowed = arith.cmpi eq, %kind, %one : i64
    cf.cond_br %borrowed, ^prepare, ^open(%current : i64)
  ^prepare:
    %statep = llvm.mlir.addressof @g_oil_return : !llvm.ptr
    %state = llvm.load %statep : !llvm.ptr -> i64
    %staged = llvm.call @oil_prepare_promotion(%current, %state) : (i64,i64) -> i64
    %no_slot = arith.cmpi slt, %staged, %zero : i64
    cf.cond_br %no_slot, ^out(%staged : i64), ^open(%staged : i64)
  ^open(%listing: i64):
    %target = llvm.call @buf_open_for_view(%path, %stage, %required, %local_only) : (i64,i1,i1,i1) -> i64
    %failed = arith.cmpi slt, %target, %zero : i64
    cf.cond_br %borrowed, ^check_promotion, ^resolve
  ^check_promotion:
    cf.cond_br %failed, ^rollback, ^commit
  ^rollback:
    %released = llvm.call @oil_cancel_promotion(%current, %listing) : (i64,i64) -> i64
    %error = arith.minsi %target, %released : i64
    cf.br ^out(%error : i64)
  ^commit:
    %state_slot = arith.constant 752 : i64
    %saved_state = llvm.call @buf_get(%listing, %state_slot) : (i64,i64) -> i64
    llvm.call @oil_commit_promotion(%current, %listing, %saved_state) : (i64,i64,i64) -> ()
    cf.br ^attach
  ^resolve:
    cf.cond_br %failed, ^out(%target : i64), ^attach
  ^attach:
    llvm.call @oil_disable_float() : () -> ()
    %switched = llvm.call @buf_switch_in_win(%target) : (i64) -> i64
    %nr_field = arith.constant 16 : i64
    %path_field = arith.constant 24 : i64
    %page = arith.constant 4096 : i64
    %number = llvm.call @buf_get(%listing, %nr_field) : (i64,i64) -> i64
    %paths = llvm.call @buf_get(%listing, %path_field) : (i64,i64) -> i64
    %parent_dir = arith.addi %paths, %page : i64
    %cwdp = llvm.mlir.addressof @g_oil_cwd : !llvm.ptr
    %cwd = llvm.load %cwdp : !llvm.ptr -> i64
    %remembered = llvm.call @copy_cstr(%parent_dir, %cwd) : (i64,i64) -> i64
    %parentp = llvm.mlir.addressof @g_oil_file_from_oil : !llvm.ptr
    llvm.store %number, %parentp : i64, !llvm.ptr
    cf.br ^out(%zero : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  llvm.func internal @oil_return_to_listing() -> i64 {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %oil_field = arith.constant 360 : i64
    %path_field = arith.constant 24 : i64
    %page = arith.constant 4096 : i64
    %parentp = llvm.mlir.addressof @g_oil_file_from_oil : !llvm.ptr
    %number = llvm.load %parentp : !llvm.ptr -> i64
    %cwdp = llvm.mlir.addressof @g_oil_cwd : !llvm.ptr
    %cwd = llvm.load %cwdp : !llvm.ptr -> i64
    %slot = llvm.call @buf_find_by_nr(%number) : (i64) -> i64
    %found = arith.cmpi sge, %slot, %zero : i64
    cf.cond_br %found, ^check_listing, ^open
  ^check_listing:
    %oil = llvm.call @buf_get(%slot, %oil_field) : (i64,i64) -> i64
    %listing = arith.cmpi ne, %oil, %zero : i64
    cf.cond_br %listing, ^check_dir, ^open
  ^check_dir:
    %paths = llvm.call @buf_get(%slot, %path_field) : (i64,i64) -> i64
    %directory = arith.addi %paths, %page : i64
    %same = llvm.call @cstr_eq(%directory, %cwd) : (i64,i64) -> i64
    %matches = arith.cmpi ne, %same, %zero : i64
    cf.cond_br %matches, ^attach, ^open
  ^attach:
    %restored = llvm.call @buf_switch_in_win(%slot) : (i64) -> i64
    llvm.return %restored : i64
  ^open:
    %opened = llvm.call @oil_open_listing(%cwd, %one) : (i64,i64) -> i64
    llvm.return %opened : i64
  }

  llvm.func @oil_nav_guard() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %ap = llvm.mlir.addressof @g_oil_active : !llvm.ptr
    %a = llvm.load %ap : !llvm.ptr -> i64
    %active = arith.cmpi ne, %a, %c0 : i64
    cf.cond_br %active, ^dirty, ^ok
  ^dirty:
    %dp = llvm.mlir.addressof @g_dirty : !llvm.ptr
    %d = llvm.load %dp : !llvm.ptr -> i64
    %don = arith.cmpi ne, %d, %c0 : i64
    cf.cond_br %don, ^blocked, ^ok
  ^blocked:
    %mp = llvm.mlir.addressof @m_oil_nav_write : !llvm.ptr
    %c35 = llvm.mlir.constant(35 : i64) : i64
    %st = llvm.call @set_status_global(%mp, %c35) : (!llvm.ptr,i64) -> i64
    llvm.return %c1 : i64
  ^ok:
    llvm.return %c0 : i64
  }

  llvm.func @oil_parent() -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %slash = llvm.mlir.constant(47 : i64) : i64
    %agp = llvm.mlir.addressof @g_trash_aggregate : !llvm.ptr
    %aggregate = llvm.load %agp : !llvm.ptr -> i64
    %synthetic = arith.cmpi ne, %aggregate, %zero : i64
    cf.cond_br %synthetic, ^leave_trash, ^guard_parent
  ^leave_trash:
    %left = llvm.call @oil_trash_toggle() : () -> i64
    llvm.return %left : i64
  ^guard_parent:
    %guard = llvm.call @oil_nav_guard() : () -> i64
    %blocked = arith.cmpi ne, %guard, %zero : i64
    %hp = llvm.mlir.addressof @g_oil_has_parent : !llvm.ptr
    %parent = llvm.load %hp : !llvm.ptr -> i64
    %at_root = arith.cmpi eq, %parent, %zero : i64
    %stay_here = arith.ori %blocked, %at_root : i1
    cf.cond_br %stay_here, ^done, ^prepare
  ^prepare:
    %ocp = llvm.mlir.addressof @g_oil_cwd : !llvm.ptr
    %live = llvm.load %ocp : !llvm.ptr -> i64
    %cap = llvm.mlir.constant(4096 : i64) : i64
    %scratch = llvm.alloca %cap x i8 : (i64) -> !llvm.ptr
    %cwd = llvm.ptrtoint %scratch : !llvm.ptr to i64
    %copied = llvm.call @copy_cstr_end(%live, %cwd) : (i64,i64) -> i64
    %len = arith.subi %copied, %cwd : i64
    cf.br ^trim(%len : i64)
  ^trim(%end: i64):
    %empty = arith.cmpi eq, %end, %zero : i64
    cf.cond_br %empty, ^done, ^trim_check
  ^trim_check:
    %last = arith.subi %end, %one : i64
    %byte = llvm.call @load_byte(%cwd, %last) : (i64,i64) -> i64
    %trailing = arith.cmpi eq, %byte, %slash : i64
    cf.cond_br %trailing, ^trim(%last : i64), ^scan(%last, %end : i64,i64)
  ^scan(%i: i64, %name_end: i64):
    %ch = llvm.call @load_byte(%cwd, %i) : (i64,i64) -> i64
    %separator = arith.cmpi eq, %ch, %slash : i64
    cf.cond_br %separator, ^cut, ^previous
  ^previous:
    %prev = arith.subi %i, %one : i64
    cf.br ^scan(%prev, %name_end : i64,i64)
  ^cut:
    %start = arith.addi %i, %one : i64
    %basename = arith.addi %cwd, %start : i64
    %basename_len = arith.subi %name_end, %start : i64
    // Keep the basename in our own path scratch, not the scanner's name buffer.
    %first = llvm.call @load_byte(%basename, %zero) : (i64,i64) -> i64
    %cut_path = llvm.call @store_byte(%basename, %zero, %zero) : (i64,i64,i64) -> i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %row = llvm.call @current_line(%cur) : (i64) -> i64
    %id = llvm.call @oil_entry_at_row(%row) : (i64) -> i64
    %real = arith.cmpi sge, %id, %zero : i64
    cf.cond_br %real, ^save_name, ^load(%zero : i64)
  ^save_name:
    // A successful load leaves the old names in staging storage.
    %name = llvm.call @oil_name(%id) : (i64) -> i64
    cf.br ^load(%name : i64)
  ^load(%selected: i64):
    %loaded = llvm.call @oil_load_listing(%cwd) : (i64) -> i64
    %failed = arith.cmpi slt, %loaded, %zero : i64
    cf.cond_br %failed, ^done, ^remember
  ^remember:
    %restored = llvm.call @store_byte(%basename, %zero, %first) : (i64,i64,i64) -> i64
    %msp = llvm.mlir.addressof @g_oil_mem_sel : !llvm.ptr
    llvm.store %row, %msp : i64, !llvm.ptr
    %mpp = llvm.mlir.addressof @g_oil_mem_path : !llvm.ptr
    %mem_path = llvm.load %mpp : !llvm.ptr -> i64
    %path_end = llvm.call @copy_cstr_end(%cwd, %mem_path) : (i64,i64) -> i64
    %mem_name = arith.addi %path_end, %one : i64
    cf.cond_br %real, ^remember_name, ^clear_name
  ^remember_name:
    %recorded = llvm.call @copy_cstr(%selected, %mem_name) : (i64,i64) -> i64
    cf.br ^select_child
  ^clear_name:
    %cleared = llvm.call @store_byte(%mem_name, %zero, %zero) : (i64,i64,i64) -> i64
    cf.br ^select_child
  ^select_child:
    %directory = arith.constant 1 : i64
    %chosen = llvm.call @oil_select_name(%basename, %basename_len, %directory) : (i64,i64,i64) -> i64
    cf.br ^done
  ^done:
    llvm.return %zero : i64
  }

  // A directory and a non-directory can share a name in an S3 listing.
  llvm.func internal @oil_select_name(%name: i64, %nlen: i64, %match_dir: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %length_off = llvm.mlir.constant(120 : i64) : i64
    %any = arith.cmpi slt, %match_dir, %c0 : i64
    %ocp = llvm.mlir.addressof @g_oil_line_origin_count : !llvm.ptr
    %cnt = llvm.load %ocp : !llvm.ptr -> i64
    %hp = llvm.mlir.addressof @g_oil_has_parent : !llvm.ptr
    %starti = llvm.load %hp : !llvm.ptr -> i64
    cf.br ^loop(%starti : i64)
  ^loop(%i: i64):
    %done = arith.cmpi uge, %i, %cnt : i64
    cf.cond_br %done, ^out, ^body(%i : i64)
  ^body(%i2: i64):
    %id = llvm.call @oil_entry_at_row(%i2) : (i64) -> i64
    %valid = arith.cmpi sge, %id, %c0 : i64
    cf.cond_br %valid, ^compare_length, ^next(%i2 : i64)
  ^compare_length:
    %l = llvm.call @oil_field(%id, %length_off) : (i64,i64) -> i64
    %same = arith.cmpi eq, %l, %nlen : i64
    cf.cond_br %same, ^compare_kind, ^next(%i2 : i64)
  ^compare_kind:
    cf.cond_br %any, ^compare_name, ^kind
  ^kind:
    %kind = llvm.call @oil_field(%id, %c8) : (i64,i64) -> i64
    %is_dir = arith.cmpi eq, %kind, %c1 : i64
    %dir = arith.extui %is_dir : i1 to i64
    %matches_dir = arith.cmpi eq, %dir, %match_dir : i64
    cf.cond_br %matches_dir, ^compare_name, ^next(%i2 : i64)
  ^compare_name:
    %np = llvm.call @oil_name(%id) : (i64) -> i64
    %eq = llvm.call @str_eq_n(%np, %name, %nlen) : (i64,i64,i64) -> i64
    %on = arith.cmpi ne, %eq, %c0 : i64
    cf.cond_br %on, ^hit(%i2 : i64), ^next(%i2 : i64)
  ^hit(%i4: i64):
    %off2 = llvm.call @line_start(%i4) : (i64) -> i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    llvm.store %off2, %curp : i64, !llvm.ptr
    %rop = llvm.mlir.addressof @g_rowoff : !llvm.ptr
    llvm.store %c0, %rop : i64, !llvm.ptr
    llvm.return %c1 : i64
  ^next(%i5: i64):
    %n = arith.addi %i5, %c1 : i64
    cf.br ^loop(%n : i64)
  ^out:
    llvm.return %c0 : i64
  }

  // Return -1 for a blank/staged row, preserving the synthetic parent ID.
  llvm.func internal @oil_entry_at_row(%row: i64) -> i64 {
    %minus_one = llvm.mlir.constant(-1 : i64) : i64
    %parent = llvm.mlir.constant(-2 : i64) : i64
    %oc = llvm.mlir.addressof @g_oil_line_origin_count : !llvm.ptr
    %rows = llvm.load %oc : !llvm.ptr -> i64
    %in_rows = arith.cmpi ult, %row, %rows : i64
    cf.cond_br %in_rows, ^lookup, ^missing
  ^lookup:
    %op = llvm.mlir.addressof @g_oil_line_origin : !llvm.ptr
    %origins = llvm.load %op : !llvm.ptr -> i64
    %id = llvm.call @load_u64(%origins, %row) : (i64,i64) -> i64
    %cp = llvm.mlir.addressof @g_oil_count : !llvm.ptr
    %count = llvm.load %cp : !llvm.ptr -> i64
    %real = arith.cmpi ult, %id, %count : i64
    %is_parent = arith.cmpi eq, %id, %parent : i64
    %valid = arith.ori %real, %is_parent : i1
    %result = arith.select %valid, %id, %minus_one : i64
    llvm.return %result : i64
  ^missing:
    llvm.return %minus_one : i64
  }

  llvm.func @oil_select() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %m2 = llvm.mlir.constant(-2 : i64) : i64
    %ng = llvm.call @oil_nav_guard() : () -> i64
    %nblock = arith.cmpi ne, %ng, %c0 : i64
    cf.cond_br %nblock, ^navret, ^go
  ^navret:
    llvm.return %c0 : i64
  ^go:
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %line = llvm.call @current_line(%cur) : (i64) -> i64
    %id = llvm.call @oil_entry_at_row(%line) : (i64) -> i64
    %is_parent = arith.cmpi eq, %id, %m2 : i64
    cf.cond_br %is_parent, ^parent, ^checkentry
  ^checkentry:
    %is_entry = arith.cmpi sge, %id, %c0 : i64
    cf.cond_br %is_entry, ^pathtype, ^navret
  ^parent:
    %p = llvm.call @oil_parent() : () -> i64
    llvm.return %c0 : i64
  ^pathtype:
    %name = llvm.call @oil_name(%id) : (i64) -> i64
    %kind = llvm.call @oil_field(%id, %c8) : (i64, i64) -> i64
    %ocp = llvm.mlir.addressof @g_oil_cwd : !llvm.ptr
    %cwd = llvm.load %ocp : !llvm.ptr -> i64
    %fp = llvm.mlir.addressof @g_oil_fullpath : !llvm.ptr
    %full = llvm.load %fp : !llvm.ptr -> i64
    %pj = llvm.call @path_join(%full, %cwd, %name) : (i64,i64,i64) -> i64
    %isdirs = arith.cmpi eq, %kind, %c1 : i64
    cf.cond_br %isdirs, ^opendir, ^check_link
  ^check_link:
    %link_kind = arith.constant 2 : i64
    %link = arith.cmpi eq, %kind, %link_kind : i64
    cf.cond_br %link, ^check_local, ^openfile
  ^check_local:
    %scheme = llvm.call @remote_is(%full) : (i64) -> i64
    %local = arith.cmpi eq, %scheme, %c0 : i64
    cf.cond_br %local, ^follow_link, ^openfile
  ^follow_link:
    %statp = llvm.mlir.addressof @g_stat : !llvm.ptr
    %stat = llvm.load %statp : !llvm.ptr -> i64
    %result = llvm.call @sys_stat(%full, %stat) : (i64,i64) -> i64
    %exists = arith.cmpi eq, %result, %c0 : i64
    cf.cond_br %exists, ^link_target, ^openfile
  ^link_target:
    %target_kind = llvm.call @stat_file_kind(%stat) : (i64) -> i64
    %directory = arith.constant 16384 : i64
    %is_directory = arith.cmpi eq, %target_kind, %directory : i64
    cf.cond_br %is_directory, ^opendir, ^openfile
  ^opendir:
    %ld = llvm.call @oil_open_listing(%full, %c0) : (i64,i64) -> i64
    llvm.return %c0 : i64
  ^openfile:
    %opened = llvm.call @oil_enter_entry(%full) : (i64) -> i64
    llvm.return %opened : i64
  }

  llvm.func @oil_refresh() -> i64 {
    %refresh = llvm.mlir.constant(1 : i64) : i64
    %loaded = llvm.call @oil_request_reload(%refresh) : (i64) -> i64
    llvm.return %loaded : i64
  }

  // The pending confirmation retains the operation, not a pre-applied option.
  // 1 is a plain refresh; other nonzero values are sort actions.
  llvm.func internal @oil_request_reload(%action: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %dp = llvm.mlir.addressof @g_dirty : !llvm.ptr
    %d = llvm.load %dp : !llvm.ptr -> i64
    %dirty = arith.cmpi ne, %d, %c0 : i64
    cf.cond_br %dirty, ^confirm, ^go
  ^confirm:
    %rp = llvm.mlir.addressof @g_oil_refresh_confirm : !llvm.ptr
    llvm.store %action, %rp : i64, !llvm.ptr
    %mp = llvm.mlir.addressof @m_oil_refresh_confirm : !llvm.ptr
    %c45 = llvm.mlir.constant(45 : i64) : i64
    %st = llvm.call @set_status_global(%mp, %c45) : (!llvm.ptr,i64) -> i64
    llvm.return %c0 : i64
  ^go:
    %loaded = llvm.call @oil_reload_action(%action) : (i64) -> i64
    llvm.return %loaded : i64
  }

  llvm.func internal @oil_reload_action(%action: i64) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %refresh = arith.cmpi eq, %action, %one : i64
    cf.cond_br %refresh, ^reload, ^sort
  ^reload:
    %loaded = llvm.call @oil_reload_now() : () -> i64
    llvm.return %loaded : i64
  ^sort:
    %sorted = llvm.call @oil_apply_sort(%action) : (i64) -> i64
    llvm.return %sorted : i64
  }

