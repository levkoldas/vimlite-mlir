// Tree-sitter's public C ABI on System V x86-64. TSNode, TSTreeCursor
// and TSInput are memory-class aggregates; TSPoint and TSParseOptions
// use integer registers. Byval/sret describe the actual C call boundary.
!ts_node = !llvm.struct<(array<4 x i32>, ptr, ptr)>
!ts_cursor = !llvm.struct<(ptr, ptr, array<3 x i32>)>
!ts_input = !llvm.struct<(ptr, ptr, i32, ptr)>
!ts_point = !llvm.struct<(i32, i32)>
!ts_edit = !llvm.struct<(i32, i32, i32, struct<(i32, i32)>, struct<(i32, i32)>, struct<(i32, i32)>)>
!ts_source = !llvm.struct<(ptr, i32, i64, i1)>

  llvm.func @tree_sitter_c() -> !llvm.ptr
  llvm.func @tree_sitter_lua() -> !llvm.ptr
  llvm.func @tree_sitter_markdown() -> !llvm.ptr
  llvm.func @dlopen(!llvm.ptr, i32) -> !llvm.ptr
  llvm.func @dlsym(!llvm.ptr, !llvm.ptr) -> !llvm.ptr
  llvm.func @dlclose(!llvm.ptr) -> i32

  llvm.func @ts_parser_new() -> !llvm.ptr
  llvm.func @ts_parser_delete(!llvm.ptr)
  llvm.func @ts_parser_reset(!llvm.ptr)
  llvm.func @ts_parser_set_language(!llvm.ptr, !llvm.ptr) -> (i1 {llvm.zeroext})
  llvm.func @ts_parser_parse_with_options(!llvm.ptr, !llvm.ptr, !llvm.ptr {llvm.byval = !ts_input, llvm.align = 8 : i64}, !llvm.ptr, !llvm.ptr) -> !llvm.ptr
  llvm.func @ts_tree_delete(!llvm.ptr)
  llvm.func @ts_tree_edit(!llvm.ptr, !llvm.ptr)
  llvm.func @ts_tree_root_node(!llvm.ptr {llvm.sret = !ts_node, llvm.align = 8 : i64}, !llvm.ptr)
  llvm.func @ts_language_symbol_count(!llvm.ptr) -> i32
  llvm.func @ts_language_symbol_name(!llvm.ptr, i16 {llvm.zeroext}) -> !llvm.ptr
  llvm.func @ts_language_symbol_type(!llvm.ptr, i16 {llvm.zeroext}) -> i32
  llvm.func @ts_language_field_id_for_name(!llvm.ptr, !llvm.ptr, i32) -> (i16 {llvm.zeroext})

  llvm.func @ts_tree_cursor_new(!llvm.ptr {llvm.sret = !ts_cursor, llvm.align = 8 : i64}, !llvm.ptr {llvm.byval = !ts_node, llvm.align = 8 : i64})
  llvm.func @ts_tree_cursor_reset(!llvm.ptr, !llvm.ptr {llvm.byval = !ts_node, llvm.align = 8 : i64})
  llvm.func @ts_tree_cursor_delete(!llvm.ptr)
  llvm.func @ts_tree_cursor_current_node(!llvm.ptr {llvm.sret = !ts_node, llvm.align = 8 : i64}, !llvm.ptr)
  llvm.func @ts_tree_cursor_current_field_id(!llvm.ptr) -> (i16 {llvm.zeroext})
  llvm.func @ts_tree_cursor_goto_first_child(!llvm.ptr) -> (i1 {llvm.zeroext})
  llvm.func @ts_tree_cursor_goto_first_child_for_byte(!llvm.ptr, i32) -> i64
  llvm.func @ts_tree_cursor_goto_next_sibling(!llvm.ptr) -> (i1 {llvm.zeroext})
  llvm.func @ts_tree_cursor_goto_parent(!llvm.ptr) -> (i1 {llvm.zeroext})
  llvm.func @ts_node_start_byte(!llvm.ptr {llvm.byval = !ts_node, llvm.align = 8 : i64}) -> i32
  llvm.func @ts_node_end_byte(!llvm.ptr {llvm.byval = !ts_node, llvm.align = 8 : i64}) -> i32
  llvm.func @ts_node_symbol(!llvm.ptr {llvm.byval = !ts_node, llvm.align = 8 : i64}) -> (i16 {llvm.zeroext})
  llvm.func @ts_node_child_count(!llvm.ptr {llvm.byval = !ts_node, llvm.align = 8 : i64}) -> i32
  llvm.func @ts_node_child(!llvm.ptr {llvm.sret = !ts_node, llvm.align = 8 : i64}, !llvm.ptr {llvm.byval = !ts_node, llvm.align = 8 : i64}, i32)

  llvm.mlir.global internal @g_ts_parser() : !llvm.ptr {
    %null = llvm.mlir.zero : !llvm.ptr
    llvm.return %null : !llvm.ptr
  }
  llvm.mlir.global internal @g_ts_tree() : !llvm.ptr {
    %null = llvm.mlir.zero : !llvm.ptr
    llvm.return %null : !llvm.ptr
  }
  llvm.mlir.global internal @g_ts_buffer(-1 : i64) : i64
  llvm.mlir.global internal @g_ts_grammar(0 : i64) : i64
  llvm.mlir.global internal @g_ts_ready(false) : i1
  llvm.mlir.global internal @g_ts_cursor() : !ts_cursor
  llvm.mlir.global internal @g_ts_cursor_live(false) : i1
  llvm.mlir.global internal @g_ts_rules(0 : i64) : i64
  llvm.mlir.global internal @g_ts_rules_cap(0 : i64) : i64
  llvm.mlir.global internal @g_ts_symbol_count(0 : i32) : i32
  llvm.mlir.global internal @g_ts_fields() : !llvm.array<5 x i16>
  llvm.mlir.global internal @g_ts_name_path(0 : i64) : i64
  llvm.mlir.global internal @g_ts_name_path_cap(0 : i64) : i64

  // Keys are the canonical names selected by file_language. A null language
  // for a populated slot is a negative lookup; handles with live grammars
  // remain loaded until process exit. Aliases share the same slot.
  llvm.mlir.global internal @g_ts_optional() : !llvm.array<11 x !llvm.struct<(i64, ptr)>> {
    %zero = llvm.mlir.zero : !llvm.array<11 x !llvm.struct<(i64, ptr)>>
    llvm.return %zero : !llvm.array<11 x !llvm.struct<(i64, ptr)>>
  }
  llvm.mlir.global internal constant @s_ts_symbol_format("tree_sitter_%s\00") : !llvm.array<15 x i8>
  // Grammar packages can ship only their SONAME, with the grammar ABI as
  // the major version and, in the upstream builds, a .0 minor version.
  llvm.mlir.global internal constant @s_ts_library_formats("libtree-sitter-%s.so\00libtree-sitter-%s.so.0\00libtree-sitter-%s.so.15\00libtree-sitter-%s.so.15.0\00libtree-sitter-%s.so.14\00libtree-sitter-%s.so.14.0\00libtree-sitter-%s.so.13\00libtree-sitter-%s.so.13.0\00/usr/lib/libtree-sitter-%s.so\00/usr/lib/x86_64-linux-gnu/libtree-sitter-%s.so\00/usr/local/lib/libtree-sitter-%s.so\00\00") : !llvm.array<308 x i8>

  llvm.func internal @syntax_load_grammar(%name: !llvm.ptr) -> !llvm.ptr {
    %size = arith.constant 128 : i64
    %flags = arith.constant 2 : i32 // RTLD_NOW | RTLD_LOCAL
    %null = llvm.mlir.zero : !llvm.ptr
    %symbol = llvm.alloca %size x i8 : (i64) -> !llvm.ptr
    %path = llvm.alloca %size x i8 : (i64) -> !llvm.ptr
    %symfmt = llvm.mlir.addressof @s_ts_symbol_format : !llvm.ptr
    %symn = llvm.call @snprintf(%symbol, %size, %symfmt, %name) vararg(!llvm.func<i32 (ptr, i64, ptr, ...)>) : (!llvm.ptr,i64,!llvm.ptr,!llvm.ptr) -> i32
    %formats = llvm.mlir.addressof @s_ts_library_formats : !llvm.ptr
    cf.br ^try(%formats : !llvm.ptr)
  ^try(%fmt: !llvm.ptr):
    %byte = llvm.load %fmt : !llvm.ptr -> i8
    %zero = arith.constant 0 : i8
    %end = arith.cmpi eq, %byte, %zero : i8
    cf.cond_br %end, ^out(%null : !llvm.ptr), ^open
  ^open:
    %pathn = llvm.call @snprintf(%path, %size, %fmt, %name) vararg(!llvm.func<i32 (ptr, i64, ptr, ...)>) : (!llvm.ptr,i64,!llvm.ptr,!llvm.ptr) -> i32
    %handle = llvm.call @dlopen(%path, %flags) : (!llvm.ptr,i32) -> !llvm.ptr
    %missing = llvm.icmp "eq" %handle, %null : !llvm.ptr
    cf.cond_br %missing, ^next, ^lookup
  ^lookup:
    %factory = llvm.call @dlsym(%handle, %symbol) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %absent = llvm.icmp "eq" %factory, %null : !llvm.ptr
    cf.cond_br %absent, ^close, ^make
  ^make:
    %lang = llvm.call %factory() : !llvm.ptr, () -> !llvm.ptr
    %empty = llvm.icmp "eq" %lang, %null : !llvm.ptr
    cf.cond_br %empty, ^close, ^out(%lang : !llvm.ptr)
  ^close:
    %closed = llvm.call @dlclose(%handle) : (!llvm.ptr) -> i32
    cf.br ^next
  ^next:
    %after = llvm.call @syntax_string_end(%fmt) : (!llvm.ptr) -> !llvm.ptr
    cf.br ^try(%after : !llvm.ptr)
  ^out(%result: !llvm.ptr):
    llvm.return %result : !llvm.ptr
  }

  llvm.func internal @syntax_language(%key: i64) -> !llvm.ptr {
    %c = llvm.mlir.addressof @s_lang_c : !llvm.ptr
    %lua = llvm.mlir.addressof @s_grammar_lua : !llvm.ptr
    %md = llvm.mlir.addressof @s_grammar_md : !llvm.ptr
    %name = llvm.inttoptr %key : i64 to !llvm.ptr
    %is_c = llvm.icmp "eq" %name, %c : !llvm.ptr
    cf.cond_br %is_c, ^c, ^check_lua
  ^check_lua:
    %is_lua = llvm.icmp "eq" %name, %lua : !llvm.ptr
    cf.cond_br %is_lua, ^lua, ^check_md
  ^check_md:
    %is_md = llvm.icmp "eq" %name, %md : !llvm.ptr
    cf.cond_br %is_md, ^md, ^optional
  ^c:
    %cl = llvm.call @tree_sitter_c() : () -> !llvm.ptr
    llvm.return %cl : !llvm.ptr
  ^lua:
    %ll = llvm.call @tree_sitter_lua() : () -> !llvm.ptr
    llvm.return %ll : !llvm.ptr
  ^md:
    %ml = llvm.call @tree_sitter_markdown() : () -> !llvm.ptr
    llvm.return %ml : !llvm.ptr
  ^optional:
    %cache = llvm.mlir.addressof @g_ts_optional : !llvm.ptr
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    cf.br ^scan(%zero : i64)
  ^scan(%i: i64):
    %entry = llvm.getelementptr %cache[%i] : (!llvm.ptr,i64) -> !llvm.ptr, !llvm.struct<(i64, ptr)>
    %saved = llvm.load %entry : !llvm.ptr -> i64
    %lp = llvm.getelementptr %entry[0, 1] : (!llvm.ptr) -> !llvm.ptr, !llvm.struct<(i64, ptr)>
    %same = arith.cmpi eq, %saved, %key : i64
    cf.cond_br %same, ^hit, ^check_empty
  ^hit:
    %cached = llvm.load %lp : !llvm.ptr -> !llvm.ptr
    llvm.return %cached : !llvm.ptr
  ^check_empty:
    %empty = arith.cmpi eq, %saved, %zero : i64
    %next = arith.addi %i, %one : i64
    cf.cond_br %empty, ^load, ^scan(%next : i64)
  ^load:
    %lang = llvm.call @syntax_load_grammar(%name) : (!llvm.ptr) -> !llvm.ptr
    llvm.store %key, %entry : i64, !llvm.ptr
    llvm.store %lang, %lp : !llvm.ptr, !llvm.ptr
    llvm.return %lang : !llvm.ptr
  }

  llvm.func internal @syntax_drop_cursor() {
    %livep = llvm.mlir.addressof @g_ts_cursor_live : !llvm.ptr
    %live = llvm.load %livep : !llvm.ptr -> i1
    cf.cond_br %live, ^drop, ^done
  ^drop:
    %cursor = llvm.mlir.addressof @g_ts_cursor : !llvm.ptr
    llvm.call @ts_tree_cursor_delete(%cursor) : (!llvm.ptr) -> ()
    %off = arith.constant false
    llvm.store %off, %livep : i1, !llvm.ptr
    cf.br ^done
  ^done:
    llvm.return
  }

  llvm.func internal @syntax_drop_tree() {
    %p = llvm.mlir.addressof @g_ts_tree : !llvm.ptr
    %tree = llvm.load %p : !llvm.ptr -> !llvm.ptr
    %null = llvm.mlir.zero : !llvm.ptr
    %exists = llvm.icmp "ne" %tree, %null : !llvm.ptr
    cf.cond_br %exists, ^drop, ^done
  ^drop:
    llvm.call @syntax_drop_cursor() : () -> ()
    llvm.call @ts_tree_delete(%tree) : (!llvm.ptr) -> ()
    llvm.store %null, %p : !llvm.ptr, !llvm.ptr
    cf.br ^done
  ^done:
    llvm.return
  }

  llvm.func internal @syntax_same_buffer(%buf: i64) -> i1 {
    %p = llvm.mlir.addressof @g_ts_buffer : !llvm.ptr
    %saved = llvm.load %p : !llvm.ptr -> i64
    %same = arith.cmpi eq, %saved, %buf : i64
    llvm.return %same : i1
  }

  llvm.func internal @syntax_forget_document() {
    %p = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %buf = llvm.load %p : !llvm.ptr -> i64
    llvm.call @syntax_forget_buffer(%buf) : (i64) -> ()
    llvm.return
  }

  llvm.func internal @syntax_forget_buffer(%buf: i64) {
    %same = llvm.call @syntax_same_buffer(%buf) : (i64) -> i1
    cf.cond_br %same, ^drop, ^done
  ^drop:
    llvm.call @syntax_drop_tree() : () -> ()
    cf.br ^done
  ^done:
    llvm.return
  }

  llvm.func @syntax_stop() -> i64 {
    %zero = arith.constant 0 : i64
    %null = llvm.mlir.zero : !llvm.ptr
    llvm.call @syntax_drop_tree() : () -> ()
    %p = llvm.mlir.addressof @g_ts_parser : !llvm.ptr
    %parser = llvm.load %p : !llvm.ptr -> !llvm.ptr
    %live = llvm.icmp "ne" %parser, %null : !llvm.ptr
    cf.cond_br %live, ^drop, ^out
  ^drop:
    llvm.call @ts_parser_delete(%parser) : (!llvm.ptr) -> ()
    llvm.store %null, %p : !llvm.ptr, !llvm.ptr
    %key = llvm.mlir.addressof @g_ts_grammar : !llvm.ptr
    llvm.store %zero, %key : i64, !llvm.ptr
    cf.br ^out
  ^out:
    llvm.return %zero : i64
  }

  llvm.func internal @syntax_continuation(%byte: i64) -> i1 {
    %mask = arith.constant 192 : i64
    %lead = arith.constant 128 : i64
    %bits = arith.andi %byte, %mask : i64
    %tail = arith.cmpi eq, %bits, %lead : i64
    llvm.return %tail : i1
  }

  llvm.func internal @syntax_point(%offset: i64) -> !ts_point {
    %row = llvm.call @pt_line_of_offset(%offset) : (i64) -> i64
    %first = llvm.call @pt_line_start(%row) : (i64) -> i64
    %column = arith.subi %offset, %first : i64
    %row32 = arith.trunci %row : i64 to i32
    %col32 = arith.trunci %column : i64 to i32
    %undef = llvm.mlir.undef : !ts_point
    %with_row = llvm.insertvalue %row32, %undef[0] : !ts_point
    %point = llvm.insertvalue %col32, %with_row[1] : !ts_point
    llvm.return %point : !ts_point
  }

  // Undo exchanges mappings, so both documents are available without copying
  // either one. Find the differing run from its two edges in vector blocks.
  llvm.func internal @syntax_equal_edge(%old: i64, %new: i64, %length: i64, %reverse: i1) -> i64 {
    %zero = arith.constant 0 : i64
    %width = arith.constant 16 : i64
    %one = arith.constant 1 : i64
    %backstep = arith.constant -16 : i64
    %backbyte = arith.constant -1 : i64
    %none = arith.constant 0 : i16
    %step = arith.select %reverse, %backstep, %width : i64
    %byte_step = arith.select %reverse, %backbyte, %one : i64
    %block_bias = arith.select %reverse, %backstep, %zero : i64
    %byte_bias = arith.select %reverse, %backbyte, %zero : i64
    cf.br ^chunks(%old, %new, %length : i64,i64,i64)
  ^chunks(%a: i64, %b: i64, %left: i64):
    %full = arith.cmpi uge, %left, %width : i64
    cf.cond_br %full, ^probe, ^tail(%a, %b, %left : i64,i64,i64)
  ^probe:
    %x = arith.addi %a, %block_bias : i64
    %y = arith.addi %b, %block_bias : i64
    %xp = llvm.inttoptr %x : i64 to !llvm.ptr
    %yp = llvm.inttoptr %y : i64 to !llvm.ptr
    %vx = llvm.load %xp {alignment = 1 : i64} : !llvm.ptr -> vector<16xi8>
    %vy = llvm.load %yp {alignment = 1 : i64} : !llvm.ptr -> vector<16xi8>
    %different = arith.cmpi ne, %vx, %vy : vector<16xi8>
    %mask = llvm.bitcast %different : vector<16xi1> to i16
    %same = arith.cmpi eq, %mask, %none : i16
    %next_a = arith.addi %a, %step : i64
    %next_b = arith.addi %b, %step : i64
    %rest = arith.subi %left, %width : i64
    cf.cond_br %same, ^chunks(%next_a, %next_b, %rest : i64,i64,i64), ^different
  ^different:
    %head = "llvm.intr.cttz"(%mask) <{is_zero_poison = true}> : (i16) -> i16
    %end = "llvm.intr.ctlz"(%mask) <{is_zero_poison = true}> : (i16) -> i16
    %equal = arith.select %reverse, %end, %head : i16
    %count = arith.extui %equal : i16 to i64
    %unmatched = arith.subi %left, %count : i64
    cf.br ^out(%unmatched : i64)
  ^tail(%p: i64, %q: i64, %n: i64):
    %done = arith.cmpi eq, %n, %zero : i64
    cf.cond_br %done, ^out(%n : i64), ^byte
  ^byte:
    %old_byte = llvm.call @load_byte(%p, %byte_bias) : (i64,i64) -> i64
    %new_byte = llvm.call @load_byte(%q, %byte_bias) : (i64,i64) -> i64
    %matches = arith.cmpi eq, %old_byte, %new_byte : i64
    %next_p = arith.addi %p, %byte_step : i64
    %next_q = arith.addi %q, %byte_step : i64
    %remaining = arith.subi %n, %one : i64
    cf.cond_br %matches, ^tail(%next_p, %next_q, %remaining : i64,i64,i64), ^out(%n : i64)
  ^out(%leftover: i64):
    %shared = arith.subi %length, %leftover : i64
    llvm.return %shared : i64
  }

  llvm.func internal @syntax_note_snapshot(%replacement: i64, %new_len: i64) {
    %null = llvm.mlir.zero : !llvm.ptr
    %bp = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %buf = llvm.load %bp : !llvm.ptr -> i64
    %same = llvm.call @syntax_same_buffer(%buf) : (i64) -> i1
    %tp = llvm.mlir.addressof @g_ts_tree : !llvm.ptr
    %tree = llvm.load %tp : !llvm.ptr -> !llvm.ptr
    %have = llvm.icmp "ne" %tree, %null : !llvm.ptr
    %reuse = arith.andi %same, %have : i1
    cf.cond_br %reuse, ^measure, ^done
  ^measure:
    %lp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %old_len = llvm.load %lp : !llvm.ptr -> i64
    %old = llvm.call @pt_borrow_text() : () -> i64
    %shared = arith.minui %old_len, %new_len : i64
    %forward = arith.constant false
    %prefix = llvm.call @syntax_equal_edge(%old, %replacement, %shared, %forward) : (i64,i64,i64,i1) -> i64
    %same_len = arith.cmpi eq, %old_len, %new_len : i64
    %complete = arith.cmpi eq, %prefix, %shared : i64
    %unchanged = arith.andi %same_len, %complete : i1
    cf.cond_br %unchanged, ^done, ^suffix
  ^suffix:
    %from_end = arith.constant true
    %old_eof = arith.addi %old, %old_len : i64
    %new_eof = arith.addi %replacement, %new_len : i64
    %available = arith.subi %shared, %prefix : i64
    %common_tail = llvm.call @syntax_equal_edge(%old_eof, %new_eof, %available, %from_end) : (i64,i64,i64,i1) -> i64
    %old_end = arith.subi %old_len, %common_tail : i64
    %new_end = arith.subi %new_len, %common_tail : i64
    %src = arith.addi %replacement, %prefix : i64
    %added = arith.subi %new_end, %prefix : i64
    llvm.call @syntax_note_splice(%prefix, %old_end, %src, %added, %old_len, %new_len) : (i64,i64,i64,i64,i64,i64) -> ()
    cf.br ^done
  ^done:
    llvm.return
  }

  // Called after the editor has reserved all storage, before the splice
  // mutates bytes or line offsets. No document snapshot or diff is needed.
  llvm.func internal @syntax_note_splice(%start: i64, %end: i64, %src: i64, %added: i64, %old_len: i64, %new_len: i64) {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %max = arith.constant 4294967295 : i64
    %null = llvm.mlir.zero : !llvm.ptr
    %bp = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %buf = llvm.load %bp : !llvm.ptr -> i64
    %same = llvm.call @syntax_same_buffer(%buf) : (i64) -> i1
    %tp = llvm.mlir.addressof @g_ts_tree : !llvm.ptr
    %tree = llvm.load %tp : !llvm.ptr -> !llvm.ptr
    %have = llvm.icmp "ne" %tree, %null : !llvm.ptr
    %reuse = arith.andi %same, %have : i1
    cf.cond_br %reuse, ^check_size, ^done
  ^check_size:
    %fits = arith.cmpi ule, %new_len, %max : i64
    %start_zero = arith.cmpi eq, %start, %zero : i64
    %end_eof = arith.cmpi eq, %end, %old_len : i64
    %whole = arith.andi %start_zero, %end_eof : i1
    %yes = arith.constant true
    %partial = arith.xori %whole, %yes : i1
    %can_edit = arith.andi %partial, %fits : i1
    cf.cond_br %can_edit, ^prepare, ^forget
  ^forget:
    llvm.call @syntax_drop_tree() : () -> ()
    cf.br ^done
  ^prepare:
    %base = llvm.call @pt_borrow_text() : () -> i64
    %inserts = arith.cmpi ne, %added, %zero : i64
    cf.cond_br %inserts, ^inserted_byte, ^suffix_byte
  ^inserted_byte:
    %first = llvm.call @load_byte(%src, %zero) : (i64,i64) -> i64
    %new_tail = llvm.call @syntax_continuation(%first) : (i64) -> i1
    cf.br ^start_boundary(%new_tail : i1)
  ^suffix_byte:
    %next = llvm.call @pt_byte_at(%end) : (i64) -> i64
    %suffix_tail = llvm.call @syntax_continuation(%next) : (i64) -> i1
    cf.br ^start_boundary(%suffix_tail : i1)
  ^start_boundary(%new_cont: i1):
    %old_byte = llvm.call @pt_byte_at(%start) : (i64) -> i64
    %old_cont = llvm.call @syntax_continuation(%old_byte) : (i64) -> i1
    %middle = arith.ori %old_cont, %new_cont : i1
    cf.br ^back(%start, %middle : i64,i1)
  ^back(%s: i64, %tail: i1):
    %not_first = arith.cmpi ne, %s, %zero : i64
    %extend = arith.andi %tail, %not_first : i1
    cf.cond_br %extend, ^previous, ^forward(%end : i64)
  ^previous:
    %prev = arith.subi %s, %one : i64
    %before = llvm.call @load_byte(%base, %prev) : (i64,i64) -> i64
    %more = llvm.call @syntax_continuation(%before) : (i64) -> i1
    cf.br ^back(%prev, %more : i64,i1)
  ^forward(%e: i64):
    %byte = llvm.call @pt_byte_at(%e) : (i64) -> i64
    %extend_end = llvm.call @syntax_continuation(%byte) : (i64) -> i1
    %next_end = arith.addi %e, %one : i64
    cf.cond_br %extend_end, ^forward(%next_end : i64), ^geometry
  ^geometry:
    %extent = arith.subi %e, %end : i64
    %insert_end = arith.addi %start, %added : i64
    %n = arith.addi %insert_end, %extent : i64
    %at = llvm.call @syntax_point(%start) : (i64) -> !ts_point
    %same_start = arith.cmpi eq, %s, %start : i64
    cf.cond_br %same_start, ^end_point(%at : !ts_point), ^widened_start
  ^widened_start:
    %first_point = llvm.call @syntax_point(%s) : (i64) -> !ts_point
    cf.br ^end_point(%first_point : !ts_point)
  ^end_point(%start_point: !ts_point):
    %same_end = arith.cmpi eq, %e, %start : i64
    cf.cond_br %same_end, ^scan_insert(%at : !ts_point), ^measure_end
  ^measure_end:
    %end_point = llvm.call @syntax_point(%e) : (i64) -> !ts_point
    cf.br ^scan_insert(%end_point : !ts_point)
  ^scan_insert(%old_point: !ts_point):
    %row = llvm.extractvalue %at[0] : !ts_point
    %col = llvm.extractvalue %at[1] : !ts_point
    %one32 = arith.constant 1 : i32
    %zero32 = arith.constant 0 : i32
    cf.cond_br %inserts, ^lf(%src, %added, %row, %col : i64,i64,i32,i32), ^edit(%zero, %row, %col : i64,i32,i32)
  ^lf(%text: i64, %left: i64, %r: i32, %c: i32):
    %found = llvm.call @find_lf(%text, %left) : (i64,i64) -> i64
    %more_lf = arith.cmpi ult, %found, %left : i64
    cf.cond_br %more_lf, ^next_line, ^edit(%left, %r, %c : i64,i32,i32)
  ^next_line:
    %consumed = arith.addi %found, %one : i64
    %rest = arith.subi %left, %consumed : i64
    %next_text = arith.addi %text, %consumed : i64
    %next_row = arith.addi %r, %one32 : i32
    cf.br ^lf(%next_text, %rest, %next_row, %zero32 : i64,i64,i32,i32)
  ^edit(%remaining: i64, %new_row: i32, %column: i32):
    %tail_bytes = arith.addi %remaining, %extent : i64
    %tail32 = arith.trunci %tail_bytes : i64 to i32
    %new_column = arith.addi %column, %tail32 : i32
    %s32 = arith.trunci %s : i64 to i32
    %e32 = arith.trunci %e : i64 to i32
    %n32 = arith.trunci %n : i64 to i32
    %slot = llvm.alloca %one x !ts_edit : (i64) -> !llvm.ptr
    %undef = llvm.mlir.undef : !ts_edit
    %b0 = llvm.insertvalue %s32, %undef[0] : !ts_edit
    %b1 = llvm.insertvalue %e32, %b0[1] : !ts_edit
    %b2 = llvm.insertvalue %n32, %b1[2] : !ts_edit
    %p0 = llvm.insertvalue %start_point, %b2[3] : !ts_edit
    %p1 = llvm.insertvalue %old_point, %p0[4] : !ts_edit
    %p2 = llvm.insertvalue %new_row, %p1[5, 0] : !ts_edit
    %record = llvm.insertvalue %new_column, %p2[5, 1] : !ts_edit
    llvm.store %record, %slot : !ts_edit, !llvm.ptr
    llvm.call @syntax_drop_cursor() : () -> ()
    llvm.call @ts_tree_edit(%tree, %slot) : (!llvm.ptr,!llvm.ptr) -> ()
    cf.br ^done
  ^done:
    llvm.return
  }

  // Low three bits: color. Bit 3: leaf only. Bits 4..6: name target
  // (function, member, method, unfielded). Bit 7: identifier.
  llvm.mlir.global internal constant @s_ts_directives("#include\00#define\00#if\00#ifdef\00#ifndef\00#endif\00#else\00#elif\00#elifdef\00#elifndef\00preproc_directive\00#undef\00#pragma\00command_name\00\00") : !llvm.array<121 x i8>
  llvm.mlir.global internal constant @s_ts_strings("string\00string_literal\00char_literal\00system_lib_string\00raw_string_literal\00interpreted_string_literal\00template_string\00fenced_code_block\00indented_code_block\00code_span\00string_content\00\00") : !llvm.array<179 x i8>
  llvm.mlir.global internal constant @s_ts_comments("comment\00line_comment\00block_comment\00hash_bang_line\00\00") : !llvm.array<51 x i8>
  llvm.mlir.global internal constant @s_ts_constants("number\00number_literal\00integer_literal\00float_literal\00integer\00float\00true\00false\00null\00nil\00none\00None\00True\00False\00boolean\00null_literal\00escape_sequence\00\00") : !llvm.array<145 x i8>
  llvm.mlir.global internal constant @s_ts_types("primitive_type\00type_identifier\00builtin_type\00int\00char\00void\00short\00long\00double\00unsigned\00signed\00bool\00type\00link_destination\00uri_autolink\00\00") : !llvm.array<133 x i8>
  llvm.mlir.global internal constant @s_ts_headings("atx_heading\00setext_heading\00\00") : !llvm.array<28 x i8>
  llvm.mlir.global internal constant @s_ts_keywords("defined\00thread_local\00constexpr\00_Atomic\00_Noreturn\00noreturn\00_Alignas\00alignas\00_Alignof\00_alignof\00alignof\00_Generic\00if\00else\00for\00while\00do\00switch\00case\00default\00break\00break_statement\00continue\00return\00goto\00struct\00union\00enum\00typedef\00sizeof\00extern\00static\00const\00volatile\00inline\00register\00auto\00restrict\00local\00function\00end\00then\00elseif\00repeat\00until\00in\00and\00or\00not\00def\00class\00import\00from\00as\00try\00except\00finally\00with\00yield\00lambda\00pass\00raise\00fn\00let\00mut\00pub\00impl\00trait\00match\00use\00mod\00where\00async\00await\00func\00package\00defer\00chan\00select\00var\00new\00export\00set\00endif\00endfor\00endwhile\00endfunction\00\00") : !llvm.array<560 x i8>
  llvm.mlir.global internal constant @s_ts_functions("function_declarator\00function_declaration\00function_definition\00function_item\00method_declaration\00call_expression\00function_call\00preproc_function_def\00\00") : !llvm.array<146 x i8>
  llvm.mlir.global internal constant @s_ts_members("field_expression\00dot_index_expression\00\00") : !llvm.array<39 x i8>
  llvm.mlir.global internal constant @s_ts_methods("method_index_expression\00\00") : !llvm.array<25 x i8>
  llvm.mlir.global internal constant @s_ts_grouped("parenthesized_declarator\00parenthesized_expression\00attributed_declarator\00\00") : !llvm.array<73 x i8>
  llvm.mlir.global internal constant @s_ts_identifiers("identifier\00field_identifier\00\00") : !llvm.array<29 x i8>
  llvm.mlir.global internal constant @s_ts_codes("\01\02\03\04\05\06\09\10\20\30\40\80") : !llvm.array<12 x i8>
  llvm.mlir.global internal constant @s_ts_field_names("name\00declarator\00function\00field\00method\00\00") : !llvm.array<39 x i8>
  llvm.mlir.global internal constant @s_ts_float("float\00") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @s_ts_groups() : !llvm.array<12 x !llvm.ptr> {
    %a = llvm.mlir.addressof @s_ts_directives : !llvm.ptr
    %b = llvm.mlir.addressof @s_ts_strings : !llvm.ptr
    %c = llvm.mlir.addressof @s_ts_comments : !llvm.ptr
    %d = llvm.mlir.addressof @s_ts_constants : !llvm.ptr
    %e = llvm.mlir.addressof @s_ts_types : !llvm.ptr
    %f = llvm.mlir.addressof @s_ts_headings : !llvm.ptr
    %g = llvm.mlir.addressof @s_ts_keywords : !llvm.ptr
    %h = llvm.mlir.addressof @s_ts_functions : !llvm.ptr
    %i = llvm.mlir.addressof @s_ts_members : !llvm.ptr
    %j = llvm.mlir.addressof @s_ts_methods : !llvm.ptr
    %k = llvm.mlir.addressof @s_ts_grouped : !llvm.ptr
    %l = llvm.mlir.addressof @s_ts_identifiers : !llvm.ptr
    %u = llvm.mlir.undef : !llvm.array<12 x !llvm.ptr>
    %p0 = llvm.insertvalue %a, %u[0] : !llvm.array<12 x !llvm.ptr>
    %p1 = llvm.insertvalue %b, %p0[1] : !llvm.array<12 x !llvm.ptr>
    %p2 = llvm.insertvalue %c, %p1[2] : !llvm.array<12 x !llvm.ptr>
    %p3 = llvm.insertvalue %d, %p2[3] : !llvm.array<12 x !llvm.ptr>
    %p4 = llvm.insertvalue %e, %p3[4] : !llvm.array<12 x !llvm.ptr>
    %p5 = llvm.insertvalue %f, %p4[5] : !llvm.array<12 x !llvm.ptr>
    %p6 = llvm.insertvalue %g, %p5[6] : !llvm.array<12 x !llvm.ptr>
    %p7 = llvm.insertvalue %h, %p6[7] : !llvm.array<12 x !llvm.ptr>
    %p8 = llvm.insertvalue %i, %p7[8] : !llvm.array<12 x !llvm.ptr>
    %p9 = llvm.insertvalue %j, %p8[9] : !llvm.array<12 x !llvm.ptr>
    %p10 = llvm.insertvalue %k, %p9[10] : !llvm.array<12 x !llvm.ptr>
    %p11 = llvm.insertvalue %l, %p10[11] : !llvm.array<12 x !llvm.ptr>
    llvm.return %p11 : !llvm.array<12 x !llvm.ptr>
  }

  llvm.func internal @syntax_string_end(%str: !llvm.ptr) -> !llvm.ptr {
    %addr = llvm.ptrtoint %str : !llvm.ptr to i64
    %n = llvm.call @strlen(%addr) : (i64) -> i64
    %one = arith.constant 1 : i64
    %skip = arith.addi %n, %one : i64
    %end = llvm.getelementptr %str[%skip] : (!llvm.ptr,i64) -> !llvm.ptr, i8
    llvm.return %end : !llvm.ptr
  }

  llvm.func internal @syntax_symbol_rule(%lang: !llvm.ptr, %symbol: i16) -> i8 {
    %zero = arith.constant 0 : i8
    %null = llvm.mlir.zero : !llvm.ptr
    %name = llvm.call @ts_language_symbol_name(%lang, %symbol) {arg_attrs = [{}, {llvm.zeroext}]} : (!llvm.ptr,i16) -> !llvm.ptr
    %exists = llvm.icmp "ne" %name, %null : !llvm.ptr
    cf.cond_br %exists, ^check_float, ^out(%zero : i8)
  ^check_float:
    %float = llvm.mlir.addressof @s_ts_float : !llvm.ptr
    %cmp = llvm.call @strcmp(%name, %float) : (!llvm.ptr,!llvm.ptr) -> i32
    %z32 = arith.constant 0 : i32
    %is_float = arith.cmpi eq, %cmp, %z32 : i32
    cf.cond_br %is_float, ^float_style, ^setup
  ^float_style:
    %kind = llvm.call @ts_language_symbol_type(%lang, %symbol) {arg_attrs = [{}, {llvm.zeroext}]} : (!llvm.ptr,i16) -> i32
    %anonymous = arith.constant 1 : i32
    %is_type = arith.cmpi eq, %kind, %anonymous : i32
    %cyan = arith.constant 5 : i8
    %yellow = arith.constant 4 : i8
    %float_rule = arith.select %is_type, %cyan, %yellow : i8
    cf.br ^out(%float_rule : i8)
  ^setup:
    %groups = llvm.mlir.addressof @s_ts_groups : !llvm.ptr
    %start = arith.constant 0 : i64
    %last = arith.constant 12 : i64
    %one = arith.constant 1 : i64
    cf.br ^group(%start : i64)
  ^group(%i: i64):
    %end = arith.cmpi eq, %i, %last : i64
    cf.cond_br %end, ^out(%zero : i8), ^load
  ^load:
    %p = llvm.getelementptr %groups[%i] : (!llvm.ptr,i64) -> !llvm.ptr, !llvm.ptr
    %first = llvm.load %p : !llvm.ptr -> !llvm.ptr
    cf.br ^word(%first : !llvm.ptr)
  ^word(%at: !llvm.ptr):
    %byte = llvm.load %at : !llvm.ptr -> i8
    %empty = arith.cmpi eq, %byte, %zero : i8
    cf.cond_br %empty, ^advance, ^compare
  ^advance:
    %next = arith.addi %i, %one : i64
    cf.br ^group(%next : i64)
  ^compare:
    %diff = llvm.call @strcmp(%name, %at) : (!llvm.ptr,!llvm.ptr) -> i32
    %same = arith.cmpi eq, %diff, %z32 : i32
    cf.cond_br %same, ^match, ^skip
  ^skip:
    %after = llvm.call @syntax_string_end(%at) : (!llvm.ptr) -> !llvm.ptr
    cf.br ^word(%after : !llvm.ptr)
  ^match:
    %codes = llvm.mlir.addressof @s_ts_codes : !llvm.ptr
    %rp = llvm.getelementptr %codes[%i] : (!llvm.ptr,i64) -> !llvm.ptr, i8
    %rule = llvm.load %rp : !llvm.ptr -> i8
    cf.br ^out(%rule : i8)
  ^out(%result: i8):
    llvm.return %result : i8
  }

  // Resolve node rules once per selected grammar, not per visible node.
  llvm.func internal @syntax_classify(%lang: !llvm.ptr) -> i64 {
    %z = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %five = arith.constant 5 : i64
    %count = llvm.call @ts_language_symbol_count(%lang) : (!llvm.ptr) -> i32
    %count64 = arith.extui %count : i32 to i64
    %rules = llvm.mlir.addressof @g_ts_rules : !llvm.ptr
    %cap = llvm.mlir.addressof @g_ts_rules_cap : !llvm.ptr
    %r = llvm.call @ensure_mapping(%rules, %cap, %count64) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %failed = arith.cmpi slt, %r, %z : i64
    cf.cond_br %failed, ^out(%r : i64), ^fields
  ^fields:
    %fields = llvm.mlir.addressof @g_ts_fields : !llvm.ptr
    %names = llvm.mlir.addressof @s_ts_field_names : !llvm.ptr
    cf.br ^field(%z, %names : i64,!llvm.ptr)
  ^field(%f: i64, %name: !llvm.ptr):
    %str = llvm.ptrtoint %name : !llvm.ptr to i64
    %size = llvm.call @strlen(%str) : (i64) -> i64
    %length = arith.trunci %size : i64 to i32
    %id = llvm.call @ts_language_field_id_for_name(%lang, %name, %length) {res_attrs = [{llvm.zeroext}]} : (!llvm.ptr,!llvm.ptr,i32) -> i16
    %fp = llvm.getelementptr %fields[%f] : (!llvm.ptr,i64) -> !llvm.ptr, i16
    llvm.store %id, %fp : i16, !llvm.ptr
    %nf = arith.addi %f, %one : i64
    %last = arith.cmpi eq, %nf, %five : i64
    cf.cond_br %last, ^ready, ^next_field
  ^next_field:
    %next = llvm.call @syntax_string_end(%name) : (!llvm.ptr) -> !llvm.ptr
    cf.br ^field(%nf, %next : i64,!llvm.ptr)
  ^ready:
    %base = llvm.load %rules : !llvm.ptr -> i64
    %table = llvm.inttoptr %base : i64 to !llvm.ptr
    cf.br ^symbols(%z : i64)
  ^symbols(%s: i64):
    %end = arith.cmpi eq, %s, %count64 : i64
    cf.cond_br %end, ^publish, ^set
  ^set:
    %symbol = arith.trunci %s : i64 to i16
    %rule = llvm.call @syntax_symbol_rule(%lang, %symbol) : (!llvm.ptr,i16) -> i8
    %slot = llvm.getelementptr %table[%s] : (!llvm.ptr,i64) -> !llvm.ptr, i8
    llvm.store %rule, %slot : i8, !llvm.ptr
    %next_symbol = arith.addi %s, %one : i64
    cf.br ^symbols(%next_symbol : i64)
  ^publish:
    %np = llvm.mlir.addressof @g_ts_symbol_count : !llvm.ptr
    llvm.store %count, %np : i32, !llvm.ptr
    cf.br ^out(%z : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  llvm.func internal @syntax_budget_expired(%deadline: i64) -> i1 {
    %now = llvm.call @monotonic_millis() : () -> i64
    %zero = arith.constant 0 : i64
    %clock_failed = arith.cmpi slt, %now, %zero : i64
    %late = arith.cmpi sge, %now, %deadline : i64
    %stop = arith.ori %clock_failed, %late : i1
    llvm.return %stop : i1
  }

  llvm.func internal @syntax_source_expired(%source: !llvm.ptr) -> (i1 {llvm.zeroext}) {
    %stop_p = llvm.getelementptr %source[0, 3] : (!llvm.ptr) -> !llvm.ptr, !ts_source
    %stop = llvm.load %stop_p : !llvm.ptr -> i1
    cf.cond_br %stop, ^out(%stop : i1), ^check
  ^check:
    %deadline_p = llvm.getelementptr %source[0, 2] : (!llvm.ptr) -> !llvm.ptr, !ts_source
    %deadline = llvm.load %deadline_p : !llvm.ptr -> i64
    %expired = llvm.call @syntax_budget_expired(%deadline) : (i64) -> i1
    llvm.store %expired, %stop_p : i1, !llvm.ptr
    cf.br ^out(%expired : i1)
  ^out(%result: i1):
    llvm.return %result : i1
  }

  llvm.func internal @syntax_parse_progress(%state: !llvm.ptr) -> (i1 {llvm.zeroext}) {
    // TSParseState's first field is TSParseOptions.payload.
    %source = llvm.load %state : !llvm.ptr -> !llvm.ptr
    %stop = llvm.call @syntax_source_expired(%source) : (!llvm.ptr) -> i1
    llvm.return %stop : i1
  }

  // Borrow contiguous editor bytes. Chunk boundaries also check the deadline
  // when a lexer has not returned control yet (e.g. a long string or comment).
  llvm.func internal @syntax_input_read(%source: !llvm.ptr, %offset: i32, %point: i64, %bytes: !llvm.ptr) -> !llvm.ptr {
    %zero = arith.constant 0 : i32
    %lp = llvm.getelementptr %source[0, 1] : (!llvm.ptr) -> !llvm.ptr, !ts_source
    %len = llvm.load %lp : !llvm.ptr -> i32
    %eof = arith.cmpi uge, %offset, %len : i32
    cf.cond_br %eof, ^stop, ^budget
  ^budget:
    %expired = llvm.call @syntax_source_expired(%source) : (!llvm.ptr) -> i1
    cf.cond_br %expired, ^stop, ^prepare
  ^prepare:
    %base = llvm.load %source : !llvm.ptr -> !llvm.ptr
    %base64 = llvm.ptrtoint %base : !llvm.ptr to i64
    %i = arith.extui %offset : i32 to i64
    %start = llvm.getelementptr %base[%i] : (!llvm.ptr,i64) -> !llvm.ptr, i8
    %left = arith.subi %len, %offset : i32
    %chunk = arith.constant 16384 : i32
    %small = arith.cmpi ule, %left, %chunk : i32
    cf.cond_br %small, ^input(%left : i32), ^check_chunk
  ^check_chunk:
    %after = arith.addi %offset, %chunk : i32
    %one = arith.constant 1 : i32
    %three = arith.constant 3 : i32
    cf.br ^boundary(%after, %three : i32,i32)
  ^boundary(%e: i32, %tries: i32):
    %j = arith.extui %e : i32 to i64
    %byte = llvm.call @load_byte(%base64, %j) : (i64,i64) -> i64
    %cont = llvm.call @syntax_continuation(%byte) : (i64) -> i1
    %have = arith.cmpi ne, %tries, %zero : i32
    %more = arith.andi %cont, %have : i1
    %prev = arith.subi %e, %one : i32
    %rest = arith.subi %tries, %one : i32
    %take = arith.subi %e, %offset : i32
    cf.cond_br %more, ^boundary(%prev, %rest : i32,i32), ^input(%take : i32)
  ^input(%n: i32):
    llvm.store %n, %bytes : i32, !llvm.ptr
    llvm.return %start : !llvm.ptr
  ^stop:
    llvm.store %zero, %bytes : i32, !llvm.ptr
    %null = llvm.mlir.zero : !llvm.ptr
    llvm.return %null : !llvm.ptr
  }

  llvm.func internal @syntax_parse(%parser: !llvm.ptr, %len: i32, %deadline: i64) -> i64 {
    %one = arith.constant 1 : i64
    %null = llvm.mlir.zero : !llvm.ptr
    %zero = arith.constant 0 : i32
    %off = arith.constant false
    %oldp = llvm.mlir.addressof @g_ts_tree : !llvm.ptr
    %old = llvm.load %oldp : !llvm.ptr -> !llvm.ptr
    %addr = llvm.call @pt_borrow_text() : () -> i64
    %base = llvm.inttoptr %addr : i64 to !llvm.ptr
    %source = llvm.alloca %one x !ts_source : (i64) -> !llvm.ptr
    %su = llvm.mlir.undef : !ts_source
    %s0 = llvm.insertvalue %base, %su[0] : !ts_source
    %s1 = llvm.insertvalue %len, %s0[1] : !ts_source
    %s2 = llvm.insertvalue %deadline, %s1[2] : !ts_source
    %s3 = llvm.insertvalue %off, %s2[3] : !ts_source
    llvm.store %s3, %source : !ts_source, !llvm.ptr
    %input = llvm.alloca %one x !ts_input : (i64) -> !llvm.ptr
    %read = llvm.mlir.addressof @syntax_input_read : !llvm.ptr
    %progress = llvm.mlir.addressof @syntax_parse_progress : !llvm.ptr
    %iu = llvm.mlir.undef : !ts_input
    %i0 = llvm.insertvalue %source, %iu[0] : !ts_input
    %i1 = llvm.insertvalue %read, %i0[1] : !ts_input
    %i2 = llvm.insertvalue %zero, %i1[2] : !ts_input
    %i3 = llvm.insertvalue %null, %i2[3] : !ts_input
    llvm.store %i3, %input : !ts_input, !llvm.ptr
    %tree = llvm.call @ts_parser_parse_with_options(%parser, %old, %input, %source, %progress) {arg_attrs = [{}, {}, {llvm.byval = !ts_input, llvm.align = 8 : i64}, {}, {}]} : (!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %late = llvm.call @syntax_source_expired(%source) : (!llvm.ptr) -> i1
    %missing = llvm.icmp "eq" %tree, %null : !llvm.ptr
    cf.cond_br %late, ^timeout, ^check
  ^timeout:
    cf.cond_br %missing, ^cancel, ^discard
  ^discard:
    llvm.call @ts_tree_delete(%tree) : (!llvm.ptr) -> ()
    cf.br ^cancel
  ^cancel:
    llvm.call @ts_parser_reset(%parser) : (!llvm.ptr) -> ()
    %expired = arith.constant -110 : i64
    llvm.return %expired : i64
  ^check:
    cf.cond_br %missing, ^failed, ^publish
  ^failed:
    llvm.call @ts_parser_reset(%parser) : (!llvm.ptr) -> ()
    llvm.call @syntax_drop_tree() : () -> ()
    %eio = arith.constant -5 : i64
    llvm.return %eio : i64
  ^publish:
    llvm.call @syntax_drop_tree() : () -> ()
    llvm.store %tree, %oldp : !llvm.ptr, !llvm.ptr
    %ok = arith.constant 0 : i64
    llvm.return %ok : i64
  }

  llvm.func internal @syntax_name_child(%cursor: !llvm.ptr, %target: i8) -> i1 {
    %zero = arith.constant 0 : i16
    %field = llvm.call @ts_tree_cursor_current_field_id(%cursor) {res_attrs = [{llvm.zeroext}]} : (!llvm.ptr) -> i16
    %empty = arith.cmpi eq, %field, %zero : i16
    cf.switch %target : i8, [
      default: ^no,
      16: ^qualified,
      32: ^member,
      48: ^method,
      64: ^out(%empty : i1)
    ]
  ^qualified:
    %fields = llvm.mlir.addressof @g_ts_fields : !llvm.ptr
    %name = llvm.load %fields : !llvm.ptr -> i16
    %dp = llvm.getelementptr %fields[1] : (!llvm.ptr) -> !llvm.ptr, i16
    %decl = llvm.load %dp : !llvm.ptr -> i16
    %fp = llvm.getelementptr %fields[2] : (!llvm.ptr) -> !llvm.ptr, i16
    %fun = llvm.load %fp : !llvm.ptr -> i16
    %a = arith.cmpi eq, %field, %name : i16
    %b = arith.cmpi eq, %field, %decl : i16
    %c = arith.cmpi eq, %field, %fun : i16
    %ab = arith.ori %a, %b : i1
    %any = arith.ori %ab, %c : i1
    cf.br ^present(%any : i1)
  ^member:
    %member_id = arith.constant 3 : i64
    cf.br ^single(%member_id : i64)
  ^method:
    %method_id = arith.constant 4 : i64
    cf.br ^single(%method_id : i64)
  ^single(%index: i64):
    %base = llvm.mlir.addressof @g_ts_fields : !llvm.ptr
    %slot = llvm.getelementptr %base[%index] : (!llvm.ptr,i64) -> !llvm.ptr, i16
    %id = llvm.load %slot : !llvm.ptr -> i16
    %match = arith.cmpi eq, %field, %id : i16
    cf.br ^present(%match : i1)
  ^present(%matched: i1):
    %yes = arith.constant true
    %has_field = arith.xori %empty, %yes : i1
    %named = arith.andi %matched, %has_field : i1
    cf.br ^out(%named : i1)
  ^no:
    %off = arith.constant false
    cf.br ^out(%off : i1)
  ^out(%result: i1):
    llvm.return %result : i1
  }

  llvm.func internal @syntax_rule_for_node(%node: !llvm.ptr, %count: i32, %table: !llvm.ptr) -> i8 {
    %sym16 = llvm.call @ts_node_symbol(%node) {arg_attrs = [{llvm.byval = !ts_node, llvm.align = 8 : i64}], res_attrs = [{llvm.zeroext}]} : (!llvm.ptr) -> i16
    %symbol = arith.extui %sym16 : i16 to i32
    // Tree-sitter's built-in ERROR symbol is outside the grammar's table.
    %in_range = arith.cmpi ult, %symbol, %count : i32
    cf.cond_br %in_range, ^load, ^unstyled
  ^load:
    %i = arith.extui %sym16 : i16 to i64
    %p = llvm.getelementptr %table[%i] : (!llvm.ptr,i64) -> !llvm.ptr, i8
    %r = llvm.load %p : !llvm.ptr -> i8
    llvm.return %r : i8
  ^unstyled:
    %zero = arith.constant 0 : i8
    llvm.return %zero : i8
  }

  llvm.func internal @syntax_seek_child(%cursor: !llvm.ptr, %node: !llvm.ptr, %count: i32, %start: i32) -> i1 {
    %zero = arith.constant 0 : i64
    %next = llvm.call @ts_tree_cursor_goto_first_child_for_byte(%cursor, %start) : (!llvm.ptr,i32) -> i64
    %found = arith.cmpi sge, %next, %zero : i64
    cf.cond_br %found, ^out(%found : i1), ^fallback
  ^fallback:
    // A seek into trailing trivia of a hidden grammar node can fail. Find
    // the next visible child without traversing all preceding siblings.
    %one = arith.constant 1 : i32
    %z32 = arith.constant 0 : i32
    %one64 = arith.constant 1 : i64
    %child = llvm.alloca %one64 x !ts_node : (i64) -> !llvm.ptr
    cf.br ^search(%z32, %count : i32,i32)
  ^search(%lo: i32, %hi: i32):
    %done = arith.cmpi eq, %lo, %hi : i32
    cf.cond_br %done, ^scan(%lo : i32), ^probe
  ^probe:
    %delta = arith.subi %hi, %lo : i32
    %half = arith.shrui %delta, %one : i32
    %mid = arith.addi %lo, %half : i32
    llvm.call @ts_node_child(%child, %node, %mid) {arg_attrs = [{llvm.sret = !ts_node, llvm.align = 8 : i64}, {llvm.byval = !ts_node, llvm.align = 8 : i64}, {}]} : (!llvm.ptr,!llvm.ptr,i32) -> ()
    %end = llvm.call @ts_node_end_byte(%child) {arg_attrs = [{llvm.byval = !ts_node, llvm.align = 8 : i64}]} : (!llvm.ptr) -> i32
    %before = arith.cmpi ule, %end, %start : i32
    %after = arith.addi %mid, %one : i32
    %nlo = arith.select %before, %after, %lo : i32
    %nhi = arith.select %before, %hi, %mid : i32
    cf.br ^search(%nlo, %nhi : i32,i32)
  ^scan(%i: i32):
    %inside = arith.cmpi ult, %i, %count : i32
    cf.cond_br %inside, ^candidate, ^out(%inside : i1)
  ^candidate:
    llvm.call @ts_node_child(%child, %node, %i) {arg_attrs = [{llvm.sret = !ts_node, llvm.align = 8 : i64}, {llvm.byval = !ts_node, llvm.align = 8 : i64}, {}]} : (!llvm.ptr,!llvm.ptr,i32) -> ()
    %cs = llvm.call @ts_node_start_byte(%child) {arg_attrs = [{llvm.byval = !ts_node, llvm.align = 8 : i64}]} : (!llvm.ptr) -> i32
    %ce = llvm.call @ts_node_end_byte(%child) {arg_attrs = [{llvm.byval = !ts_node, llvm.align = 8 : i64}]} : (!llvm.ptr) -> i32
    %nonempty = arith.cmpi ult, %cs, %ce : i32
    %advance = arith.addi %i, %one : i32
    cf.cond_br %nonempty, ^seek, ^scan(%advance : i32)
  ^seek:
    %at = llvm.call @ts_tree_cursor_goto_first_child_for_byte(%cursor, %cs) : (!llvm.ptr,i32) -> i64
    %ok = arith.cmpi sge, %at, %zero : i64
    cf.br ^out(%ok : i1)
  ^out(%result: i1):
    llvm.return %result : i1
  }

  llvm.func internal @syntax_save_span(%i: i64, %start: i32, %end: i32, %style: i8) -> i64 {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %stride = arith.constant 12 : i64
    %next = arith.addi %i, %one : i64
    %need = arith.muli %next, %stride : i64
    %sp = llvm.mlir.addressof @g_hl_spans : !llvm.ptr
    %cp = llvm.mlir.addressof @g_hl_cap : !llvm.ptr
    %r = llvm.call @ensure_mapping(%sp, %cp, %need) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %failed = arith.cmpi slt, %r, %zero : i64
    cf.cond_br %failed, ^out(%r : i64), ^save
  ^save:
    %addr = llvm.load %sp : !llvm.ptr -> i64
    %table = llvm.inttoptr %addr : i64 to !llvm.ptr
    %record = llvm.getelementptr %table[%i] : (!llvm.ptr,i64) -> !llvm.ptr, !llvm.struct<(i32,i32,i32)>
    %ep = llvm.getelementptr %record[0, 1] : (!llvm.ptr) -> !llvm.ptr, !llvm.struct<(i32,i32,i32)>
    %stylep = llvm.getelementptr %record[0, 2] : (!llvm.ptr) -> !llvm.ptr, !llvm.struct<(i32,i32,i32)>
    %color = arith.extui %style : i8 to i32
    llvm.store %start, %record : i32, !llvm.ptr
    llvm.store %end, %ep : i32, !llvm.ptr
    llvm.store %color, %stylep : i32, !llvm.ptr
    cf.br ^out(%next : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  // Depth-first within one visible byte range. A styled parent absorbs its
  // children; clipping keeps spans disjoint when a parent crosses a closed fold.
  llvm.func internal @syntax_walk(%tree: !llvm.ptr, %from: i32, %to: i32, %initial: i64, %deadline: i64) -> i64 {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %mask = arith.constant 255 : i64
    %timed_out = arith.constant -110 : i64
    %z8 = arith.constant 0 : i8
    %z32 = arith.constant 0 : i32
    %root = llvm.alloca %one x !ts_node : (i64) -> !llvm.ptr
    %node = llvm.alloca %one x !ts_node : (i64) -> !llvm.ptr
    %cursor = llvm.mlir.addressof @g_ts_cursor : !llvm.ptr
    %livep = llvm.mlir.addressof @g_ts_cursor_live : !llvm.ptr
    %live = llvm.load %livep : !llvm.ptr -> i1
    %tablep = llvm.mlir.addressof @g_ts_rules : !llvm.ptr
    %addr = llvm.load %tablep : !llvm.ptr -> i64
    %table = llvm.inttoptr %addr : i64 to !llvm.ptr
    %symbolsp = llvm.mlir.addressof @g_ts_symbol_count : !llvm.ptr
    %symbols = llvm.load %symbolsp : !llvm.ptr -> i32
    %pathp = llvm.mlir.addressof @g_ts_name_path : !llvm.ptr
    %capacity = llvm.mlir.addressof @g_ts_name_path_cap : !llvm.ptr
    llvm.call @ts_tree_root_node(%root, %tree) {arg_attrs = [{llvm.sret = !ts_node, llvm.align = 8 : i64}, {}]} : (!llvm.ptr,!llvm.ptr) -> ()
    cf.cond_br %live, ^reset, ^new
  ^reset:
    llvm.call @ts_tree_cursor_reset(%cursor, %root) {arg_attrs = [{}, {llvm.byval = !ts_node, llvm.align = 8 : i64}]} : (!llvm.ptr,!llvm.ptr) -> ()
    cf.br ^visit(%zero, %initial, %zero : i64,i64,i64)
  ^new:
    llvm.call @ts_tree_cursor_new(%cursor, %root) {arg_attrs = [{llvm.sret = !ts_cursor, llvm.align = 8 : i64}, {llvm.byval = !ts_node, llvm.align = 8 : i64}]} : (!llvm.ptr,!llvm.ptr) -> ()
    %on = arith.constant true
    llvm.store %on, %livep : i1, !llvm.ptr
    cf.br ^visit(%zero, %initial, %zero : i64,i64,i64)
  ^visit(%depth: i64, %count: i64, %tick: i64):
    %sample = arith.andi %tick, %mask : i64
    %check = arith.cmpi eq, %sample, %zero : i64
    %next_tick = arith.addi %tick, %one : i64
    cf.cond_br %check, ^budget, ^range
  ^budget:
    %expired = llvm.call @syntax_budget_expired(%deadline) : (i64) -> i1
    cf.cond_br %expired, ^out(%timed_out : i64), ^range
  ^range:
    llvm.call @ts_tree_cursor_current_node(%node, %cursor) {arg_attrs = [{llvm.sret = !ts_node, llvm.align = 8 : i64}, {}]} : (!llvm.ptr,!llvm.ptr) -> ()
    %s = llvm.call @ts_node_start_byte(%node) {arg_attrs = [{llvm.byval = !ts_node, llvm.align = 8 : i64}]} : (!llvm.ptr) -> i32
    %past = arith.cmpi uge, %s, %to : i32
    cf.cond_br %past, ^finish(%count : i64), ^end
  ^end:
    %e = llvm.call @ts_node_end_byte(%node) {arg_attrs = [{llvm.byval = !ts_node, llvm.align = 8 : i64}]} : (!llvm.ptr) -> i32
    %nonempty = arith.cmpi ult, %s, %e : i32
    %intersects = arith.cmpi ugt, %e, %from : i32
    %visible = arith.andi %nonempty, %intersects : i1
    cf.cond_br %visible, ^rule, ^advance(%depth, %count, %next_tick : i64,i64,i64)
  ^rule:
    %rule = llvm.call @syntax_rule_for_node(%node, %symbols, %table) : (!llvm.ptr,i32,!llvm.ptr) -> i8
    %color_mask = arith.constant 7 : i8
    %style = arith.andi %rule, %color_mask : i8
    %leaf_bit = arith.constant 8 : i8
    %leaf = arith.andi %rule, %leaf_bit : i8
    %styled = arith.cmpi ne, %style, %z8 : i8
    %any_children = arith.cmpi eq, %leaf, %z8 : i8
    %absorbs = arith.andi %styled, %any_children : i1
    cf.cond_br %absorbs, ^span(%style : i8), ^children
  ^children:
    %n = llvm.call @ts_node_child_count(%node) {arg_attrs = [{llvm.byval = !ts_node, llvm.align = 8 : i64}]} : (!llvm.ptr) -> i32
    %leaf_node = arith.cmpi eq, %n, %z32 : i32
    %paint = arith.andi %styled, %leaf_node : i1
    cf.cond_br %paint, ^span(%style : i8), ^check_name
  ^check_name:
    %target_mask = arith.constant 112 : i8
    %id_mask = arith.constant 128 : i8
    %function_target = arith.constant 16 : i8
    %target = arith.andi %rule, %target_mask : i8
    %terminal = arith.andi %rule, %id_mask : i8
    %identifier = arith.cmpi ne, %terminal, %z8 : i8
    %qualified = arith.cmpi ugt, %target, %function_target : i8
    %accepts_name = arith.ori %identifier, %qualified : i1
    cf.cond_br %accepts_name, ^has_parent, ^descend(%target : i8)
  ^has_parent:
    %nonroot = arith.cmpi ne, %depth, %zero : i64
    cf.cond_br %nonroot, ^name, ^descend(%z8 : i8)
  ^name:
    %path_addr = llvm.load %pathp : !llvm.ptr -> i64
    %path = llvm.inttoptr %path_addr : i64 to !llvm.ptr
    %prev = arith.subi %depth, %one : i64
    %pp = llvm.getelementptr %path[%prev] : (!llvm.ptr,i64) -> !llvm.ptr, i8
    %parent = llvm.load %pp : !llvm.ptr -> i8
    %allowed = arith.cmpi ne, %parent, %z8 : i8
    cf.cond_br %allowed, ^field, ^descend(%z8 : i8)
  ^field:
    %named = llvm.call @syntax_name_child(%cursor, %parent) : (!llvm.ptr,i8) -> i1
    %paint_name = arith.andi %identifier, %named : i1
    %inherited = arith.select %named, %target, %z8 : i8
    %magenta = arith.constant 6 : i8
    cf.cond_br %paint_name, ^span(%magenta : i8), ^descend(%inherited : i8)
  ^span(%color: i8):
    %first_byte = arith.maxui %s, %from : i32
    %last_byte = arith.minui %e, %to : i32
    %added = llvm.call @syntax_save_span(%count, %first_byte, %last_byte, %color) : (i64,i32,i32,i8) -> i64
    %bad = arith.cmpi slt, %added, %zero : i64
    cf.cond_br %bad, ^out(%added : i64), ^advance(%depth, %added, %next_tick : i64,i64,i64)
  ^descend(%new_target: i8):
    cf.cond_br %leaf_node, ^advance(%depth, %count, %next_tick : i64,i64,i64), ^choose_child
  ^choose_child:
    %near = arith.cmpi uge, %s, %from : i32
    cf.cond_br %near, ^first, ^seek
  ^first:
    %first = llvm.call @ts_tree_cursor_goto_first_child(%cursor) {res_attrs = [{llvm.zeroext}]} : (!llvm.ptr) -> i1
    cf.br ^child(%first : i1)
  ^seek:
    %found = llvm.call @syntax_seek_child(%cursor, %node, %n, %from) : (!llvm.ptr,!llvm.ptr,i32,i32) -> i1
    cf.br ^child(%found : i1)
  ^child(%entered: i1):
    cf.cond_br %entered, ^reserve, ^advance(%depth, %count, %next_tick : i64,i64,i64)
  ^reserve:
    %new_depth = arith.addi %depth, %one : i64
    %grow = llvm.call @ensure_mapping(%pathp, %capacity, %new_depth) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %failed = arith.cmpi slt, %grow, %zero : i64
    cf.cond_br %failed, ^out(%grow : i64), ^push
  ^push:
    %pa = llvm.load %pathp : !llvm.ptr -> i64
    %name_path = llvm.inttoptr %pa : i64 to !llvm.ptr
    %tp = llvm.getelementptr %name_path[%depth] : (!llvm.ptr,i64) -> !llvm.ptr, i8
    llvm.store %new_target, %tp : i8, !llvm.ptr
    cf.br ^visit(%new_depth, %count, %next_tick : i64,i64,i64)
  ^advance(%d: i64, %written: i64, %t: i64):
    %sibling = llvm.call @ts_tree_cursor_goto_next_sibling(%cursor) {res_attrs = [{llvm.zeroext}]} : (!llvm.ptr) -> i1
    cf.cond_br %sibling, ^visit(%d, %written, %t : i64,i64,i64), ^ascend
  ^ascend:
    %has_parent = llvm.call @ts_tree_cursor_goto_parent(%cursor) {res_attrs = [{llvm.zeroext}]} : (!llvm.ptr) -> i1
    %previous_depth = arith.subi %d, %one : i64
    %step = arith.addi %t, %one : i64
    %interval = arith.andi %step, %mask : i64
    %sample_parent = arith.cmpi eq, %interval, %zero : i64
    cf.cond_br %has_parent, ^parent_budget, ^finish(%written : i64)
  ^parent_budget:
    cf.cond_br %sample_parent, ^check_parent, ^advance(%previous_depth, %written, %step : i64,i64,i64)
  ^check_parent:
    %parent_expired = llvm.call @syntax_budget_expired(%deadline) : (i64) -> i1
    cf.cond_br %parent_expired, ^out(%timed_out : i64), ^advance(%previous_depth, %written, %step : i64,i64,i64)
  ^finish(%total: i64):
    %late = llvm.call @syntax_budget_expired(%deadline) : (i64) -> i1
    %status = arith.select %late, %timed_out, %total : i64
    cf.br ^out(%status : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  // Parse all the text, but don't collect colors for large hidden gaps.
  // Keep short folds within the same walk to avoid reseeking for each one.
  llvm.func internal @syntax_collect_spans(%tree: !llvm.ptr, %from: i32, %to: i32, %deadline: i64) -> i64 {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %min_gap = arith.constant 4096 : i64
    %start = arith.extui %from : i32 to i64
    %stop = arith.extui %to : i32 to i64
    %foldp = llvm.mlir.addressof @g_fold_count : !llvm.ptr
    %folds = llvm.load %foldp : !llvm.ptr -> i64
    %has_folds = arith.cmpi ne, %folds, %zero : i64
    cf.cond_br %has_folds, ^seek, ^tail(%start, %zero : i64,i64)
  ^seek:
    %line = llvm.call @current_line(%start) : (i64) -> i64
    %view = llvm.call @fold_view_start(%line) : (i64) -> !llvm.struct<(i64,i64,i64)>
    %first = llvm.extractvalue %view[1] : !llvm.struct<(i64,i64,i64)>
    %limit = llvm.extractvalue %view[2] : !llvm.struct<(i64,i64,i64)>
    cf.br ^scan(%first, %start, %zero : i64,i64,i64)
  ^scan(%span: i64, %begin: i64, %count: i64):
    %more = arith.cmpi ult, %span, %limit : i64
    cf.cond_br %more, ^header, ^tail(%begin, %count : i64,i64)
  ^header:
    %row = llvm.call @load_u64(%span, %zero) : (i64,i64) -> i64
    %hidden_line = arith.addi %row, %one : i64
    %hidden = llvm.call @line_start(%hidden_line) : (i64) -> i64
    %intersects = arith.cmpi ult, %hidden, %stop : i64
    cf.cond_br %intersects, ^gap, ^tail(%begin, %count : i64,i64)
  ^gap:
    %last = llvm.call @load_u64(%span, %one) : (i64,i64) -> i64
    %resume_line = arith.addi %last, %one : i64
    %resume = llvm.call @line_start(%resume_line) : (i64) -> i64
    %next = llvm.call @fold_record(%span, %one) : (i64,i64) -> i64
    %size = arith.subi %resume, %hidden : i64
    %large = arith.cmpi uge, %size, %min_gap : i64
    cf.cond_br %large, ^split, ^scan(%next, %begin, %count : i64,i64,i64)
  ^split:
    %visible = arith.cmpi ult, %begin, %hidden : i64
    cf.cond_br %visible, ^segment, ^scan(%next, %resume, %count : i64,i64,i64)
  ^segment:
    %left = arith.trunci %begin : i64 to i32
    %right = arith.trunci %hidden : i64 to i32
    %written = llvm.call @syntax_walk(%tree, %left, %right, %count, %deadline) : (!llvm.ptr,i32,i32,i64,i64) -> i64
    %failed = arith.cmpi slt, %written, %zero : i64
    cf.cond_br %failed, ^out(%written : i64), ^scan(%next, %resume, %written : i64,i64,i64)
  ^tail(%offset: i64, %saved: i64):
    %nonempty = arith.cmpi ult, %offset, %stop : i64
    cf.cond_br %nonempty, ^finish, ^out(%saved : i64)
  ^finish:
    %tail_from = arith.trunci %offset : i64 to i32
    %total = llvm.call @syntax_walk(%tree, %tail_from, %to, %saved, %deadline) : (!llvm.ptr,i32,i32,i64,i64) -> i64
    cf.br ^out(%total : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  // Return 1 for an absent optional grammar without evicting a usable tree.
  llvm.func internal @syntax_select_grammar(%key: i64) -> i64 {
    %zero = arith.constant 0 : i64
    %null = llvm.mlir.zero : !llvm.ptr
    %kp = llvm.mlir.addressof @g_ts_grammar : !llvm.ptr
    %ready = llvm.mlir.addressof @g_ts_ready : !llvm.ptr
    %pp = llvm.mlir.addressof @g_ts_parser : !llvm.ptr
    %previous = llvm.load %kp : !llvm.ptr -> i64
    %same = arith.cmpi eq, %key, %previous : i64
    cf.cond_br %same, ^out(%zero : i64), ^change
  ^change:
    %lang = llvm.call @syntax_language(%key) : (i64) -> !llvm.ptr
    %missing = llvm.icmp "eq" %lang, %null : !llvm.ptr
    %absent = arith.constant 1 : i64
    cf.cond_br %missing, ^out(%absent : i64), ^replace
  ^replace:
    llvm.call @syntax_drop_tree() : () -> ()
    %off = arith.constant false
    llvm.store %off, %ready : i1, !llvm.ptr
    llvm.store %zero, %kp : i64, !llvm.ptr
    cf.br ^parser
  ^parser:
    %saved = llvm.load %pp : !llvm.ptr -> !llvm.ptr
    %new = llvm.icmp "eq" %saved, %null : !llvm.ptr
    cf.cond_br %new, ^allocate, ^set(%saved : !llvm.ptr)
  ^allocate:
    %made = llvm.call @ts_parser_new() : () -> !llvm.ptr
    %bad = llvm.icmp "eq" %made, %null : !llvm.ptr
    cf.cond_br %bad, ^memory, ^remember
  ^memory:
    %enomem = arith.constant -12 : i64
    cf.br ^out(%enomem : i64)
  ^remember:
    llvm.store %made, %pp : !llvm.ptr, !llvm.ptr
    cf.br ^set(%made : !llvm.ptr)
  ^set(%p: !llvm.ptr):
    %ok = llvm.call @ts_parser_set_language(%p, %lang) {res_attrs = [{llvm.zeroext}]} : (!llvm.ptr,!llvm.ptr) -> i1
    cf.cond_br %ok, ^classify, ^incompatible
  ^incompatible:
    %einval = arith.constant -22 : i64
    cf.br ^publish(%off, %einval : i1,i64)
  ^classify:
    %status = llvm.call @syntax_classify(%lang) : (!llvm.ptr) -> i64
    %failed = arith.cmpi slt, %status, %zero : i64
    cf.cond_br %failed, ^out(%status : i64), ^publish(%ok, %zero : i1,i64)
  ^publish(%available: i1, %result: i64):
    llvm.store %key, %kp : i64, !llvm.ptr
    llvm.store %available, %ready : i1, !llvm.ptr
    cf.br ^out(%result : i64)
  ^out(%status_out: i64):
    llvm.return %status_out : i64
  }

  llvm.func internal @syntax_tree_sync(%key: i64, %buf: i64, %dirty: i1, %len: i32, %from: i32, %to: i32, %deadline: i64) -> i64 {
    %zero = arith.constant 0 : i64
    %null = llvm.mlir.zero : !llvm.ptr
    %countp = llvm.mlir.addressof @g_hl_count : !llvm.ptr
    llvm.store %zero, %countp : i64, !llvm.ptr
    %status = llvm.call @syntax_select_grammar(%key) : (i64) -> i64
    cf.switch %status : i64, [
      default: ^out(%status : i64),
      0: ^check_ready,
      1: ^out(%zero : i64)
    ]
  ^check_ready:
    %ready = llvm.mlir.addressof @g_ts_ready : !llvm.ptr
    %available = llvm.load %ready : !llvm.ptr -> i1
    cf.cond_br %available, ^check_buffer, ^out(%zero : i64)
  ^check_buffer:
    %tp = llvm.mlir.addressof @g_ts_tree : !llvm.ptr
    %same = llvm.call @syntax_same_buffer(%buf) : (i64) -> i1
    cf.cond_br %same, ^check_parse, ^change_buffer
  ^change_buffer:
    llvm.call @syntax_drop_tree() : () -> ()
    %bp = llvm.mlir.addressof @g_ts_buffer : !llvm.ptr
    llvm.store %buf, %bp : i64, !llvm.ptr
    cf.br ^parse
  ^check_parse:
    %previous = llvm.load %tp : !llvm.ptr -> !llvm.ptr
    %missing = llvm.icmp "eq" %previous, %null : !llvm.ptr
    %parse_needed = arith.ori %dirty, %missing : i1
    cf.cond_br %parse_needed, ^parse, ^walk
  ^parse:
    %pp = llvm.mlir.addressof @g_ts_parser : !llvm.ptr
    %p = llvm.load %pp : !llvm.ptr -> !llvm.ptr
    %parsed = llvm.call @syntax_parse(%p, %len, %deadline) : (!llvm.ptr,i32,i64) -> i64
    %failed = arith.cmpi slt, %parsed, %zero : i64
    cf.cond_br %failed, ^out(%parsed : i64), ^walk
  ^walk:
    %tree = llvm.load %tp : !llvm.ptr -> !llvm.ptr
    %count = llvm.call @syntax_collect_spans(%tree, %from, %to, %deadline) : (!llvm.ptr,i32,i32,i64) -> i64
    %unusable = arith.cmpi slt, %count, %zero : i64
    cf.cond_br %unusable, ^out(%count : i64), ^commit
  ^commit:
    llvm.store %count, %countp : i64, !llvm.ptr
    cf.br ^out(%zero : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }
