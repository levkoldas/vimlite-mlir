// One buffer-owned mapping: visible-span count, greatest fold end, sorted
// (start, end, closed) records, then disjoint visible closed spans.
// The derived spans let both coordinate transforms binary-search instead of
// rescanning every fold for each screen row. Nested spans consume no rows.
  llvm.mlir.global internal @g_history_folds(0 : i64) : i64
  llvm.mlir.global internal @g_history_folds_cap(0 : i64) : i64
  llvm.mlir.global internal @g_history_fold_count(0 : i64) : i64
  llvm.mlir.global internal @g_fold_geometry_changed(0 : i64) : i64

  llvm.func internal @fold_records() -> i64 {
    %slot = llvm.mlir.addressof @g_folds : !llvm.ptr
    %base = llvm.load %slot : !llvm.ptr -> i64
    %header = llvm.mlir.constant(16 : i64) : i64
    %out = arith.addi %base, %header : i64
    llvm.return %out : i64
  }

  llvm.func internal @fold_record(%base: i64, %idx: i64) -> i64 {
    %size = llvm.mlir.constant(24 : i64) : i64
    %off = arith.muli %idx, %size : i64
    %out = arith.addi %base, %off : i64
    llvm.return %out : i64
  }

  llvm.func internal @fold_reserve_in(%slot: !llvm.ptr, %cap: !llvm.ptr, %n: i64) -> i64 {
    %header = llvm.mlir.constant(16 : i64) : i64
    %size = llvm.mlir.constant(48 : i64) : i64
    %bytes = arith.muli %n, %size : i64
    %need = arith.addi %bytes, %header : i64
    %result = llvm.call @ensure_mapping(%slot, %cap, %need) : (!llvm.ptr, !llvm.ptr, i64) -> i64
    llvm.return %result : i64
  }

  llvm.func internal @fold_reserve(%n: i64) -> i64 {
    %slot = llvm.mlir.addressof @g_folds : !llvm.ptr
    %cap = llvm.mlir.addressof @g_folds_cap : !llvm.ptr
    %result = llvm.call @fold_reserve_in(%slot, %cap, %n) : (!llvm.ptr, !llvm.ptr, i64) -> i64
    llvm.return %result : i64
  }

  llvm.func internal @fold_history_reserve() -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %np = llvm.mlir.addressof @g_fold_count : !llvm.ptr
    %n = llvm.load %np : !llvm.ptr -> i64
    %empty = arith.cmpi eq, %n, %zero : i64
    cf.cond_br %empty, ^out(%zero : i64), ^reserve
  ^reserve:
    %saved = llvm.mlir.addressof @g_history_folds : !llvm.ptr
    %cap = llvm.mlir.addressof @g_history_folds_cap : !llvm.ptr
    %r = llvm.call @fold_reserve_in(%saved, %cap, %n) : (!llvm.ptr, !llvm.ptr, i64) -> i64
    cf.br ^out(%r : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  llvm.func internal @fold_history_capture_reserved() {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %np = llvm.mlir.addressof @g_fold_count : !llvm.ptr
    %n = llvm.load %np : !llvm.ptr -> i64
    %empty = arith.cmpi eq, %n, %zero : i64
    cf.cond_br %empty, ^publish, ^copy
  ^copy:
    %saved = llvm.mlir.addressof @g_history_folds : !llvm.ptr
    %live = llvm.mlir.addressof @g_folds : !llvm.ptr
    %src = llvm.load %live : !llvm.ptr -> i64
    %ptr = llvm.inttoptr %src : i64 to !llvm.ptr
    %visible = llvm.load %ptr : !llvm.ptr -> i64
    %records = arith.addi %n, %visible : i64
    %header = llvm.mlir.constant(16 : i64) : i64
    %bytes = llvm.call @fold_record(%header, %records) : (i64, i64) -> i64
    %dst = llvm.load %saved : !llvm.ptr -> i64
    %copy = llvm.call @memcpy(%dst, %src, %bytes) : (i64, i64, i64) -> i64
    cf.br ^publish
  ^publish:
    %saved_n = llvm.mlir.addressof @g_history_fold_count : !llvm.ptr
    llvm.store %n, %saved_n : i64, !llvm.ptr
    %changed = llvm.mlir.addressof @g_fold_geometry_changed : !llvm.ptr
    llvm.store %zero, %changed : i64, !llvm.ptr
    llvm.return
  }

  llvm.func internal @fold_history_change_geometry() {
    %changed = llvm.mlir.addressof @g_fold_geometry_changed : !llvm.ptr
    %one = llvm.mlir.constant(1 : i64) : i64
    llvm.store %one, %changed : i64, !llvm.ptr
    llvm.return
  }

  llvm.func internal @fold_history_restore() {
    %z = llvm.mlir.constant(0 : i64) : i64
    %changed = llvm.mlir.addressof @g_fold_geometry_changed : !llvm.ptr
    %value = llvm.load %changed : !llvm.ptr -> i64
    %needs_swap = arith.cmpi ne, %value, %z : i64
    // Character-only edits leave current fold commands and visibility intact.
    cf.cond_br %needs_swap, ^swap, ^done
  ^swap:
    %live = llvm.mlir.addressof @g_folds : !llvm.ptr
    %cap = llvm.mlir.addressof @g_folds_cap : !llvm.ptr
    %count = llvm.mlir.addressof @g_fold_count : !llvm.ptr
    %saved = llvm.mlir.addressof @g_history_folds : !llvm.ptr
    %saved_cap = llvm.mlir.addressof @g_history_folds_cap : !llvm.ptr
    %saved_count = llvm.mlir.addressof @g_history_fold_count : !llvm.ptr
    %a = llvm.call @history_swap_word(%live, %saved) : (!llvm.ptr, !llvm.ptr) -> i64
    %b = llvm.call @history_swap_word(%cap, %saved_cap) : (!llvm.ptr, !llvm.ptr) -> i64
    %c = llvm.call @history_swap_word(%count, %saved_count) : (!llvm.ptr, !llvm.ptr) -> i64
    cf.br ^done
  ^done:
    llvm.return
  }

  llvm.func internal @fold_write(%ptr: i64, %start: i64, %end: i64, %data: i64) {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %stored_start = llvm.call @store_u64(%ptr, %z, %start) : (i64, i64, i64) -> i64
    %stored_end = llvm.call @store_u64(%ptr, %one, %end) : (i64, i64, i64) -> i64
    %stored_data = llvm.call @store_u64(%ptr, %two, %data) : (i64, i64, i64) -> i64
    llvm.return
  }

  llvm.func @fold_clear() {
    %z = llvm.mlir.constant(0 : i64) : i64
    %cp = llvm.mlir.addressof @g_fold_count : !llvm.ptr
    llvm.store %z, %cp : i64, !llvm.ptr
    llvm.call @syntax_invalidate_spans() : () -> ()
    llvm.return
  }

  llvm.func internal @fold_index(%n: i64) {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %none = llvm.mlir.constant(-1 : i64) : i64
    %cp = llvm.mlir.addressof @g_fold_count : !llvm.ptr
    llvm.store %n, %cp : i64, !llvm.ptr
    llvm.call @syntax_invalidate_spans() : () -> ()
    %empty = arith.cmpi eq, %n, %z : i64
    cf.cond_br %empty, ^done, ^init
  ^init:
    %folds = llvm.call @fold_records() : () -> i64
    %spans = llvm.call @fold_record(%folds, %n) : (i64, i64) -> i64
    cf.br ^loop(%z, %z, %none, %z, %z : i64, i64, i64, i64, i64)
  ^loop(%i: i64, %used: i64, %prev_end: i64, %hidden: i64, %last: i64):
    %more = arith.cmpi ult, %i, %n : i64
    cf.cond_br %more, ^check, ^publish
  ^check:
    %at = llvm.call @fold_record(%folds, %i) : (i64, i64) -> i64
    %start = llvm.call @load_u64(%at, %z) : (i64, i64) -> i64
    %end = llvm.call @load_u64(%at, %one) : (i64, i64) -> i64
    %last_end = arith.maxui %last, %end : i64
    %closed = llvm.call @load_u64(%at, %two) : (i64, i64) -> i64
    %isclosed = arith.cmpi ne, %closed, %z : i64
    %visible = arith.cmpi sgt, %start, %prev_end : i64
    %add = arith.andi %isclosed, %visible : i1
    %next = arith.addi %i, %one : i64
    cf.cond_br %add, ^span, ^loop(%next, %used, %prev_end, %hidden, %last_end : i64, i64, i64, i64, i64)
  ^span:
    %row = arith.subi %start, %hidden : i64
    %dest = llvm.call @fold_record(%spans, %used) : (i64, i64) -> i64
    llvm.call @fold_write(%dest, %start, %end, %row) : (i64, i64, i64, i64) -> ()
    %length = arith.subi %end, %start : i64
    %hidden_next = arith.addi %hidden, %length : i64
    %used_next = arith.addi %used, %one : i64
    cf.br ^loop(%next, %used_next, %end, %hidden_next, %last_end : i64, i64, i64, i64, i64)
  ^publish:
    %slot = llvm.mlir.addressof @g_folds : !llvm.ptr
    %base = llvm.load %slot : !llvm.ptr -> i64
    %ptr = llvm.inttoptr %base : i64 to !llvm.ptr
    llvm.store %used, %ptr : i64, !llvm.ptr
    %last_field = llvm.getelementptr %ptr[1] : (!llvm.ptr) -> !llvm.ptr, i64
    llvm.store %last, %last_field : i64, !llvm.ptr
    cf.br ^done
  ^done:
    llvm.return
  }

  llvm.func internal @fold_spans() -> !llvm.struct<(i64,i64)> {
    %z = llvm.mlir.constant(0 : i64) : i64
    %header = llvm.mlir.constant(16 : i64) : i64
    %cp = llvm.mlir.addressof @g_fold_count : !llvm.ptr
    %n = llvm.load %cp : !llvm.ptr -> i64
    %empty = arith.cmpi eq, %n, %z : i64
    cf.cond_br %empty, ^result(%z, %z : i64, i64), ^load
  ^load:
    %slot = llvm.mlir.addressof @g_folds : !llvm.ptr
    %base = llvm.load %slot : !llvm.ptr -> i64
    %ptr = llvm.inttoptr %base : i64 to !llvm.ptr
    %used = llvm.load %ptr : !llvm.ptr -> i64
    %records = arith.addi %base, %header : i64
    %spans = llvm.call @fold_record(%records, %n) : (i64, i64) -> i64
    cf.br ^result(%spans, %used : i64, i64)
  ^result(%first: i64, %count: i64):
    %empty_pair = llvm.mlir.undef : !llvm.struct<(i64,i64)>
    %with_first = llvm.insertvalue %first, %empty_pair[0] : !llvm.struct<(i64,i64)>
    %pair = llvm.insertvalue %count, %with_first[1] : !llvm.struct<(i64,i64)>
    llvm.return %pair : !llvm.struct<(i64,i64)>
  }

  llvm.func internal @fold_bound(%base: i64, %count: i64, %key: i64, %stride: i64, %include_key: i1) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    cf.br ^loop(%z, %count : i64, i64)
  ^loop(%lo: i64, %hi: i64):
    %more = arith.cmpi ult, %lo, %hi : i64
    cf.cond_br %more, ^probe, ^finish
  ^probe:
    %span = arith.subi %hi, %lo : i64
    %half = arith.shrui %span, %one : i64
    %mid = arith.addi %lo, %half : i64
    %offset = arith.muli %mid, %stride : i64
    %at = arith.addi %base, %offset : i64
    %ptr = llvm.inttoptr %at : i64 to !llvm.ptr
    %value = llvm.load %ptr : !llvm.ptr -> i64
    %strict = arith.cmpi ult, %value, %key : i64
    %inclusive = arith.cmpi ule, %value, %key : i64
    %before = arith.select %include_key, %inclusive, %strict : i1
    %next = arith.addi %mid, %one : i64
    cf.cond_br %before, ^loop(%next, %hi : i64, i64), ^loop(%lo, %mid : i64, i64)
  ^finish:
    llvm.return %lo : i64
  }

  // Find the preceding closed span. On display rows the header itself still
  // uses the previous span's offset, so the display-row comparison is strict.
  llvm.func internal @fold_lookup(%key: i64, %by_row: i1) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %row_field = llvm.mlir.constant(16 : i64) : i64
    %stride = llvm.mlir.constant(24 : i64) : i64
    %bounds = llvm.call @fold_spans() : () -> !llvm.struct<(i64,i64)>
    %spans = llvm.extractvalue %bounds[0] : !llvm.struct<(i64,i64)>
    %count = llvm.extractvalue %bounds[1] : !llvm.struct<(i64,i64)>
    %field = arith.select %by_row, %row_field, %z : i64
    %base = arith.addi %spans, %field : i64
    %true = arith.constant true
    %include_key = arith.xori %by_row, %true : i1
    %lo = llvm.call @fold_bound(%base, %count, %key, %stride, %include_key) : (i64, i64, i64, i64, i1) -> i64
    %found = arith.cmpi ne, %lo, %z : i64
    cf.cond_br %found, ^hit, ^miss
  ^hit:
    %last = arith.subi %lo, %one : i64
    %out = llvm.call @fold_record(%spans, %last) : (i64, i64) -> i64
    llvm.return %out : i64
  ^miss:
    llvm.return %z : i64
  }

  // Start at the first visible line of the viewport. A pane's stored top
  // line may be hidden by a fold closed in another pane on the same buffer.
  llvm.func internal @fold_view_start(%line: i64) -> !llvm.struct<(i64,i64,i64)> {
    %z = llvm.mlir.constant(0 : i64) : i64
    %end_field = llvm.mlir.constant(8 : i64) : i64
    %stride = llvm.mlir.constant(24 : i64) : i64
    %strict = arith.constant false
    %bounds = llvm.call @fold_spans() : () -> !llvm.struct<(i64,i64)>
    %spans = llvm.extractvalue %bounds[0] : !llvm.struct<(i64,i64)>
    %count = llvm.extractvalue %bounds[1] : !llvm.struct<(i64,i64)>
    %ends = arith.addi %spans, %end_field : i64
    %i = llvm.call @fold_bound(%ends, %count, %line, %stride, %strict) : (i64, i64, i64, i64, i1) -> i64
    %at = llvm.call @fold_record(%spans, %i) : (i64, i64) -> i64
    %limit = llvm.call @fold_record(%spans, %count) : (i64, i64) -> i64
    %has_span = arith.cmpi ult, %at, %limit : i64
    cf.cond_br %has_span, ^normalize, ^result(%line : i64)
  ^normalize:
    %start = llvm.call @load_u64(%at, %z) : (i64, i64) -> i64
    %visible = arith.minui %line, %start : i64
    cf.br ^result(%visible : i64)
  ^result(%top: i64):
    %empty = llvm.mlir.undef : !llvm.struct<(i64,i64,i64)>
    %with_line = llvm.insertvalue %top, %empty[0] : !llvm.struct<(i64,i64,i64)>
    %with_span = llvm.insertvalue %at, %with_line[1] : !llvm.struct<(i64,i64,i64)>
    %view = llvm.insertvalue %limit, %with_span[2] : !llvm.struct<(i64,i64,i64)>
    llvm.return %view : !llvm.struct<(i64,i64,i64)>
  }

  // Advance one screen row, consuming a closed span only at its header.
  llvm.func internal @fold_view_step(%line: i64, %span: i64, %limit: i64) -> !llvm.struct<(i64,i64)> {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %size = llvm.mlir.constant(24 : i64) : i64
    %has_span = arith.cmpi ult, %span, %limit : i64
    cf.cond_br %has_span, ^check, ^next(%line, %span : i64, i64)
  ^check:
    %start = llvm.call @load_u64(%span, %z) : (i64, i64) -> i64
    %header = arith.cmpi eq, %start, %line : i64
    cf.cond_br %header, ^skip, ^next(%line, %span : i64, i64)
  ^skip:
    %end = llvm.call @load_u64(%span, %one) : (i64, i64) -> i64
    %after = arith.addi %span, %size : i64
    cf.br ^next(%end, %after : i64, i64)
  ^next(%prev: i64, %pending: i64):
    %next_line = arith.addi %prev, %one : i64
    %empty = llvm.mlir.undef : !llvm.struct<(i64,i64)>
    %with_line = llvm.insertvalue %next_line, %empty[0] : !llvm.struct<(i64,i64)>
    %view = llvm.insertvalue %pending, %with_line[1] : !llvm.struct<(i64,i64)>
    llvm.return %view : !llvm.struct<(i64,i64)>
  }

  // A hidden line maps to its visible fold header's row.
  llvm.func @fold_visible_row(%line: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %by_line = arith.constant false
    %at = llvm.call @fold_lookup(%line, %by_line) : (i64, i1) -> i64
    %found = arith.cmpi ne, %at, %z : i64
    cf.cond_br %found, ^span, ^plain
  ^span:
    %end = llvm.call @load_u64(%at, %one) : (i64, i64) -> i64
    %header = llvm.call @load_u64(%at, %two) : (i64, i64) -> i64
    %at_least_end = arith.maxui %end, %line : i64
    %after = arith.subi %at_least_end, %end : i64
    %visible = arith.addi %header, %after : i64
    llvm.return %visible : i64
  ^plain:
    llvm.return %line : i64
  }

  llvm.func @fold_visible_line(%row: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %by_row = arith.constant true
    %at = llvm.call @fold_lookup(%row, %by_row) : (i64, i1) -> i64
    %found = arith.cmpi ne, %at, %z : i64
    cf.cond_br %found, ^span, ^plain
  ^span:
    %end = llvm.call @load_u64(%at, %one) : (i64, i64) -> i64
    %header = llvm.call @load_u64(%at, %two) : (i64, i64) -> i64
    %after = arith.subi %row, %header : i64
    %line = arith.addi %end, %after : i64
    llvm.return %line : i64
  ^plain:
    llvm.return %row : i64
  }

  llvm.func @fold_offset_line(%line: i64, %delta: i64, %last: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %row = llvm.call @fold_visible_row(%line) : (i64) -> i64
    %bottom = llvm.call @fold_visible_row(%last) : (i64) -> i64
    %requested = arith.addi %row, %delta : i64
    %nonnegative = arith.maxsi %requested, %z : i64
    %target = arith.minui %nonnegative, %bottom : i64
    %result = llvm.call @fold_visible_line(%target) : (i64) -> i64
    llvm.return %result : i64
  }

  llvm.func @fold_closed_end(%line: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %by_line = arith.constant false
    %at = llvm.call @fold_lookup(%line, %by_line) : (i64, i1) -> i64
    %found = arith.cmpi ne, %at, %z : i64
    cf.cond_br %found, ^span, ^plain
  ^span:
    %start = llvm.call @load_u64(%at, %z) : (i64, i64) -> i64
    %end = llvm.call @load_u64(%at, %one) : (i64, i64) -> i64
    %header = arith.cmpi eq, %line, %start : i64
    %result = arith.select %header, %end, %line : i64
    llvm.return %result : i64
  ^plain:
    llvm.return %line : i64
  }

  // The innermost open fold and first closed fold visible from this row.
  // Descendants of a closed fold never participate in selection.
  llvm.func internal @fold_select(%line: i64) -> !llvm.struct<(i64,i64)> {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %cp = llvm.mlir.addressof @g_fold_count : !llvm.ptr
    %n = llvm.load %cp : !llvm.ptr -> i64
    %folds = llvm.call @fold_records() : () -> i64
    cf.br ^loop(%z, %z : i64, i64)
  ^loop(%i: i64, %candidate: i64):
    %more = arith.cmpi ult, %i, %n : i64
    cf.cond_br %more, ^start, ^result(%candidate, %z : i64,i64)
  ^start:
    %at = llvm.call @fold_record(%folds, %i) : (i64, i64) -> i64
    %first = llvm.call @load_u64(%at, %z) : (i64, i64) -> i64
    %past = arith.cmpi ugt, %first, %line : i64
    cf.cond_br %past, ^result(%candidate, %z : i64,i64), ^end
  ^end:
    %last = llvm.call @load_u64(%at, %one) : (i64, i64) -> i64
    %inside = arith.cmpi ule, %line, %last : i64
    %next = arith.addi %i, %one : i64
    cf.cond_br %inside, ^check, ^loop(%next, %candidate : i64, i64)
  ^check:
    %closed = llvm.call @load_u64(%at, %two) : (i64, i64) -> i64
    %isclosed = arith.cmpi ne, %closed, %z : i64
    cf.cond_br %isclosed, ^result(%candidate, %at : i64,i64), ^loop(%next, %at : i64,i64)
  ^result(%open: i64, %shut: i64):
    %empty = llvm.mlir.undef : !llvm.struct<(i64,i64)>
    %pair0 = llvm.insertvalue %open, %empty[0] : !llvm.struct<(i64,i64)>
    %pair = llvm.insertvalue %shut, %pair0[1] : !llvm.struct<(i64,i64)>
    llvm.return %pair : !llvm.struct<(i64,i64)>
  }

  llvm.func @fold_set_at(%line: i64, %close: i1) {
    %z = llvm.mlir.constant(0 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %targets = llvm.call @fold_select(%line) : (i64) -> !llvm.struct<(i64,i64)>
    %open = llvm.extractvalue %targets[0] : !llvm.struct<(i64,i64)>
    %shut = llvm.extractvalue %targets[1] : !llvm.struct<(i64,i64)>
    %dest = arith.select %close, %open, %shut : i64
    %found = arith.cmpi ne, %dest, %z : i64
    cf.cond_br %found, ^set, ^done
  ^set:
    %flag = arith.extui %close : i1 to i64
    %updated_flag = llvm.call @store_u64(%dest, %two, %flag) : (i64, i64, i64) -> i64
    %cp = llvm.mlir.addressof @g_fold_count : !llvm.ptr
    %n = llvm.load %cp : !llvm.ptr -> i64
    llvm.call @fold_index(%n) : (i64) -> ()
    cf.br ^done
  ^done:
    llvm.return
  }

  // Removing one entry promotes its descendants; a recursive removal drops
  // that entire contiguous range from the preorder vector.
  llvm.func internal @fold_delete_at(%line: i64, %recursive: i1) {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %bytes_per_fold = llvm.mlir.constant(24 : i64) : i64
    %targets = llvm.call @fold_select(%line) : (i64) -> !llvm.struct<(i64,i64)>
    %open = llvm.extractvalue %targets[0] : !llvm.struct<(i64,i64)>
    %shut = llvm.extractvalue %targets[1] : !llvm.struct<(i64,i64)>
    %closed = arith.cmpi ne, %shut, %zero : i64
    %first = arith.select %closed, %shut, %open : i64
    %found = arith.cmpi ne, %first, %zero : i64
    cf.cond_br %found, ^range, ^done
  ^range:
    %cp = llvm.mlir.addressof @g_fold_count : !llvm.ptr
    %n = llvm.load %cp : !llvm.ptr -> i64
    %base = llvm.call @fold_records() : () -> i64
    %end = llvm.call @fold_record(%base, %n) : (i64,i64) -> i64
    %next = arith.addi %first, %bytes_per_fold : i64
    cf.cond_br %recursive, ^descendants, ^erase(%next : i64)
  ^descendants:
    %last = llvm.call @load_u64(%first, %one) : (i64,i64) -> i64
    %inclusive = arith.constant true
    %bound = llvm.call @fold_bound(%base, %n, %last, %bytes_per_fold, %inclusive) : (i64,i64,i64,i64,i1) -> i64
    %after_subtree = llvm.call @fold_record(%base, %bound) : (i64,i64) -> i64
    cf.br ^erase(%after_subtree : i64)
  ^erase(%tail: i64):
    %moved_bytes = arith.subi %end, %tail : i64
    %copied = llvm.call @memmove(%first, %tail, %moved_bytes) : (i64,i64,i64) -> i64
    %removed_bytes = arith.subi %tail, %first : i64
    %removed = arith.divui %removed_bytes, %bytes_per_fold : i64
    %remaining = arith.subi %n, %removed : i64
    llvm.call @fold_index(%remaining) : (i64) -> ()
    cf.br ^done
  ^done:
    llvm.return
  }

  llvm.func @fold_all(%closed: i64) {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %cp = llvm.mlir.addressof @g_fold_count : !llvm.ptr
    %n = llvm.load %cp : !llvm.ptr -> i64
    %folds = llvm.call @fold_records() : () -> i64
    cf.br ^loop(%z : i64)
  ^loop(%i: i64):
    %more = arith.cmpi ult, %i, %n : i64
    cf.cond_br %more, ^store, ^finish
  ^store:
    %at = llvm.call @fold_record(%folds, %i) : (i64, i64) -> i64
    %updated_closed = llvm.call @store_u64(%at, %two, %closed) : (i64, i64, i64) -> i64
    %next = arith.addi %i, %one : i64
    cf.br ^loop(%next : i64)
  ^finish:
    llvm.call @fold_index(%n) : (i64) -> ()
    llvm.return
  }

  llvm.func internal @fold_hidden_span(%line: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %by_line = arith.constant false
    %at = llvm.call @fold_lookup(%line, %by_line) : (i64, i1) -> i64
    %found = arith.cmpi ne, %at, %z : i64
    cf.cond_br %found, ^check, ^done(%z : i64)
  ^check:
    %start = llvm.call @load_u64(%at, %z) : (i64, i64) -> i64
    %end = llvm.call @load_u64(%at, %one) : (i64, i64) -> i64
    %after_head = arith.cmpi ugt, %line, %start : i64
    %before_end = arith.cmpi ule, %line, %end : i64
    %hidden = arith.andi %after_head, %before_end : i1
    %result = arith.select %hidden, %at, %z : i64
    cf.br ^done(%result : i64)
  ^done(%out: i64):
    llvm.return %out : i64
  }

  // Linewise absolute targets inside a closed fold select its visible header.
  llvm.func internal @fold_closed_start(%line: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %at = llvm.call @fold_hidden_span(%line) : (i64) -> i64
    %hidden = arith.cmpi ne, %at, %z : i64
    cf.cond_br %hidden, ^span, ^plain
  ^span:
    %start = llvm.call @load_u64(%at, %z) : (i64, i64) -> i64
    llvm.return %start : i64
  ^plain:
    llvm.return %line : i64
  }

  llvm.func @fold_snap_cursor() -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %cp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %cp : !llvm.ptr -> i64
    %np = llvm.mlir.addressof @g_fold_count : !llvm.ptr
    %n = llvm.load %np : !llvm.ptr -> i64
    %has = arith.cmpi ne, %n, %z : i64
    cf.cond_br %has, ^check, ^done(%cur : i64)
  ^check:
    %line = llvm.call @current_line(%cur) : (i64) -> i64
    %at = llvm.call @fold_hidden_span(%line) : (i64) -> i64
    %hidden = arith.cmpi ne, %at, %z : i64
    cf.cond_br %hidden, ^snap, ^done(%cur : i64)
  ^snap:
    %head = llvm.call @load_u64(%at, %z) : (i64, i64) -> i64
    %start = llvm.call @line_start(%head) : (i64) -> i64
    llvm.store %start, %cp : i64, !llvm.ptr
    cf.br ^done(%start : i64)
  ^done(%out: i64):
    llvm.return %out : i64
  }

  // Absolute jumps and searches keep their exact destination. Open only the
  // folds whose bodies cover it, leaving nested folds starting there closed.
  llvm.func @fold_reveal(%line: i64) {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %span = llvm.call @fold_hidden_span(%line) : (i64) -> i64
    %hidden = arith.cmpi ne, %span, %z : i64
    cf.cond_br %hidden, ^init, ^done
  ^init:
    %cp = llvm.mlir.addressof @g_fold_count : !llvm.ptr
    %n = llvm.load %cp : !llvm.ptr -> i64
    %folds = llvm.call @fold_records() : () -> i64
    // Any earlier ancestor of this visible closed span is already open.
    %start_line = llvm.call @load_u64(%span, %z) : (i64,i64) -> i64
    %stride = llvm.mlir.constant(24 : i64) : i64
    %strict = arith.constant false
    %first = llvm.call @fold_bound(%folds, %n, %start_line, %stride, %strict) : (i64,i64,i64,i64,i1) -> i64
    cf.br ^loop(%first : i64)
  ^loop(%i: i64):
    %more = arith.cmpi ult, %i, %n : i64
    cf.cond_br %more, ^record, ^finish
  ^record:
    %at = llvm.call @fold_record(%folds, %i) : (i64, i64) -> i64
    %start = llvm.call @load_u64(%at, %z) : (i64, i64) -> i64
    %past = arith.cmpi uge, %start, %line : i64
    cf.cond_br %past, ^finish, ^body
  ^body:
    %last = llvm.call @load_u64(%at, %one) : (i64, i64) -> i64
    %inside = arith.cmpi ule, %line, %last : i64
    %next = arith.addi %i, %one : i64
    cf.cond_br %inside, ^open, ^loop(%next : i64)
  ^open:
    %opened = llvm.call @store_u64(%at, %two, %z) : (i64, i64, i64) -> i64
    cf.br ^loop(%next : i64)
  ^finish:
    llvm.call @fold_index(%n) : (i64) -> ()
    cf.br ^done
  ^done:
    llvm.return
  }

  llvm.mlir.global internal constant @m_fold_crossing("Folds cannot overlap without nesting") : !llvm.array<36 x i8>

  llvm.func @fold_add(%start: i64, %requested: i64) {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %size = llvm.mlir.constant(24 : i64) : i64
    %count = llvm.call @real_line_count() : () -> i64
    %last_line = arith.subi %count, %one : i64
    %end = arith.minui %requested, %last_line : i64
    %valid = arith.cmpi ult, %start, %end : i64
    cf.cond_br %valid, ^init, ^done
  ^init:
    %cp = llvm.mlir.addressof @g_fold_count : !llvm.ptr
    %n = llvm.load %cp : !llvm.ptr -> i64
    %folds = llvm.call @fold_records() : () -> i64
    cf.br ^loop(%z, %z : i64, i64)
  ^loop(%i: i64, %position: i64):
    %more = arith.cmpi ult, %i, %n : i64
    cf.cond_br %more, ^check, ^insert(%position : i64)
  ^check:
    %at = llvm.call @fold_record(%folds, %i) : (i64, i64) -> i64
    %first = llvm.call @load_u64(%at, %z) : (i64, i64) -> i64
    %past = arith.cmpi ugt, %first, %end : i64
    cf.cond_br %past, ^insert(%position : i64), ^range
  ^range:
    %last = llvm.call @load_u64(%at, %one) : (i64, i64) -> i64
    %same_start = arith.cmpi eq, %first, %start : i64
    %same_end = arith.cmpi eq, %last, %end : i64
    %duplicate = arith.andi %same_start, %same_end : i1
    cf.cond_br %duplicate, ^close, ^overlap
  ^close:
    %reclosed = llvm.call @store_u64(%at, %two, %one) : (i64, i64, i64) -> i64
    llvm.call @fold_index(%n) : (i64) -> ()
    cf.br ^done
  ^overlap:
    %ends_before = arith.cmpi ult, %last, %start : i64
    %starts_before = arith.cmpi ult, %first, %start : i64
    %ends_inside = arith.cmpi ult, %last, %end : i64
    %cross_a = arith.andi %starts_before, %ends_inside : i1
    %starts_inside = arith.cmpi ugt, %first, %start : i64
    %ends_after = arith.cmpi ugt, %last, %end : i64
    %cross_b = arith.andi %starts_inside, %ends_after : i1
    %cross = arith.ori %cross_a, %cross_b : i1
    cf.cond_br %ends_before, ^next_before, ^overlap_check
  ^overlap_check:
    cf.cond_br %cross, ^crossing, ^order
  ^order:
    %wider = arith.andi %same_start, %ends_after : i1
    %before = arith.ori %starts_before, %wider : i1
    cf.cond_br %before, ^next_before, ^next_after
  ^next_before:
    %next = arith.addi %i, %one : i64
    cf.br ^loop(%next, %next : i64, i64)
  ^next_after:
    %after = arith.addi %i, %one : i64
    cf.br ^loop(%after, %position : i64, i64)
  ^insert(%idx: i64):
    %new_count = arith.addi %n, %one : i64
    %reserved = llvm.call @fold_reserve(%new_count) : (i64) -> i64
    %failed = arith.cmpi slt, %reserved, %z : i64
    cf.cond_br %failed, ^memory, ^store
  ^store:
    %base = llvm.call @fold_records() : () -> i64
    %dest = llvm.call @fold_record(%base, %idx) : (i64, i64) -> i64
    %after_dest = arith.addi %dest, %size : i64
    %remaining = arith.subi %n, %idx : i64
    %bytes = arith.muli %remaining, %size : i64
    %moved = llvm.call @memmove(%after_dest, %dest, %bytes) : (i64, i64, i64) -> i64
    llvm.call @fold_write(%dest, %start, %end, %one) : (i64, i64, i64, i64) -> ()
    llvm.call @fold_index(%new_count) : (i64) -> ()
    cf.br ^done
  ^crossing:
    %msg = llvm.mlir.addressof @m_fold_crossing : !llvm.ptr
    %len = llvm.mlir.constant(36 : i64) : i64
    %status = llvm.call @set_status_global(%msg, %len) : (!llvm.ptr, i64) -> i64
    cf.br ^done
  ^memory:
    %reported = llvm.call @edit_memory_error(%reserved) : (i64) -> i64
    cf.br ^done
  ^done:
    llvm.return
  }

  // Blank lines do not set a level. Return -1 for an all-whitespace line.
  llvm.func internal @fold_indent(%line: i64, %tabstop: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %minus_one = llvm.mlir.constant(-1 : i64) : i64
    %sp = llvm.mlir.constant(32 : i64) : i64
    %tab = llvm.mlir.constant(9 : i64) : i64
    %lf = llvm.mlir.constant(10 : i64) : i64
    %start = llvm.call @line_start(%line) : (i64) -> i64
    %lp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %end = llvm.load %lp : !llvm.ptr -> i64
    cf.br ^loop(%start, %z : i64, i64)
  ^loop(%pos: i64, %col: i64):
    %eof = arith.cmpi uge, %pos, %end : i64
    cf.cond_br %eof, ^blank, ^load
  ^load:
    %byte = llvm.call @doc_byte_at(%pos) : (i64) -> i64
    %issp = arith.cmpi eq, %byte, %sp : i64
    %next = arith.addi %pos, %one : i64
    cf.cond_br %issp, ^space, ^check_tab
  ^space:
    %col_next = arith.addi %col, %one : i64
    cf.br ^loop(%next, %col_next : i64, i64)
  ^check_tab:
    %istab = arith.cmpi eq, %byte, %tab : i64
    cf.cond_br %istab, ^tab, ^check_end
  ^tab:
    %mod = arith.remui %col, %tabstop : i64
    %width = arith.subi %tabstop, %mod : i64
    %tab_next = arith.addi %col, %width : i64
    cf.br ^loop(%next, %tab_next : i64, i64)
  ^check_end:
    %newline = arith.cmpi eq, %byte, %lf : i64
    %result = arith.select %newline, %minus_one, %col : i64
    llvm.return %result : i64
  ^blank:
    llvm.return %minus_one : i64
  }

  // The still-open records are the indentation stack. Until popped their
  // end/closed fields hold the indentation and one-past parent index.
  llvm.func @fold_recompute() {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %count = llvm.call @real_line_count() : () -> i64
    %tabstop = llvm.call @get_tabstop() : () -> i64
    cf.br ^line(%z, %z, %z, %z : i64, i64, i64, i64)
  ^line(%ln: i64, %n: i64, %top: i64, %previous: i64):
    %eof = arith.cmpi uge, %ln, %count : i64
    cf.cond_br %eof, ^level(%z, %n, %top : i64, i64, i64), ^indent
  ^indent:
    %cols = llvm.call @fold_indent(%ln, %tabstop) : (i64, i64) -> i64
    %blank = arith.cmpi slt, %cols, %z : i64
    %next_line = arith.addi %ln, %one : i64
    cf.cond_br %blank, ^line(%next_line, %n, %top, %previous : i64, i64, i64, i64), ^level(%cols, %n, %top : i64, i64, i64)
  ^level(%indentation: i64, %used: i64, %stack: i64):
    %empty = arith.cmpi eq, %stack, %z : i64
    cf.cond_br %empty, ^compare(%z : i64), ^peek
  ^peek:
    %index = arith.subi %stack, %one : i64
    %folds = llvm.call @fold_records() : () -> i64
    %at = llvm.call @fold_record(%folds, %index) : (i64, i64) -> i64
    %depth = llvm.call @load_u64(%at, %one) : (i64, i64) -> i64
    %dedent = arith.cmpi ult, %indentation, %depth : i64
    cf.cond_br %dedent, ^pop, ^compare(%depth : i64)
  ^pop:
    %start = llvm.call @load_u64(%at, %z) : (i64, i64) -> i64
    %parent = llvm.call @load_u64(%at, %two) : (i64, i64) -> i64
    %multi = arith.cmpi ult, %start, %previous : i64
    cf.cond_br %multi, ^finish_fold, ^level(%indentation, %index, %parent : i64, i64, i64)
  ^finish_fold:
    llvm.call @fold_write(%at, %start, %previous, %z) : (i64, i64, i64, i64) -> ()
    cf.br ^level(%indentation, %used, %parent : i64, i64, i64)
  ^compare(%depth_now: i64):
    %deeper = arith.cmpi ugt, %indentation, %depth_now : i64
    cf.cond_br %deeper, ^push, ^advance(%used, %stack : i64, i64)
  ^push:
    %grown = arith.addi %used, %one : i64
    %r = llvm.call @fold_reserve(%grown) : (i64) -> i64
    %failed = arith.cmpi slt, %r, %z : i64
    cf.cond_br %failed, ^memory, ^store
  ^store:
    %base = llvm.call @fold_records() : () -> i64
    %dest = llvm.call @fold_record(%base, %used) : (i64, i64) -> i64
    llvm.call @fold_write(%dest, %ln, %indentation, %stack) : (i64, i64, i64, i64) -> ()
    cf.br ^advance(%grown, %grown : i64, i64)
  ^advance(%next_used: i64, %next_stack: i64):
    %next = arith.addi %ln, %one : i64
    cf.cond_br %eof, ^finish, ^line(%next, %next_used, %next_stack, %ln : i64, i64, i64, i64)
  ^finish:
    llvm.call @fold_index(%next_used) : (i64) -> ()
    llvm.return
  ^memory:
    llvm.call @fold_clear() : () -> ()
    %reported = llvm.call @edit_memory_error(%r) : (i64) -> i64
    llvm.return
  }

  // Sorting preserves rows outside the permutation and the bounds of any
  // enclosing fold whose header did not move. Other ranges lose their anchor.
  llvm.func internal @fold_permute(%first: i64, %last: i64) {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    // Undo must restore the previous anchors, even if the only folds in
    // the permuted rows are created after the sort.
    llvm.call @fold_history_change_geometry() : () -> ()
    %cp = llvm.mlir.addressof @g_fold_count : !llvm.ptr
    %n = llvm.load %cp : !llvm.ptr -> i64
    %folds = llvm.call @fold_records() : () -> i64
    cf.br ^loop(%z, %z : i64, i64)
  ^loop(%i: i64, %kept: i64):
    %more = arith.cmpi ult, %i, %n : i64
    cf.cond_br %more, ^check, ^finish
  ^check:
    %at = llvm.call @fold_record(%folds, %i) : (i64, i64) -> i64
    %start = llvm.call @load_u64(%at, %z) : (i64, i64) -> i64
    %end = llvm.call @load_u64(%at, %one) : (i64, i64) -> i64
    %header_before = arith.cmpi ult, %start, %first : i64
    %body_after = arith.cmpi uge, %end, %last : i64
    %enclosing = arith.andi %header_before, %body_after : i1
    %before = arith.cmpi ult, %end, %first : i64
    %after = arith.cmpi ugt, %start, %last : i64
    %outside = arith.ori %before, %after : i1
    %survives = arith.ori %outside, %enclosing : i1
    %next = arith.addi %i, %one : i64
    cf.cond_br %survives, ^keep, ^loop(%next, %kept : i64, i64)
  ^keep:
    %already = arith.cmpi eq, %i, %kept : i64
    %inc = arith.addi %kept, %one : i64
    cf.cond_br %already, ^loop(%next, %inc : i64, i64), ^move
  ^move:
    %closed = llvm.call @load_u64(%at, %two) : (i64, i64) -> i64
    %dst = llvm.call @fold_record(%folds, %kept) : (i64, i64) -> i64
    llvm.call @fold_write(%dst, %start, %end, %closed) : (i64, i64, i64, i64) -> ()
    cf.br ^loop(%next, %inc : i64, i64)
  ^finish:
    %discarded = arith.cmpi ne, %kept, %n : i64
    cf.cond_br %discarded, ^reindex, ^done
  ^reindex:
    llvm.call @fold_index(%kept) : (i64) -> ()
    cf.br ^done
  ^done:
    llvm.return
  }

  llvm.func internal @fold_expansion(%rows: i64, %count: i64, %line: i64, %inclusive: i1) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %stride = llvm.mlir.constant(16 : i64) : i64
    %bound = llvm.call @fold_bound(%rows, %count, %line, %stride, %inclusive) : (i64,i64,i64,i64,i1) -> i64
    %before = arith.cmpi eq, %bound, %z : i64
    cf.cond_br %before, ^done(%z : i64), ^load
  ^load:
    %index = arith.subi %bound, %one : i64
    %offset = arith.muli %index, %stride : i64
    %at = arith.addi %rows, %offset : i64
    %added = llvm.call @load_u64(%at, %one) : (i64,i64) -> i64
    cf.br ^done(%added : i64)
  ^done(%shift: i64):
    llvm.return %shift : i64
  }

  // A replaced row expands into consecutive rows. Keep the first fragment
  // as a fold header and all fragments of the last row inside the fold.
  llvm.func internal @fold_expand_rows(%rows: i64, %count: i64) {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %strict = arith.constant false
    %inclusive = arith.constant true
    %cp = llvm.mlir.addressof @g_fold_count : !llvm.ptr
    %n = llvm.load %cp : !llvm.ptr -> i64
    %empty = arith.cmpi eq, %n, %z : i64
    cf.cond_br %empty, ^done, ^bounds
  ^bounds:
    %first = llvm.call @load_u64(%rows, %z) : (i64,i64) -> i64
    %table = llvm.mlir.addressof @g_folds : !llvm.ptr
    %header = llvm.load %table : !llvm.ptr -> i64
    %last_end = llvm.call @load_u64(%header, %one) : (i64,i64) -> i64
    %after = arith.cmpi ugt, %first, %last_end : i64
    cf.cond_br %after, ^done, ^init
  ^init:
    %folds = llvm.call @fold_records() : () -> i64
    %live = llvm.call @real_line_count() : () -> i64
    %last = arith.subi %live, %one : i64
    cf.br ^loop(%z : i64)
  ^loop(%i: i64):
    %more = arith.cmpi ult, %i, %n : i64
    cf.cond_br %more, ^check, ^finish
  ^check:
    %at = llvm.call @fold_record(%folds, %i) : (i64,i64) -> i64
    %end = llvm.call @load_u64(%at, %one) : (i64,i64) -> i64
    %unaffected = arith.cmpi ult, %end, %first : i64
    %next = arith.addi %i, %one : i64
    cf.cond_br %unaffected, ^loop(%next : i64), ^move
  ^move:
    %start = llvm.call @load_u64(%at, %z) : (i64,i64) -> i64
    %before_start = llvm.call @fold_expansion(%rows, %count, %start, %strict) : (i64,i64,i64,i1) -> i64
    %through_end = llvm.call @fold_expansion(%rows, %count, %end, %inclusive) : (i64,i64,i64,i1) -> i64
    %new_start = arith.addi %start, %before_start : i64
    %expanded_end = arith.addi %end, %through_end : i64
    %new_end = arith.minui %expanded_end, %last : i64
    %saved_start = llvm.call @store_u64(%at, %z, %new_start) : (i64,i64,i64) -> i64
    %saved_end = llvm.call @store_u64(%at, %one, %new_end) : (i64,i64,i64) -> i64
    cf.br ^loop(%next : i64)
  ^finish:
    llvm.call @fold_index(%n) : (i64) -> ()
    cf.br ^done
  ^done:
    llvm.return
  }

  // Splicing line breaks keeps unrelated folds attached to their lines. A
  // replaced header is no longer a fold; an intersected body is resized.
  llvm.func @fold_splice(%first: i64, %after: i64, %added: i64, %offset: i64, %inserted_bytes: i64, %preserve_rows: i1, %old_tail_count: i64, %inline: i1) {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %lf = llvm.mlir.constant(10 : i64) : i64
    %true = arith.constant true
    %remap_rows = arith.xori %preserve_rows, %true : i1
    %removed = arith.subi %after, %first : i64
    %either = arith.ori %removed, %added : i64
    %line_breaks = arith.cmpi ne, %either, %z : i64
    %structural = arith.andi %line_breaks, %remap_rows : i1
    %net_change = arith.cmpi ne, %added, %removed : i64
    %geometry = arith.ori %structural, %net_change : i1
    cf.cond_br %geometry, ^history(%z : i64), ^check_tail
  ^check_tail:
    %touches_eof = arith.cmpi ne, %old_tail_count, %z : i64
    cf.cond_br %touches_eof, ^tail_geometry, ^done
  ^tail_geometry:
    // The last row can become or stop being the EOF sentinel without any
    // added or removed line breaks, changing which folds can exist there.
    %new_count = llvm.call @real_line_count() : () -> i64
    %tail_changed = arith.cmpi ne, %new_count, %old_tail_count : i64
    cf.cond_br %tail_changed, ^history(%new_count : i64), ^done
  ^history(%new_tail_count: i64):
    llvm.call @fold_history_change_geometry() : () -> ()
    %cp = llvm.mlir.addressof @g_fold_count : !llvm.ptr
    %n = llvm.load %cp : !llvm.ptr -> i64
    %has_folds = arith.cmpi ne, %n, %z : i64
    cf.cond_br %has_folds, ^bounds, ^done
  ^bounds:
    %table = llvm.mlir.addressof @g_folds : !llvm.ptr
    %header = llvm.load %table : !llvm.ptr -> i64
    %last_fold_end = llvm.call @load_u64(%header, %one) : (i64,i64) -> i64
    %after_all_folds = arith.cmpi ugt, %first, %last_fold_end : i64
    cf.cond_br %structural, ^check_splice, ^clamp
  ^check_splice:
    cf.cond_br %after_all_folds, ^done, ^init
  ^clamp:
    // A row-preserving edit with added breaks handles interior splits itself.
    %overhang = arith.cmpi uge, %last_fold_end, %new_tail_count : i64
    %has_limit = arith.cmpi ne, %new_tail_count, %z : i64
    %truncate = arith.andi %has_limit, %overhang : i1
    cf.cond_br %truncate, ^shrink, ^done
  ^shrink:
    %past = arith.addi %last_fold_end, %one : i64
    %new_last = arith.subi %new_tail_count, %one : i64
    cf.br ^adjust(%past, %past, %past, %past, %z, %new_last, %z : i64, i64, i64, i64, i64, i64, i64)
  ^init:
    %previous = arith.subi %offset, %one : i64
    %byte = llvm.call @doc_byte_at(%previous) : (i64) -> i64
    %first_byte = arith.cmpi eq, %offset, %z : i64
    %newline = arith.cmpi eq, %byte, %lf : i64
    %bol = arith.ori %first_byte, %newline : i1
    %midline = arith.xori %bol, %true : i1
    %inside = arith.extui %midline : i1 to i64
    %cuts_rows = arith.cmpi ne, %removed, %z : i64
    %adds_rows = arith.cmpi ne, %added, %z : i64
    %replaces_rows = arith.andi %cuts_rows, %adds_rows : i1
    %check_separator = arith.andi %midline, %replaces_rows : i1
    cf.cond_br %check_separator, ^tail_separator, ^splice(%inside : i64)
  ^tail_separator:
    // A terminating LF keeps the suffix row separate from the replacement.
    %tail = arith.addi %offset, %inserted_bytes : i64
    %previous_tail = arith.subi %tail, %one : i64
    %tail_byte = llvm.call @doc_byte_at(%previous_tail) : (i64) -> i64
    %separate = arith.cmpi eq, %tail_byte, %lf : i64
    %suffix_skip = arith.select %separate, %z, %one : i64
    cf.br ^splice(%suffix_skip : i64)
  ^splice(%absorbed_suffix: i64):
    %count = llvm.call @real_line_count() : () -> i64
    %edited_last = arith.subi %count, %one : i64
    %splice_first = arith.addi %first, %inside : i64
    %splice_after = arith.addi %after, %absorbed_suffix : i64
    %shift = arith.subi %added, %removed : i64
    %inserted_after = arith.addi %splice_after, %shift : i64
    // Inline splits keep every fragment of a fold's last row inside it,
    // unlike a linewise insertion after that row.
    %body_first = arith.select %inline, %first, %splice_first : i64
    %inline_at_start = arith.andi %inline, %bol : i1
    cf.cond_br %inline_at_start, ^leading, ^adjust(%splice_first, %splice_after, %inserted_after, %body_first, %shift, %edited_last, %shift : i64, i64, i64, i64, i64, i64, i64)
  ^leading:
    // Replay the row identity of typing at BOL: initial blank lines move the
    // current row, then subsequent splits leave its anchor on the first text
    // fragment. A linewise put instead moves it past all inserted rows.
    %text = llvm.call @pt_borrow_text() : () -> i64
    %inserted = arith.addi %text, %offset : i64
    %prefix = llvm.call @insert_leading_lf(%inserted, %added) : (i64,i64) -> i64
    cf.br ^adjust(%splice_first, %splice_after, %inserted_after, %body_first, %shift, %edited_last, %prefix : i64, i64, i64, i64, i64, i64, i64)
  ^adjust(%cut_first: i64, %cut_after: i64, %new_after: i64, %end_first: i64, %delta: i64, %last: i64, %seam_shift: i64):
    %cut_end = arith.subi %new_after, %one : i64
    %folds = llvm.call @fold_records() : () -> i64
    cf.br ^loop(%z, %z : i64, i64)
  ^loop(%i: i64, %used: i64):
    %more = arith.cmpi ult, %i, %n : i64
    cf.cond_br %more, ^check, ^finish
  ^check:
    %at = llvm.call @fold_record(%folds, %i) : (i64, i64) -> i64
    %start = llvm.call @load_u64(%at, %z) : (i64, i64) -> i64
    %start_before = arith.cmpi ult, %start, %cut_first : i64
    %start_after = arith.cmpi uge, %start, %cut_after : i64
    %keep = arith.ori %start_before, %start_after : i1
    %next = arith.addi %i, %one : i64
    cf.cond_br %keep, ^body, ^loop(%next, %used : i64, i64)
  ^body:
    %end = llvm.call @load_u64(%at, %one) : (i64, i64) -> i64
    %end_before = arith.cmpi ult, %end, %end_first : i64
    %end_after = arith.cmpi uge, %end, %cut_after : i64
    %moved_end = arith.addi %end, %delta : i64
    %adjusted_end = arith.select %end_after, %moved_end, %cut_end : i64
    %end_line = arith.select %end_before, %end, %adjusted_end : i64
    %new_end = arith.minui %end_line, %last : i64
    %start_at_seam = arith.cmpi eq, %start, %cut_after : i64
    %start_shift = arith.select %start_at_seam, %seam_shift, %delta : i64
    %moved_start = arith.addi %start, %start_shift : i64
    %new_start = arith.select %start_after, %moved_start, %start : i64
    %multi = arith.cmpi ult, %new_start, %new_end : i64
    cf.cond_br %multi, ^check_duplicate, ^loop(%next, %used : i64, i64)
  ^check_duplicate:
    %has_previous = arith.cmpi ne, %used, %z : i64
    cf.cond_br %has_previous, ^compare_previous, ^store
  ^compare_previous:
    %prev_idx = arith.subi %used, %one : i64
    %prev = llvm.call @fold_record(%folds, %prev_idx) : (i64,i64) -> i64
    %prev_start = llvm.call @load_u64(%prev, %z) : (i64,i64) -> i64
    %prev_end = llvm.call @load_u64(%prev, %one) : (i64,i64) -> i64
    %same_start = arith.cmpi eq, %prev_start, %new_start : i64
    %same_end = arith.cmpi eq, %prev_end, %new_end : i64
    %duplicate = arith.andi %same_start, %same_end : i1
    cf.cond_br %duplicate, ^merge, ^store
  ^merge:
    // Deleting the tail of nested folds can make their spans identical.
    %a = llvm.call @load_u64(%prev, %two) : (i64,i64) -> i64
    %b = llvm.call @load_u64(%at, %two) : (i64,i64) -> i64
    %either_closed = arith.ori %a, %b : i64
    %merged = llvm.call @store_u64(%prev, %two, %either_closed) : (i64,i64,i64) -> i64
    cf.br ^loop(%next, %used : i64,i64)
  ^store:
    %closed = llvm.call @load_u64(%at, %two) : (i64, i64) -> i64
    %dest = llvm.call @fold_record(%folds, %used) : (i64, i64) -> i64
    llvm.call @fold_write(%dest, %new_start, %new_end, %closed) : (i64, i64, i64, i64) -> ()
    %inc = arith.addi %used, %one : i64
    cf.br ^loop(%next, %inc : i64, i64)
  ^finish:
    llvm.call @fold_index(%used) : (i64) -> ()
    cf.br ^done
  ^done:
    llvm.return
  }
