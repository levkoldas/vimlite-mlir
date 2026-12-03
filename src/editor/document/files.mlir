// ---------------------------------------------------------------------------
// File loading and saving
// ---------------------------------------------------------------------------
  llvm.func @load_file() -> i64 {
    %pathp = llvm.mlir.addressof @g_path : !llvm.ptr
    %path = llvm.load %pathp : !llvm.ptr -> i64
    %allow_missing = arith.constant true
    %opened = llvm.call @open_document_path(%path, %allow_missing) : (i64, i1) -> i64
    llvm.return %opened : i64
  }

  // Return 0 for a text document, 1 for an Oil listing, or a negative error.
  llvm.func internal @open_document_path(%path: i64, %allow_missing: i1) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %remote = llvm.call @remote_is(%path) : (i64) -> i64
    %is_remote = arith.cmpi ne, %remote, %zero : i64
    cf.cond_br %is_remote, ^listing, ^stat
  ^stat:
    %sp = llvm.mlir.addressof @g_stat : !llvm.ptr
    %stat = llvm.load %sp : !llvm.ptr -> i64
    %st = llvm.call @sys_stat(%path, %stat) : (i64,i64) -> i64
    %stat_ok = arith.cmpi sge, %st, %zero : i64
    cf.cond_br %stat_ok, ^check_directory, ^file
  ^check_directory:
    %kind = llvm.call @stat_file_kind(%stat) : (i64) -> i64
    %directory = llvm.mlir.constant(16384 : i64) : i64
    %is_directory = arith.cmpi eq, %kind, %directory : i64
    cf.cond_br %is_directory, ^listing, ^check_regular
  ^check_regular:
    %regular = llvm.mlir.constant(32768 : i64) : i64
    %is_regular = arith.cmpi eq, %kind, %regular : i64
    cf.cond_br %is_regular, ^file, ^bad_type
  ^bad_type:
    %invalid = llvm.mlir.constant(-22 : i64) : i64
    %r = llvm.call @document_open_error(%invalid) : (i64) -> i64
    llvm.return %r : i64
  ^listing:
    %open_listing = llvm.call @oil_open_listing(%path, %zero) : (i64,i64) -> i64
    %failed_listing = arith.cmpi slt, %open_listing, %zero : i64
    %listing_status = arith.select %failed_listing, %open_listing, %one : i64
    llvm.return %listing_status : i64
  ^file:
    %len = llvm.call @load_local_document(%path, %allow_missing) : (i64, i1) -> i64
    llvm.return %len : i64
  }

  // Reloading replaces the live buffer, even when it is visible elsewhere or
  // 'hidden' permits switching away from it. Only ! can discard its edits.
  llvm.func internal @reload_document(%force: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %failure = arith.constant -1 : i64
    %dirty_p = llvm.mlir.addressof @g_dirty : !llvm.ptr
    %dirty = llvm.load %dirty_p : !llvm.ptr -> i64
    %clean = arith.cmpi eq, %dirty, %zero : i64
    %forced = arith.cmpi ne, %force, %zero : i64
    %may_discard = arith.ori %clean, %forced : i1
    cf.cond_br %may_discard, ^check_name, ^dirty_error
  ^dirty_error:
    %dirty_msg = llvm.mlir.addressof @m_dirty : !llvm.ptr
    %dirty_len = llvm.mlir.constant(47 : i64) : i64
    %dirty_status = llvm.call @set_status_global(%dirty_msg, %dirty_len) : (!llvm.ptr, i64) -> i64
    llvm.return %failure : i64
  ^check_name:
    %named_p = llvm.mlir.addressof @g_path_nonempty : !llvm.ptr
    %named = llvm.load %named_p : !llvm.ptr -> i64
    %has_name = arith.cmpi ne, %named, %zero : i64
    cf.cond_br %has_name, ^check_oil, ^no_name
  ^no_name:
    %name_msg = llvm.mlir.addressof @m_no_name : !llvm.ptr
    %name_len = llvm.mlir.constant(29 : i64) : i64
    %name_status = llvm.call @set_status_global(%name_msg, %name_len) : (!llvm.ptr, i64) -> i64
    llvm.return %failure : i64
  ^check_oil:
    %oil_p = llvm.mlir.addressof @g_oil_active : !llvm.ptr
    %oil = llvm.load %oil_p : !llvm.ptr -> i64
    %listing = arith.cmpi ne, %oil, %zero : i64
    cf.cond_br %listing, ^reload_oil, ^check_remote
  ^reload_oil:
    %oil_result = llvm.call @oil_reload_now() : () -> i64
    cf.br ^reloaded(%oil_result : i64)
  ^check_remote:
    %path_p = llvm.mlir.addressof @g_path : !llvm.ptr
    %path = llvm.load %path_p : !llvm.ptr -> i64
    %remote = llvm.call @remote_is(%path) : (i64) -> i64
    %is_remote = arith.cmpi ne, %remote, %zero : i64
    cf.cond_br %is_remote, ^reload_remote, ^reload_local
  ^reload_remote:
    %remote_result = llvm.call @load_remote_document(%path) : (i64) -> i64
    cf.br ^reloaded(%remote_result : i64)
  ^reload_local:
    // A previously loaded file disappearing is a read failure when there
    // are edits to preserve. An unsaved new file can reload as empty.
    %allow_missing = llvm.call @document_reload_allows_missing(%clean) : (i1) -> i1
    %local_result = llvm.call @load_local_document(%path, %allow_missing) : (i64, i1) -> i64
    cf.br ^reloaded(%local_result : i64)
  ^reloaded(%result: i64):
    %failed = arith.cmpi slt, %result, %zero : i64
    cf.cond_br %failed, ^error, ^save
  ^save:
    %saved = llvm.call @buf_save_active() : () -> i64
    llvm.return %saved : i64
  ^error:
    llvm.return %result : i64
  }

  llvm.func internal @document_reload_allows_missing(%clean: i1) -> i1 {
    cf.cond_br %clean, ^allow, ^check_stamp
  ^check_stamp:
    %zero = llvm.mlir.constant(0 : i64) : i64
    %cur = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %slot = llvm.load %cur : !llvm.ptr -> i64
    %stamp = llvm.call @document_expected_stat(%slot) : (i64) -> i64
    %known = arith.cmpi ne, %stamp, %zero : i64
    cf.cond_br %known, ^check_kind, ^deny
  ^check_kind:
    %regular = llvm.mlir.constant(32768 : i64) : i64
    %kind = llvm.call @stat_file_kind(%stamp) : (i64) -> i64
    %new_file = arith.cmpi ne, %kind, %regular : i64
    llvm.return %new_file : i1
  ^allow:
    %yes = arith.constant true
    llvm.return %yes : i1
  ^deny:
    %no = arith.constant false
    llvm.return %no : i1
  }

  llvm.func internal @load_local_document(%path: i64, %allow_missing: i1) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %stat_bytes = llvm.mlir.constant(144 : i64) : i64
    %scratch = llvm.alloca %stat_bytes x i8 : (i64) -> !llvm.ptr
    %stamp = llvm.ptrtoint %scratch : !llvm.ptr to i64
    %len = llvm.call @read_document_file_with_stat(%path, %zero, %allow_missing, %stamp) : (i64,i64,i1,i64) -> i64
    %read_failed = arith.cmpi slt, %len, %zero : i64
    cf.cond_br %read_failed, ^failed(%len : i64), ^check_empty
  ^check_empty:
    %is_empty = arith.cmpi eq, %len, %zero : i64
    cf.cond_br %is_empty, ^empty, ^adopt
  ^adopt:
    %iop = llvm.mlir.addressof @g_pt_io : !llvm.ptr
    %io = llvm.load %iop : !llvm.ptr -> i64
    %adopt_io = arith.constant true
    %installed_io = llvm.call @pt_install_text(%io, %len, %adopt_io) : (i64, i64, i1) -> i64
    cf.br ^installed(%installed_io : i64)
  ^empty:
    %installed_empty = llvm.call @pt_load_text(%zero, %zero) : (i64, i64) -> i64
    cf.br ^installed(%installed_empty : i64)
  ^installed(%result: i64):
    %bad = arith.cmpi slt, %result, %zero : i64
    cf.cond_br %bad, ^install_error, ^finish_reset
  ^install_error:
    %reported = llvm.call @document_read_error(%result) : (i64) -> i64
    cf.br ^failed(%reported : i64)
  ^failed(%error: i64):
    llvm.return %error : i64
  ^finish_reset:
    llvm.call @document_record_disk(%stamp, %path) : (i64,i64) -> ()
    %reset = llvm.call @document_finish_load() : () -> i64
    llvm.return %reset : i64
  }

  llvm.func internal @document_finish_load() -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    llvm.store %zero, %curp : i64, !llvm.ptr
    %iv = llvm.call @col_cache_invalidate() : () -> i64
    %dirtyp = llvm.mlir.addressof @g_dirty : !llvm.ptr
    llvm.store %zero, %dirtyp : i64, !llvm.ptr
    %history = llvm.call @history_clear() : () -> i64
    %rop = llvm.mlir.addressof @g_rowoff : !llvm.ptr
    %cop = llvm.mlir.addressof @g_coloff : !llvm.ptr
    llvm.store %zero, %rop : i64, !llvm.ptr
    llvm.store %zero, %cop : i64, !llvm.ptr
    %onep2 = llvm.mlir.addressof @g_path_nonempty : !llvm.ptr
    llvm.store %one, %onep2 : i64, !llvm.ptr
    %sdp = llvm.mlir.addressof @g_syntax_dirty : !llvm.ptr
    llvm.store %one, %sdp : i64, !llvm.ptr
    %timeoutp = llvm.mlir.addressof @g_syntax_timed_out : !llvm.ptr
    llvm.store %zero, %timeoutp : i64, !llvm.ptr
    %hcp = llvm.mlir.addressof @g_hl_count : !llvm.ptr
    llvm.store %zero, %hcp : i64, !llvm.ptr
    %hrsp = llvm.mlir.addressof @g_hl_range_start : !llvm.ptr
    %hrep = llvm.mlir.addressof @g_hl_range_end : !llvm.ptr
    llvm.store %zero, %hrsp : i64, !llvm.ptr
    llvm.store %zero, %hrep : i64, !llvm.ptr
    llvm.return %zero : i64
  }

  llvm.func internal @stat_file_kind(%stat: i64) -> i64 {
    %field = llvm.mlir.constant(24 : i64) : i64
    %mask = llvm.mlir.constant(61440 : i64) : i64
    %addr = arith.addi %stat, %field : i64
    %mode = llvm.call @ld32(%addr) : (i64) -> i64
    %kind = arith.andi %mode, %mask : i64
    llvm.return %kind : i64
  }

  // Linux x86-64 struct stat: size at 48, mtime and ctime at 88 and 104.
  // Ignore atime (reading the file can change it), padding, and block counts.
  llvm.func internal @document_stat_size(%stat: i64) -> i64 {
    %offset = llvm.mlir.constant(48 : i64) : i64
    %field = arith.addi %stat, %offset : i64
    %size = llvm.call @ld64(%field) : (i64) -> i64
    llvm.return %size : i64
  }

  llvm.func internal @document_same_disk_version(%old: i64, %new: i64) -> i1 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %identity_bytes = llvm.mlir.constant(16 : i64) : i64
    %times_offset = llvm.mlir.constant(88 : i64) : i64
    %times_bytes = llvm.mlir.constant(32 : i64) : i64
    %old_size = llvm.call @document_stat_size(%old) : (i64) -> i64
    %new_size = llvm.call @document_stat_size(%new) : (i64) -> i64
    %same_size = arith.cmpi eq, %old_size, %new_size : i64
    cf.cond_br %same_size, ^identity, ^different
  ^identity:
    %id_eq = llvm.call @str_eq_n(%old, %new, %identity_bytes) : (i64,i64,i64) -> i64
    %same_id = arith.cmpi ne, %id_eq, %zero : i64
    cf.cond_br %same_id, ^times, ^different
  ^times:
    %old_times = arith.addi %old, %times_offset : i64
    %new_times = arith.addi %new, %times_offset : i64
    %time_eq = llvm.call @str_eq_n(%old_times, %new_times, %times_bytes) : (i64,i64,i64) -> i64
    %same = arith.cmpi ne, %time_eq, %zero : i64
    llvm.return %same : i1
  ^different:
    %no = arith.constant false
    llvm.return %no : i1
  }

  // One record per buffer slot: buffer number (to reject recycled slots)
  // followed by a 144-byte stat: regular file, dangling symlink, or zero mode
  // for an absent directory entry. Both kinds of new file also record the
  // device and inode of the destination directory and the absent basename.
  // An empty basename marks a destination that could not be observed.
  llvm.mlir.global internal @g_document_disk_stamps() : !llvm.array<3392 x i64>

  llvm.func internal @document_disk_record(%table: !llvm.ptr, %slot: i64) -> i64 {
    %stride = llvm.mlir.constant(424 : i64) : i64
    %offset = arith.muli %slot, %stride : i64
    %base = llvm.ptrtoint %table : !llvm.ptr to i64
    %record = arith.addi %base, %offset : i64
    llvm.return %record : i64
  }

  llvm.func internal @document_buffer_number(%slot: i64) -> i64 {
    %number_offset = llvm.mlir.constant(16 : i64) : i64
    %number = llvm.call @buf_get(%slot, %number_offset) : (i64,i64) -> i64
    llvm.return %number : i64
  }

  llvm.func internal @document_clear_stat(%stamp: i64) {
    %mode_offset = llvm.mlir.constant(24 : i64) : i64
    %mode = arith.addi %stamp, %mode_offset : i64
    %field = llvm.inttoptr %mode : i64 to !llvm.ptr
    %zero = llvm.mlir.constant(0 : i32) : i32
    llvm.store %zero, %field : i32, !llvm.ptr
    llvm.return
  }

  llvm.func internal @document_missing_basename(%stamp: i64) -> i64 {
    %offset = llvm.mlir.constant(160 : i64) : i64
    %basename = arith.addi %stamp, %offset : i64
    llvm.return %basename : i64
  }

  llvm.func internal @document_same_missing_destination(%directory: i64, %basename: i64, %stamp: i64) -> i1 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %expected_name = llvm.call @document_missing_basename(%stamp) : (i64) -> i64
    %name_eq = llvm.call @cstr_eq(%basename, %expected_name) : (i64,i64) -> i64
    %same_name = arith.cmpi ne, %name_eq, %zero : i64
    cf.cond_br %same_name, ^compare_directory, ^different
  ^compare_directory:
    %stat_bytes = llvm.mlir.constant(144 : i64) : i64
    %identity_bytes = llvm.mlir.constant(16 : i64) : i64
    %expected_directory = arith.addi %stamp, %stat_bytes : i64
    %dir_eq = llvm.call @str_eq_n(%directory, %expected_directory, %identity_bytes) : (i64,i64,i64) -> i64
    %same_directory = arith.cmpi ne, %dir_eq, %zero : i64
    llvm.return %same_directory : i1
  ^different:
    %no = arith.constant false
    llvm.return %no : i1
  }

  llvm.func internal @document_record_disk(%stamp: i64, %path: i64) {
    %table = llvm.mlir.addressof @g_document_disk_stamps : !llvm.ptr
    %cur = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %slot = llvm.load %cur : !llvm.ptr -> i64
    %record = llvm.call @document_disk_record(%table, %slot) : (!llvm.ptr,i64) -> i64
    %tag = llvm.call @document_buffer_number(%slot) : (i64) -> i64
    %tagged = llvm.call @st64(%record, %tag) : (i64,i64) -> i64
    %eight = llvm.mlir.constant(8 : i64) : i64
    %dest = arith.addi %record, %eight : i64
    %zero = llvm.mlir.constant(0 : i64) : i64
    %kind = llvm.call @stat_file_kind(%stamp) : (i64) -> i64
    %present = arith.cmpi ne, %kind, %zero : i64
    cf.cond_br %present, ^copy, ^clear
  ^copy:
    %stat_bytes = llvm.mlir.constant(144 : i64) : i64
    %copied = llvm.call @memcpy(%dest, %stamp, %stat_bytes) : (i64,i64,i64) -> i64
    %symlink = llvm.mlir.constant(40960 : i64) : i64
    %is_link = arith.cmpi eq, %kind, %symlink : i64
    cf.cond_br %is_link, ^remember_target(%is_link : i1), ^done
  ^remember_target(%follow: i1):
    // A missing parent has no identity to guard. A later save must not
    // silently trust whichever directory first appears at that path.
    %capture = arith.constant true
    %observed = llvm.call @document_new_path(%path, %zero, %stamp, %follow, %dest, %capture) : (i64,i64,i64,i1,i64,i1) -> i64
    %unresolved = arith.cmpi slt, %observed, %zero : i64
    cf.cond_br %unresolved, ^forget_target, ^done
  ^forget_target:
    %basename = llvm.call @document_missing_basename(%dest) : (i64) -> i64
    %unset = llvm.call @store_byte(%basename, %zero, %zero) : (i64,i64,i64) -> i64
    cf.br ^done
  ^done:
    llvm.return
  ^clear:
    llvm.call @document_clear_stat(%dest) : (i64) -> ()
    %nofollow = arith.constant false
    cf.br ^remember_target(%nofollow : i1)
  }

  llvm.func internal @document_expected_stat(%slot: i64) -> i64 {
    %table = llvm.mlir.addressof @g_document_disk_stamps : !llvm.ptr
    %record = llvm.call @document_disk_record(%table, %slot) : (!llvm.ptr,i64) -> i64
    %tag = llvm.call @ld64(%record) : (i64) -> i64
    %number = llvm.call @document_buffer_number(%slot) : (i64) -> i64
    %same = arith.cmpi eq, %tag, %number : i64
    %zero = llvm.mlir.constant(0 : i64) : i64
    cf.cond_br %same, ^found, ^missing
  ^found:
    %eight = llvm.mlir.constant(8 : i64) : i64
    %stat = arith.addi %record, %eight : i64
    llvm.return %stat : i64
  ^missing:
    llvm.return %zero : i64
  }

  llvm.func internal @document_open_error(%error: i64) -> i64 {
    %msg = llvm.mlir.addressof @m_open_error : !llvm.ptr
    %len = llvm.mlir.constant(19 : i64) : i64
    %status = llvm.call @set_status_global(%msg, %len) : (!llvm.ptr,i64) -> i64
    llvm.return %error : i64
  }

  llvm.func internal @document_read_error(%error: i64) -> i64 {
    %msg = llvm.mlir.addressof @m_read_error : !llvm.ptr
    %len = llvm.mlir.constant(19 : i64) : i64
    %status = llvm.call @set_status_global(%msg, %len) : (!llvm.ptr,i64) -> i64
    llvm.return %error : i64
  }

  llvm.func internal @document_lstat(%dirfd: i64, %path: i64, %stat: i64) -> i64 {
    %fstatat = llvm.mlir.constant(262 : i64) : i64
    %nofollow = llvm.mlir.constant(256 : i64) : i64 // AT_SYMLINK_NOFOLLOW
    %result = vl.syscall %fstatat(%dirfd, %path, %stat, %nofollow) : i64
    llvm.return %result : i64
  }

  // Stage CRLF-normalized regular-file contents in g_pt_io. Reserve
  // %padding bytes on each side, so :read can add separators without moving
  // the staged payload. No caller state is changed until read and close finish.
  llvm.func internal @read_document_file(%path: i64, %padding: i64, %allow_missing: i1) -> i64 {
    %stat_bytes = llvm.mlir.constant(144 : i64) : i64
    %storage = llvm.alloca %stat_bytes x i8 : (i64) -> !llvm.ptr
    %stat = llvm.ptrtoint %storage : !llvm.ptr to i64
    %len = llvm.call @read_document_file_with_stat(%path, %padding, %allow_missing, %stat) : (i64,i64,i1,i64) -> i64
    llvm.return %len : i64
  }

  llvm.func internal @read_document_file_with_stat(%path: i64, %padding: i64, %allow_missing: i1,
                                                    %stat: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %newline = llvm.mlir.constant(10 : i64) : i64
    %open_flags = llvm.mlir.constant(2304 : i64) : i64 // O_NONBLOCK | O_NOCTTY
    %regular = llvm.mlir.constant(32768 : i64) : i64
    %carriage_return = llvm.mlir.constant(13 : i64) : i64
    %symlink = llvm.mlir.constant(40960 : i64) : i64
    %estale = llvm.mlir.constant(-116 : i64) : i64
    %enoent = llvm.mlir.constant(-2 : i64) : i64
    %eintr = llvm.mlir.constant(-4 : i64) : i64
    %invalid = llvm.mlir.constant(-22 : i64) : i64
    %overhead = arith.addi %padding, %padding : i64
    %probe = llvm.alloca %one x i8 : (i64) -> !llvm.ptr
    %probe_addr = llvm.ptrtoint %probe : !llvm.ptr to i64
    %iop = llvm.mlir.addressof @g_pt_io : !llvm.ptr
    %ioc = llvm.mlir.addressof @g_pt_io_cap : !llvm.ptr
    cf.br ^open
  ^open:
    %fd = llvm.call @sys_open(%path, %open_flags, %zero) : (i64,i64,i64) -> i64
    %open_interrupted = arith.cmpi eq, %fd, %eintr : i64
    cf.cond_br %open_interrupted, ^open, ^opened
  ^opened:
    %open_failed = arith.cmpi slt, %fd, %zero : i64
    cf.cond_br %open_failed, ^open_failure, ^inspect
  ^open_failure:
    %not_found = arith.cmpi eq, %fd, %enoent : i64
    %new_file = arith.andi %not_found, %allow_missing : i1
    cf.cond_br %new_file, ^check_new_name, ^open_error(%fd : i64)
  ^check_new_name:
    // A trailing slash requires a directory, not a new text document.
    %path_length = llvm.call @strlen(%path) : (i64) -> i64
    %tail = arith.subi %path_length, %one : i64
    %last = llvm.call @load_byte(%path, %tail) : (i64,i64) -> i64
    %slash = llvm.mlir.constant(47 : i64) : i64
    %requires_directory = arith.cmpi eq, %last, %slash : i64
    cf.cond_br %requires_directory, ^open_error(%fd : i64), ^inspect_missing
  ^inspect_missing:
    // A dangling symlink is a new text file but not an absent name.
    %cwd = llvm.mlir.constant(-100 : i64) : i64
    %entry = llvm.call @document_lstat(%cwd, %path, %stat) : (i64,i64,i64) -> i64
    %missing_entry = arith.cmpi eq, %entry, %enoent : i64
    cf.cond_br %missing_entry, ^missing, ^check_entry
  ^check_entry:
    %entry_failed = arith.cmpi slt, %entry, %zero : i64
    cf.cond_br %entry_failed, ^open_error(%entry : i64), ^dangling
  ^dangling:
    %entry_kind = llvm.call @stat_file_kind(%stat) : (i64) -> i64
    %is_link = arith.cmpi eq, %entry_kind, %symlink : i64
    cf.cond_br %is_link, ^done(%zero : i64), ^open_error(%estale : i64)
  ^missing:
    llvm.call @document_clear_stat(%stat) : (i64) -> ()
    cf.br ^done(%zero : i64)
  ^inspect:
    %fst = llvm.call @sys_fstat(%fd, %stat) : (i64,i64) -> i64
    %bad_stat = arith.cmpi slt, %fst, %zero : i64
    cf.cond_br %bad_stat, ^reject(%fst : i64), ^check_kind
  ^check_kind:
    %kind = llvm.call @stat_file_kind(%stat) : (i64) -> i64
    %ok = arith.cmpi eq, %kind, %regular : i64
    cf.cond_br %ok, ^size, ^reject(%invalid : i64)
  ^reject(%why: i64):
    %closed_rejected = llvm.call @sys_close(%fd) : (i64) -> i64
    cf.br ^open_error(%why : i64)
  ^open_error(%open_err: i64):
    %reported_open = llvm.call @document_open_error(%open_err) : (i64) -> i64
    cf.br ^done(%reported_open : i64)
  ^size:
    %hint = llvm.call @document_stat_size(%stat) : (i64) -> i64
    %max_len = llvm.mlir.constant(9223372036854775807 : i64) : i64
    %max_payload = arith.subi %max_len, %overhead : i64
    %too_large = arith.cmpi ugt, %hint, %max_payload : i64
    %eoverflow = llvm.mlir.constant(-75 : i64) : i64
    cf.cond_br %too_large, ^abort(%eoverflow : i64), ^reserve
  ^reserve:
    %need = arith.addi %hint, %overhead : i64
    %alloc = llvm.call @ensure_mapping(%iop, %ioc, %need) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %alloc_failed = arith.cmpi slt, %alloc, %zero : i64
    cf.cond_br %alloc_failed, ^abort(%alloc : i64), ^loop(%zero : i64)
  ^loop(%total: i64):
    %cap = llvm.load %ioc : !llvm.ptr -> i64
    %used = arith.addi %total, %overhead : i64
    %room = arith.subi %cap, %used : i64
    %full = arith.cmpi eq, %room, %zero : i64
    %scratch = llvm.load %iop : !llvm.ptr -> i64
    %at = arith.addi %total, %padding : i64
    %dest = arith.addi %scratch, %at : i64
    // Probe an exact fit before growing; stat's size is only a hint.
    %read_dest = arith.select %full, %probe_addr, %dest : i64
    %read_size = arith.select %full, %one, %room : i64
    cf.br ^sysread
  ^sysread:
    %got = llvm.call @sys_read(%fd, %read_dest, %read_size) : (i64,i64,i64) -> i64
    %interrupted = arith.cmpi eq, %got, %eintr : i64
    cf.cond_br %interrupted, ^sysread, ^read_result
  ^read_result:
    %read_failed = arith.cmpi slt, %got, %zero : i64
    cf.cond_br %read_failed, ^abort(%got : i64), ^check_end
  ^check_end:
    %end = arith.cmpi eq, %got, %zero : i64
    cf.cond_br %end, ^verify, ^advance
  ^advance:
    %next = arith.addi %total, %got : i64
    cf.cond_br %full, ^grow, ^loop(%next : i64)
  ^grow:
    %larger = arith.addi %used, %one : i64
    %growth = llvm.call @ensure_mapping(%iop, %ioc, %larger) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %growth_failed = arith.cmpi slt, %growth, %zero : i64
    cf.cond_br %growth_failed, ^abort(%growth : i64), ^append_probe
  ^append_probe:
    %new_scratch = llvm.load %iop : !llvm.ptr -> i64
    %byte = llvm.load %probe : !llvm.ptr -> i8
    %new_byte_addr = arith.addi %new_scratch, %at : i64
    %new_byte = llvm.inttoptr %new_byte_addr : i64 to !llvm.ptr
    llvm.store %byte, %new_byte : i8, !llvm.ptr
    cf.br ^loop(%next : i64)
  ^abort(%why_read: i64):
    %aborted = llvm.call @sys_close(%fd) : (i64) -> i64
    cf.br ^read_error(%why_read : i64)
  ^verify:
    %scratchp = llvm.mlir.addressof @g_stat : !llvm.ptr
    %scratch_stat = llvm.load %scratchp : !llvm.ptr -> i64
    // Check the name, not just the descriptor: an unchanged inode can stop
    // being the requested file when a symlink or parent directory is replaced.
    %after = llvm.call @sys_stat(%path, %scratch_stat) : (i64,i64) -> i64
    %after_failed = arith.cmpi slt, %after, %zero : i64
    cf.cond_br %after_failed, ^abort(%after : i64), ^stable
  ^stable:
    %unchanged = llvm.call @document_same_disk_version(%stat, %scratch_stat) : (i64,i64) -> i1
    cf.cond_br %unchanged, ^close, ^abort(%estale : i64)
  ^close:
    %closed = llvm.call @sys_close(%fd) : (i64) -> i64
    %close_failed = arith.cmpi slt, %closed, %zero : i64
    cf.cond_br %close_failed, ^read_error(%closed : i64), ^normalize
  ^normalize:
    %empty = arith.cmpi eq, %total, %zero : i64
    cf.cond_br %empty, ^done(%zero : i64), ^start_compact
  ^start_compact:
    %raw = llvm.load %iop : !llvm.ptr -> i64
    %text = arith.addi %raw, %padding : i64
    cf.br ^compact(%zero, %zero : i64, i64)
  ^compact(%scan: i64, %written: i64):
    %left = arith.subi %total, %scan : i64
    %src = arith.addi %text, %scan : i64
    %dst = arith.addi %text, %written : i64
    %shifted = arith.cmpi ne, %written, %scan : i64
    %cr = llvm.call @scan_byte_to(%text, %scan, %total, %carriage_return) : (i64,i64,i64,i64) -> i64
    %after_cr = arith.addi %cr, %one : i64
    %has_next = arith.cmpi ult, %after_cr, %total : i64
    cf.cond_br %has_next, ^check_lf, ^tail
  ^check_lf:
    %b = llvm.call @load_byte(%text, %after_cr) : (i64,i64) -> i64
    %is_crlf = arith.cmpi eq, %b, %newline : i64
    %keep_end = arith.select %is_crlf, %cr, %after_cr : i64
    %keep = arith.subi %keep_end, %scan : i64
    cf.cond_br %shifted, ^copy_prefix, ^continue
  ^copy_prefix:
    %copy = llvm.call @memmove(%dst, %src, %keep) : (i64,i64,i64) -> i64
    cf.br ^continue
  ^continue:
    %next_written = arith.addi %written, %keep : i64
    cf.br ^compact(%after_cr, %next_written : i64, i64)
  ^tail:
    cf.cond_br %shifted, ^copy_tail, ^done(%total : i64)
  ^copy_tail:
    %tail_copy = llvm.call @memmove(%dst, %src, %left) : (i64,i64,i64) -> i64
    %length = arith.addi %written, %left : i64
    cf.br ^done(%length : i64)
  ^read_error(%read_err: i64):
    %reported_read = llvm.call @document_read_error(%read_err) : (i64) -> i64
    cf.br ^done(%reported_read : i64)
  ^done(%result: i64):
    llvm.return %result : i64
  }

  // Return 1 when saved, 0 on failure or when awaiting Oil confirmation.
  llvm.func @save_file(%force: i1) -> i64 {

    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %oap = llvm.mlir.addressof @g_oil_active : !llvm.ptr
    %oa = llvm.load %oap : !llvm.ptr -> i64
    %on = arith.cmpi ne, %oa, %c0 : i64
    cf.cond_br %on, ^oilplan, ^checkname
  ^oilplan:
    %bplan = llvm.call @oil_build_plan() : () -> i64
    %pendingp = llvm.mlir.addressof @g_oil_confirm_pending : !llvm.ptr
    %pending = llvm.load %pendingp : !llvm.ptr -> i64
    %ready = arith.cmpi eq, %pending, %c0 : i64
    %valid = arith.cmpi sge, %bplan, %c0 : i64
    %clean = arith.andi %ready, %valid : i1
    %oil_ok = arith.select %clean, %c1, %c0 : i64
    llvm.return %oil_ok : i64
  ^checkname:
    %pp = llvm.mlir.addressof @g_path : !llvm.ptr
    %path = llvm.load %pp : !llvm.ptr -> i64
    %pnp = llvm.mlir.addressof @g_path_nonempty : !llvm.ptr
    %pn = llvm.load %pnp : !llvm.ptr -> i64
    %named = arith.cmpi ne, %pn, %c0 : i64
    cf.cond_br %named, ^write, ^noname
  ^noname:
    %np = llvm.mlir.addressof @m_no_name : !llvm.ptr
    %c29 = llvm.mlir.constant(29 : i64) : i64
    %st = llvm.call @set_status_global(%np, %c29) : (!llvm.ptr,i64) -> i64
    llvm.return %c0 : i64
  ^write:
    %replace = arith.constant true
    %ok = llvm.call @write_file_to(%path, %path, %replace, %replace, %force) : (i64,i64,i1,i1,i1) -> i64
    %saved = arith.cmpi ne, %ok, %c0 : i64
    cf.cond_br %saved, ^mark, ^failed_save
  ^mark:
    %mk = llvm.call @mark_document_saved() : () -> i64
    cf.br ^failed_save
  ^failed_save:
    llvm.return %ok : i64
  }

  llvm.func internal @mark_document_saved() -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %dp = llvm.mlir.addressof @g_dirty : !llvm.ptr
    %dirty = llvm.load %dp : !llvm.ptr -> i64
    %history = llvm.call @history_mark_saved(%dirty) : (i64) -> i64
    llvm.store %z, %dp : i64, !llvm.ptr
    llvm.call @lsp_document_saved() : () -> ()
    llvm.return %z : i64
  }

  // An explicit write from a named buffer exports a copy unless it targets
  // the buffer's own file. Only a successful save-as adopts a different name.
  llvm.func @save_file_as(%path: i64, %rename: i1, %force: i1) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %oap = llvm.mlir.addressof @g_oil_active : !llvm.ptr
    %oa = llvm.load %oap : !llvm.ptr -> i64
    %oil = arith.cmpi ne, %oa, %z : i64
    cf.cond_br %oil, ^unsupported, ^check
  ^check:
    %scratchp = llvm.mlir.addressof @g_buf_tmp_path : !llvm.ptr
    %resolved = llvm.load %scratchp : !llvm.ptr -> i64
    %prepared = llvm.call @prepare_document_path(%path, %resolved) : (i64, i64) -> i64
    %path_failed = arith.cmpi slt, %prepared, %z : i64
    cf.cond_br %path_failed, ^fail, ^lookup
  ^lookup:
    %currentp = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %current = llvm.load %currentp : !llvm.ptr -> i64
    %found = llvm.call @buf_find_by_path(%resolved) : (i64) -> i64
    %found_buffer = arith.cmpi sge, %found, %z : i64
    cf.cond_br %found_buffer, ^check_target(%found : i64), ^lookup_missing
  ^lookup_missing:
    %missing_slot = llvm.call @document_find_missing_buffer(%resolved) : (i64) -> i64
    cf.br ^check_target(%missing_slot : i64)
  ^check_target(%target: i64):
    %same = arith.cmpi eq, %target, %current : i64
    %loaded = arith.cmpi sge, %target, %z : i64
    %different = arith.cmpi ne, %target, %current : i64
    %collision = arith.andi %loaded, %different : i1
    cf.cond_br %collision, ^occupied, ^write
  ^write:
    %pnp = llvm.mlir.addressof @g_path_nonempty : !llvm.ptr
    %pn = llvm.load %pnp : !llvm.ptr -> i64
    %unnamed = arith.cmpi eq, %pn, %z : i64
    %adopt = arith.ori %rename, %unnamed : i1
    %replace = arith.ori %force, %same : i1
    %pathp = llvm.mlir.addressof @g_path : !llvm.ptr
    %current_path = llvm.load %pathp : !llvm.ptr -> i64
    %saved_path = arith.select %adopt, %resolved, %current_path : i64
    %track = arith.ori %adopt, %same : i1
    %record_path = arith.select %track, %saved_path, %z : i64
    %ok = llvm.call @write_file_to(%resolved, %record_path, %replace, %same, %force) : (i64,i64,i1,i1,i1) -> i64
    %saved = arith.cmpi ne, %ok, %z : i64
    cf.cond_br %saved, ^finish, ^fail
  ^finish:
    cf.cond_br %adopt, ^name, ^maybe_mark
  ^name:
    %unchanged_name = llvm.call @cstr_eq(%current_path, %resolved) : (i64,i64) -> i64
    %same_name = arith.cmpi ne, %unchanged_name, %z : i64
    cf.cond_br %same_name, ^mark, ^adopt_name
  ^adopt_name:
    %set = llvm.call @set_path_from(%resolved) : (i64) -> i64
    %scheme = llvm.call @remote_is(%resolved) : (i64) -> i64
    %remote = arith.cmpi ne, %scheme, %z : i64
    %remote_flag = arith.extui %remote : i1 to i64
    %remote_p = llvm.mlir.addressof @g_remote_file_active : !llvm.ptr
    llvm.store %remote_flag, %remote_p : i64, !llvm.ptr
    %oil_origin_p = llvm.mlir.addressof @g_oil_file_from_oil : !llvm.ptr
    llvm.store %z, %oil_origin_p : i64, !llvm.ptr
    %changed = llvm.call @doc_mark_changed() : () -> i64
    %timeoutp = llvm.mlir.addressof @g_syntax_timed_out : !llvm.ptr
    llvm.store %z, %timeoutp : i64, !llvm.ptr
    llvm.call @lsp_document_closed(%current) : (i64) -> ()
    cf.br ^mark
  ^maybe_mark:
    cf.cond_br %same, ^mark, ^done
  ^mark:
    %mk = llvm.call @mark_document_saved() : () -> i64
    cf.br ^done
  ^done:
    llvm.return %one : i64
  ^unsupported:
    %msg_oil = llvm.mlir.addressof @m_oil_explicit_write : !llvm.ptr
    %len_oil = llvm.mlir.constant(30 : i64) : i64
    %oil_status = llvm.call @set_status_global(%msg_oil, %len_oil) : (!llvm.ptr, i64) -> i64
    cf.br ^fail
  ^occupied:
    llvm.call @document_report_open_elsewhere() : () -> ()
    cf.br ^fail
  ^fail:
    llvm.return %z : i64
  }

  llvm.mlir.global internal constant @m_oil_explicit_write("Oil does not take a write path") : !llvm.array<30 x i8>
  llvm.mlir.global internal constant @m_file_open_in_buffer("File is open in another buffer") : !llvm.array<30 x i8>
  llvm.mlir.global internal constant @m_file_exists_force("File exists; use ! to overwrite") : !llvm.array<31 x i8>
  llvm.mlir.global internal constant @m_remote_write_force("Use ! to write a new remote path") : !llvm.array<32 x i8>
  llvm.mlir.global internal constant @m_file_changed("File changed on disk; use ! to overwrite") : !llvm.array<40 x i8>

  llvm.func internal @document_report_open_elsewhere() {
    %msg = llvm.mlir.addressof @m_file_open_in_buffer : !llvm.ptr
    %len = llvm.mlir.constant(30 : i64) : i64
    %status = llvm.call @set_status_global(%msg, %len) : (!llvm.ptr,i64) -> i64
    llvm.return
  }

  // Match a live buffer against an opened inode, or against the directory
  // identity and basename of a missing target. A pathname alone is neither
  // stable against redirects nor enough to identify aliases.
  llvm.func internal @document_find_disk_buffer(%identity: i64, %basename: i64,
                                               %skip_current: i1) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %limit = llvm.mlir.constant(64 : i64) : i64
    %name_offset = llvm.mlir.constant(24 : i64) : i64
    %named_offset = llvm.mlir.constant(32 : i64) : i64
    %oil_offset = llvm.mlir.constant(360 : i64) : i64
    %id_bytes = llvm.mlir.constant(16 : i64) : i64
    %currentp = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %current = llvm.load %currentp : !llvm.ptr -> i64
    %missing = arith.cmpi ne, %basename, %zero : i64
    cf.cond_br %missing, ^setup_missing, ^setup_inode
  ^setup_missing:
    %record_bytes = llvm.mlir.constant(416 : i64) : i64
    %storage = llvm.alloca %record_bytes x i8 : (i64) -> !llvm.ptr
    %record = llvm.ptrtoint %storage : !llvm.ptr to i64
    cf.br ^start(%record : i64)
  ^setup_inode:
    %statp = llvm.mlir.addressof @g_stat : !llvm.ptr
    %stat = llvm.load %statp : !llvm.ptr -> i64
    cf.br ^start(%stat : i64)
  ^start(%scratch: i64):
    cf.br ^loop(%zero : i64)
  ^loop(%slot: i64):
    %done = arith.cmpi eq, %slot, %limit : i64
    cf.cond_br %done, ^miss, ^check_slot
  ^check_slot:
    %self = arith.cmpi eq, %slot, %current : i64
    %skip_self = arith.andi %self, %skip_current : i1
    %active = llvm.call @buf_get(%slot, %zero) : (i64,i64) -> i64
    %inactive = arith.cmpi eq, %active, %zero : i64
    %skip = arith.ori %skip_self, %inactive : i1
    cf.cond_br %skip, ^next, ^check_kind
  ^check_kind:
    %named = llvm.call @buf_get(%slot, %named_offset) : (i64,i64) -> i64
    %oil = llvm.call @buf_get(%slot, %oil_offset) : (i64,i64) -> i64
    %has_name = arith.cmpi ne, %named, %zero : i64
    %text = arith.cmpi eq, %oil, %zero : i64
    %file = arith.andi %has_name, %text : i1
    cf.cond_br %file, ^probe, ^next
  ^probe:
    %name = llvm.call @buf_get(%slot, %name_offset) : (i64,i64) -> i64
    cf.cond_br %missing, ^check_missing_claim, ^check_opened_inode
  ^check_missing_claim:
    // For writes, protect the observed missing destination even after a
    // redirect. Reuse still follows the buffer's live name, not its old one.
    cf.cond_br %skip_current, ^check_cached_missing, ^probe_missing
  ^check_cached_missing:
    %missing_stamp = llvm.call @document_expected_stat(%slot) : (i64) -> i64
    %known_missing = arith.cmpi ne, %missing_stamp, %zero : i64
    cf.cond_br %known_missing, ^check_missing_kind, ^probe_missing
  ^check_missing_kind:
    %missing_kind = llvm.call @stat_file_kind(%missing_stamp) : (i64) -> i64
    %no_entry = arith.cmpi eq, %missing_kind, %zero : i64
    %symlink = llvm.mlir.constant(40960 : i64) : i64
    %dangling = arith.cmpi eq, %missing_kind, %symlink : i64
    %has_missing_kind = arith.ori %no_entry, %dangling : i1
    cf.cond_br %has_missing_kind, ^compare_missing_claim, ^probe_missing
  ^compare_missing_claim:
    %same_claim = llvm.call @document_same_missing_destination(%identity, %basename, %missing_stamp) : (i64,i64,i64) -> i1
    cf.cond_br %same_claim, ^check_local, ^probe_missing
  ^check_opened_inode:
    // A redirect doesn't release the inode whose contents the buffer loaded.
    // Also probe the current name below to protect the new destination.
    %cached = llvm.call @document_expected_stat(%slot) : (i64) -> i64
    %known = arith.cmpi ne, %cached, %zero : i64
    cf.cond_br %known, ^check_cached_kind, ^probe_regular
  ^check_cached_kind:
    %kind = llvm.call @stat_file_kind(%cached) : (i64) -> i64
    %regular_type = llvm.mlir.constant(32768 : i64) : i64
    %cached_regular = arith.cmpi eq, %kind, %regular_type : i64
    cf.cond_br %cached_regular, ^check_cached_identity, ^probe_regular
  ^check_cached_identity:
    %cached_eq = llvm.call @str_eq_n(%identity, %cached, %id_bytes) : (i64,i64,i64) -> i64
    %same_inode = arith.cmpi ne, %cached_eq, %zero : i64
    cf.cond_br %same_inode, ^check_local, ^probe_regular
  ^check_local:
    %scheme = llvm.call @remote_is(%name) : (i64) -> i64
    %local = arith.cmpi eq, %scheme, %zero : i64
    cf.cond_br %local, ^hit, ^next
  ^probe_regular:
    %regular = llvm.call @buf_stat_regular(%name, %scratch) : (i64,i64) -> i1
    cf.cond_br %regular, ^compare(%scratch : i64), ^next
  ^probe_missing:
    %observed = llvm.call @document_probe_missing(%name, %scratch) : (i64,i64) -> i1
    cf.cond_br %observed, ^compare_missing_path, ^next
  ^compare_missing_path:
    %same_destination = llvm.call @document_same_missing_destination(%identity, %basename, %scratch) : (i64,i64,i64) -> i1
    cf.cond_br %same_destination, ^hit, ^next
  ^compare(%candidate_identity: i64):
    %eq = llvm.call @str_eq_n(%identity, %candidate_identity, %id_bytes) : (i64,i64,i64) -> i64
    %same = arith.cmpi ne, %eq, %zero : i64
    cf.cond_br %same, ^hit, ^next
  ^next:
    %next_slot = arith.addi %slot, %one : i64
    cf.br ^loop(%next_slot : i64)
  ^hit:
    llvm.return %slot : i64
  ^miss:
    %none = llvm.mlir.constant(-1 : i64) : i64
    llvm.return %none : i64
  }

  llvm.func internal @document_find_missing_buffer(%path: i64) -> i64 {
    %record_bytes = llvm.mlir.constant(416 : i64) : i64
    %storage = llvm.alloca %record_bytes x i8 : (i64) -> !llvm.ptr
    %record = llvm.ptrtoint %storage : !llvm.ptr to i64
    %observed = llvm.call @document_probe_missing(%path, %record) : (i64,i64) -> i1
    cf.cond_br %observed, ^lookup, ^miss
  ^lookup:
    %stat_bytes = llvm.mlir.constant(144 : i64) : i64
    %parent = arith.addi %record, %stat_bytes : i64
    %basename = llvm.call @document_missing_basename(%record) : (i64) -> i64
    %include_current = arith.constant false
    %slot = llvm.call @document_find_disk_buffer(%parent, %basename, %include_current) : (i64,i64,i1) -> i64
    llvm.return %slot : i64
  ^miss:
    %none = llvm.mlir.constant(-1 : i64) : i64
    llvm.return %none : i64
  }

  llvm.func internal @document_probe_missing(%path: i64, %record: i64) -> i1 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %remote = llvm.call @remote_is(%path) : (i64) -> i64
    %local = arith.cmpi eq, %remote, %zero : i64
    cf.cond_br %local, ^probe, ^no_match
  ^probe:
    %cwd = llvm.mlir.constant(-100 : i64) : i64
    %entry = llvm.call @document_lstat(%cwd, %path, %record) : (i64,i64,i64) -> i64
    %enoent = llvm.mlir.constant(-2 : i64) : i64
    %missing = arith.cmpi eq, %entry, %enoent : i64
    %nofollow = arith.constant false
    cf.cond_br %missing, ^resolve(%nofollow : i1), ^check_entry
  ^check_entry:
    %found = arith.cmpi eq, %entry, %zero : i64
    cf.cond_br %found, ^check_link, ^no_match
  ^check_link:
    %kind = llvm.call @stat_file_kind(%record) : (i64) -> i64
    %symlink = llvm.mlir.constant(40960 : i64) : i64
    %link = arith.cmpi eq, %kind, %symlink : i64
    cf.cond_br %link, ^resolve(%link : i1), ^no_match
  ^resolve(%follow: i1):
    %stat_bytes = llvm.mlir.constant(144 : i64) : i64
    %storage = llvm.alloca %stat_bytes x i8 : (i64) -> !llvm.ptr
    %stat = llvm.ptrtoint %storage : !llvm.ptr to i64
    %capture = arith.constant true
    %status = llvm.call @document_new_path(%path, %zero, %stat, %follow, %record, %capture) : (i64,i64,i64,i1,i64,i1) -> i64
    %observed = arith.cmpi eq, %status, %zero : i64
    llvm.return %observed : i1
  ^no_match:
    %no = arith.constant false
    llvm.return %no : i1
  }

  // Update the on-disk stamp only for a write that saves the live buffer.
  // Exports must not change the stamp of the current path.
  llvm.func internal @write_file_to(%path: i64, %record_path: i64, %replace: i1,
                                    %current: i1, %force: i1) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %true = arith.constant true
    %false = arith.constant false
    %eintr = llvm.mlir.constant(-4 : i64) : i64
    %enoent = llvm.mlir.constant(-2 : i64) : i64
    %eexist = llvm.mlir.constant(-17 : i64) : i64
    %remote = llvm.call @remote_is(%path) : (i64) -> i64
    %is_remote = arith.cmpi ne, %remote, %zero : i64
    cf.cond_br %is_remote, ^remote_gate, ^check_length
  ^remote_gate:
    cf.cond_br %replace, ^remote_save, ^remote_refused
  ^remote_save:
    %rs = llvm.call @oil_remote_save_file(%path) : (i64) -> i64
    %remote_written = arith.cmpi ne, %rs, %zero : i64
    cf.cond_br %remote_written, ^saved, ^failed
  ^remote_refused:
    %rm = llvm.mlir.addressof @m_remote_write_force : !llvm.ptr
    %rlen = llvm.mlir.constant(32 : i64) : i64
    %rst = llvm.call @set_status_global(%rm, %rlen) : (!llvm.ptr, i64) -> i64
    llvm.return %zero : i64
  ^check_length:
    %dlp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %doclen = llvm.load %dlp : !llvm.ptr -> i64
    // Reject a guaranteed SIGXFSZ/short write before touching the file.
    %getrlimit = llvm.mlir.constant(97 : i64) : i64
    %rlimit_fsize = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %rlimit = llvm.alloca %two x i64 : (i64) -> !llvm.ptr
    %rlimit_addr = llvm.ptrtoint %rlimit : !llvm.ptr to i64
    %limit_result = vl.syscall %getrlimit(%rlimit_fsize, %rlimit_addr) : i64
    %limit_failed = arith.cmpi slt, %limit_result, %zero : i64
    cf.cond_br %limit_failed, ^statuserr, ^file_limit
  ^file_limit:
    %maximum = llvm.load %rlimit : !llvm.ptr -> i64
    %over_limit = arith.cmpi ugt, %doclen, %maximum : i64
    cf.cond_br %over_limit, ^statuserr, ^prepare_local
  ^prepare_local:
    %stat_bytes = llvm.mlir.constant(144 : i64) : i64
    %storage = llvm.alloca %stat_bytes x i8 : (i64) -> !llvm.ptr
    %stamp = llvm.ptrtoint %storage : !llvm.ptr to i64
    %unforced = arith.xori %force, %true : i1
    %guard = arith.andi %unforced, %current : i1
    cf.cond_br %guard, ^expect, ^select_local(%zero, %zero : i64,i64)
  ^expect:
    %cur = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %slot = llvm.load %cur : !llvm.ptr -> i64
    %cached = llvm.call @document_expected_stat(%slot) : (i64) -> i64
    %known = arith.cmpi ne, %cached, %zero : i64
    // A failed initial read leaves no observed version or new-file destination.
    cf.cond_br %known, ^expect_kind, ^conflict
  ^expect_kind:
    %cached_kind = llvm.call @stat_file_kind(%cached) : (i64) -> i64
    cf.br ^select_local(%cached, %cached_kind : i64,i64)
  ^select_local(%expected: i64, %expected_kind: i64):
    %regular = llvm.mlir.constant(32768 : i64) : i64
    %symlink = llvm.mlir.constant(40960 : i64) : i64
    %was_regular = arith.cmpi eq, %expected_kind, %regular : i64
    %was_link = arith.cmpi eq, %expected_kind, %symlink : i64
    cf.cond_br %replace, ^open_existing, ^create(%path, %false : i64,i1)
  ^open_existing:
    // Preserve inode identity, links, and metadata for existing targets.
    // Never truncate before writing, and inspect the opened descriptor.
    %flags = llvm.mlir.constant(2305 : i64) : i64 // O_WRONLY | O_NONBLOCK | O_NOCTTY
    %fd = llvm.call @sys_open(%path, %flags, %zero) : (i64,i64,i64) -> i64
    %interrupted = arith.cmpi eq, %fd, %eintr : i64
    cf.cond_br %interrupted, ^open_existing, ^opened
  ^opened:
    %missing = arith.cmpi eq, %fd, %enoent : i64
    cf.cond_br %missing, ^check_missing, ^check_fd
  ^check_missing:
    cf.cond_br %was_regular, ^conflict, ^new_path
  ^new_path:
    cf.cond_br %guard, ^guarded_create, ^create(%path, %true : i64,i1)
  ^guarded_create:
    // The missing-file stamp describes the buffer's name, even when an
    // explicit write used an alias. Validate that name before publishing;
    // the requested path is checked against the written inode afterward.
    %current_pathp = llvm.mlir.addressof @g_path : !llvm.ptr
    %current_path = llvm.load %current_pathp : !llvm.ptr -> i64
    cf.br ^create(%current_path, %was_link : i64,i1)
  ^check_fd:
    %bad_fd = arith.cmpi slt, %fd, %zero : i64
    cf.cond_br %bad_fd, ^failed_open, ^inspect
  ^failed_open:
    // A replacement may reject a write-only open (e.g. a FIFO with no
    // reader). Report a disk conflict if it can still be identified.
    cf.cond_br %guard, ^probe_path, ^statuserr
  ^probe_path:
    %probed = llvm.call @sys_stat(%path, %stamp) : (i64,i64) -> i64
    %found = arith.cmpi eq, %probed, %zero : i64
    cf.cond_br %found, ^check_probed, ^check_unresolved(%probed : i64)
  ^check_probed:
    cf.cond_br %was_regular, ^compare_probed, ^conflict
  ^compare_probed:
    %same_path_version = llvm.call @document_same_disk_version(%expected, %stamp) : (i64,i64) -> i1
    cf.cond_br %same_path_version, ^statuserr, ^conflict
  ^check_unresolved(%lookup_error: i64):
    %enotdir = llvm.mlir.constant(-20 : i64) : i64
    %eloop = llvm.mlir.constant(-40 : i64) : i64
    %gone = arith.cmpi eq, %lookup_error, %enoent : i64
    %parent_replaced = arith.cmpi eq, %lookup_error, %enotdir : i64
    %link_loop = arith.cmpi eq, %lookup_error, %eloop : i64
    %invalid_parent = arith.ori %parent_replaced, %link_loop : i1
    %unresolved = arith.ori %gone, %invalid_parent : i1
    cf.cond_br %unresolved, ^check_observed, ^statuserr
  ^check_observed:
    cf.cond_br %was_regular, ^conflict, ^check_absent_name
  ^check_absent_name:
    %absent_name = llvm.call @document_missing_basename(%expected) : (i64) -> i64
    %initial_byte = llvm.call @load_byte(%absent_name, %zero) : (i64,i64) -> i64
    %observed_parent = arith.cmpi ne, %initial_byte, %zero : i64
    cf.cond_br %observed_parent, ^conflict, ^statuserr
  ^inspect:
    %st = llvm.call @sys_fstat(%fd, %stamp) : (i64,i64) -> i64
    %stat_failed = arith.cmpi slt, %st, %zero : i64
    cf.cond_br %stat_failed, ^closeerr, ^check_version
  ^check_version:
    cf.cond_br %guard, ^need_stamp, ^check_kind
  ^need_stamp:
    cf.cond_br %was_regular, ^compare, ^close_conflict
  ^compare:
    %unchanged = llvm.call @document_same_disk_version(%expected, %stamp) : (i64,i64) -> i1
    cf.cond_br %unchanged, ^check_kind, ^close_conflict
  ^close_conflict:
    %closed_conflict = llvm.call @sys_close(%fd) : (i64) -> i64
    cf.br ^conflict
  ^check_kind:
    %kind = llvm.call @stat_file_kind(%stamp) : (i64) -> i64
    %is_regular = arith.cmpi eq, %kind, %regular : i64
    cf.cond_br %is_regular, ^check_occupancy, ^closeerr
  ^check_occupancy:
    // Neither a plain nor a forced write may overwrite another live buffer.
    %owner = llvm.call @document_find_disk_buffer(%stamp, %zero, %true) : (i64,i64,i1) -> i64
    %open_elsewhere = arith.cmpi sge, %owner, %zero : i64
    cf.cond_br %open_elsewhere, ^close_occupied, ^check_size
  ^close_occupied:
    %closed_occupied = llvm.call @sys_close(%fd) : (i64) -> i64
    cf.br ^occupied
  ^check_size:
    %old_size = llvm.call @document_stat_size(%stamp) : (i64) -> i64
    %shrink = arith.cmpi ult, %doclen, %old_size : i64
    %same_size = arith.cmpi eq, %doclen, %old_size : i64
    cf.cond_br %same_size, ^write, ^check_seals
  ^check_seals:
    // On a sealed file, a write can modify existing bytes before a resize
    // fails. Reject a forbidden size change before writing the prefix.
    %fcntl = llvm.mlir.constant(72 : i64) : i64
    %get_seals = llvm.mlir.constant(1034 : i64) : i64 // F_GET_SEALS
    %seals = vl.syscall %fcntl(%fd, %get_seals, %zero) : i64
    %unsupported = llvm.mlir.constant(-22 : i64) : i64 // EINVAL: file has no seals API
    %no_seals_api = arith.cmpi eq, %seals, %unsupported : i64
    cf.cond_br %no_seals_api, ^write, ^check_seal_result
  ^check_seal_result:
    %seal_shrink = llvm.mlir.constant(2 : i64) : i64
    %seal_grow = llvm.mlir.constant(4 : i64) : i64
    %size_seal = arith.select %shrink, %seal_shrink, %seal_grow : i64
    %matching_seal = arith.andi %seals, %size_seal : i64
    %no_size_seal = arith.cmpi eq, %matching_seal, %zero : i64
    %seals_ok = arith.cmpi sge, %seals, %zero : i64
    %can_resize = arith.andi %seals_ok, %no_size_seal : i1
    cf.cond_br %can_resize, ^write, ^closeerr
  ^write:
    %written = llvm.call @document_write_bytes(%fd, %doclen) : (i64,i64) -> i64
    %write_failed = arith.cmpi slt, %written, %zero : i64
    cf.cond_br %write_failed, ^closeerr, ^size
  ^size:
    cf.cond_br %shrink, ^truncate, ^finish_existing
  ^truncate:
    %ftruncate = llvm.mlir.constant(77 : i64) : i64
    %truncated = vl.syscall %ftruncate(%fd, %doclen) : i64
    %truncate_interrupted = arith.cmpi eq, %truncated, %eintr : i64
    cf.cond_br %truncate_interrupted, ^truncate, ^truncated_result
  ^truncated_result:
    %truncate_failed = arith.cmpi slt, %truncated, %zero : i64
    cf.cond_br %truncate_failed, ^closeerr, ^finish_existing
  ^finish_existing:
    %finished = llvm.call @document_finish_write(%fd, %stamp) : (i64,i64) -> i64
    %finish_failed = arith.cmpi slt, %finished, %zero : i64
    %existing_file = arith.constant false
    cf.cond_br %finish_failed, ^statuserr, ^verify(%existing_file : i1)
  ^closeerr:
    %closed_bad = llvm.call @sys_close(%fd) : (i64) -> i64
    cf.br ^statuserr
  ^create(%creation_path: i64, %follow: i1):
    %created = llvm.call @document_new_path(%creation_path, %doclen, %stamp, %follow, %expected, %false) : (i64,i64,i64,i1,i64,i1) -> i64
    %exists = arith.cmpi eq, %created, %eexist : i64
    cf.cond_br %exists, ^creation_collision, ^created_result
  ^creation_collision:
    cf.cond_br %guard, ^conflict, ^creation_unguarded
  ^creation_unguarded:
    cf.cond_br %force, ^statuserr, ^existing
  ^created_result:
    %create_failed = arith.cmpi ne, %created, %zero : i64
    cf.cond_br %create_failed, ^create_error, ^verify(%true : i1)
  ^create_error:
    %claimed = arith.cmpi eq, %created, %one : i64
    cf.cond_br %claimed, ^occupied, ^unresolved_create
  ^unresolved_create:
    cf.cond_br %guard, ^check_unresolved(%created : i64), ^statuserr
  ^verify(%created_file: i1):
    %statp = llvm.mlir.addressof @g_stat : !llvm.ptr
    %stat = llvm.load %statp : !llvm.ptr -> i64
    %on_disk = llvm.call @sys_stat(%path, %stat) : (i64,i64) -> i64
    %stat_bad = arith.cmpi slt, %on_disk, %zero : i64
    cf.cond_br %stat_bad, ^statuserr, ^verify_size
  ^verify_size:
    %final_size = llvm.call @document_stat_size(%stat) : (i64) -> i64
    %right_size = arith.cmpi eq, %final_size, %doclen : i64
    cf.cond_br %right_size, ^verify_identity, ^statuserr
  ^verify_identity:
    cf.cond_br %created_file, ^verify_created, ^verify_existing
  ^verify_created:
    // Publishing a new path changes ctime, so check its identity and mtime.
    %id_bytes = llvm.mlir.constant(16 : i64) : i64
    %mtime_offset = llvm.mlir.constant(88 : i64) : i64
    %id_eq = llvm.call @str_eq_n(%stamp, %stat, %id_bytes) : (i64,i64,i64) -> i64
    %stage_mtime = arith.addi %stamp, %mtime_offset : i64
    %path_mtime = arith.addi %stat, %mtime_offset : i64
    %mtime_eq = llvm.call @str_eq_n(%stage_mtime, %path_mtime, %id_bytes) : (i64,i64,i64) -> i64
    %created_eq = arith.andi %id_eq, %mtime_eq : i64
    %same_created = arith.cmpi ne, %created_eq, %zero : i64
    cf.cond_br %same_created, ^maybe_record, ^statuserr
  ^verify_existing:
    %same_existing = llvm.call @document_same_disk_version(%stamp, %stat) : (i64,i64) -> i1
    cf.cond_br %same_existing, ^maybe_record, ^statuserr
  ^maybe_record:
    %track = arith.cmpi ne, %record_path, %zero : i64
    cf.cond_br %track, ^check_record_path, ^saved
  ^check_record_path:
    %same_path = arith.cmpi eq, %record_path, %path : i64
    cf.cond_br %same_path, ^record, ^compare_record_name
  ^compare_record_name:
    %name_eq = llvm.call @cstr_eq(%record_path, %path) : (i64,i64) -> i64
    %same_name = arith.cmpi ne, %name_eq, %zero : i64
    cf.cond_br %same_name, ^record, ^stat_record_path
  ^stat_record_path:
    // An explicit write through an alias can save the live buffer only
    // if both the requested name and the buffer name still name that file.
    %tracked_stat = llvm.call @sys_stat(%record_path, %stamp) : (i64,i64) -> i64
    %tracked_failed = arith.cmpi slt, %tracked_stat, %zero : i64
    cf.cond_br %tracked_failed, ^statuserr, ^verify_record_path
  ^verify_record_path:
    %same_file = llvm.call @document_same_disk_version(%stamp, %stat) : (i64,i64) -> i1
    cf.cond_br %same_file, ^record, ^statuserr
  ^record:
    llvm.call @document_record_disk(%stat, %record_path) : (i64,i64) -> ()
    cf.br ^saved
  ^saved:
    %wp = llvm.mlir.addressof @m_written : !llvm.ptr
    %written_len = llvm.mlir.constant(7 : i64) : i64
    %st2 = llvm.call @set_status_global(%wp, %written_len) : (!llvm.ptr,i64) -> i64
    llvm.return %one : i64
  ^existing:
    %msg = llvm.mlir.addressof @m_file_exists_force : !llvm.ptr
    %len = llvm.mlir.constant(31 : i64) : i64
    %status = llvm.call @set_status_global(%msg, %len) : (!llvm.ptr, i64) -> i64
    cf.br ^failed
  ^conflict:
    %conflict_msg = llvm.mlir.addressof @m_file_changed : !llvm.ptr
    %conflict_len = llvm.mlir.constant(40 : i64) : i64
    %conflict_status = llvm.call @set_status_global(%conflict_msg, %conflict_len) : (!llvm.ptr,i64) -> i64
    cf.br ^failed
  ^occupied:
    llvm.call @document_report_open_elsewhere() : () -> ()
    cf.br ^failed
  ^statuserr:
    %ep = llvm.mlir.addressof @m_write_error : !llvm.ptr
    %error_len = llvm.mlir.constant(20 : i64) : i64
    %st3 = llvm.call @set_status_global(%ep, %error_len) : (!llvm.ptr,i64) -> i64
    cf.br ^failed
  ^failed:
    llvm.return %zero : i64
  }

  llvm.func internal @document_write_bytes(%fd: i64, %doclen: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %eintr = llvm.mlir.constant(-4 : i64) : i64
    %eio = llvm.mlir.constant(-5 : i64) : i64
    %base = llvm.call @pt_borrow_text() : () -> i64
    cf.br ^loop(%base, %doclen : i64, i64)
  ^loop(%src: i64, %left: i64):
    %done = arith.cmpi eq, %left, %zero : i64
    cf.cond_br %done, ^out(%zero : i64), ^part
  ^part:
    %r = llvm.call @sys_write(%fd, %src, %left) : (i64,i64,i64) -> i64
    %interrupted = arith.cmpi eq, %r, %eintr : i64
    cf.cond_br %interrupted, ^part, ^result
  ^result:
    %progress = arith.cmpi sgt, %r, %zero : i64
    cf.cond_br %progress, ^wrote, ^error
  ^wrote:
    %next_src = arith.addi %src, %r : i64
    %remaining = arith.subi %left, %r : i64
    cf.br ^loop(%next_src, %remaining : i64, i64)
  ^error:
    %no_progress = arith.cmpi eq, %r, %zero : i64
    %err = arith.select %no_progress, %eio, %r : i64
    cf.br ^out(%err : i64)
  ^out(%res: i64):
    llvm.return %res : i64
  }

  // Drain delayed write errors, remember the written inode, and close once.
  llvm.func internal @document_finish_write(%fd: i64, %stamp: i64) -> i64 {
    %fsync = llvm.mlir.constant(74 : i64) : i64
    %eintr = llvm.mlir.constant(-4 : i64) : i64
    %zero = llvm.mlir.constant(0 : i64) : i64
    cf.br ^sync
  ^sync:
    %synced = vl.syscall %fsync(%fd) : i64
    %interrupted = arith.cmpi eq, %synced, %eintr : i64
    cf.cond_br %interrupted, ^sync, ^check_sync
  ^check_sync:
    %sync_failed = arith.cmpi slt, %synced, %zero : i64
    cf.cond_br %sync_failed, ^close(%synced : i64), ^stat
  ^stat:
    %st = llvm.call @sys_fstat(%fd, %stamp) : (i64,i64) -> i64
    cf.br ^close(%st : i64)
  ^close(%result: i64):
    %closed = llvm.call @sys_close(%fd) : (i64) -> i64
    %status = arith.minsi %result, %closed : i64
    llvm.return %status : i64
  }

  llvm.mlir.global internal constant @s_document_root("/\00") : !llvm.array<2 x i8>
  llvm.mlir.global internal constant @s_document_dot(".\00") : !llvm.array<2 x i8>
  llvm.mlir.global internal constant @s_document_stage(".vimlite-write-0000000000000000\00") : !llvm.array<32 x i8>
  llvm.mlir.global internal constant @s_document_hex("0123456789abcdef") : !llvm.array<16 x i8>

  // Resolve a missing name relative to its target directory. Capture that
  // destination on load or verify it on save. Publish only a complete new
  // file, without replacing an entry.
  llvm.func internal @document_new_path(%path: i64, %len: i64, %stamp: i64,
                                       %follow: i1, %expected: i64, %capture: i1) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %cwd = llvm.mlir.constant(-100 : i64) : i64
    %limit = llvm.mlir.constant(4096 : i64) : i64
    %symlink_limit = llvm.mlir.constant(40 : i64) : i64
    %eloop = llvm.mlir.constant(-40 : i64) : i64
    %enoent = llvm.mlir.constant(-2 : i64) : i64
    %eintr = llvm.mlir.constant(-4 : i64) : i64
    %einval = llvm.mlir.constant(-22 : i64) : i64
    %eexist = llvm.mlir.constant(-17 : i64) : i64
    %enametoolong = llvm.mlir.constant(-36 : i64) : i64
    %pathp = llvm.alloca %limit x i8 : (i64) -> !llvm.ptr
    %name = llvm.ptrtoint %pathp : !llvm.ptr to i64
    %targetp = llvm.alloca %limit x i8 : (i64) -> !llvm.ptr
    %target = llvm.ptrtoint %targetp : !llvm.ptr to i64
    %copy = llvm.call @copy_cstr(%path, %name) : (i64,i64) -> i64
    cf.br ^path_loop(%cwd, %zero : i64, i64)
  ^path_loop(%search_dir: i64, %links: i64):
    %length = llvm.call @strlen(%name) : (i64) -> i64
    %index = llvm.call @path_last_slash(%name, %length) : (i64,i64) -> i64
    %has_parent = arith.cmpi sge, %index, %zero : i64
    cf.cond_br %has_parent, ^split, ^open_dot
  ^open_dot:
    %dotp = llvm.mlir.addressof @s_document_dot : !llvm.ptr
    %dot = llvm.ptrtoint %dotp : !llvm.ptr to i64
    cf.br ^open_dir(%dot, %name : i64, i64)
  ^split:
    %rootp = llvm.mlir.addressof @s_document_root : !llvm.ptr
    %root = llvm.ptrtoint %rootp : !llvm.ptr to i64
    %at_root = arith.cmpi eq, %index, %zero : i64
    %parent = arith.select %at_root, %root, %name : i64
    %term = llvm.call @store_byte(%name, %index, %zero) : (i64,i64,i64) -> i64
    %pos = arith.addi %index, %one : i64
    %base = arith.addi %name, %pos : i64
    cf.br ^open_dir(%parent, %base : i64, i64)
  ^open_dir(%directory: i64, %basename: i64):
    %flags = llvm.mlir.constant(2162688 : i64) : i64 // O_PATH | O_DIRECTORY
    %dirfd = llvm.call @sys_openat(%search_dir, %directory, %flags, %zero) : (i64,i64,i64,i64) -> i64
    %interrupted = arith.cmpi eq, %dirfd, %eintr : i64
    cf.cond_br %interrupted, ^open_dir(%directory, %basename : i64,i64), ^release_search
  ^release_search:
    %has_search = arith.cmpi sge, %search_dir, %zero : i64
    cf.cond_br %has_search, ^close_search, ^check_dir
  ^close_search:
    %search_closed = llvm.call @sys_close(%search_dir) : (i64) -> i64
    cf.br ^check_dir
  ^check_dir:
    %bad_dir = arith.cmpi slt, %dirfd, %zero : i64
    cf.cond_br %bad_dir, ^out(%dirfd : i64), ^check_name
  ^check_name:
    %first = llvm.call @load_byte(%basename, %zero) : (i64,i64) -> i64
    %empty = arith.cmpi eq, %first, %zero : i64
    cf.cond_br %empty, ^close_dir(%enoent : i64), ^maybe_link
  ^maybe_link:
    %initial = arith.cmpi eq, %links, %zero : i64
    %has_expected = arith.cmpi ne, %expected, %zero : i64
    %expected_link = arith.andi %has_expected, %follow : i1
    %verify_link = arith.andi %initial, %expected_link : i1
    cf.cond_br %verify_link, ^check_link_stamp, ^follow_setting
  ^check_link_stamp:
    %entry = llvm.call @document_lstat(%dirfd, %basename, %stamp) : (i64,i64,i64) -> i64
    %entry_missing = arith.cmpi eq, %entry, %enoent : i64
    cf.cond_br %entry_missing, ^close_dir(%eexist : i64), ^entry_result
  ^entry_result:
    %entry_failed = arith.cmpi slt, %entry, %zero : i64
    cf.cond_br %entry_failed, ^close_dir(%entry : i64), ^compare_link
  ^compare_link:
    %same_link = llvm.call @document_same_disk_version(%expected, %stamp) : (i64,i64) -> i1
    cf.cond_br %same_link, ^read_link, ^close_dir(%eexist : i64)
  ^follow_setting:
    cf.cond_br %follow, ^read_link, ^probe_name
  ^read_link:
    %read = llvm.call @sys_readlinkat(%dirfd, %basename, %target, %limit) : (i64,i64,i64,i64) -> i64
    %read_interrupted = arith.cmpi eq, %read, %eintr : i64
    cf.cond_br %read_interrupted, ^read_link, ^link_result
  ^link_result:
    %is_link = arith.cmpi sgt, %read, %zero : i64
    cf.cond_br %is_link, ^check_link, ^check_absent
  ^check_link:
    %too_many = arith.cmpi uge, %links, %symlink_limit : i64
    cf.cond_br %too_many, ^close_dir(%eloop : i64), ^check_link_len
  ^check_link_len:
    %too_long = arith.cmpi eq, %read, %limit : i64
    cf.cond_br %too_long, ^close_dir(%enametoolong : i64), ^use_link
  ^use_link:
    %link_copy = llvm.call @memcpy(%name, %target, %read) : (i64,i64,i64) -> i64
    %link_term = llvm.call @store_byte(%name, %read, %zero) : (i64,i64,i64) -> i64
    %next_link = arith.addi %links, %one : i64
    cf.br ^path_loop(%dirfd, %next_link : i64,i64)
  ^check_absent:
    %not_a_link = arith.cmpi eq, %read, %einval : i64
    %link_disappeared = arith.cmpi eq, %read, %enoent : i64
    %changed_link = arith.andi %verify_link, %link_disappeared : i1
    %occupied = arith.ori %not_a_link, %changed_link : i1
    %observed = arith.select %occupied, %eexist, %read : i64
    cf.br ^absent(%observed : i64)
  ^probe_name:
    %st = llvm.call @document_lstat(%dirfd, %basename, %stamp) : (i64,i64,i64) -> i64
    %found = arith.cmpi eq, %st, %zero : i64
    %probed = arith.select %found, %eexist, %st : i64
    cf.br ^absent(%probed : i64)
  ^absent(%probe: i64):
    %missing = arith.cmpi eq, %probe, %enoent : i64
    cf.cond_br %missing, ^destination, ^close_dir(%probe : i64)
  ^destination:
    %dir_stat = llvm.call @sys_fstat(%dirfd, %stamp) : (i64,i64) -> i64
    %stat_ok = arith.cmpi eq, %dir_stat, %zero : i64
    cf.cond_br %stat_ok, ^check_target_identity, ^close_dir(%dir_stat : i64)
  ^check_target_identity:
    cf.cond_br %has_expected, ^target_identity, ^check_destination_buffer
  ^target_identity:
    cf.cond_br %capture, ^capture_target, ^compare_target
  ^capture_target:
    %name_bytes = llvm.call @strlen(%basename) : (i64) -> i64
    %name_capacity = llvm.mlir.constant(256 : i64) : i64
    %fits = arith.cmpi ult, %name_bytes, %name_capacity : i64
    cf.cond_br %fits, ^store_target, ^close_dir(%enametoolong : i64)
  ^store_target:
    %stat_bytes = llvm.mlir.constant(144 : i64) : i64
    %id_bytes = llvm.mlir.constant(16 : i64) : i64
    %expected_dir = arith.addi %expected, %stat_bytes : i64
    %expected_name = llvm.call @document_missing_basename(%expected) : (i64) -> i64
    %stored_dir = llvm.call @memcpy(%expected_dir, %stamp, %id_bytes) : (i64,i64,i64) -> i64
    %terminated_len = arith.addi %name_bytes, %one : i64
    %stored_name = llvm.call @memcpy(%expected_name, %basename, %terminated_len) : (i64,i64,i64) -> i64
    cf.br ^close_dir(%zero : i64)
  ^compare_target:
    %same_target = llvm.call @document_same_missing_destination(%stamp, %basename, %expected) : (i64,i64,i64) -> i1
    cf.cond_br %same_target, ^check_destination_buffer, ^close_dir(%eexist : i64)
  ^check_destination_buffer:
    %skip_current = arith.constant true
    %owner = llvm.call @document_find_disk_buffer(%stamp, %basename, %skip_current) : (i64,i64,i1) -> i64
    %occupied_buffer = arith.cmpi sge, %owner, %zero : i64
    cf.cond_br %occupied_buffer, ^close_dir(%one : i64), ^stage
  ^stage:
    %staged = llvm.call @document_publish_new_file(%dirfd, %basename, %len, %stamp) : (i64,i64,i64,i64) -> i64
    cf.br ^close_dir(%staged : i64)
  ^close_dir(%status: i64):
    %closed = llvm.call @sys_close(%dirfd) : (i64) -> i64
    cf.br ^out(%status : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  llvm.func internal @document_publish_new_file(%dirfd: i64, %basename: i64,
                                                %len: i64, %stamp: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %four = llvm.mlir.constant(4 : i64) : i64
    %eight = llvm.mlir.constant(8 : i64) : i64
    %prefix = llvm.mlir.constant(15 : i64) : i64
    %name_bytes = llvm.mlir.constant(32 : i64) : i64
    %mask = llvm.mlir.constant(15 : i64) : i64
    %getrandom = llvm.mlir.constant(318 : i64) : i64
    %eintr = llvm.mlir.constant(-4 : i64) : i64
    %eexist = llvm.mlir.constant(-17 : i64) : i64
    %eio = llvm.mlir.constant(-5 : i64) : i64
    %buf = llvm.alloca %name_bytes x i8 : (i64) -> !llvm.ptr
    %temp = llvm.ptrtoint %buf : !llvm.ptr to i64
    %templatep = llvm.mlir.addressof @s_document_stage : !llvm.ptr
    %template = llvm.ptrtoint %templatep : !llvm.ptr to i64
    %copied = llvm.call @memcpy(%temp, %template, %name_bytes) : (i64,i64,i64) -> i64
    %alphabetp = llvm.mlir.addressof @s_document_hex : !llvm.ptr
    %alphabet = llvm.ptrtoint %alphabetp : !llvm.ptr to i64
    %randomp = llvm.alloca %one x i64 : (i64) -> !llvm.ptr
    %random_addr = llvm.ptrtoint %randomp : !llvm.ptr to i64
    cf.br ^random
  ^random:
    %random_read = vl.syscall %getrandom(%random_addr, %eight, %zero) : i64
    %interrupted = arith.cmpi eq, %random_read, %eintr : i64
    cf.cond_br %interrupted, ^random, ^check_random
  ^check_random:
    %enough = arith.cmpi eq, %random_read, %eight : i64
    %random_failed = arith.cmpi slt, %random_read, %zero : i64
    %bad_random = arith.select %random_failed, %random_read, %eio : i64
    cf.cond_br %enough, ^encode, ^out(%bad_random : i64)
  ^encode:
    %value = llvm.load %randomp : !llvm.ptr -> i64
    %end = llvm.mlir.constant(31 : i64) : i64
    cf.br ^digit(%prefix, %value : i64,i64)
  ^digit(%index: i64, %remaining: i64):
    %nibble = arith.andi %remaining, %mask : i64
    %hex = llvm.call @load_byte(%alphabet, %nibble) : (i64,i64) -> i64
    %digit_written = llvm.call @store_byte(%temp, %index, %hex) : (i64,i64,i64) -> i64
    %next = arith.addi %index, %one : i64
    %rest = arith.shrui %remaining, %four : i64
    %done = arith.cmpi eq, %next, %end : i64
    cf.cond_br %done, ^open, ^digit(%next, %rest : i64,i64)
  ^open:
    %flags = llvm.mlir.constant(193 : i64) : i64 // O_WRONLY | O_CREAT | O_EXCL
    %mode = llvm.mlir.constant(420 : i64) : i64 // 0644, subject to umask/ACL
    %fd = llvm.call @sys_openat(%dirfd, %temp, %flags, %mode) : (i64,i64,i64,i64) -> i64
    %open_interrupted = arith.cmpi eq, %fd, %eintr : i64
    cf.cond_br %open_interrupted, ^open, ^open_result
  ^open_result:
    %collision = arith.cmpi eq, %fd, %eexist : i64
    cf.cond_br %collision, ^random, ^check_fd
  ^check_fd:
    %open_failed = arith.cmpi slt, %fd, %zero : i64
    cf.cond_br %open_failed, ^out(%fd : i64), ^write
  ^write:
    %written = llvm.call @document_write_bytes(%fd, %len) : (i64,i64) -> i64
    %write_failed = arith.cmpi slt, %written, %zero : i64
    cf.cond_br %write_failed, ^abort_write, ^finish
  ^abort_write:
    %aborted = llvm.call @sys_close(%fd) : (i64) -> i64
    cf.br ^unlink(%written : i64)
  ^finish:
    %finished = llvm.call @document_finish_write(%fd, %stamp) : (i64,i64) -> i64
    %finish_failed = arith.cmpi slt, %finished, %zero : i64
    cf.cond_br %finish_failed, ^unlink(%finished : i64), ^publish
  ^publish:
    %published = llvm.call @sys_renameat2(%dirfd, %temp, %dirfd, %basename, %one) : (i64,i64,i64,i64,i64) -> i64
    %publish_failed = arith.cmpi slt, %published, %zero : i64
    cf.cond_br %publish_failed, ^unlink(%published : i64), ^out(%zero : i64)
  ^unlink(%failure: i64):
    %removed = llvm.call @sys_unlinkat(%dirfd, %temp, %zero) : (i64,i64,i64) -> i64
    %result = arith.minsi %failure, %removed : i64
    cf.br ^out(%result : i64)
  ^out(%status: i64):
    llvm.return %status : i64
  }

