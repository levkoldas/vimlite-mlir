  // The (line, byte column) table describes only a prefix of the quickfix
  // list. Entries appended from Oil and location-list entries are path-only.
  // A normal record is a NUL-terminated path. A zero first byte instead
  // marks a Trash record: the marker precedes a NUL-terminated alias and label.
  llvm.func @qf_populate(%loc: i64, %append: i64, %msg: !llvm.ptr, %msglen: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %eight = llvm.mlir.constant(8 : i64) : i64
    %length_off = llvm.mlir.constant(120 : i64) : i64
    %slash = llvm.mlir.constant(47 : i64) : i64
    %limit = llvm.mlir.constant(4096 : i64) : i64
    %dirty = llvm.call @oil_nav_guard() : () -> i64
    %blocked = arith.cmpi ne, %dirty, %zero : i64
    cf.cond_br %blocked, ^out, ^setup
  ^setup:
    %is_loc = arith.cmpi ne, %loc, %zero : i64
    %is_append = arith.cmpi ne, %append, %zero : i64
    %qp = llvm.mlir.addressof @g_qf_paths : !llvm.ptr
    %qc = llvm.mlir.addressof @g_qf_paths_cap : !llvm.ptr
    %qo = llvm.mlir.addressof @g_qf_offsets : !llvm.ptr
    %qoc = llvm.mlir.addressof @g_qf_offsets_cap : !llvm.ptr
    %qn = llvm.mlir.addressof @g_qf_count : !llvm.ptr
    %qu = llvm.mlir.addressof @g_qf_used : !llvm.ptr
    %qi = llvm.mlir.addressof @g_qf_index : !llvm.ptr
    %lp = llvm.mlir.addressof @g_loc_paths : !llvm.ptr
    %lc = llvm.mlir.addressof @g_loc_paths_cap : !llvm.ptr
    %lo = llvm.mlir.addressof @g_loc_offsets : !llvm.ptr
    %loc_cap = llvm.mlir.addressof @g_loc_offsets_cap : !llvm.ptr
    %ln = llvm.mlir.addressof @g_loc_count : !llvm.ptr
    %lu = llvm.mlir.addressof @g_loc_used : !llvm.ptr
    %li = llvm.mlir.addressof @g_loc_index : !llvm.ptr
    %paths = arith.select %is_loc, %lp, %qp : !llvm.ptr
    %paths_cap = arith.select %is_loc, %lc, %qc : !llvm.ptr
    %offsets = arith.select %is_loc, %lo, %qo : !llvm.ptr
    %offsets_cap = arith.select %is_loc, %loc_cap, %qoc : !llvm.ptr
    %cp = arith.select %is_loc, %ln, %qn : !llvm.ptr
    %up = arith.select %is_loc, %lu, %qu : !llvm.ptr
    %ip = arith.select %is_loc, %li, %qi : !llvm.ptr
    %old_count = llvm.load %cp : !llvm.ptr -> i64
    %old_used = llvm.load %up : !llvm.ptr -> i64
    %initial_count = arith.select %is_append, %old_count, %zero : i64
    %initial_used = arith.select %is_append, %old_used, %zero : i64
    %cwdp = llvm.mlir.addressof @g_oil_cwd : !llvm.ptr
    %cwd = llvm.load %cwdp : !llvm.ptr -> i64
    %cwdlen = llvm.call @strlen(%cwd) : (i64) -> i64
    %last = arith.subi %cwdlen, %one : i64
    %last_byte = llvm.call @load_byte(%cwd, %last) : (i64,i64) -> i64
    %has_sep = arith.cmpi eq, %last_byte, %slash : i64
    %sep = arith.select %has_sep, %zero, %one : i64
    %prefix = arith.addi %cwdlen, %sep : i64
    %trashp = llvm.mlir.addressof @g_trash_aggregate : !llvm.ptr
    %trash = llvm.load %trashp : !llvm.ptr -> i64
    %aggregate = arith.cmpi ne, %trash, %zero : i64
    %aliasp = llvm.mlir.addressof @g_trash_aliases : !llvm.ptr
    %aliases = llvm.load %aliasp : !llvm.ptr -> i64
    %ocp = llvm.mlir.addressof @g_oil_line_origin_count : !llvm.ptr
    %rows = llvm.load %ocp : !llvm.ptr -> i64
    %measure = arith.constant false
    %write = arith.constant true
    cf.br ^rows(%zero, %initial_count, %initial_used, %measure : i64,i64,i64,i1)
  ^rows(%row: i64, %count: i64, %used: i64, %commit: i1):
    %done = arith.cmpi uge, %row, %rows : i64
    cf.cond_br %done, ^pass_done, ^entry
  ^entry:
    %id = llvm.call @oil_entry_at_row(%row) : (i64) -> i64
    %next_row = arith.addi %row, %one : i64
    %listed = arith.cmpi sge, %id, %zero : i64
    cf.cond_br %listed, ^length, ^rows(%next_row, %count, %used, %commit : i64,i64,i64,i1)
  ^length:
    %len = llvm.call @oil_field(%id, %length_off) : (i64,i64) -> i64
    %kind = llvm.call @oil_field(%id, %eight) : (i64,i64) -> i64
    %dir = arith.cmpi eq, %kind, %one : i64
    %suffix = arith.select %dir, %one, %zero : i64
    %name_end = arith.addi %prefix, %len : i64
    %total = arith.addi %name_end, %suffix : i64
    %too_long = arith.cmpi uge, %total, %limit : i64
    cf.cond_br %too_long, ^path_error, ^alias_check
  ^alias_check:
    cf.cond_br %aggregate, ^measure_alias, ^entry_ready(%zero, %zero : i64,i64)
  ^measure_alias:
    %slot = arith.addi %id, %one : i64
    %off = arith.muli %slot, %limit : i64
    %alias = arith.addi %aliases, %off : i64
    %alias_len = llvm.call @strlen(%alias) : (i64) -> i64
    %alias_bytes = arith.addi %alias_len, %one : i64
    %meta_bytes = arith.addi %alias_bytes, %one : i64
    cf.br ^entry_ready(%alias, %meta_bytes : i64,i64)
  ^entry_ready(%token: i64, %meta: i64):
    %path_bytes = arith.addi %total, %one : i64
    %bytes = arith.addi %path_bytes, %meta : i64
    %next_used = arith.addi %used, %bytes : i64
    %next_count = arith.addi %count, %one : i64
    cf.cond_br %commit, ^store, ^next
  ^store:
    %ob = llvm.load %offsets : !llvm.ptr -> i64
    %o = llvm.call @store_u64(%ob, %count, %used) : (i64,i64,i64) -> i64
    %pb = llvm.load %paths : !llvm.ptr -> i64
    %record = arith.addi %pb, %used : i64
    cf.cond_br %aggregate, ^store_alias, ^store_path(%record : i64)
  ^store_alias:
    %marker = llvm.call @store_byte(%record, %zero, %zero) : (i64,i64,i64) -> i64
    %alias_dst = arith.addi %record, %one : i64
    %token_bytes = arith.subi %meta, %one : i64
    %copied_alias = llvm.call @memcpy(%alias_dst, %token, %token_bytes) : (i64,i64,i64) -> i64
    %label = arith.addi %record, %meta : i64
    cf.br ^store_path(%label : i64)
  ^store_path(%dst: i64):
    %copied_prefix = llvm.call @memcpy(%dst, %cwd, %cwdlen) : (i64,i64,i64) -> i64
    %delimiter = llvm.call @store_byte(%dst, %cwdlen, %slash) : (i64,i64,i64) -> i64
    %name_dst = arith.addi %dst, %prefix : i64
    %name = llvm.call @oil_name(%id) : (i64) -> i64
    %copied_name = llvm.call @memcpy(%name_dst, %name, %len) : (i64,i64,i64) -> i64
    %dir_mark = llvm.call @store_byte(%dst, %name_end, %slash) : (i64,i64,i64) -> i64
    %end = llvm.call @store_byte(%dst, %total, %zero) : (i64,i64,i64) -> i64
    cf.br ^next
  ^next:
    cf.br ^rows(%next_row, %next_count, %next_used, %commit : i64,i64,i64,i1)
  ^pass_done:
    cf.cond_br %commit, ^publish, ^reserve_offsets
  ^reserve_offsets:
    %offset_bytes = arith.muli %count, %eight : i64
    %oe = llvm.call @ensure_mapping(%offsets, %offsets_cap, %offset_bytes) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %obad = arith.cmpi slt, %oe, %zero : i64
    cf.cond_br %obad, ^memory, ^reserve_paths
  ^reserve_paths:
    %pe = llvm.call @ensure_mapping(%paths, %paths_cap, %used) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %pbad = arith.cmpi slt, %pe, %zero : i64
    cf.cond_br %pbad, ^memory, ^rows(%zero, %initial_count, %initial_used, %write : i64,i64,i64,i1)
  ^publish:
    llvm.store %count, %cp : i64, !llvm.ptr
    llvm.store %used, %up : i64, !llvm.ptr
    cf.cond_br %is_append, ^success, ^reset_index
  ^reset_index:
    %unset = llvm.mlir.constant(-1 : i64) : i64
    llvm.store %unset, %ip : i64, !llvm.ptr
    cf.cond_br %is_loc, ^success, ^reset_lines
  ^reset_lines:
    %line_count = llvm.mlir.addressof @g_qf_positions_count : !llvm.ptr
    llvm.call @qf_follow_selection() : () -> ()
    llvm.store %zero, %line_count : i64, !llvm.ptr
    cf.br ^success
  ^success:
    %status = llvm.call @set_status_global(%msg, %msglen) : (!llvm.ptr,i64) -> i64
    cf.br ^out
  ^path_error:
    %lm = llvm.mlir.addressof @m_path_unavailable : !llvm.ptr
    %ll = llvm.mlir.constant(27 : i64) : i64
    %lr = llvm.call @set_status_global(%lm, %ll) : (!llvm.ptr,i64) -> i64
    cf.br ^out
  ^memory:
    %mm = llvm.mlir.addressof @m_oil_qf_failed : !llvm.ptr
    %ml = llvm.mlir.constant(40 : i64) : i64
    %mr = llvm.call @set_status_global(%mm, %ml) : (!llvm.ptr,i64) -> i64
    cf.br ^out
  ^out:
    llvm.return %zero : i64
  }

  // NUL-separated command spellings shared by dispatch and completion.
  llvm.mlir.global internal constant @qf_words("cfirst\00clast\00cnext\00cprev\00cc\00lfirst\00llast\00lnext\00lprev\00ll\00\00") : !llvm.array<57 x i8>
  llvm.mlir.global internal constant @m_loc_empty("The location list is empty or has no next entry") : !llvm.array<47 x i8>
  llvm.mlir.global internal constant @m_loc_no_previous("No previous location entry") : !llvm.array<26 x i8>
  llvm.mlir.global internal constant @m_qf_index_range("List entry out of range") : !llvm.array<23 x i8>

  llvm.func internal @qf_command_prefix(%cmd: i64) -> i1 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %c = llvm.mlir.constant(99 : i64) : i64
    %l = llvm.mlir.constant(108 : i64) : i64
    %first = llvm.call @load_byte(%cmd, %zero) : (i64,i64) -> i64
    %quickfix_word = arith.cmpi eq, %first, %c : i64
    %loc_word = arith.cmpi eq, %first, %l : i64
    %maybe = arith.ori %quickfix_word, %loc_word : i1
    llvm.return %maybe : i1
  }

  // A list count is not a document address and may exceed its line count.
  // A zero command pointer means this is not a counted navigation command.
  llvm.func internal @qf_count_prefix(%raw: i64) -> !llvm.struct<(i64,i64)> {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %prefix = llvm.call @ex_decimal(%raw) : (i64) -> !llvm.struct<(i64,i64)>
    %end = llvm.extractvalue %prefix[0] : !llvm.struct<(i64,i64)>
    %count = llvm.extractvalue %prefix[1] : !llvm.struct<(i64,i64)>
    %positive = arith.cmpi ne, %count, %zero : i64
    cf.cond_br %positive, ^trim, ^out(%zero : i64)
  ^trim:
    %cmd = llvm.call @skip_spaces(%end) : (i64) -> i64
    %nav = llvm.call @qf_command_prefix(%cmd) : (i64) -> i1
    %selected = arith.select %nav, %cmd, %zero : i64
    cf.br ^out(%selected : i64)
  ^out(%command: i64):
    %result = llvm.insertvalue %command, %prefix[0] : !llvm.struct<(i64,i64)>
    llvm.return %result : !llvm.struct<(i64,i64)>
  }

  llvm.func internal @qf_word_accepts_count(%index: i64) -> i1 {
    // Only next, previous, and the direct jump accept a prefixed count.
    %two = llvm.mlir.constant(2 : i64) : i64
    %five = llvm.mlir.constant(5 : i64) : i64
    %op = arith.remui %index, %five : i64
    %supported = arith.cmpi uge, %op, %two : i64
    llvm.return %supported : i1
  }

  // Validate the whole command rather than treating arbitrary c.../l... as
  // navigation. The five operation indices repeat for the location list.
  llvm.func internal @qf_command(%raw: i64, %counted: i1) -> i1 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %five = llvm.mlir.constant(5 : i64) : i64
    cf.cond_br %counted, ^count_prefix, ^plain
  ^count_prefix:
    %prefix = llvm.call @qf_count_prefix(%raw) : (i64) -> !llvm.struct<(i64,i64)>
    %command = llvm.extractvalue %prefix[0] : !llvm.struct<(i64,i64)>
    %count = llvm.extractvalue %prefix[1] : !llvm.struct<(i64,i64)>
    %valid = arith.cmpi ne, %command, %zero : i64
    cf.cond_br %valid, ^table(%command, %count : i64,i64), ^bad
  ^plain:
    %maybe = llvm.call @qf_command_prefix(%raw) : (i64) -> i1
    cf.cond_br %maybe, ^table(%raw, %zero : i64,i64), ^bad
  ^table(%buf: i64, %prefix_count: i64):
    %p = llvm.mlir.addressof @qf_words : !llvm.ptr
    %start = llvm.ptrtoint %p : !llvm.ptr to i64
    cf.br ^loop(%start, %zero : i64,i64)
  ^loop(%word: i64, %i: i64):
    %initial = llvm.call @load_byte(%word, %zero) : (i64,i64) -> i64
    %done = arith.cmpi eq, %initial, %zero : i64
    cf.cond_br %done, ^bad, ^match
  ^match:
    %ptr = llvm.inttoptr %word : i64 to !llvm.ptr
    %eq = llvm.call @cmd_word_eq(%buf, %ptr) : (i64,!llvm.ptr) -> i64
    %hit = arith.cmpi ne, %eq, %zero : i64
    cf.cond_br %hit, ^args, ^next
  ^next:
    %size = llvm.call @strlen(%word) : (i64) -> i64
    %end = arith.addi %word, %size : i64
    %next_word = arith.addi %end, %one : i64
    %ni = arith.addi %i, %one : i64
    cf.br ^loop(%next_word, %ni : i64,i64)
  ^args:
    %arg = llvm.call @cmd_word_arg(%buf, %ptr) : (i64,!llvm.ptr) -> i64
    %byte = llvm.call @load_byte(%arg, %zero) : (i64,i64) -> i64
    %has_arg = arith.cmpi ne, %byte, %zero : i64
    %op = arith.remui %i, %five : i64
    cf.cond_br %counted, ^use_prefix, ^optional_arg
  ^use_prefix:
    %supported = llvm.call @qf_word_accepts_count(%i) : (i64) -> i1
    %no_arg = arith.cmpi eq, %byte, %zero : i64
    %valid_prefix = arith.andi %supported, %no_arg : i1
    cf.cond_br %valid_prefix, ^run(%prefix_count : i64), ^bad
  ^optional_arg:
    cf.cond_br %has_arg, ^parse, ^run(%zero : i64)
  ^parse:
    %ordinal = llvm.call @cmd_positive_number(%arg) : (i64) -> i64
    %valid_arg = arith.cmpi ne, %ordinal, %zero : i64
    cf.cond_br %valid_arg, ^run(%ordinal : i64), ^bad
  ^run(%entry: i64):
    %force = llvm.call @cmd_word_bang(%buf, %ptr) : (i64,!llvm.ptr) -> i64
    %loc = arith.cmpi uge, %i, %five : i64
    llvm.call @qf_nav(%loc, %op, %force, %entry) : (i1,i64,i64,i64) -> ()
    %handled = arith.constant true
    llvm.return %handled : i1
  ^bad:
    %unknown = arith.constant false
    llvm.return %unknown : i1
  }

  // An explicit number is a step count for next/previous and an ordinal otherwise.
  llvm.func internal @qf_nav(%loc: i1, %op: i64, %force: i64, %number: i64) {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %three = llvm.mlir.constant(3 : i64) : i64
    %minus = llvm.mlir.constant(-1 : i64) : i64
    %floatingp = llvm.mlir.addressof @g_oil_float_active : !llvm.ptr
    %floating = llvm.load %floatingp : !llvm.ptr -> i64
    %is_float = arith.cmpi ne, %floating, %zero : i64
    cf.cond_br %is_float, ^overlay, ^setup
  ^overlay:
    %blocked = llvm.call @jump_blocked_by_oil() : () -> i1
    cf.br ^out
  ^setup:
    %qp = llvm.mlir.addressof @g_qf_paths : !llvm.ptr
    %qo = llvm.mlir.addressof @g_qf_offsets : !llvm.ptr
    %qc = llvm.mlir.addressof @g_qf_count : !llvm.ptr
    %qi = llvm.mlir.addressof @g_qf_index : !llvm.ptr
    %lp = llvm.mlir.addressof @g_loc_paths : !llvm.ptr
    %lo = llvm.mlir.addressof @g_loc_offsets : !llvm.ptr
    %lc = llvm.mlir.addressof @g_loc_count : !llvm.ptr
    %li = llvm.mlir.addressof @g_loc_index : !llvm.ptr
    %ps = arith.select %loc, %lp, %qp : !llvm.ptr
    %os = arith.select %loc, %lo, %qo : !llvm.ptr
    %cs = arith.select %loc, %lc, %qc : !llvm.ptr
    %is = arith.select %loc, %li, %qi : !llvm.ptr
    %count = llvm.load %cs : !llvm.ptr -> i64
    %cur = llvm.load %is : !llvm.ptr -> i64
    %empty = arith.cmpi eq, %count, %zero : i64
    cf.cond_br %empty, ^no_entry, ^choose
  ^choose:
    %is_next = arith.cmpi eq, %op, %two : i64
    %is_prev = arith.cmpi eq, %op, %three : i64
    %relative = arith.ori %is_next, %is_prev : i1
    cf.cond_br %relative, ^steps, ^absolute
  ^steps:
    %step = arith.maxui %number, %one : i64
    %implicit = arith.constant false
    cf.cond_br %is_prev, ^backward, ^forward
  ^forward:
    // An unset index is -1, so one step selects entry zero.
    %next = arith.addi %cur, %step : i64
    cf.br ^bound(%next, %implicit : i64,i1)
  ^backward:
    %unset = arith.cmpi eq, %cur, %minus : i64
    %base = arith.select %unset, %count, %cur : i64
    %before = arith.cmpi ugt, %step, %base : i64
    %prev = arith.subi %base, %step : i64
    cf.cond_br %before, ^no_prev, ^bound(%prev, %implicit : i64,i1)
  ^absolute:
    %last = arith.subi %count, %one : i64
    %is_first = arith.cmpi eq, %op, %zero : i64
    %is_last = arith.cmpi eq, %op, %one : i64
    %present = arith.maxsi %cur, %zero : i64
    %default_other = arith.select %is_last, %last, %present : i64
    %default = arith.select %is_first, %zero, %default_other : i64
    %indexed = arith.cmpi ne, %number, %zero : i64
    %explicit = arith.subi %number, %one : i64
    %chosen = arith.select %indexed, %explicit, %default : i64
    cf.br ^bound(%chosen, %indexed : i64,i1)
  ^bound(%idx: i64, %ordinal_jump: i1):
    %past = arith.cmpi uge, %idx, %count : i64
    cf.cond_br %past, ^miss, ^target
  ^miss:
    cf.cond_br %ordinal_jump, ^out_of_range, ^no_entry
  ^out_of_range:
    %range_msg = llvm.mlir.addressof @m_qf_index_range : !llvm.ptr
    %range_len = llvm.mlir.constant(23 : i64) : i64
    cf.br ^report(%range_msg, %range_len : !llvm.ptr,i64)
  ^target:
    %borrowed_buffer = llvm.call @jump_in_temporary_oil() : () -> i1
    %cursor = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %origin = llvm.load %cursor : !llvm.ptr -> i64
    %origin_nr = llvm.call @jump_buffer_number() : () -> i64
    %offsets = llvm.load %os : !llvm.ptr -> i64
    %offset = llvm.call @load_u64(%offsets, %idx) : (i64,i64) -> i64
    %paths = llvm.load %ps : !llvm.ptr -> i64
    %record = arith.addi %paths, %offset : i64
    %tag = llvm.call @load_byte(%record, %zero) : (i64,i64) -> i64
    %trash = arith.cmpi eq, %tag, %zero : i64
    cf.cond_br %trash, ^resolve_trash, ^check_buffer(%record : i64)
  ^resolve_trash:
    %alias = arith.addi %record, %one : i64
    cf.br ^check_buffer(%alias : i64)
  ^check_buffer(%path: i64):
    %line_count = llvm.mlir.addressof @g_qf_positions_count : !llvm.ptr
    %lines = llvm.load %line_count : !llvm.ptr -> i64
    %inrange = arith.cmpi ult, %idx, %lines : i64
    %not_loc = arith.constant true
    %quickfix = arith.xori %loc, %not_loc : i1
    %seekable = arith.andi %inrange, %quickfix : i1
    %can = llvm.call @buf_can_abandon(%force) : (i64) -> i64
    %allowed = arith.cmpi ne, %can, %zero : i64
    cf.cond_br %allowed, ^open, ^same_buffer
  ^same_buffer:
    %slot = llvm.call @buf_find_by_path(%path) : (i64) -> i64
    %bp = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %current_slot = llvm.load %bp : !llvm.ptr -> i64
    %same = arith.cmpi eq, %slot, %current_slot : i64
    cf.cond_br %same, ^probe_current, ^dirty
  ^probe_current:
    // A name match alone does not prove a local file still exists.
    %sp = llvm.mlir.addressof @g_stat : !llvm.ptr
    %stat = llvm.load %sp : !llvm.ptr -> i64
    %regular = llvm.call @buf_stat_regular(%path, %stat) : (i64,i64) -> i1
    cf.cond_br %regular, ^opened, ^check_remote
  ^check_remote:
    %scheme = llvm.call @remote_is(%path) : (i64) -> i64
    %remote = arith.cmpi ne, %scheme, %zero : i64
    %path_only = arith.xori %seekable, %not_loc : i1
    %remote_allowed = arith.andi %remote, %path_only : i1
    cf.cond_br %remote_allowed, ^opened, ^unavailable
  ^unavailable:
    %open_msg = llvm.mlir.addressof @m_open_error : !llvm.ptr
    %open_len = llvm.mlir.constant(19 : i64) : i64
    cf.br ^report(%open_msg, %open_len : !llvm.ptr,i64)
  ^open:
    %required = arith.constant true
    %opened_buf = llvm.call @buf_open_path(%path, %required, %seekable) : (i64,i1,i1) -> i64
    %failed = arith.cmpi slt, %opened_buf, %zero : i64
    cf.cond_br %failed, ^out, ^opened
  ^opened:
    llvm.store %idx, %is : i64, !llvm.ptr
    cf.cond_br %quickfix, ^follow, ^arrived
  ^follow:
    llvm.call @qf_follow_selection() : () -> ()
    cf.cond_br %seekable, ^seek, ^arrived
  ^seek:
    %basep = llvm.mlir.addressof @g_qf_positions : !llvm.ptr
    %positions = llvm.load %basep : !llvm.ptr -> i64
    %line_slot = arith.addi %idx, %idx : i64
    %line = llvm.call @load_u64(%positions, %line_slot) : (i64,i64) -> i64
    %target_line = arith.subi %line, %one : i64
    %rows = llvm.call @real_line_count() : () -> i64
    %final_line = arith.subi %rows, %one : i64
    %clamped = arith.minui %final_line, %target_line : i64
    %start = llvm.call @line_start(%clamped) : (i64) -> i64
    %column_slot = arith.addi %line_slot, %one : i64
    %column = llvm.call @load_u64(%positions, %column_slot) : (i64,i64) -> i64
    %has_column = arith.cmpi ne, %column, %zero : i64
    cf.cond_br %has_column, ^seek_column, ^linewise
  ^linewise:
    llvm.call @jump_place(%start, %one) : (i64,i64) -> ()
    cf.br ^arrived
  ^seek_column:
    %end = llvm.call @line_end_offset(%clamped) : (i64) -> i64
    %width_bytes = arith.subi %end, %start : i64
    %empty_line = arith.cmpi eq, %width_bytes, %zero : i64
    cf.cond_br %empty_line, ^land(%start : i64), ^nonempty_line
  ^nonempty_line:
    %last_byte = arith.subi %width_bytes, %one : i64
    %byte_column = arith.subi %column, %one : i64
    %within = arith.minui %byte_column, %last_byte : i64
    %text = llvm.call @pt_borrow_text() : () -> i64
    %line_text = arith.addi %text, %start : i64
    %scalar = llvm.call @utf8_scalar_start(%line_text, %width_bytes, %within) : (i64,i64,i64) -> i64
    %at = arith.addi %start, %scalar : i64
    cf.br ^land(%at : i64)
  ^land(%pos: i64):
    llvm.call @jump_place(%pos, %zero) : (i64,i64) -> ()
    cf.br ^arrived
  ^arrived:
    // Docked Oil may navigate, but its offsets do not belong to the
    // suspended document that supplied its buffer number.
    cf.cond_br %borrowed_buffer, ^out, ^record
  ^record:
    llvm.call @jump_record_transition(%origin, %origin_nr) : (i64,i64) -> ()
    cf.br ^out
  ^dirty:
    %dm = llvm.mlir.addressof @m_dirty : !llvm.ptr
    %dn = llvm.mlir.constant(47 : i64) : i64
    cf.br ^report(%dm, %dn : !llvm.ptr,i64)
  ^no_entry:
    %qempty = llvm.mlir.addressof @m_oil_qf_empty : !llvm.ptr
    %lempty = llvm.mlir.addressof @m_loc_empty : !llvm.ptr
    %em = arith.select %loc, %lempty, %qempty : !llvm.ptr
    %en = llvm.mlir.constant(47 : i64) : i64
    cf.br ^report(%em, %en : !llvm.ptr,i64)
  ^no_prev:
    %qprev = llvm.mlir.addressof @m_oil_qf_no_previous : !llvm.ptr
    %lprev = llvm.mlir.addressof @m_loc_no_previous : !llvm.ptr
    %pm = arith.select %loc, %lprev, %qprev : !llvm.ptr
    %pn = llvm.mlir.constant(26 : i64) : i64
    cf.br ^report(%pm, %pn : !llvm.ptr,i64)
  ^report(%message: !llvm.ptr, %length: i64):
    %status = llvm.call @set_status_global(%message, %length) : (!llvm.ptr,i64) -> i64
    cf.br ^out
  ^out:
    llvm.return
  }

  llvm.mlir.global internal @g_qf_open(false) : i1
  llvm.mlir.global internal @g_qf_scroll_top(-1 : i64) : i64
  llvm.mlir.global internal constant @s_qf_header("+ Quickfix ") : !llvm.array<11 x i8>
  llvm.mlir.global internal constant @s_qf_header_compact("+Quickfix") : !llvm.array<9 x i8>
  llvm.mlir.global internal constant @s_qf_empty("Empty") : !llvm.array<5 x i8>
  // The longest rule is the 72-column width cap minus the two corners.
  llvm.mlir.global internal constant @s_qf_rule("----------------------------------------------------------------------") : !llvm.array<70 x i8>

  llvm.func internal @qf_set_open(%open: i1) {
    %p = llvm.mlir.addressof @g_qf_open : !llvm.ptr
    llvm.store %open, %p : i1, !llvm.ptr
    llvm.call @qf_follow_selection() : () -> ()
    llvm.return
  }

  llvm.func internal @qf_follow_selection() {
    %automatic = llvm.mlir.constant(-1 : i64) : i64
    %p = llvm.mlir.addressof @g_qf_scroll_top : !llvm.ptr
    llvm.store %automatic, %p : i64, !llvm.ptr
    llvm.return
  }

  llvm.func internal @qf_bounds(%rows: i64, %cols: i64, %count: i64) -> !llvm.struct<(i64,i64,i64)> {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %five = llvm.mlir.constant(5 : i64) : i64
    %eight = llvm.mlir.constant(8 : i64) : i64
    %eleven = llvm.mlir.constant(11 : i64) : i64
    %width_cap = llvm.mlir.constant(72 : i64) : i64
    %p = llvm.mlir.addressof @g_qf_open : !llvm.ptr
    %open = llvm.load %p : !llvm.ptr -> i1
    %wide = arith.cmpi ugt, %cols, %eleven : i64
    %tall = arith.cmpi ugt, %rows, %five : i64
    %fits = arith.andi %wide, %tall : i1
    %show = arith.andi %fits, %open : i1
    cf.cond_br %show, ^measure, ^result(%zero, %zero, %zero : i64,i64,i64)
  ^measure:
    %available = arith.subi %rows, %five : i64
    %max_height = arith.minui %eight, %available : i64
    %filled = arith.minui %max_height, %count : i64
    %room = arith.subi %cols, %two : i64
    %width = arith.minui %room, %width_cap : i64
    %leftover = arith.subi %cols, %width : i64
    %margin = arith.divui %leftover, %two : i64
    cf.br ^result(%margin, %width, %filled : i64,i64,i64)
  ^result(%x: i64, %w: i64, %visible: i64):
    %p0 = llvm.mlir.undef : !llvm.struct<(i64,i64,i64)>
    %p1 = llvm.insertvalue %x, %p0[0] : !llvm.struct<(i64,i64,i64)>
    %p2 = llvm.insertvalue %w, %p1[1] : !llvm.struct<(i64,i64,i64)>
    %p3 = llvm.insertvalue %visible, %p2[2] : !llvm.struct<(i64,i64,i64)>
    llvm.return %p3 : !llvm.struct<(i64,i64,i64)>
  }

  llvm.func internal @qf_first_visible(%count: i64, %filled: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %last_top = arith.subi %count, %filled : i64
    %paged = arith.cmpi ne, %last_top, %zero : i64
    cf.cond_br %paged, ^scroll_state, ^out(%zero : i64)
  ^scroll_state:
    %p = llvm.mlir.addressof @g_qf_scroll_top : !llvm.ptr
    %manual_top = llvm.load %p : !llvm.ptr -> i64
    %manual = arith.cmpi sge, %manual_top, %zero : i64
    cf.cond_br %manual, ^clamp(%manual_top : i64), ^follow
  ^follow:
    %ip = llvm.mlir.addressof @g_qf_index : !llvm.ptr
    %index = llvm.load %ip : !llvm.ptr -> i64
    %mid = arith.divui %filled, %two : i64
    %desired = arith.subi %index, %mid : i64
    %from_zero = arith.maxsi %desired, %zero : i64
    cf.br ^clamp(%from_zero : i64)
  ^clamp(%top: i64):
    %first = arith.minui %top, %last_top : i64
    cf.br ^out(%first : i64)
  ^out(%visible: i64):
    llvm.return %visible : i64
  }

  llvm.func internal @qf_scroll(%rows: i64, %cols: i64, %down: i1) {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %three = llvm.mlir.constant(3 : i64) : i64
    %cp = llvm.mlir.addressof @g_qf_count : !llvm.ptr
    %count = llvm.load %cp : !llvm.ptr -> i64
    %bounds = llvm.call @qf_bounds(%rows, %cols, %count) : (i64,i64,i64) -> !llvm.struct<(i64,i64,i64)>
    %filled = llvm.extractvalue %bounds[2] : !llvm.struct<(i64,i64,i64)>
    %visible = arith.cmpi ne, %filled, %zero : i64
    %overflow = arith.cmpi ult, %filled, %count : i64
    %scrollable = arith.andi %visible, %overflow : i1
    cf.cond_br %scrollable, ^scroll, ^out
  ^scroll:
    %first = llvm.call @qf_first_visible(%count, %filled) : (i64,i64) -> i64
    %last = arith.subi %count, %filled : i64
    %higher = arith.subi %first, %three : i64
    %lower = arith.addi %first, %three : i64
    %up = arith.maxsi %higher, %zero : i64
    %below = arith.minui %lower, %last : i64
    %top = arith.select %down, %below, %up : i64
    %p = llvm.mlir.addressof @g_qf_scroll_top : !llvm.ptr
    llvm.store %top, %p : i64, !llvm.ptr
    cf.br ^out
  ^out:
    llvm.return
  }

  // -2 outside, -1 on a border or an empty panel, otherwise a list index.
  llvm.func internal @qf_hit_test(%rows: i64, %cols: i64, %row: i64, %col: i64) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %outside = llvm.mlir.constant(-2 : i64) : i64
    %frame = llvm.mlir.constant(-1 : i64) : i64
    %cp = llvm.mlir.addressof @g_qf_count : !llvm.ptr
    %count = llvm.load %cp : !llvm.ptr -> i64
    %bounds = llvm.call @qf_bounds(%rows, %cols, %count) : (i64,i64,i64) -> !llvm.struct<(i64,i64,i64)>
    %x = llvm.extractvalue %bounds[0] : !llvm.struct<(i64,i64,i64)>
    %width = llvm.extractvalue %bounds[1] : !llvm.struct<(i64,i64,i64)>
    %filled = llvm.extractvalue %bounds[2] : !llvm.struct<(i64,i64,i64)>
    %height = arith.maxui %filled, %one : i64
    %box_height = arith.addi %height, %two : i64
    %local_x = arith.subi %col, %x : i64
    %local_y = arith.subi %row, %one : i64
    %within_x = arith.cmpi ult, %local_x, %width : i64
    %within_y = arith.cmpi ult, %local_y, %box_height : i64
    %covered = arith.andi %within_x, %within_y : i1
    cf.cond_br %covered, ^row_check, ^out(%outside : i64)
  ^row_check:
    %row_idx = arith.subi %local_y, %one : i64
    %on_entry = arith.cmpi ult, %row_idx, %filled : i64
    %left_border = arith.cmpi eq, %col, %x : i64
    %right_edge = arith.subi %width, %one : i64
    %right_border = arith.cmpi eq, %local_x, %right_edge : i64
    %side_border = arith.ori %left_border, %right_border : i1
    %interior = arith.constant true
    %inside = arith.xori %side_border, %interior : i1
    %target = arith.andi %inside, %on_entry : i1
    cf.cond_br %target, ^select, ^out(%frame : i64)
  ^select:
    %first = llvm.call @qf_first_visible(%count, %filled) : (i64,i64) -> i64
    %id = arith.addi %first, %row_idx : i64
    cf.br ^out(%id : i64)
  ^out(%hit: i64):
    llvm.return %hit : i64
  }

  llvm.func internal @qf_click(%index: i64) {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %four = llvm.mlir.constant(4 : i64) : i64
    %ready = llvm.call @mouse_command_ready() : () -> i1
    %ordinary = arith.constant false
    cf.cond_br %ready, ^jump, ^out
  ^jump:
    %entry = arith.addi %index, %one : i64
    llvm.call @qf_nav(%ordinary, %four, %zero, %entry) : (i1,i64,i64,i64) -> ()
    cf.br ^out
  ^out:
    llvm.return
  }

  llvm.mlir.global internal constant @s_qf_ellipsis("\E2\80\A6") : !llvm.array<3 x i8>

  // Keep the filename end and reserve a cell for an ellipsis when shortening.
  // Measure the suffix in cells before copying it into the frame.
  // Track the first retained base separately so a clipped combining mark
  // does not attach to the ellipsis when its original base does not fit.
  llvm.func internal @qf_path_tail(%path: i64, %len: i64, %room: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %eight = llvm.mlir.constant(8 : i64) : i64
    %ascii_limit = llvm.mlir.constant(128 : i64) : i64
    %high_bits = llvm.mlir.constant(0x8080808080808080 : i64) : i64
    cf.br ^scan(%len, %room, %len : i64,i64,i64)
  ^scan(%end: i64, %left: i64, %base: i64):
    %has_bytes = arith.cmpi ugt, %end, %eight : i64
    %has_room = arith.cmpi ugt, %left, %eight : i64
    %word_fits = arith.andi %has_bytes, %has_room : i1
    cf.cond_br %word_fits, ^packed, ^scalar
  ^packed:
    %word_start = arith.subi %end, %eight : i64
    %address = arith.addi %path, %word_start : i64
    %word_ptr = llvm.inttoptr %address : i64 to !llvm.ptr
    %word = llvm.load %word_ptr {alignment = 1 : i64} : !llvm.ptr -> i64
    %bits = arith.andi %word, %high_bits : i64
    %all_ascii = arith.cmpi eq, %bits, %zero : i64
    %word_room = arith.subi %left, %eight : i64
    cf.cond_br %all_ascii, ^scan(%word_start, %word_room, %word_start : i64,i64,i64), ^scalar
  ^scalar:
    %last = arith.subi %end, %one : i64
    %byte = llvm.call @load_byte(%path, %last) : (i64,i64) -> i64
    %ascii = arith.cmpi ult, %byte, %ascii_limit : i64
    cf.cond_br %ascii, ^fit(%last, %one : i64,i64), ^unicode
  ^unicode:
    %at = llvm.call @utf8_scalar_start(%path, %end, %last) : (i64,i64,i64) -> i64
    %ptr = arith.addi %path, %at : i64
    %available = arith.subi %end, %at : i64
    %decoded = llvm.call @utf8_decode(%ptr, %available) : (i64,i64) -> !llvm.struct<(i64,i64)>
    %cp = llvm.extractvalue %decoded[0] : !llvm.struct<(i64,i64)>
    %printable = llvm.call @text_scalar_printable(%cp) : (i64) -> i1
    %width = llvm.call @cp_width(%cp) : (i64) -> i64
    %cell_width = arith.select %printable, %width, %one : i64
    cf.br ^fit(%at, %cell_width : i64,i64)
  ^fit(%start: i64, %cells: i64):
    %complete = arith.cmpi eq, %start, %zero : i64
    %reserve = arith.select %complete, %zero, %one : i64
    %need = arith.addi %cells, %reserve : i64
    %fits = arith.cmpi ule, %need, %left : i64
    cf.cond_br %fits, ^continue, ^out(%base : i64)
  ^continue:
    %remaining = arith.subi %left, %cells : i64
    %has_base = arith.cmpi ne, %cells, %zero : i64
    %next_base = arith.select %has_base, %start, %base : i64
    cf.cond_br %complete, ^out(%zero : i64), ^scan(%start, %remaining, %next_base : i64,i64,i64)
  ^out(%offset: i64):
    llvm.return %offset : i64
  }

  llvm.func internal @qf_append_label(%name: i64, %len: i64, %line: i64, %max: i64) {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %three = llvm.mlir.constant(3 : i64) : i64
    %colon = llvm.mlir.constant(58 : i64) : i64
    %has_line = arith.cmpi ne, %line, %zero : i64
    cf.cond_br %has_line, ^reserve_line, ^path(%max, %zero : i64,i64)
  ^reserve_line:
    %digits = llvm.call @digits_count(%line) : (i64) -> i64
    %number = arith.addi %digits, %one : i64
    // Give the path priority unless the entire number and some path fit.
    %number_fits = arith.cmpi ult, %number, %max : i64
    %room = arith.subi %max, %number : i64
    cf.cond_br %number_fits, ^path(%room, %line : i64,i64), ^path(%max, %zero : i64,i64)
  ^path(%budget: i64, %shown_line: i64):
    %short = arith.cmpi ule, %len, %budget : i64
    cf.cond_br %short, ^copy(%zero : i64), ^clip
  ^clip:
    %start = llvm.call @qf_path_tail(%name, %len, %budget) : (i64,i64,i64) -> i64
    %path_lost = arith.cmpi eq, %start, %len : i64
    %number_kept = arith.cmpi ne, %shown_line, %zero : i64
    %retry = arith.andi %path_lost, %number_kept : i1
    cf.cond_br %retry, ^path(%max, %zero : i64,i64), ^mark_path
  ^mark_path:
    %cropped = arith.cmpi ne, %start, %zero : i64
    cf.cond_br %cropped, ^ellipsis, ^copy(%zero : i64)
  ^ellipsis:
    %mp = llvm.mlir.addressof @s_qf_ellipsis : !llvm.ptr
    %mark = llvm.call @append_global(%mp, %three) : (!llvm.ptr,i64) -> i64
    cf.br ^copy(%start : i64)
  ^copy(%offset: i64):
    %ptr = arith.addi %name, %offset : i64
    %size = arith.subi %len, %offset : i64
    %path_text = llvm.call @append_output(%ptr, %size) : (i64,i64) -> i64
    %show_number = arith.cmpi ne, %shown_line, %zero : i64
    cf.cond_br %show_number, ^line_number, ^out
  ^line_number:
    %sep = llvm.call @append_char(%colon) : (i64) -> i64
    %num = llvm.call @append_number(%shown_line) : (i64) -> i64
    cf.br ^out
  ^out:
    llvm.return
  }

  // Draw only visible entries into the current frame. Never borrow the Oil
  // return snapshot or copy a path into terminal output without sanitizing it.
  llvm.func internal @qf_draw(%rows: i64, %cols: i64) -> i1 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %three = llvm.mlir.constant(3 : i64) : i64
    %four = llvm.mlir.constant(4 : i64) : i64
    %five = llvm.mlir.constant(5 : i64) : i64
    %ten = llvm.mlir.constant(10 : i64) : i64
    %eleven = llvm.mlir.constant(11 : i64) : i64
    %bar = llvm.mlir.constant(124 : i64) : i64
    %plus = llvm.mlir.constant(43 : i64) : i64
    %marker = llvm.mlir.constant(62 : i64) : i64
    %space = llvm.mlir.constant(32 : i64) : i64
    %cp = llvm.mlir.addressof @g_qf_count : !llvm.ptr
    %count = llvm.load %cp : !llvm.ptr -> i64
    %bounds = llvm.call @qf_bounds(%rows, %cols, %count) : (i64,i64,i64) -> !llvm.struct<(i64,i64,i64)>
    %width = llvm.extractvalue %bounds[1] : !llvm.struct<(i64,i64,i64)>
    %show = arith.cmpi ne, %width, %zero : i64
    cf.cond_br %show, ^setup, ^out
  ^setup:
    %ip = llvm.mlir.addressof @g_qf_index : !llvm.ptr
    %index = llvm.load %ip : !llvm.ptr -> i64
    %pp = llvm.mlir.addressof @g_qf_paths : !llvm.ptr
    %paths = llvm.load %pp : !llvm.ptr -> i64
    %op = llvm.mlir.addressof @g_qf_offsets : !llvm.ptr
    %offsets = llvm.load %op : !llvm.ptr -> i64
    %lp = llvm.mlir.addressof @g_qf_positions : !llvm.ptr
    %lines = llvm.load %lp : !llvm.ptr -> i64
    %lcp = llvm.mlir.addressof @g_qf_positions_count : !llvm.ptr
    %lcount = llvm.load %lcp : !llvm.ptr -> i64
    %bytes = llvm.mlir.addressof @g_out_len : !llvm.ptr
    %filled = llvm.extractvalue %bounds[2] : !llvm.struct<(i64,i64,i64)>
    %height = arith.maxui %filled, %one : i64
    %first = llvm.call @qf_first_visible(%count, %filled) : (i64,i64) -> i64
    %margin = llvm.extractvalue %bounds[0] : !llvm.struct<(i64,i64,i64)>
    %x = arith.addi %margin, %one : i64
    %inner = arith.subi %width, %four : i64
    %head = llvm.call @emit_cup(%two, %x) : (i64,i64) -> i64
    %hp = llvm.mlir.addressof @s_qf_header : !llvm.ptr
    %compact_hp = llvm.mlir.addressof @s_qf_header_compact : !llvm.ptr
    %head_size = arith.subi %width, %one : i64
    %title = arith.minui %head_size, %eleven : i64
    %compact = arith.cmpi ult, %head_size, %ten : i64
    %header = arith.select %compact, %compact_hp, %hp : !llvm.ptr
    %ht = llvm.call @append_global(%header, %title) : (!llvm.ptr,i64) -> i64
    %hd = arith.subi %head_size, %title : i64
    %rulep = llvm.mlir.addressof @s_qf_rule : !llvm.ptr
    %head_rule = llvm.call @append_global(%rulep, %hd) : (!llvm.ptr,i64) -> i64
    %hr = llvm.call @append_char(%plus) : (i64) -> i64
    cf.br ^row(%zero : i64)
  ^row(%r: i64):
    %done = arith.cmpi uge, %r, %height : i64
    cf.cond_br %done, ^bottom, ^draw
  ^draw:
    %y = arith.addi %r, %three : i64
    %cup = llvm.call @emit_cup(%y, %x) : (i64,i64) -> i64
    %edge = llvm.call @append_char(%bar) : (i64) -> i64
    %id = arith.addi %first, %r : i64
    %has_entries = arith.cmpi ne, %count, %zero : i64
    %at_index = arith.cmpi eq, %id, %index : i64
    %selected = arith.andi %has_entries, %at_index : i1
    %mark = arith.select %selected, %marker, %space : i64
    %marked = llvm.call @append_char(%mark) : (i64) -> i64
    %start = llvm.load %bytes : !llvm.ptr -> i64
    cf.cond_br %has_entries, ^path, ^no_results
  ^no_results:
    %ep = llvm.mlir.addressof @s_qf_empty : !llvm.ptr
    %e = llvm.call @append_global(%ep, %five) : (!llvm.ptr,i64) -> i64
    cf.br ^end_row
  ^path:
    %off = llvm.call @load_u64(%offsets, %id) : (i64,i64) -> i64
    %record = arith.addi %paths, %off : i64
    %tag = llvm.call @load_byte(%record, %zero) : (i64,i64) -> i64
    %trash = arith.cmpi eq, %tag, %zero : i64
    cf.cond_br %trash, ^trash_label, ^path_label(%record : i64)
  ^trash_label:
    %alias = arith.addi %record, %one : i64
    %alias_len = llvm.call @strlen(%alias) : (i64) -> i64
    %alias_end = arith.addi %alias, %alias_len : i64
    %display = arith.addi %alias_end, %one : i64
    cf.br ^path_label(%display : i64)
  ^path_label(%name: i64):
    %len = llvm.call @strlen(%name) : (i64) -> i64
    %with_line = arith.cmpi ult, %id, %lcount : i64
    cf.cond_br %with_line, ^line, ^write_label(%zero : i64)
  ^line:
    %line_slot = arith.addi %id, %id : i64
    %ln = llvm.call @load_u64(%lines, %line_slot) : (i64,i64) -> i64
    cf.br ^write_label(%ln : i64)
  ^write_label(%number: i64):
    llvm.call @qf_append_label(%name, %len, %number, %inner) : (i64,i64,i64,i64) -> ()
    cf.br ^end_row
  ^end_row:
    %cells = llvm.call @finish_text_span(%start, %inner) : (i64,i64) -> i64
    %pad = arith.subi %inner, %cells : i64
    %tail = arith.addi %pad, %one : i64
    %ps = llvm.call @emit_spaces(%tail) : (i64) -> i64
    %right = llvm.call @append_char(%bar) : (i64) -> i64
    %nr = arith.addi %r, %one : i64
    cf.br ^row(%nr : i64)
  ^bottom:
    %by = arith.addi %height, %three : i64
    %bc = llvm.call @emit_cup(%by, %x) : (i64,i64) -> i64
    %bl = llvm.call @append_char(%plus) : (i64) -> i64
    %rule = arith.subi %width, %two : i64
    %bottom_rule = llvm.call @append_global(%rulep, %rule) : (!llvm.ptr,i64) -> i64
    %br = llvm.call @append_char(%plus) : (i64) -> i64
    cf.br ^out
  ^out:
    llvm.return %show : i1
  }
