  llvm.mlir.global internal @g_oil_sort_flags(0 : i64) : i64

  llvm.func internal @oil_request_sort(%key: i64) -> i64 {
    %none = llvm.mlir.constant(0 : i64) : i64
    %type = llvm.mlir.constant(2 : i64) : i64
    %mtime = llvm.mlir.constant(4 : i64) : i64
    %ctime = llvm.mlir.constant(8 : i64) : i64
    %atime = llvm.mlir.constant(16 : i64) : i64
    %birth = llvm.mlir.constant(32 : i64) : i64
    %size = llvm.mlir.constant(64 : i64) : i64
    %reverse = llvm.mlir.constant(128 : i64) : i64
    %fold = llvm.mlir.constant(256 : i64) : i64
    %natural = llvm.mlir.constant(512 : i64) : i64
    %reset = llvm.mlir.constant(1024 : i64) : i64
    cf.switch %key : i64, [
      default: ^ignore,
      116: ^request(%type : i64), 109: ^request(%mtime : i64),
      99: ^request(%ctime : i64), 97: ^request(%atime : i64),
      98: ^request(%birth : i64), 122: ^request(%size : i64),
      114: ^request(%reverse : i64), 73: ^request(%fold : i64),
      78: ^request(%natural : i64), 110: ^request(%reset : i64)
    ]
  ^request(%action: i64):
    %result = llvm.call @oil_request_reload(%action) : (i64) -> i64
    llvm.return %result : i64
  ^ignore:
    llvm.return %none : i64
  }

  llvm.func internal @oil_apply_sort(%action: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %reset = llvm.mlir.constant(1024 : i64) : i64
    // Reset only type/time/size keys; keep direction and name modifiers.
    %modifiers = llvm.mlir.constant(896 : i64) : i64
    %fp = llvm.mlir.addressof @g_oil_sort_flags : !llvm.ptr
    %old = llvm.load %fp : !llvm.ptr -> i64
    %clear = arith.cmpi eq, %action, %reset : i64
    %reset_flags = arith.andi %old, %modifiers : i64
    %toggled = arith.xori %old, %action : i64
    %new = arith.select %clear, %reset_flags, %toggled : i64
    llvm.store %new, %fp : i64, !llvm.ptr
    %loaded = llvm.call @oil_reload_now() : () -> i64
    %failed = arith.cmpi slt, %loaded, %zero : i64
    cf.cond_br %failed, ^restore, ^out
  ^restore:
    llvm.store %old, %fp : i64, !llvm.ptr
    cf.br ^out
  ^out:
    llvm.return %loaded : i64
  }

  llvm.func @oil_cmp_u(%a: i64, %b: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    %lt = arith.cmpi ult, %a, %b : i64
    cf.cond_br %lt, ^less, ^check
  ^check:
    %gt = arith.cmpi ugt, %a, %b : i64
    cf.cond_br %gt, ^greater, ^equal
  ^less:
    llvm.return %m1 : i64
  ^greater:
    llvm.return %c1 : i64
  ^equal:
    llvm.return %c0 : i64
  }

  llvm.func @oil_cmp_s(%a: i64, %b: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    %lt = arith.cmpi slt, %a, %b : i64
    cf.cond_br %lt, ^less, ^check
  ^check:
    %gt = arith.cmpi sgt, %a, %b : i64
    cf.cond_br %gt, ^greater, ^equal
  ^less:
    llvm.return %m1 : i64
  ^greater:
    llvm.return %c1 : i64
  ^equal:
    llvm.return %c0 : i64
  }

  llvm.func @oil_lower(%b: i64) -> i64 {
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %c65 = llvm.mlir.constant(65 : i64) : i64
    %c90 = llvm.mlir.constant(90 : i64) : i64
    %hi = arith.cmpi uge, %b, %c65 : i64
    %lo = arith.cmpi ule, %b, %c90 : i64
    %is = arith.andi %hi, %lo : i1
    %fold = arith.addi %b, %c32 : i64
    %r = arith.select %is, %fold, %b : i64
    llvm.return %r : i64
  }

  llvm.func internal @oil_is_digit(%b: i64) -> i1 {
    %c48 = llvm.mlir.constant(48 : i64) : i64
    %c10 = llvm.mlir.constant(10 : i64) : i64
    %digit = arith.subi %b, %c48 : i64
    %is = arith.cmpi ult, %digit, %c10 : i64
    llvm.return %is : i1
  }

  llvm.func internal @oil_name_cmp(%a: i64, %b: i64, %flags: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    %c48 = llvm.mlir.constant(48 : i64) : i64
    %na = llvm.call @oil_name(%a) : (i64) -> i64
    %nb = llvm.call @oil_name(%b) : (i64) -> i64
    %natural = llvm.mlir.constant(512 : i64) : i64
    %folded = llvm.mlir.constant(256 : i64) : i64
    %nat = arith.andi %flags, %natural : i64
    %cs = arith.andi %flags, %folded : i64
    %naton = arith.cmpi ne, %nat, %c0 : i64
    %cson = arith.cmpi ne, %cs, %c0 : i64
    %mode = arith.ori %nat, %cs : i64
    %plain = arith.cmpi eq, %mode, %c0 : i64
    cf.cond_br %plain, ^raw, ^loop(%c0, %c0 : i64,i64)

  ^loop(%i: i64, %j: i64):
    %ca = llvm.call @load_byte(%na, %i) : (i64,i64) -> i64
    %cb = llvm.call @load_byte(%nb, %j) : (i64,i64) -> i64
    cf.br ^bytes(%i, %j, %ca, %cb : i64, i64, i64, i64)
  ^bytes(%ia: i64, %ib: i64, %ba: i64, %bb: i64):
    %az = arith.cmpi eq, %ba, %c0 : i64
    %bz = arith.cmpi eq, %bb, %c0 : i64
    %end_of_name = arith.ori %az, %bz : i1
    cf.cond_br %end_of_name, ^ended, ^maybe_natural
  ^ended:
    %both_end = arith.andi %az, %bz : i1
    // Natural and folded comparisons can tie distinct filenames. Use raw
    // bytes as the final key, independently of directory enumeration order.
    cf.cond_br %both_end, ^raw, ^one_end
  ^one_end:
    cf.cond_br %az, ^less, ^greater
  ^maybe_natural:
    // ASCII digits form one contiguous byte range and folding does not
    // move other bytes into it, so digit/text order is independent of value.
    cf.cond_br %naton, ^digits, ^text
  ^digits:
    %da = llvm.call @oil_is_digit(%ba) : (i64) -> i1
    %db = llvm.call @oil_is_digit(%bb) : (i64) -> i1
    %both = arith.andi %da, %db : i1
    cf.cond_br %both, ^skip_a(%ia, %ba : i64, i64), ^text

  // Ignore leading zeroes, then scan significant digits in lockstep. Length
  // wins over the first differing digit, so numbers never need to fit in i64.
  ^skip_a(%za: i64, %ac: i64):
    %zero_a = arith.cmpi eq, %ac, %c48 : i64
    cf.cond_br %zero_a, ^next_a, ^skip_b(%ib, %bb : i64, i64)
  ^next_a:
    %a_next = arith.addi %za, %c1 : i64
    %a_byte = llvm.call @load_byte(%na, %a_next) : (i64,i64) -> i64
    cf.br ^skip_a(%a_next, %a_byte : i64, i64)
  ^skip_b(%zb: i64, %bc: i64):
    %zero_b = arith.cmpi eq, %bc, %c48 : i64
    cf.cond_br %zero_b, ^next_b, ^scan_num(%za, %zb, %ac, %bc, %c0 : i64, i64, i64, i64, i64)
  ^next_b:
    %b_next = arith.addi %zb, %c1 : i64
    %b_byte = llvm.call @load_byte(%nb, %b_next) : (i64,i64) -> i64
    cf.br ^skip_b(%b_next, %b_byte : i64, i64)
  ^scan_num(%sa: i64, %sb: i64, %va: i64, %vb: i64, %diff: i64):
    %digit_a = llvm.call @oil_is_digit(%va) : (i64) -> i1
    %digit_b = llvm.call @oil_is_digit(%vb) : (i64) -> i1
    %uneven = arith.xori %digit_a, %digit_b : i1
    cf.cond_br %uneven, ^num_length, ^same_length_so_far
  ^num_length:
    cf.cond_br %digit_a, ^greater, ^less
  ^same_length_so_far:
    cf.cond_br %digit_a, ^next_digits, ^end_digits
  ^next_digits:
    %tied = arith.cmpi eq, %diff, %c0 : i64
    %delta = arith.subi %va, %vb : i64
    %first_diff = arith.select %tied, %delta, %diff : i64
    %next_sa = arith.addi %sa, %c1 : i64
    %next_sb = arith.addi %sb, %c1 : i64
    %next_va = llvm.call @load_byte(%na, %next_sa) : (i64,i64) -> i64
    %next_vb = llvm.call @load_byte(%nb, %next_sb) : (i64,i64) -> i64
    cf.br ^scan_num(%next_sa, %next_sb, %next_va, %next_vb, %first_diff : i64, i64, i64, i64, i64)
  ^end_digits:
    %same_num = arith.cmpi eq, %diff, %c0 : i64
    cf.cond_br %same_num, ^bytes(%sa, %sb, %va, %vb : i64, i64, i64, i64), ^digit_order
  ^digit_order:
    %num_less = arith.cmpi slt, %diff, %c0 : i64
    cf.cond_br %num_less, ^less, ^greater

  ^text:
    cf.cond_br %cson, ^fold, ^chars(%ba, %bb : i64, i64)
  ^fold:
    %fa = llvm.call @oil_lower(%ba) : (i64) -> i64
    %fb = llvm.call @oil_lower(%bb) : (i64) -> i64
    cf.br ^chars(%fa, %fb : i64, i64)
  ^chars(%xa: i64, %xb: i64):
    %lt = arith.cmpi ult, %xa, %xb : i64
    cf.cond_br %lt, ^less, ^chgt
  ^chgt:
    %gt = arith.cmpi ugt, %xa, %xb : i64
    cf.cond_br %gt, ^greater, ^advance
  ^advance:
    %next_a_idx = arith.addi %ia, %c1 : i64
    %next_b_idx = arith.addi %ib, %c1 : i64
    cf.br ^loop(%next_a_idx, %next_b_idx : i64, i64)

  ^less:
    llvm.return %m1 : i64
  ^greater:
    llvm.return %c1 : i64
  ^raw:
    %pa = llvm.inttoptr %na : i64 to !llvm.ptr
    %pb = llvm.inttoptr %nb : i64 to !llvm.ptr
    %raw = llvm.call @strcmp(%pa, %pb) : (!llvm.ptr,!llvm.ptr) -> i32
    %result = arith.extsi %raw : i32 to i64
    llvm.return %result : i64
  }

  // Sort missing metadata together, before known values in ascending order.
  llvm.func internal @oil_compare_metadata(%a: i64, %b: i64, %off: i64, %statx_bit: i64, %timestamp: i1) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %eight = llvm.mlir.constant(8 : i64) : i64
    %validity = llvm.mlir.constant(96 : i64) : i64
    %av = llvm.call @oil_field(%a, %validity) : (i64,i64) -> i64
    %bv = llvm.call @oil_field(%b, %validity) : (i64,i64) -> i64
    %has_a = arith.andi %av, %statx_bit : i64
    %has_b = arith.andi %bv, %statx_bit : i64
    %different = arith.cmpi ne, %has_a, %has_b : i64
    cf.cond_br %different, ^availability, ^same
  ^availability:
    %order = llvm.call @oil_cmp_u(%has_a, %has_b) : (i64,i64) -> i64
    llvm.return %order : i64
  ^same:
    %known = arith.cmpi ne, %has_a, %zero : i64
    cf.cond_br %known, ^whole, ^out(%zero : i64)
  ^whole:
    %sec_a = llvm.call @oil_field(%a, %off) : (i64,i64) -> i64
    %sec_b = llvm.call @oil_field(%b, %off) : (i64,i64) -> i64
    cf.cond_br %timestamp, ^seconds, ^unsigned
  ^unsigned:
    %size_order = llvm.call @oil_cmp_u(%sec_a, %sec_b) : (i64,i64) -> i64
    cf.br ^out(%size_order : i64)
  ^seconds:
    %sec_order = llvm.call @oil_cmp_s(%sec_a, %sec_b) : (i64,i64) -> i64
    %sec_diff = arith.cmpi ne, %sec_order, %zero : i64
    cf.cond_br %sec_diff, ^out(%sec_order : i64), ^fraction
  ^fraction:
    %nanos = arith.addi %off, %eight : i64
    %ns_a = llvm.call @oil_field(%a, %nanos) : (i64,i64) -> i64
    %ns_b = llvm.call @oil_field(%b, %nanos) : (i64,i64) -> i64
    %ns_order = llvm.call @oil_cmp_u(%ns_a, %ns_b) : (i64,i64) -> i64
    cf.br ^out(%ns_order : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  llvm.func internal @oil_compare(%a: i64, %b: i64, %flags: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c24 = llvm.mlir.constant(24 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %c48 = llvm.mlir.constant(48 : i64) : i64
    %c64 = llvm.mlir.constant(64 : i64) : i64
    %c80 = llvm.mlir.constant(80 : i64) : i64
    %timestamp = arith.constant true
    %ta = llvm.call @oil_field(%a, %c8) : (i64,i64) -> i64
    %tb = llvm.call @oil_field(%b, %c8) : (i64,i64) -> i64
    %ad = arith.cmpi eq, %ta, %c1 : i64
    %bd = arith.cmpi eq, %tb, %c1 : i64
    %different_groups = arith.xori %ad, %bd : i1
    cf.cond_br %different_groups, ^groups, ^same_group
  ^groups:
    %directory_first = arith.select %ad, %m1, %c1 : i64
    llvm.return %directory_first : i64

  ^same_group:
    %metadata_mask = llvm.mlir.constant(126 : i64) : i64
    %metadata = arith.andi %flags, %metadata_mask : i64
    %by_name_only = arith.cmpi eq, %metadata, %c0 : i64
    cf.cond_br %by_name_only, ^name, ^type_key
  ^type_key:
    %type = llvm.mlir.constant(2 : i64) : i64
    %types = arith.andi %flags, %type : i64
    %usetype = arith.cmpi ne, %types, %c0 : i64
    %tdiff = arith.cmpi ne, %ta, %tb : i64
    %by_type = arith.andi %usetype, %tdiff : i1
    cf.cond_br %by_type, ^type_order, ^mtime
  ^type_order:
    %type_cmp = llvm.call @oil_cmp_u(%ta, %tb) : (i64,i64) -> i64
    cf.br ^finish(%type_cmp : i64)

  ^mtime:
    %mtime = llvm.mlir.constant(4 : i64) : i64
    %en = arith.andi %flags, %mtime : i64
    %on = arith.cmpi ne, %en, %c0 : i64
    cf.cond_br %on, ^mtcmp, ^ctime
  ^mtcmp:
    %rs = llvm.call @oil_compare_metadata(%a, %b, %c32, %c64, %timestamp) : (i64,i64,i64,i64,i1) -> i64
    %z = arith.cmpi ne, %rs, %c0 : i64
    cf.cond_br %z, ^finish(%rs : i64), ^ctime

  ^ctime:
    %ce = arith.andi %flags, %c8 : i64
    %con = arith.cmpi ne, %ce, %c0 : i64
    cf.cond_br %con, ^ctcmp, ^atime
  ^ctcmp:
    %statx_ctime = llvm.mlir.constant(128 : i64) : i64
    %rs2 = llvm.call @oil_compare_metadata(%a, %b, %c48, %statx_ctime, %timestamp) : (i64,i64,i64,i64,i1) -> i64
    %z2 = arith.cmpi ne, %rs2, %c0 : i64
    cf.cond_br %z2, ^finish(%rs2 : i64), ^atime

  ^atime:
    %atime = llvm.mlir.constant(16 : i64) : i64
    %ae = arith.andi %flags, %atime : i64
    %aon = arith.cmpi ne, %ae, %c0 : i64
    cf.cond_br %aon, ^atcmp, ^btime
  ^atcmp:
    %rs3 = llvm.call @oil_compare_metadata(%a, %b, %c64, %c32, %timestamp) : (i64,i64,i64,i64,i1) -> i64
    %z3 = arith.cmpi ne, %rs3, %c0 : i64
    cf.cond_br %z3, ^finish(%rs3 : i64), ^btime

  ^btime:
    %be = arith.andi %flags, %c32 : i64
    %bon = arith.cmpi ne, %be, %c0 : i64
    cf.cond_br %bon, ^btcmp, ^size
  ^btcmp:
    %statx_btime = llvm.mlir.constant(2048 : i64) : i64
    %rs4 = llvm.call @oil_compare_metadata(%a, %b, %c80, %statx_btime, %timestamp) : (i64,i64,i64,i64,i1) -> i64
    %z4 = arith.cmpi ne, %rs4, %c0 : i64
    cf.cond_br %z4, ^finish(%rs4 : i64), ^size

  ^size:
    %se = arith.andi %flags, %c64 : i64
    %son = arith.cmpi ne, %se, %c0 : i64
    cf.cond_br %son, ^sizecmp, ^name
  ^sizecmp:
    %statx_size = llvm.mlir.constant(512 : i64) : i64
    %not_timestamp = arith.constant false
    %rs5 = llvm.call @oil_compare_metadata(%a, %b, %c24, %statx_size, %not_timestamp) : (i64,i64,i64,i64,i1) -> i64
    %z5 = arith.cmpi ne, %rs5, %c0 : i64
    cf.cond_br %z5, ^finish(%rs5 : i64), ^name
  ^name:
    %rn5 = llvm.call @oil_name_cmp(%a, %b, %flags) : (i64,i64,i64) -> i64
    %same_name = arith.cmpi eq, %rn5, %c0 : i64
    cf.cond_br %same_name, ^input_order, ^finish(%rn5 : i64)
  ^input_order:
    // Identical names can come from distinct Trash roots. Their scanner
    // emits roots in path order; keep that order even under reverse sort.
    %stable = llvm.call @oil_cmp_u(%a, %b) : (i64,i64) -> i64
    llvm.return %stable : i64

  ^finish(%r: i64):
    %reverse = llvm.mlir.constant(128 : i64) : i64
    %rev = arith.andi %flags, %reverse : i64
    %revon = arith.cmpi ne, %rev, %c0 : i64
    %neg = arith.subi %c0, %r : i64
    %rv = arith.select %revon, %neg, %r : i64
    llvm.return %rv : i64
  }

  // Sift a held item without first storing it at the root during extraction.
  llvm.func internal @oil_sift(%base: i64, %root0: i64, %end: i64, %value: i64, %replace_root: i1, %flags: i64) {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    cf.br ^loop(%root0 : i64)
  ^loop(%root: i64):
    %doubled = arith.muli %root, %two : i64
    %left = arith.addi %doubled, %one : i64
    %has_left = arith.cmpi ult, %left, %end : i64
    cf.cond_br %has_left, ^children, ^place
  ^children:
    %lv = llvm.call @load_u64(%base, %left) : (i64,i64) -> i64
    %right = arith.addi %left, %one : i64
    %has_right = arith.cmpi ult, %right, %end : i64
    cf.cond_br %has_right, ^choose, ^compare(%left, %lv : i64,i64)
  ^choose:
    %rv = llvm.call @load_u64(%base, %right) : (i64,i64) -> i64
    %order = llvm.call @oil_compare(%lv, %rv, %flags) : (i64,i64,i64) -> i64
    %use_right = arith.cmpi slt, %order, %zero : i64
    %best = arith.select %use_right, %right, %left : i64
    %best_val = arith.select %use_right, %rv, %lv : i64
    cf.br ^compare(%best, %best_val : i64,i64)
  ^compare(%child: i64, %candidate: i64):
    %cmp = llvm.call @oil_compare(%value, %candidate, %flags) : (i64,i64,i64) -> i64
    %less = arith.cmpi slt, %cmp, %zero : i64
    cf.cond_br %less, ^move, ^place
  ^move:
    %stored = llvm.call @store_u64(%base, %root, %candidate) : (i64,i64,i64) -> i64
    cf.br ^loop(%child : i64)
  ^place:
    %moved = arith.cmpi ne, %root, %root0 : i64
    %must_write = arith.ori %moved, %replace_root : i1
    cf.cond_br %must_write, ^write, ^out
  ^write:
    %written = llvm.call @store_u64(%base, %root, %value) : (i64,i64,i64) -> i64
    cf.br ^out
  ^out:
    llvm.return
  }

  llvm.func internal @oil_sort_display(%base: i64, %count: i64) {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c2 = llvm.mlir.constant(2 : i64) : i64
    %empty = arith.cmpi eq, %count, %c0 : i64
    cf.cond_br %empty, ^out, ^prepare
  ^prepare:
    %fp = llvm.mlir.addressof @g_oil_sort_flags : !llvm.ptr
    %flags = llvm.load %fp : !llvm.ptr -> i64
    %first = llvm.call @store_u64(%base, %c0, %c0) : (i64,i64,i64) -> i64
    cf.br ^ordered(%c1 : i64)
  ^ordered(%i: i64):
    %done = arith.cmpi eq, %i, %count : i64
    cf.cond_br %done, ^out, ^check_order
  ^check_order:
    // Write each ID once. Only build a heap if the scan order differs.
    %written = llvm.call @store_u64(%base, %i, %i) : (i64,i64,i64) -> i64
    %prev = arith.subi %i, %c1 : i64
    %order = llvm.call @oil_compare(%prev, %i, %flags) : (i64,i64,i64) -> i64
    %inversion = arith.cmpi sgt, %order, %c0 : i64
    %next = arith.addi %i, %c1 : i64
    cf.cond_br %inversion, ^init(%next : i64), ^ordered(%next : i64)
  ^init(%j: i64):
    %filled = arith.cmpi eq, %j, %count : i64
    cf.cond_br %filled, ^heapstart, ^set_id
  ^set_id:
    %stored = llvm.call @store_u64(%base, %j, %j) : (i64,i64,i64) -> i64
    %n = arith.addi %j, %c1 : i64
    cf.br ^init(%n : i64)

  ^heapstart:
    %half = arith.divui %count, %c2 : i64
    cf.br ^build(%half : i64)
  ^build(%start: i64):
    %bz = arith.cmpi eq, %start, %c0 : i64
    cf.cond_br %bz, ^extractinit, ^bdec
  ^bdec:
    %s = arith.subi %start, %c1 : i64
    %value = llvm.call @load_u64(%base, %s) : (i64,i64) -> i64
    %in_place = arith.constant false
    llvm.call @oil_sift(%base, %s, %count, %value, %in_place, %flags) : (i64,i64,i64,i64,i1,i64) -> ()
    cf.br ^build(%s : i64)
  ^extractinit:
    cf.br ^extract(%count : i64)
  ^extract(%end: i64):
    %edone = arith.cmpi ule, %end, %c1 : i64
    cf.cond_br %edone, ^out, ^exbody
  ^exbody:
    %end2 = arith.subi %end, %c1 : i64
    %a0 = llvm.call @ld64(%base) : (i64) -> i64
    %ve = llvm.call @load_u64(%base, %end2) : (i64,i64) -> i64
    %se = llvm.call @store_u64(%base, %end2, %a0) : (i64,i64,i64) -> i64
    %replace = arith.constant true
    llvm.call @oil_sift(%base, %c0, %end2, %ve, %replace, %flags) : (i64,i64,i64,i64,i1,i64) -> ()
    cf.br ^extract(%end2 : i64)
  ^out:
    llvm.return
  }

