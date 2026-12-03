// ---------------------------------------------------------------------------
// Search
// ---------------------------------------------------------------------------
  llvm.func @fold_byte(%b: i64) -> i64 {
    %A = llvm.mlir.constant(65 : i64) : i64
    %Z = llvm.mlir.constant(90 : i64) : i64
    %32 = llvm.mlir.constant(32 : i64) : i64
    %lo = arith.cmpi uge, %b, %A : i64
    %hi = arith.cmpi ule, %b, %Z : i64
    %upper = arith.andi %lo, %hi : i1
    %folded = arith.addi %b, %32 : i64
    %r = arith.select %upper, %folded, %b : i64
    llvm.return %r : i64
  }

  llvm.func internal @search_folded_equal(%text: i64, %pat: i64, %len: i64) -> i1 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    cf.br ^loop(%zero : i64)
  ^loop(%i: i64):
    %done = arith.cmpi eq, %i, %len : i64
    cf.cond_br %done, ^yes, ^compare
  ^compare:
    %b = llvm.call @load_byte(%text, %i) : (i64,i64) -> i64
    %p = llvm.call @load_byte(%pat, %i) : (i64,i64) -> i64
    %bf = llvm.call @fold_byte(%b) : (i64) -> i64
    %pf = llvm.call @fold_byte(%p) : (i64) -> i64
    %same = arith.cmpi eq, %bf, %pf : i64
    %next = arith.addi %i, %one : i64
    cf.cond_br %same, ^loop(%next : i64), ^no
  ^yes:
    %true = arith.constant true
    llvm.return %true : i1
  ^no:
    %false = arith.constant false
    llvm.return %false : i1
  }

  // A prepared literal carries the pattern, the directional skip table, and
  // the case mode. Preview owns separate storage from the committed search.
  llvm.func internal @search_scan_literal(%low: i64, %high: i64, %len: i64, %reverse: i1,
                                          %literal: !llvm.struct<(i64,i64,i1)>) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %empty = arith.cmpi ugt, %low, %high : i64
    cf.cond_br %empty, ^miss, ^prepare
  ^prepare:
    %text = llvm.call @pt_borrow_text() : () -> i64
    %dlp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %doclen = llvm.load %dlp : !llvm.ptr -> i64
    %ascii_limit = llvm.mlir.constant(128 : i64) : i64
    %pat = llvm.extractvalue %literal[0] : !llvm.struct<(i64,i64,i1)>
    %table = llvm.extractvalue %literal[1] : !llvm.struct<(i64,i64,i1)>
    %fold = llvm.extractvalue %literal[2] : !llvm.struct<(i64,i64,i1)>
    %single = arith.cmpi eq, %len, %one : i64
    cf.cond_br %single, ^scan_byte, ^prepare_skip
  ^scan_byte:
    %raw_target = llvm.call @load_byte(%pat, %zero) : (i64,i64) -> i64
    %lower = llvm.call @fold_byte(%raw_target) : (i64) -> i64
    %letter_a = arith.constant 97 : i64
    %letters_minus_one = arith.constant 25 : i64
    %case_bit = arith.constant 32 : i64
    %rank = arith.subi %lower, %letter_a : i64
    %letter = arith.cmpi ule, %rank, %letters_minus_one : i64
    %ignore_case_bit = arith.andi %letter, %fold : i1
    %bits = arith.select %ignore_case_bit, %case_bit, %zero : i64
    %target = arith.ori %raw_target, %bits : i64
    %byte_bits = arith.trunci %bits : i64 to i8
    %end = arith.addi %high, %one : i64
    %ascii_target = arith.cmpi ult, %target, %ascii_limit : i64
    %target_byte = arith.trunci %target : i64 to i8
    cf.cond_br %reverse, ^find_reverse(%end : i64), ^find_byte(%low : i64)
  ^find_byte(%from: i64):
    %at_byte = llvm.call @scan_byte_to_or(%text, %from, %end, %target, %bits) : (i64,i64,i64,i64,i64) -> i64
    %out_of_range = arith.cmpi eq, %at_byte, %end : i64
    cf.cond_br %out_of_range, ^miss, ^one_byte(%at_byte : i64)
  ^find_reverse(%before: i64):
    %at_reverse = llvm.call @scan_byte_reverse_or(%text, %low, %before, %target_byte, %byte_bits) : (i64,i64,i64,i8,i8) -> i64
    %missing = arith.cmpi slt, %at_reverse, %zero : i64
    cf.cond_br %missing, ^miss, ^one_byte(%at_reverse : i64)
  ^one_byte(%found: i64):
    cf.cond_br %ascii_target, ^byte_hit, ^byte_boundary
  ^byte_boundary:
    %next_byte = arith.addi %found, %one : i64
    %complete_byte = llvm.call @search_scalar_span(%text, %doclen, %found, %next_byte) : (i64,i64,i64,i64) -> i1
    cf.cond_br %complete_byte, ^byte_hit, ^continue_byte
  ^continue_byte:
    cf.cond_br %reverse, ^find_reverse(%found : i64), ^find_byte(%next_byte : i64)
  ^byte_hit:
    llvm.return %found : i64
  ^prepare_skip:
    %lastidx = arith.subi %len, %one : i64
    %edge = arith.select %reverse, %zero, %lastidx : i64
    %pb = llvm.call @load_byte(%pat, %edge) : (i64,i64) -> i64
    %pf = llvm.call @fold_byte(%pb) : (i64) -> i64
    %want = arith.select %fold, %pf, %pb : i64
    %other_edge = arith.select %reverse, %lastidx, %zero : i64
    %other_byte = llvm.call @load_byte(%pat, %other_edge) : (i64,i64) -> i64
    %edges = arith.ori %pb, %other_byte : i64
    %ascii_edges = arith.cmpi ult, %edges, %ascii_limit : i64
    %first = arith.select %reverse, %high, %low : i64
    cf.br ^candidate(%first : i64)
  ^candidate(%pos: i64):
    %at = arith.addi %text, %pos : i64
    %raw = llvm.call @load_byte(%at, %edge) : (i64,i64) -> i64
    cf.cond_br %fold, ^fold_byte, ^check(%raw : i64)
  ^fold_byte:
    %folded = llvm.call @fold_byte(%raw) : (i64) -> i64
    cf.br ^check(%folded : i64)
  ^check(%byte: i64):
    %edge_matches = arith.cmpi eq, %byte, %want : i64
    cf.cond_br %edge_matches, ^compare_full, ^advance
  ^compare_full:
    cf.cond_br %fold, ^folded_match, ^raw_match
  ^folded_match:
    %folded_same = llvm.call @search_folded_equal(%at, %pat, %len) : (i64,i64,i64) -> i1
    cf.cond_br %folded_same, ^boundary, ^advance
  ^raw_match:
    %same = llvm.call @bytes_equal(%at, %pat, %len) : (i64,i64,i64) -> i1
    cf.cond_br %same, ^boundary, ^advance
  ^boundary:
    // A matched ASCII byte cannot be part of a multibyte scalar.
    cf.cond_br %ascii_edges, ^hit, ^scalar_boundary
  ^scalar_boundary:
    %after = arith.addi %pos, %len : i64
    %complete = llvm.call @search_scalar_span(%text, %doclen, %pos, %after) : (i64,i64,i64,i64) -> i1
    cf.cond_br %complete, ^hit, ^advance
  ^advance:
    %shift = llvm.call @load_u64(%table, %byte) : (i64,i64) -> i64
    cf.br ^step(%shift : i64)
  ^step(%skip: i64):
    %forward_room = arith.subi %high, %pos : i64
    %backward_room = arith.subi %pos, %low : i64
    %room = arith.select %reverse, %backward_room, %forward_room : i64
    %fits = arith.cmpi ule, %skip, %room : i64
    %step_back = arith.subi %zero, %skip : i64
    %step = arith.select %reverse, %step_back, %skip : i64
    %next = arith.addi %pos, %step : i64
    cf.cond_br %fits, ^candidate(%next : i64), ^miss
  ^hit:
    llvm.return %pos : i64
  ^miss:
    %none = llvm.mlir.constant(-1 : i64) : i64
    llvm.return %none : i64
  }

  // Invalid bytes are literal search targets, but not when they belong to
  // a well-formed scalar at either edge of the candidate.
  llvm.func internal @search_scalar_span(%text: i64, %len: i64, %from: i64, %to: i64) -> i1 {
    %no = arith.constant false
    %yes = arith.constant true
    %start = llvm.call @utf8_scalar_start(%text, %len, %from) : (i64,i64,i64) -> i64
    %start_ok = arith.cmpi eq, %start, %from : i64
    cf.cond_br %start_ok, ^end, ^out(%no : i1)
  ^end:
    %eof = arith.cmpi eq, %to, %len : i64
    cf.cond_br %eof, ^out(%yes : i1), ^check_end
  ^check_end:
    %end_start = llvm.call @utf8_scalar_start(%text, %len, %to) : (i64,i64,i64) -> i64
    %end_ok = arith.cmpi eq, %end_start, %to : i64
    cf.br ^out(%end_ok : i1)
  ^out(%ok: i1):
    llvm.return %ok : i1
  }

  llvm.func internal @search_literal_from(%from: i64, %len: i64) -> i64 {
    %dlp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %doclen = llvm.load %dlp : !llvm.ptr -> i64
    %fits = arith.cmpi ule, %len, %doclen : i64
    cf.cond_br %fits, ^scan, ^miss
  ^scan:
    %limit = arith.subi %doclen, %len : i64
    %forward = arith.constant false
    %literal = llvm.call @search_committed_literal(%forward) : (i1) -> !llvm.struct<(i64,i64,i1)>
    %pos = llvm.call @search_scan_literal(%from, %limit, %len, %forward, %literal) : (i64,i64,i64,i1,!llvm.struct<(i64,i64,i1)>) -> i64
    llvm.return %pos : i64
  ^miss:
    %none = llvm.mlir.constant(-1 : i64) : i64
    llvm.return %none : i64
  }

  llvm.func internal @search_literal_query(%pat: i64, %skip: i64, %fold: i1) -> !llvm.struct<(i64,i64,i1)> {
    %none = llvm.mlir.undef : !llvm.struct<(i64,i64,i1)>
    %first = llvm.insertvalue %pat, %none[0] : !llvm.struct<(i64,i64,i1)>
    %second = llvm.insertvalue %skip, %first[1] : !llvm.struct<(i64,i64,i1)>
    %query = llvm.insertvalue %fold, %second[2] : !llvm.struct<(i64,i64,i1)>
    llvm.return %query : !llvm.struct<(i64,i64,i1)>
  }

  llvm.mlir.global internal @g_search_skip_tables() : !llvm.array<4 x !llvm.array<256 x i64>> {
    %zero = llvm.mlir.zero : !llvm.array<4 x !llvm.array<256 x i64>>
    llvm.return %zero : !llvm.array<4 x !llvm.array<256 x i64>>
  }

  llvm.func internal @search_skip_table(%reverse: i1, %fold: i1) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %direction = arith.extui %reverse : i1 to i64
    %case = arith.extui %fold : i1 to i64
    %case_offset = arith.shli %case, %one : i64
    %index = arith.ori %direction, %case_offset : i64
    %base = llvm.mlir.addressof @g_search_skip_tables : !llvm.ptr
    %table = llvm.getelementptr %base[%index] : (!llvm.ptr,i64) -> !llvm.ptr, !llvm.array<256 x i64>
    %addr = llvm.ptrtoint %table : !llvm.ptr to i64
    llvm.return %addr : i64
  }

  llvm.func internal @search_committed_literal(%reverse: i1) -> !llvm.struct<(i64,i64,i1)> {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %pp = llvm.mlir.addressof @g_last : !llvm.ptr
    %pat = llvm.load %pp : !llvm.ptr -> i64
    %icp = llvm.mlir.addressof @g_ignorecase : !llvm.ptr
    %ic = llvm.load %icp : !llvm.ptr -> i64
    %fold = arith.cmpi ne, %ic, %zero : i64
    %table = llvm.call @search_skip_table(%reverse, %fold) : (i1,i1) -> i64
    %query = llvm.call @search_literal_query(%pat, %table, %fold) : (i64,i64,i1) -> !llvm.struct<(i64,i64,i1)>
    llvm.return %query : !llvm.struct<(i64,i64,i1)>
  }

  // Visit from farthest to nearest relative to the alignment edge. The
  // last write gives the shortest safe shift for that byte.
  llvm.func internal @search_fill_skip(%table: i64, %pat: i64, %len: i64, %reverse: i1, %fold: i1) {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %size = llvm.mlir.constant(256 : i64) : i64
    %last = arith.subi %len, %one : i64
    %needs_table = arith.cmpi ugt, %len, %one : i64
    cf.cond_br %needs_table, ^fill(%zero : i64), ^out
  ^fill(%i: i64):
    %stored = llvm.call @store_u64(%table, %i, %len) : (i64,i64,i64) -> i64
    %next = arith.addi %i, %one : i64
    %filled = arith.cmpi eq, %next, %size : i64
    cf.cond_br %filled, ^pattern(%last : i64), ^fill(%next : i64)
  ^pattern(%distance: i64):
    %done = arith.cmpi eq, %distance, %zero : i64
    cf.cond_br %done, ^out, ^install
  ^install:
    %forward_index = arith.subi %last, %distance : i64
    %index = arith.select %reverse, %distance, %forward_index : i64
    %raw = llvm.call @load_byte(%pat, %index) : (i64,i64) -> i64
    %folded = llvm.call @fold_byte(%raw) : (i64) -> i64
    %byte = arith.select %fold, %folded, %raw : i64
    %skip = llvm.call @store_u64(%table, %byte, %distance) : (i64,i64,i64) -> i64
    %previous = arith.subi %distance, %one : i64
    cf.br ^pattern(%previous : i64)
  ^out:
    llvm.return
  }

  llvm.func internal @search_build_skip_tables(%pat: i64, %len: i64) {
    %fwd = arith.constant false
    %back = arith.constant true
    %fbase = llvm.call @search_skip_table(%fwd, %fwd) : (i1,i1) -> i64
    %bbase = llvm.call @search_skip_table(%back, %fwd) : (i1,i1) -> i64
    %fbaseci = llvm.call @search_skip_table(%fwd, %back) : (i1,i1) -> i64
    %bbaseci = llvm.call @search_skip_table(%back, %back) : (i1,i1) -> i64
    llvm.call @search_fill_skip(%fbase, %pat, %len, %fwd, %fwd) : (i64,i64,i64,i1,i1) -> ()
    llvm.call @search_fill_skip(%bbase, %pat, %len, %back, %fwd) : (i64,i64,i64,i1,i1) -> ()
    llvm.call @search_fill_skip(%fbaseci, %pat, %len, %fwd, %back) : (i64,i64,i64,i1,i1) -> ()
    llvm.call @search_fill_skip(%bbaseci, %pat, %len, %back, %back) : (i64,i64,i64,i1,i1) -> ()
    llvm.return
  }

  llvm.func internal @search_execute(%back: i1, %count: i64, %anchor: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %lp = llvm.mlir.addressof @g_last_len : !llvm.ptr
    %len = llvm.load %lp : !llvm.ptr -> i64
    %empty = arith.cmpi eq, %len, %zero : i64
    cf.cond_br %empty, ^notfound, ^check_regex
  ^check_regex:
    %rp = llvm.mlir.addressof @g_search_is_regex : !llvm.ptr
    %kind = llvm.load %rp : !llvm.ptr -> i64
    %regex = arith.cmpi ne, %kind, %zero : i64
    cf.cond_br %regex, ^prepare_regex, ^prepare_literal
  ^prepare_literal:
    %committed = llvm.call @search_committed_literal(%back) : (i1) -> !llvm.struct<(i64,i64,i1)>
    cf.br ^find(%committed : !llvm.struct<(i64,i64,i1)>)
  ^prepare_regex:
    %ready = llvm.call @search_prepare_program() : () -> i1
    %unused = llvm.mlir.undef : !llvm.struct<(i64,i64,i1)>
    cf.cond_br %ready, ^find(%unused : !llvm.struct<(i64,i64,i1)>), ^badpattern
  ^find(%query: !llvm.struct<(i64,i64,i1)>):
    %pos = llvm.call @search_walk(%count, %len, %back, %regex, %anchor, %query) : (i64,i64,i1,i1,i64,!llvm.struct<(i64,i64,i1)>) -> i64
    %hit = arith.cmpi sge, %pos, %zero : i64
    cf.cond_br %hit, ^found, ^check_limit
  ^found:
    %cursor = llvm.call @search_cursor_for_match(%pos, %regex) : (i64,i1) -> i64
    %r = llvm.call @search_accept_match(%cursor) : (i64) -> i64
    llvm.return %r : i64
  ^check_limit:
    %none = llvm.mlir.constant(-1 : i64) : i64
    %limited = arith.cmpi slt, %pos, %none : i64
    cf.cond_br %limited, ^limit, ^notfound
  ^limit:
    %reported = llvm.call @rx_report_limit() : () -> i64
    llvm.return %reported : i64
  ^badpattern:
    %bad = llvm.call @search_report_bad_pattern() : () -> i64
    %invalid = llvm.mlir.constant(-1 : i64) : i64
    llvm.return %invalid : i64
  ^notfound:
    %np = llvm.mlir.addressof @m_not_found : !llvm.ptr
    %size = llvm.mlir.constant(17 : i64) : i64
    %miss = llvm.call @set_status_global(%np, %size) : (!llvm.ptr,i64) -> i64
    %not_found = llvm.mlir.constant(-1 : i64) : i64
    llvm.return %not_found : i64
  }

  // A zero-width match at EOL describes a boundary, not a character the
  // Normal-mode cursor can edit. Keep the raw offset for scanning and
  // previews, but place the cursor on the last scalar of a nonempty row.
  llvm.func internal @search_cursor_for_match(%pos: i64, %regex: i1) -> i64 {
    cf.cond_br %regex, ^check_end, ^raw
  ^check_end:
    %ep = llvm.mlir.addressof @g_rx_match_end : !llvm.ptr
    %end = llvm.load %ep : !llvm.ptr -> i64
    %empty = arith.cmpi eq, %pos, %end : i64
    cf.cond_br %empty, ^normalize, ^raw
  ^normalize:
    %text = llvm.call @pt_borrow_text() : () -> i64
    %lp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %length = llvm.load %lp : !llvm.ptr -> i64
    %cursor = llvm.call @normal_cursor_at(%text, %length, %pos) : (i64,i64,i64) -> i64
    llvm.return %cursor : i64
  ^raw:
    llvm.return %pos : i64
  }

  llvm.func internal @search_accept_match(%pos: i64) -> i64 {
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %old = llvm.load %curp : !llvm.ptr -> i64
    %moved = arith.cmpi ne, %old, %pos : i64
    cf.cond_br %moved, ^jump, ^highlight
  ^jump:
    llvm.store %pos, %curp : i64, !llvm.ptr
    llvm.call @jump_record_if_moved(%old) : (i64) -> ()
    cf.br ^highlight
  ^highlight:
    llvm.call @vertical_goal_reset() : () -> ()
    %line = llvm.call @current_line(%pos) : (i64) -> i64
    llvm.call @fold_reveal(%line) : (i64) -> ()
    %zero = llvm.mlir.constant(0 : i64) : i64
    %suppressed = llvm.mlir.addressof @g_hl_search_suppressed : !llvm.ptr
    llvm.store %zero, %suppressed : i64, !llvm.ptr
    %mp = llvm.mlir.addressof @m_match : !llvm.ptr
    %five = llvm.mlir.constant(5 : i64) : i64
    %st = llvm.call @set_status_global(%mp, %five) : (!llvm.ptr,i64) -> i64
    llvm.return %st : i64
  }

  // Walk matches without moving the editor cursor. After the first full
  // cycle, skip whole laps so a large count costs at most two passes.
  llvm.func internal @search_walk(%count: i64, %patlen: i64, %reverse: i1, %regex: i1,
                                  %anchor: i64, %query: !llvm.struct<(i64,i64,i1)>) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %dlp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %len = llvm.load %dlp : !llvm.ptr -> i64
    %fits = arith.cmpi ule, %patlen, %len : i64
    %valid = arith.ori %fits, %regex : i1
    cf.cond_br %valid, ^first, ^miss
  ^first:
    %cur = arith.minui %anchor, %len : i64
    %literal_limit = arith.subi %len, %patlen : i64
    %limit = arith.select %regex, %len, %literal_limit : i64
    %wp = llvm.mlir.addressof @g_wrapscan : !llvm.ptr
    %setting = llvm.load %wp : !llvm.ptr -> i64
    %wrapscan = arith.cmpi ne, %setting, %zero : i64
    %first = llvm.call @search_find(%cur, %limit, %len, %patlen, %reverse, %regex, %wrapscan, %query) : (i64,i64,i64,i64,i1,i1,i1,!llvm.struct<(i64,i64,i1)>) -> i64
    %found = arith.cmpi sge, %first, %zero : i64
    %left = arith.subi %count, %one : i64
    cf.cond_br %found, ^walk(%first, %left, %zero : i64,i64,i64), ^out(%first : i64)
  ^walk(%at_match: i64, %remaining: i64, %walked: i64):
    %done = arith.cmpi eq, %remaining, %zero : i64
    cf.cond_br %done, ^out(%at_match : i64), ^advance
  ^advance:
    %next = llvm.call @search_find(%at_match, %limit, %len, %patlen, %reverse, %regex, %wrapscan, %query) : (i64,i64,i64,i64,i1,i1,i1,!llvm.struct<(i64,i64,i1)>) -> i64
    %hit = arith.cmpi sge, %next, %zero : i64
    cf.cond_br %hit, ^progress, ^out(%next : i64)
  ^progress:
    %steps = arith.addi %walked, %one : i64
    %next_left = arith.subi %remaining, %one : i64
    %cycled = arith.cmpi eq, %next, %first : i64
    cf.cond_br %cycled, ^cycle, ^walk(%next, %next_left, %steps : i64,i64,i64)
  ^cycle:
    %remainder = arith.remui %next_left, %steps : i64
    cf.br ^walk(%next, %remainder, %steps : i64,i64,i64)
  ^miss:
    %none = llvm.mlir.constant(-1 : i64) : i64
    cf.br ^out(%none : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  // Navigation and preview use the same ordered, disjoint candidate ranges;
  // clipping the candidate starts does not truncate the text being matched.
  llvm.func internal @search_find(%cur: i64, %limit: i64, %len: i64, %patlen: i64,
                                  %reverse: i1, %regex: i1, %wrapscan: i1,
                                  %query: !llvm.struct<(i64,i64,i1)>) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %miss = llvm.mlir.constant(-1 : i64) : i64
    %yes = arith.constant true
    cf.cond_br %reverse, ^back, ^forward
  ^forward:
    %bytes = llvm.call @utf8_len_at(%cur) : (i64) -> i64
    %after = arith.addi %cur, %bytes : i64
    %wrap_end = arith.minui %cur, %limit : i64
    cf.br ^first(%after, %limit, %zero, %wrap_end : i64,i64,i64,i64)
  ^back:
    %at_start = arith.cmpi eq, %cur, %zero : i64
    cf.cond_br %at_start, ^at_beginning, ^before
  ^at_beginning:
    cf.cond_br %wrapscan, ^wrapped(%zero, %limit : i64,i64), ^out(%miss : i64)
  ^before:
    %previous = llvm.call @utf8_prev_at(%cur, %zero) : (i64,i64) -> i64
    %end = arith.minui %previous, %limit : i64
    cf.br ^first(%zero, %end, %cur, %limit : i64,i64,i64,i64)
  ^first(%low: i64, %high: i64, %wrap_low: i64, %wrap_high: i64):
    %pos = llvm.call @search_scan(%low, %high, %len, %patlen, %reverse, %regex, %query) : (i64,i64,i64,i64,i1,i1,!llvm.struct<(i64,i64,i1)>) -> i64
    %adjacent = arith.cmpi eq, %pos, %low : i64
    %forward = arith.xori %reverse, %yes : i1
    %forward_regex = arith.andi %regex, %forward : i1
    %check = arith.andi %adjacent, %forward_regex : i1
    cf.cond_br %check, ^check_cursor, ^finish(%pos, %wrap_high : i64,i64)
  ^check_cursor:
    %cursor = llvm.call @search_cursor_for_match(%pos, %regex) : (i64,i1) -> i64
    %same = arith.cmpi eq, %cursor, %cur : i64
    cf.cond_br %same, ^skip_boundary, ^finish(%pos, %wrap_high : i64,i64)
  ^skip_boundary:
    // A match here would leave the cursor on the same character. Put it
    // last in wrap order, so a lone match still works with 'wrapscan'.
    %one = arith.constant 1 : i64
    %next = arith.addi %pos, %one : i64
    %later = llvm.call @search_scan(%next, %high, %len, %patlen, %reverse, %regex, %query) : (i64,i64,i64,i64,i1,i1,!llvm.struct<(i64,i64,i1)>) -> i64
    cf.br ^finish(%later, %pos : i64,i64)
  ^finish(%result_pos: i64, %last_wrap: i64):
    %not_found = arith.cmpi eq, %result_pos, %miss : i64
    %wrap_needed = arith.andi %not_found, %wrapscan : i1
    cf.cond_br %wrap_needed, ^wrapped(%wrap_low, %last_wrap : i64,i64), ^out(%result_pos : i64)
  ^wrapped(%lo: i64, %hi: i64):
    %wrap = llvm.call @search_scan(%lo, %hi, %len, %patlen, %reverse, %regex, %query) : (i64,i64,i64,i64,i1,i1,!llvm.struct<(i64,i64,i1)>) -> i64
    cf.br ^out(%wrap : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  llvm.func internal @search_scan(%low: i64, %high: i64, %len: i64, %patlen: i64,
                                  %reverse: i1, %regex: i1, %query: !llvm.struct<(i64,i64,i1)>) -> i64 {
    cf.cond_br %regex, ^regex, ^literal
  ^regex:
    %pp = llvm.mlir.addressof @g_rx_prog : !llvm.ptr
    %prog = llvm.load %pp : !llvm.ptr -> i64
    %cp = llvm.mlir.addressof @g_rx_caps : !llvm.ptr
    %caps = llvm.load %cp : !llvm.ptr -> i64
    %hit = llvm.call @rx_scan(%prog, %low, %high, %len, %caps, %reverse) : (i64,i64,i64,i64,i64,i1) -> i64
    llvm.return %hit : i64
  ^literal:
    %pos = llvm.call @search_scan_literal(%low, %high, %patlen, %reverse, %query) : (i64,i64,i64,i1,!llvm.struct<(i64,i64,i1)>) -> i64
    llvm.return %pos : i64
  }

  llvm.func internal @search_prepare_program() -> i1 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %ready = arith.constant true
    %owner = llvm.mlir.addressof @g_rx_search_program : !llvm.ptr
    %owned = llvm.load %owner : !llvm.ptr -> i64
    %valid = arith.cmpi ne, %owned, %zero : i64
    cf.cond_br %valid, ^out(%ready : i1), ^compile
  ^compile:
    %lp = llvm.mlir.addressof @g_last_len : !llvm.ptr
    %len = llvm.load %lp : !llvm.ptr -> i64
    %bp = llvm.mlir.addressof @g_last : !llvm.ptr
    %buf = llvm.load %bp : !llvm.ptr -> i64
    %program = llvm.call @rx_compile(%buf, %len) : (i64,i64) -> i64
    %ok = arith.cmpi sgt, %program, %zero : i64
    %state = arith.extui %ok : i1 to i64
    llvm.store %state, %owner : i64, !llvm.ptr
    cf.br ^out(%ok : i1)
  ^out(%r: i1):
    llvm.return %r : i1
  }

  llvm.func internal @search_report_bad_pattern() -> i64 {
    %msg = llvm.mlir.addressof @m_bad_pattern : !llvm.ptr
    %size = llvm.mlir.constant(20 : i64) : i64
    %status = llvm.call @set_status_global(%msg, %size) : (!llvm.ptr,i64) -> i64
    llvm.return %status : i64
  }

  llvm.func internal @search_report_memory_error() -> i64 {
    %msg = llvm.mlir.addressof @m_search_memory : !llvm.ptr
    %size = llvm.mlir.constant(44 : i64) : i64
    %status = llvm.call @set_status_global(%msg, %size) : (!llvm.ptr,i64) -> i64
    llvm.return %status : i64
  }

  llvm.func internal @search_count() -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %cp = llvm.mlir.addressof @g_count : !llvm.ptr
    %count = llvm.load %cp : !llvm.ptr -> i64
    %steps = arith.maxui %count, %one : i64
    llvm.return %steps : i64
  }

  llvm.func @search_hist_push() -> i64 {
    %bp = llvm.mlir.addressof @g_search : !llvm.ptr
    %lp = llvm.mlir.addressof @g_search_len : !llvm.ptr
    %hp = llvm.mlir.addressof @g_search_hist : !llvm.ptr
    %hc = llvm.mlir.addressof @g_search_hist_cap : !llvm.ptr
    %cp = llvm.mlir.addressof @g_search_hist_count : !llvm.ptr
    %np = llvm.mlir.addressof @g_search_hist_next : !llvm.ptr
    %r = llvm.call @hist_push(%bp, %lp, %hp, %hc, %cp, %np) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i64
    llvm.return %r : i64
  }

  llvm.func @search_hist_recall(%dir: i64) -> i64 {
    %bp = llvm.mlir.addressof @g_search : !llvm.ptr
    %lp = llvm.mlir.addressof @g_search_len : !llvm.ptr
    %hp = llvm.mlir.addressof @g_search_hist : !llvm.ptr
    %cp = llvm.mlir.addressof @g_search_hist_count : !llvm.ptr
    %np = llvm.mlir.addressof @g_search_hist_next : !llvm.ptr
    %copied = llvm.call @hist_recall(%dir, %bp, %lp, %hp, %cp, %np) : (i64,!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i64
    %warn = llvm.call @hist_report_error(%copied) : (i64) -> i64
    llvm.return %warn : i64
  }

  llvm.func @enter_search(%dir: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c2 = llvm.mlir.constant(2 : i64) : i64
    %c3 = llvm.mlir.constant(3 : i64) : i64
    %bp = llvm.mlir.addressof @g_search : !llvm.ptr
    %bc = llvm.mlir.addressof @g_search_cap : !llvm.ptr
    %er = llvm.call @ensure_mapping(%bp, %bc, %c2) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %failed = arith.cmpi slt, %er, %c0 : i64
    cf.cond_br %failed, ^memory_error, ^prompt
  ^memory_error:
    %status = llvm.call @search_report_memory_error() : () -> i64
    llvm.return %er : i64
  ^prompt:
    %mp = llvm.mlir.addressof @g_mode : !llvm.ptr
    llvm.store %c3, %mp : i64, !llvm.ptr
    %dp = llvm.mlir.addressof @g_search_prompt_dir : !llvm.ptr
    llvm.store %dir, %dp : i64, !llvm.ptr
    %lp = llvm.mlir.addressof @g_search_len : !llvm.ptr
    llvm.store %c0, %lp : i64, !llvm.ptr
    %cp = llvm.mlir.addressof @g_search_prompt_count : !llvm.ptr
    %steps = llvm.call @search_count() : () -> i64
    llvm.store %steps, %cp : i64, !llvm.ptr
    %hap = llvm.mlir.addressof @g_hist_age : !llvm.ptr
    llvm.store %c0, %hap : i64, !llvm.ptr
    %buf = llvm.load %bp : !llvm.ptr -> i64
    %st = llvm.call @store_byte(%buf, %c0, %c0) : (i64,i64,i64) -> i64
    llvm.return %c0 : i64
  }

  // Preview the finished input batch, including bytes inserted by paste.
  // Enter searches from the prompt bytes independently of any rendered frame.
  llvm.func internal @incsearch_preview(%startp: !llvm.ptr, %endp: !llvm.ptr) {
    %z = llvm.mlir.constant(0 : i64) : i64
    %lp = llvm.mlir.addressof @g_search_len : !llvm.ptr
    %len = llvm.load %lp : !llvm.ptr -> i64
    %empty = arith.cmpi eq, %len, %z : i64
    cf.cond_br %empty, ^clear, ^classify
  ^classify:
    %bp = llvm.mlir.addressof @g_search : !llvm.ptr
    %buf = llvm.load %bp : !llvm.ptr -> i64
    %meta = llvm.call @rx_has_meta(%buf, %len) : (i64,i64) -> i64
    %regex = arith.cmpi ne, %meta, %z : i64
    %dp = llvm.mlir.addressof @g_search_prompt_dir : !llvm.ptr
    %dir = llvm.load %dp : !llvm.ptr -> i64
    %back = arith.cmpi ne, %dir, %z : i64
    %cp = llvm.mlir.addressof @g_search_prompt_count : !llvm.ptr
    %count = llvm.load %cp : !llvm.ptr -> i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    cf.cond_br %regex, ^compile, ^literal
  ^compile:
    %prog = llvm.call @rx_compile(%buf, %len) : (i64,i64) -> i64
    %bad = arith.cmpi slt, %prog, %z : i64
    %unused = llvm.mlir.undef : !llvm.struct<(i64,i64,i1)>
    cf.cond_br %bad, ^clear, ^find(%unused : !llvm.struct<(i64,i64,i1)>)
  ^literal:
    %one = llvm.mlir.constant(1 : i64) : i64
    %single = arith.cmpi eq, %len, %one : i64
    %icp = llvm.mlir.addressof @g_ignorecase : !llvm.ptr
    %ic = llvm.load %icp : !llvm.ptr -> i64
    %fold = arith.cmpi ne, %ic, %z : i64
    cf.cond_br %single, ^literal_query(%z : i64), ^preview_table
  ^preview_table:
    %size = llvm.mlir.constant(256 : i64) : i64
    %skip = llvm.alloca %size x i64 : (i64) -> !llvm.ptr
    %table = llvm.ptrtoint %skip : !llvm.ptr to i64
    llvm.call @search_fill_skip(%table, %buf, %len, %back, %fold) : (i64,i64,i64,i1,i1) -> ()
    cf.br ^literal_query(%table : i64)
  ^literal_query(%skip_table: i64):
    %prepared = llvm.call @search_literal_query(%buf, %skip_table, %fold) : (i64,i64,i1) -> !llvm.struct<(i64,i64,i1)>
    cf.br ^find(%prepared : !llvm.struct<(i64,i64,i1)>)
  ^find(%query: !llvm.struct<(i64,i64,i1)>):
    %pos = llvm.call @search_walk(%count, %len, %back, %regex, %cur, %query) : (i64,i64,i1,i1,i64,!llvm.struct<(i64,i64,i1)>) -> i64
    %hit = arith.cmpi sge, %pos, %z : i64
    cf.cond_br %hit, ^found, ^clear
  ^found:
    %literal_end = arith.addi %pos, %len : i64
    cf.cond_br %regex, ^regex_end, ^store(%pos, %literal_end : i64,i64)
  ^regex_end:
    %eaddr = llvm.mlir.addressof @g_rx_match_end : !llvm.ptr
    %me = llvm.load %eaddr : !llvm.ptr -> i64
    cf.br ^store(%pos, %me : i64,i64)
  ^clear:
    %none = llvm.mlir.constant(-1 : i64) : i64
    cf.br ^store(%none, %none : i64,i64)
  ^store(%start: i64, %end: i64):
    llvm.store %start, %startp : i64, !llvm.ptr
    llvm.store %end, %endp : i64, !llvm.ptr
    llvm.return
  }

  // Fit the visible part of the draft match for drawing only. The search
  // anchor and saved viewport must remain unchanged when the prompt closes.
  llvm.func internal @search_preview_view(%textrows: i64, %width: i64, %count: i64,
                                          %active: i1) -> !llvm.struct<(i64,i64)> {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %rp = llvm.mlir.addressof @g_rowoff : !llvm.ptr
    %rowoff = llvm.load %rp : !llvm.ptr -> i64
    %cp = llvm.mlir.addressof @g_coloff : !llvm.ptr
    %coloff = llvm.load %cp : !llvm.ptr -> i64
    %kp = llvm.mlir.addressof @g_hl_scan_kind : !llvm.ptr
    %kind = llvm.load %kp : !llvm.ptr -> i64
    %draft = arith.cmpi eq, %kind, %one : i64
    %preview = arith.andi %active, %draft : i1
    cf.cond_br %preview, ^check, ^out(%rowoff, %coloff : i64,i64)
  ^check:
    %sp = llvm.mlir.addressof @g_hl_scan_start : !llvm.ptr
    %start = llvm.load %sp : !llvm.ptr -> i64
    %hit = arith.cmpi sge, %start, %zero : i64
    cf.cond_br %hit, ^fit, ^out(%rowoff, %coloff : i64,i64)
  ^fit:
    %line = llvm.call @current_line(%start) : (i64) -> i64
    %line_view = llvm.call @fold_view_start(%line) : (i64) -> !llvm.struct<(i64,i64,i64)>
    %visible = llvm.extractvalue %line_view[0] : !llvm.struct<(i64,i64,i64)>
    %row = llvm.call @fit_view_row(%visible, %rowoff, %textrows) : (i64,i64,i64) -> i64
    %drawn = arith.cmpi eq, %visible, %line : i64
    cf.cond_br %drawn, ^measure, ^out(%row, %coloff : i64,i64)
  ^measure:
    %ep = llvm.mlir.addressof @g_hl_scan_end : !llvm.ptr
    %end = llvm.load %ep : !llvm.ptr -> i64
    %eol = llvm.call @line_end_offset(%line) : (i64) -> i64
    %line_end = arith.minui %end, %eol : i64
    %col = llvm.call @column_at_offset(%start, %line) : (i64,i64) -> i64
    %last_col = llvm.call @column_scan_from(%start, %col, %line_end) : (i64,i64,i64) -> i64
    %span = arith.subi %last_col, %col : i64
    %cells = arith.maxui %span, %one : i64
    %empty_span = llvm.mlir.undef : !llvm.struct<(i64,i64)>
    %with_col = llvm.insertvalue %col, %empty_span[0] : !llvm.struct<(i64,i64)>
    %cell = llvm.insertvalue %cells, %with_col[1] : !llvm.struct<(i64,i64)>
    %offset = llvm.call @fit_view_col(%cell, %coloff, %width, %count) : (!llvm.struct<(i64,i64)>,i64,i64,i64) -> i64
    cf.br ^out(%row, %offset : i64,i64)
  ^out(%top: i64, %left: i64):
    %empty = llvm.mlir.undef : !llvm.struct<(i64,i64)>
    %with_top = llvm.insertvalue %top, %empty[0] : !llvm.struct<(i64,i64)>
    %view = llvm.insertvalue %left, %with_top[1] : !llvm.struct<(i64,i64)>
    llvm.return %view : !llvm.struct<(i64,i64)>
  }

  // Reserve once so a paste or text frame is appended in full or not at all.
  llvm.func internal @search_append_text(%src: i64, %size: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %empty = arith.cmpi eq, %size, %zero : i64
    cf.cond_br %empty, ^out, ^reserve
  ^reserve:
    %bp = llvm.mlir.addressof @g_search : !llvm.ptr
    %cp = llvm.mlir.addressof @g_search_cap : !llvm.ptr
    %lp = llvm.mlir.addressof @g_search_len : !llvm.ptr
    %len = llvm.load %lp : !llvm.ptr -> i64
    %next = arith.addi %len, %size : i64
    %need = arith.addi %next, %one : i64
    %r = llvm.call @ensure_mapping(%bp, %cp, %need) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %failed = arith.cmpi slt, %r, %zero : i64
    cf.cond_br %failed, ^error, ^append
  ^append:
    %base = llvm.load %bp : !llvm.ptr -> i64
    %dst = arith.addi %base, %len : i64
    %copied = llvm.call @memcpy(%dst, %src, %size) : (i64,i64,i64) -> i64
    llvm.call @prompt_truncate(%bp, %lp, %next) : (!llvm.ptr,!llvm.ptr,i64) -> ()
    cf.br ^out
  ^error:
    %status = llvm.call @search_report_memory_error() : () -> i64
    llvm.return %r : i64
  ^out:
    llvm.return %zero : i64
  }

  // Compute the same match that Enter would accept even when the terminal
  // delivers these keys together and no preview has been rendered.
  llvm.func internal @search_extend_preview() -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %lf = llvm.mlir.constant(10 : i64) : i64
    %incp = llvm.mlir.addressof @g_incsearch : !llvm.ptr
    %inc = llvm.load %incp : !llvm.ptr -> i64
    %enabled = arith.cmpi ne, %inc, %zero : i64
    cf.cond_br %enabled, ^preview, ^unchanged
  ^preview:
    %slots = llvm.alloca %two x i64 : (i64) -> !llvm.ptr
    %endp = llvm.getelementptr %slots[%one] : (!llvm.ptr,i64) -> !llvm.ptr, i64
    llvm.call @incsearch_preview(%slots, %endp) : (!llvm.ptr,!llvm.ptr) -> ()
    %end = llvm.load %endp : !llvm.ptr -> i64
    %lenp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %len = llvm.load %lenp : !llvm.ptr -> i64
    %available = arith.cmpi ult, %end, %len : i64
    cf.cond_br %available, ^read, ^unchanged
  ^read:
    %text = llvm.call @pt_borrow_text() : () -> i64
    %next = arith.addi %text, %end : i64
    %byte = llvm.call @load_byte(%next, %zero) : (i64,i64) -> i64
    %newline = arith.cmpi eq, %byte, %lf : i64
    cf.cond_br %newline, ^unchanged, ^classify
  ^classify:
    %needs_escape = llvm.call @rx_meta_byte(%byte) : (i64) -> i1
    cf.cond_br %needs_escape, ^escaped, ^scalar
  ^escaped:
    %backslash = llvm.mlir.constant(92 : i64) : i64
    %pair = llvm.alloca %two x i8 : (i64) -> !llvm.ptr
    %address = llvm.ptrtoint %pair : !llvm.ptr to i64
    %escape = llvm.call @store_byte(%address, %zero, %backslash) : (i64,i64,i64) -> i64
    %character = llvm.call @store_byte(%address, %one, %byte) : (i64,i64,i64) -> i64
    %escaped_result = llvm.call @search_append_text(%address, %two) : (i64,i64) -> i64
    llvm.return %escaped_result : i64
  ^scalar:
    %width = llvm.call @utf8_len_at(%end) : (i64) -> i64
    %result = llvm.call @search_append_text(%next, %width) : (i64,i64) -> i64
    llvm.return %result : i64
  ^unchanged:
    llvm.return %zero : i64
  }

  llvm.func @search_key(%k: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c10 = llvm.mlir.constant(10 : i64) : i64
    %c13 = llvm.mlir.constant(13 : i64) : i64
    %ctrl_l = llvm.mlir.constant(12 : i64) : i64
    %ctrl_u = llvm.mlir.constant(21 : i64) : i64
    %ctrl_w = llvm.mlir.constant(23 : i64) : i64
    %c27 = llvm.mlir.constant(27 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %c127 = llvm.mlir.constant(127 : i64) : i64
    %first_special = llvm.mlir.constant(246 : i64) : i64
    %esc = arith.cmpi eq, %k, %c27 : i64
    cf.cond_br %esc, ^cancel, ^shistcheck
  ^shistcheck:
    %direction = llvm.call @hist_key_direction(%k) : (i64) -> i64
    %is_history = arith.cmpi ne, %direction, %c0 : i64
    cf.cond_br %is_history, ^history, ^n1
  ^n1:
    %ent = arith.cmpi eq, %k, %c13 : i64
    %ent2 = arith.cmpi eq, %k, %c10 : i64
    %entany = arith.ori %ent, %ent2 : i1
    cf.cond_br %entany, ^run, ^n2
  ^n2:
    %bs = arith.cmpi eq, %k, %c8 : i64
    %bs2 = arith.cmpi eq, %k, %c127 : i64
    %bsany = arith.ori %bs, %bs2 : i1
    cf.cond_br %bsany, ^back, ^check_clear
  ^check_clear:
    %clear_line = arith.cmpi eq, %k, %ctrl_u : i64
    cf.cond_br %clear_line, ^clear, ^check_word
  ^check_word:
    %delete_word = arith.cmpi eq, %k, %ctrl_w : i64
    cf.cond_br %delete_word, ^word, ^check_extend
  ^check_extend:
    %extend = arith.cmpi eq, %k, %ctrl_l : i64
    cf.cond_br %extend, ^append_preview, ^n3
  ^append_preview:
    %extended = llvm.call @search_extend_preview() : () -> i64
    llvm.return %extended : i64
  ^n3:
    %pr = arith.cmpi uge, %k, %c32 : i64
    %ordinary = arith.cmpi ult, %k, %first_special : i64
    %printable = arith.andi %pr, %ordinary : i1
    cf.cond_br %printable, ^append, ^done
  ^cancel:
    %mp = llvm.mlir.addressof @g_mode : !llvm.ptr
    llvm.store %c0, %mp : i64, !llvm.ptr
    cf.br ^clear
  ^clear:
    %bufp = llvm.mlir.addressof @g_search : !llvm.ptr
    %lp = llvm.mlir.addressof @g_search_len : !llvm.ptr
    llvm.call @prompt_truncate(%bufp, %lp, %c0) : (!llvm.ptr,!llvm.ptr,i64) -> ()
    cf.br ^done
  ^back:
    %bp = llvm.mlir.addressof @g_search : !llvm.ptr
    %lp2 = llvm.mlir.addressof @g_search_len : !llvm.ptr
    %removed = llvm.call @prompt_backspace(%bp, %lp2) : (!llvm.ptr,!llvm.ptr) -> i1
    cf.cond_br %removed, ^done, ^cancel
  ^word:
    %word_bufp = llvm.mlir.addressof @g_search : !llvm.ptr
    %word_lenp = llvm.mlir.addressof @g_search_len : !llvm.ptr
    llvm.call @prompt_delete_word(%word_bufp, %word_lenp) : (!llvm.ptr,!llvm.ptr) -> ()
    cf.br ^done
  ^append:
    %byte = arith.trunci %k : i64 to i8
    %scratch = llvm.alloca %c1 x i8 : (i64) -> !llvm.ptr
    llvm.store %byte, %scratch : i8, !llvm.ptr
    %address = llvm.ptrtoint %scratch : !llvm.ptr to i64
    %appended = llvm.call @search_append_text(%address, %c1) : (i64,i64) -> i64
    llvm.return %appended : i64
  ^history:
    %recall = llvm.call @search_hist_recall(%direction) : (i64) -> i64
    cf.br ^done
  ^run:
    %cp = llvm.mlir.addressof @g_search_prompt_count : !llvm.ptr
    %count = llvm.load %cp : !llvm.ptr -> i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %r = llvm.call @run_search(%count, %cur) : (i64,i64) -> i64
    llvm.return %r : i64
  ^done:
    llvm.return %c0 : i64
  }

  llvm.func internal @search_reserve_pattern(%len: i64) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %dp = llvm.mlir.addressof @g_last : !llvm.ptr
    %dc = llvm.mlir.addressof @g_last_cap : !llvm.ptr
    %need = arith.addi %len, %one : i64
    %error = llvm.call @ensure_mapping(%dp, %dc, %need) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    llvm.return %error : i64
  }

  llvm.func internal @search_publish_pattern(%src: i64, %len: i64, %compiled: i64) {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %owner = llvm.mlir.addressof @g_rx_search_program : !llvm.ptr
    llvm.store %compiled, %owner : i64, !llvm.ptr
    %rp = llvm.mlir.addressof @g_search_is_regex : !llvm.ptr
    llvm.store %compiled, %rp : i64, !llvm.ptr
    %dp = llvm.mlir.addressof @g_last : !llvm.ptr
    %dst = llvm.load %dp : !llvm.ptr -> i64
    %copied = llvm.call @memcpy(%dst, %src, %len) : (i64,i64,i64) -> i64
    %terminated = llvm.call @store_byte(%dst, %len, %zero) : (i64,i64,i64) -> i64
    %lp = llvm.mlir.addressof @g_last_len : !llvm.ptr
    llvm.store %len, %lp : i64, !llvm.ptr
    llvm.return
  }

  llvm.func internal @run_search(%count: i64, %anchor: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %mode = llvm.mlir.addressof @g_mode : !llvm.ptr
    llvm.store %c0, %mode : i64, !llvm.ptr
    %lp = llvm.mlir.addressof @g_search_len : !llvm.ptr
    %len = llvm.load %lp : !llvm.ptr -> i64
    %z = arith.cmpi eq, %len, %c0 : i64
    cf.cond_br %z, ^reuse(%c0 : i64), ^copy
  ^copy:
    %bp = llvm.mlir.addressof @g_search : !llvm.ptr
    %src = llvm.load %bp : !llvm.ptr -> i64
    %er = llvm.call @search_reserve_pattern(%len) : (i64) -> i64
    %bad = arith.cmpi slt, %er, %c0 : i64
    cf.cond_br %bad, ^memerr, ^classify
  ^classify:
    %meta = llvm.call @rx_has_meta(%src, %len) : (i64,i64) -> i64
    %isregex = arith.cmpi ne, %meta, %c0 : i64
    cf.cond_br %isregex, ^validate, ^skip
  ^validate:
    %prog = llvm.call @rx_compile(%src, %len) : (i64,i64) -> i64
    %invalid = arith.cmpi slt, %prog, %c0 : i64
    cf.cond_br %invalid, ^badpattern, ^copied(%c1 : i64)
  ^skip:
    llvm.call @search_build_skip_tables(%src, %len) : (i64,i64) -> ()
    cf.br ^copied(%c0 : i64)
  ^copied(%owner_state: i64):
    llvm.call @search_publish_pattern(%src, %len, %owner_state) : (i64,i64,i64) -> ()
    %shp = llvm.call @search_hist_push() : () -> i64
    cf.br ^reuse(%shp : i64)
  ^badpattern:
    %status = llvm.call @search_report_bad_pattern() : () -> i64
    llvm.return %prog : i64
  ^memerr:
    %memory = llvm.call @search_report_memory_error() : () -> i64
    llvm.return %er : i64
  ^reuse(%hist: i64):
    %draft_dir = llvm.mlir.addressof @g_search_prompt_dir : !llvm.ptr
    %chosen = llvm.load %draft_dir : !llvm.ptr -> i64
    %saved_dir = llvm.mlir.addressof @g_search_dir : !llvm.ptr
    llvm.store %chosen, %saved_dir : i64, !llvm.ptr
    %back = arith.cmpi ne, %chosen, %c0 : i64
    %e = llvm.call @search_execute(%back, %count, %anchor) : (i1,i64,i64) -> i64
    %warn = llvm.call @hist_report_error(%hist) : (i64) -> i64
    llvm.return %e : i64
  }

  llvm.func @search_next() -> i64 {
    %forward = arith.constant false
    %r = llvm.call @search_repeat(%forward) : (i1) -> i64
    llvm.return %r : i64
  }

  llvm.func @search_previous() -> i64 {
    %reverse = arith.constant true
    %r = llvm.call @search_repeat(%reverse) : (i1) -> i64
    llvm.return %r : i64
  }

  llvm.func internal @search_repeat(%reverse: i1) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %dp = llvm.mlir.addressof @g_search_dir : !llvm.ptr
    %saved = llvm.load %dp : !llvm.ptr -> i64
    %back = arith.cmpi ne, %saved, %zero : i64
    %direction = arith.xori %back, %reverse : i1
    %count = llvm.call @search_count() : () -> i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %r = llvm.call @search_execute(%direction, %count, %cur) : (i1,i64,i64) -> i64
    llvm.return %r : i64
  }

  llvm.mlir.global internal constant @m_search_no_word("No string under cursor") : !llvm.array<22 x i8>

  llvm.func @search_word(%rev: i64, %whole: i1) -> i64 {
    %z = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %two = arith.constant 2 : i64
    %small = arith.constant false
    %big = arith.constant true
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %line = llvm.call @current_line(%cur) : (i64) -> i64
    %bol = llvm.call @line_start(%line) : (i64) -> i64
    %eol = llvm.call @line_end_offset(%line) : (i64) -> i64
    // Prefer a keyword at or after the cursor over a punctuation WORD.
    // Remember the first nonblank byte while looking for a keyword.
    cf.br ^find(%cur, %eol : i64,i64)
  ^find(%at: i64, %fallback: i64):
    %inside = arith.cmpi ult, %at, %eol : i64
    cf.cond_br %inside, ^classify, ^punctuation
  ^classify:
    %byte = llvm.call @doc_byte_at(%at) : (i64) -> i64
    %class = llvm.call @word_byte_class(%byte, %small) : (i64,i1) -> i64
    %keyword = arith.cmpi eq, %class, %one : i64
    cf.cond_br %keyword, ^back(%at, %small : i64,i1), ^advance
  ^advance:
    %nonblank = arith.cmpi ne, %class, %z : i64
    %first = arith.cmpi eq, %fallback, %eol : i64
    %remember = arith.andi %nonblank, %first : i1
    %candidate = arith.select %remember, %at, %fallback : i64
    %next = arith.addi %at, %one : i64
    cf.br ^find(%next, %candidate : i64,i64)
  ^punctuation:
    %absent = arith.cmpi eq, %fallback, %eol : i64
    cf.cond_br %absent, ^no_word, ^back(%fallback, %big : i64,i1)
  ^back(%p: i64, %is_big: i1):
    %at_start = arith.cmpi eq, %p, %bol : i64
    cf.cond_br %at_start, ^fwd(%p, %p : i64,i64), ^prev
  ^prev:
    %previous = arith.subi %p, %one : i64
    %prior = llvm.call @doc_byte_at(%previous) : (i64) -> i64
    %prior_class = llvm.call @word_byte_class(%prior, %is_big) : (i64,i1) -> i64
    %part = arith.cmpi eq, %prior_class, %one : i64
    cf.cond_br %part, ^back(%previous, %is_big : i64,i1), ^fwd(%p, %p : i64,i64)
  ^fwd(%start: i64, %pos: i64):
    %past = arith.cmpi uge, %pos, %eol : i64
    cf.cond_br %past, ^reserve(%pos : i64), ^scan
  ^scan:
    %current = llvm.call @doc_byte_at(%pos) : (i64) -> i64
    %kind = llvm.call @word_byte_class(%current, %is_big) : (i64,i1) -> i64
    %same = arith.cmpi eq, %kind, %one : i64
    %following = arith.addi %pos, %one : i64
    cf.cond_br %same, ^fwd(%start, %following : i64,i64), ^reserve(%pos : i64)
  ^reserve(%end: i64):
    %bounded = arith.xori %is_big, %big : i1
    %whole_keyword = arith.andi %whole, %bounded : i1
    %payload = arith.subi %end, %start : i64
    %four = arith.constant 4 : i64
    %extra = arith.select %whole_keyword, %four, %z : i64
    %keyword_len = arith.addi %payload, %extra : i64
    %escaped_capacity = arith.muli %payload, %two : i64
    %len = arith.select %is_big, %escaped_capacity, %keyword_len : i64
    %bp = llvm.mlir.addressof @g_search : !llvm.ptr
    %bc = llvm.mlir.addressof @g_search_cap : !llvm.ptr
    %need = arith.addi %len, %one : i64
    %er = llvm.call @ensure_mapping(%bp, %bc, %need) : (!llvm.ptr, !llvm.ptr, i64) -> i64
    %failed = arith.cmpi slt, %er, %z : i64
    cf.cond_br %failed, ^memory_error, ^finish
  ^memory_error:
    %status = llvm.call @search_report_memory_error() : () -> i64
    llvm.return %er : i64
  ^finish:
    %buf = llvm.load %bp : !llvm.ptr -> i64
    %escape = arith.constant 92 : i64
    cf.cond_br %is_big, ^quote(%start, %z : i64,i64), ^keyword_pattern
  ^keyword_pattern:
    cf.cond_br %whole_keyword, ^bounded, ^write(%buf : i64)
  ^bounded:
    %letter_b = llvm.mlir.constant(98 : i64) : i64
    %first_mark = llvm.call @store_byte(%buf, %z, %escape) : (i64,i64,i64) -> i64
    %second_mark = llvm.call @store_byte(%buf, %one, %letter_b) : (i64,i64,i64) -> i64
    %tail = arith.addi %payload, %two : i64
    %tail1 = arith.addi %tail, %one : i64
    %last_mark = llvm.call @store_byte(%buf, %tail, %escape) : (i64,i64,i64) -> i64
    %last_b = llvm.call @store_byte(%buf, %tail1, %letter_b) : (i64,i64,i64) -> i64
    %wrapped = arith.addi %buf, %two : i64
    cf.br ^write(%wrapped : i64)
  ^write(%dst: i64):
    %copy = llvm.call @doc_copy_range(%start, %dst, %payload) : (i64,i64,i64) -> i64
    cf.br ^publish(%keyword_len : i64)
  ^quote(%src: i64, %offset: i64):
    %finished = arith.cmpi eq, %src, %end : i64
    cf.cond_br %finished, ^publish(%offset : i64), ^quote_byte
  ^quote_byte:
    %raw = llvm.call @doc_byte_at(%src) : (i64) -> i64
    %meta = llvm.call @rx_meta_byte(%raw) : (i64) -> i1
    cf.cond_br %meta, ^prefix, ^literal(%offset : i64)
  ^prefix:
    %escaped = llvm.call @store_byte(%buf, %offset, %escape) : (i64,i64,i64) -> i64
    %after_escape = arith.addi %offset, %one : i64
    cf.br ^literal(%after_escape : i64)
  ^literal(%out: i64):
    %written = llvm.call @store_byte(%buf, %out, %raw) : (i64,i64,i64) -> i64
    %src_next = arith.addi %src, %one : i64
    %dst_next = arith.addi %out, %one : i64
    cf.br ^quote(%src_next, %dst_next : i64,i64)
  ^publish(%length: i64):
    %sn = llvm.call @store_byte(%buf, %length, %z) : (i64,i64,i64) -> i64
    %lp = llvm.mlir.addressof @g_search_len : !llvm.ptr
    llvm.store %length, %lp : i64, !llvm.ptr
    %dirp = llvm.mlir.addressof @g_search_prompt_dir : !llvm.ptr
    llvm.store %rev, %dirp : i64, !llvm.ptr
    %count = llvm.call @search_count() : () -> i64
    %r = llvm.call @run_search(%count, %start) : (i64,i64) -> i64
    llvm.return %r : i64
  ^no_word:
    %message = llvm.mlir.addressof @m_search_no_word : !llvm.ptr
    %size = arith.constant 22 : i64
    %reported = llvm.call @set_status_global(%message, %size) : (!llvm.ptr,i64) -> i64
    %not_found = arith.constant -1 : i64
    llvm.return %not_found : i64
  }


