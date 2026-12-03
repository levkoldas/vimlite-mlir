  llvm.func internal @strlen(%p: i64) -> i64 attributes {no_inline, optimize_none} {
    %r = llvm.inline_asm has_side_effects asm_dialect = att "cld\n\tmovq $0, %rdi\n\txorl %eax, %eax\n\tmovq $$-1, %rcx\n\trepne scasb\n\tnotq %rcx\n\tleaq -1(%rcx), %rax", "={rax},r,~{rdi},~{rcx},~{flags},~{memory}" %p : (i64) -> i64
    llvm.return %r : i64
  }

// Index of the first LF in [p, p+n), or n when absent.
  llvm.func internal @find_lf(%p: i64, %n: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %lf = llvm.mlir.constant(10 : i64) : i64
    %result = llvm.call @scan_byte_to(%p, %zero, %n, %lf) : (i64,i64,i64,i64) -> i64
    llvm.return %result : i64
  }

  llvm.func @cstr_len(%p: i64) -> i64 {
    %r = llvm.call @strlen(%p) : (i64) -> i64
    llvm.return %r : i64
  }

  llvm.func @copy_cstr(%src: i64, %dst: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    cf.br ^loop(%c0 : i64)
  ^loop(%i: i64):
    %sp = llvm.inttoptr %src : i64 to !llvm.ptr
    %s = llvm.getelementptr %sp[%i] : (!llvm.ptr, i64) -> !llvm.ptr, i8
    %ch = llvm.load %s : !llvm.ptr -> i8
    %dp = llvm.inttoptr %dst : i64 to !llvm.ptr
    %d = llvm.getelementptr %dp[%i] : (!llvm.ptr, i64) -> !llvm.ptr, i8
    llvm.store %ch, %d : i8, !llvm.ptr
    %z = llvm.zext %ch : i8 to i64
    %nz = arith.cmpi ne, %z, %c0 : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %next = arith.addi %i, %one : i64
    cf.cond_br %nz, ^loop(%next : i64), ^done
  ^done:
    llvm.return %dst : i64
  }

  llvm.func @copy_bytes(%dst: i64, %src: i64, %n: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    cf.br ^loop(%c0 : i64)
  ^loop(%i: i64):
    %done = arith.cmpi uge, %i, %n : i64
    cf.cond_br %done, ^out, ^body
  ^body:
    %b = llvm.call @load_byte(%src, %i) : (i64,i64) -> i64
    %st = llvm.call @store_byte(%dst, %i, %b) : (i64,i64,i64) -> i64
    %next = arith.addi %i, %c1 : i64
    cf.br ^loop(%next : i64)
  ^out:
    llvm.return %dst : i64
  }

  llvm.func @store_byte(%addr: i64, %off: i64, %value: i64) -> i64 {
    %p = llvm.inttoptr %addr : i64 to !llvm.ptr
    %q = llvm.getelementptr %p[%off] : (!llvm.ptr, i64) -> !llvm.ptr, i8
    %b = llvm.trunc %value : i64 to i8
    llvm.store %b, %q : i8, !llvm.ptr
    llvm.return %value : i64
  }

  llvm.func @load_byte(%addr: i64, %off: i64) -> i64 {
    %p = llvm.inttoptr %addr : i64 to !llvm.ptr
    %q = llvm.getelementptr %p[%off] : (!llvm.ptr, i64) -> !llvm.ptr, i8
    %b = llvm.load %q : !llvm.ptr -> i8
    %z = llvm.zext %b : i8 to i64
    llvm.return %z : i64
  }

  llvm.func @ld64(%addr: i64) -> i64 {
    %p = llvm.inttoptr %addr : i64 to !llvm.ptr
    %v = llvm.load %p : !llvm.ptr -> i64
    llvm.return %v : i64
  }

  llvm.func @st64(%addr: i64, %value: i64) -> i64 {
    %p = llvm.inttoptr %addr : i64 to !llvm.ptr
    llvm.store %value, %p : i64, !llvm.ptr
    llvm.return %value : i64
  }

  llvm.func @ld32(%addr: i64) -> i64 {
    %p = llvm.inttoptr %addr : i64 to !llvm.ptr
    %v = llvm.load %p : !llvm.ptr -> i32
    %z = llvm.zext %v : i32 to i64
    llvm.return %z : i64
  }

  llvm.func @ld16(%addr: i64) -> i64 {
    %p = llvm.inttoptr %addr : i64 to !llvm.ptr
    %v = llvm.load %p {alignment = 1 : i64} : !llvm.ptr -> i16
    %z = llvm.zext %v : i16 to i64
    llvm.return %z : i64
  }

// ---------------------------------------------------------------------------
// Growable anonymous mappings
// ---------------------------------------------------------------------------
  // Capacities are nonnegative, page-aligned byte counts. Reject a size
  // whose page rounding would hit the sign bit before touching the mapping.
  llvm.func internal @mapping_capacity(%need: i64) -> i64 {
    %limit = llvm.mlir.constant(0x7ffffffffffff000 : i64) : i64
    %invalid = arith.cmpi ugt, %need, %limit : i64
    %overflow = llvm.mlir.constant(-75 : i64) : i64
    cf.cond_br %invalid, ^out(%overflow : i64), ^round
  ^round:
    %page = llvm.mlir.constant(4096 : i64) : i64
    %slack = llvm.mlir.constant(4095 : i64) : i64
    %mask = llvm.mlir.constant(-4096 : i64) : i64
    %with_slack = arith.addi %need, %slack : i64
    %rounded = arith.andi %with_slack, %mask : i64
    %size = arith.maxui %page, %rounded : i64
    cf.br ^out(%size : i64)
  ^out(%size_or_error: i64):
    llvm.return %size_or_error : i64
  }

  llvm.func @ensure_mapping(%ptr_slot: !llvm.ptr, %cap_slot: !llvm.ptr, %need: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %cap = llvm.load %cap_slot : !llvm.ptr -> i64
    %enough = arith.cmpi uge, %cap, %need : i64
    cf.cond_br %enough, ^out(%zero : i64), ^grow
  ^grow:
    %rounded = llvm.call @mapping_capacity(%need) : (i64) -> i64
    %invalid = arith.cmpi slt, %rounded, %zero : i64
    %page = llvm.mlir.constant(4096 : i64) : i64
    %start = arith.maxui %cap, %page : i64
    cf.cond_br %invalid, ^out(%rounded : i64), ^sizing(%start : i64)
  ^sizing(%size: i64):
    %fits = arith.cmpi uge, %size, %rounded : i64
    cf.cond_br %fits, ^resize(%size : i64), ^double
  ^double:
    %doubled = arith.addi %size, %size : i64
    %too_large = arith.cmpi slt, %doubled, %zero : i64
    %next = arith.select %too_large, %rounded, %doubled : i64
    cf.br ^sizing(%next : i64)
  ^resize(%new: i64):
    %resized = llvm.call @mapping_resize(%ptr_slot, %cap_slot, %cap, %new) : (!llvm.ptr,!llvm.ptr,i64,i64) -> i64
    cf.br ^out(%resized : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  llvm.func @ensure_mapping_exact(%ptr_slot: !llvm.ptr, %cap_slot: !llvm.ptr, %need: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %rounded = llvm.call @mapping_capacity(%need) : (i64) -> i64
    %invalid = arith.cmpi slt, %rounded, %zero : i64
    cf.cond_br %invalid, ^out(%rounded : i64), ^check
  ^check:
    %cap = llvm.load %cap_slot : !llvm.ptr -> i64
    %same = arith.cmpi eq, %cap, %rounded : i64
    cf.cond_br %same, ^out(%zero : i64), ^resize
  ^resize:
    %resized = llvm.call @mapping_resize(%ptr_slot, %cap_slot, %cap, %rounded) : (!llvm.ptr,!llvm.ptr,i64,i64) -> i64
    cf.br ^out(%resized : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  llvm.func internal @mapping_resize(%ptr_slot: !llvm.ptr, %cap_slot: !llvm.ptr, %old: i64, %new: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %ptr = llvm.load %ptr_slot : !llvm.ptr -> i64
    %fresh = arith.cmpi eq, %ptr, %zero : i64
    cf.cond_br %fresh, ^map, ^remap
  ^map:
    %mapped = llvm.call @sys_mmap(%new) : (i64) -> i64
    cf.br ^check(%mapped : i64)
  ^remap:
    %remapped = llvm.call @sys_mremap(%ptr, %old, %new) : (i64,i64,i64) -> i64
    cf.br ^check(%remapped : i64)
  ^check(%addr: i64):
    %failed = arith.cmpi slt, %addr, %zero : i64
    cf.cond_br %failed, ^out(%addr : i64), ^publish
  ^publish:
    llvm.store %addr, %ptr_slot : i64, !llvm.ptr
    llvm.store %new, %cap_slot : i64, !llvm.ptr
    cf.br ^out(%zero : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

// ---------------------------------------------------------------------------
// String, path and environment helpers
// ---------------------------------------------------------------------------
  llvm.func @str_eq_n(%a: i64, %b: i64, %n: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    cf.br ^loop(%c0 : i64)
  ^loop(%i: i64):
    %done = arith.cmpi uge, %i, %n : i64
    cf.cond_br %done, ^yes, ^cmp
  ^cmp:
    %ca = llvm.call @load_byte(%a, %i) : (i64,i64) -> i64
    %cb = llvm.call @load_byte(%b, %i) : (i64,i64) -> i64
    %eq = arith.cmpi eq, %ca, %cb : i64
    cf.cond_br %eq, ^next(%i : i64), ^no
  ^next(%i2: i64):
    %n2 = arith.addi %i2, %c1 : i64
    cf.br ^loop(%n2 : i64)
  ^yes:
    llvm.return %c1 : i64
  ^no:
    llvm.return %c0 : i64
  }

  llvm.func @env_find(%prefix: i64, %plen: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %ep = llvm.mlir.addressof @g_envp : !llvm.ptr
    %envp = llvm.load %ep : !llvm.ptr -> i64
    cf.br ^loop(%c0 : i64)
  ^loop(%i: i64):
    %p = llvm.call @load_u64(%envp, %i) : (i64,i64) -> i64
    %end = arith.cmpi eq, %p, %c0 : i64
    cf.cond_br %end, ^missing, ^test
  ^test:
    %m = llvm.call @str_eq_n(%p, %prefix, %plen) : (i64,i64,i64) -> i64
    %match = arith.cmpi ne, %m, %c0 : i64
    cf.cond_br %match, ^checkeq(%p : i64), ^next(%i : i64)
  ^checkeq(%pp: i64):
    %epos = llvm.call @load_byte(%pp, %plen) : (i64,i64) -> i64
    %c61 = llvm.mlir.constant(61 : i64) : i64
    %is = arith.cmpi eq, %epos, %c61 : i64
    %valoff = arith.addi %plen, %c1 : i64
    cf.cond_br %is, ^found(%pp, %valoff : i64, i64), ^next(%i : i64)
  ^found(%pp2: i64, %off: i64):
    %v = arith.addi %pp2, %off : i64
    llvm.return %v : i64
  ^next(%i2: i64):
    %n = arith.addi %i2, %c1 : i64
    cf.br ^loop(%n : i64)
  ^missing:
    llvm.return %c0 : i64
  }

  llvm.func @copy_cstr_end(%src: i64, %dst: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    cf.br ^loop(%c0 : i64)
  ^loop(%i: i64):
    %b = llvm.call @load_byte(%src, %i) : (i64,i64) -> i64
    %addr = arith.addi %dst, %i : i64
    %st = llvm.call @store_byte(%addr, %c0, %b) : (i64,i64,i64) -> i64
    %nz = arith.cmpi ne, %b, %c0 : i64
    %next = arith.addi %i, %c1 : i64
    cf.cond_br %nz, ^loop(%next : i64), ^done(%addr : i64)
  ^done(%endp: i64):
    llvm.return %endp : i64
  }

  llvm.func @str_concat(%dst: i64, %src: i64) -> i64 {
    %len = llvm.call @cstr_len(%dst) : (i64) -> i64
    %at = arith.addi %dst, %len : i64
    %e = llvm.call @copy_cstr_end(%src, %at) : (i64,i64) -> i64
    llvm.return %e : i64
  }

  llvm.func @ensure_trailing_slash(%p: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c47 = llvm.mlir.constant(47 : i64) : i64
    %len = llvm.call @cstr_len(%p) : (i64) -> i64
    %z = arith.cmpi eq, %len, %c0 : i64
    cf.cond_br %z, ^addnow(%p : i64), ^check
  ^check:
    %one1 = llvm.mlir.constant(1 : i64) : i64
    %last = arith.subi %len, %one1 : i64
    %laddr = arith.addi %p, %last : i64
    %b = llvm.call @load_byte(%laddr, %c0) : (i64,i64) -> i64
    %is = arith.cmpi eq, %b, %c47 : i64
    cf.cond_br %is, ^done, ^add(%p, %len : i64, i64)
  ^add(%p2: i64, %l2: i64):
    %addr = arith.addi %p2, %l2 : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %st = llvm.call @store_byte(%addr, %c0, %c47) : (i64,i64,i64) -> i64
    %a2 = arith.addi %addr, %one : i64
    %st2 = llvm.call @store_byte(%a2, %c0, %c0) : (i64,i64,i64) -> i64
    cf.br ^done
  ^addnow(%p3: i64):
    %st3 = llvm.call @store_byte(%p3, %c0, %c47) : (i64,i64,i64) -> i64
    %one2 = llvm.mlir.constant(1 : i64) : i64
    %a3 = arith.addi %p3, %one2 : i64
    %st4 = llvm.call @store_byte(%a3, %c0, %c0) : (i64,i64,i64) -> i64
    cf.br ^done
  ^done:
    llvm.return %p : i64
  }

  llvm.func @path_join(%dst: i64, %a: i64, %b: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c47 = llvm.mlir.constant(47 : i64) : i64
    %b0 = llvm.call @load_byte(%b, %c0) : (i64,i64) -> i64
    %abs = arith.cmpi eq, %b0, %c47 : i64
    cf.cond_br %abs, ^absolute, ^relative
  ^absolute:
    %e = llvm.call @copy_cstr_end(%b, %dst) : (i64,i64) -> i64
    llvm.return %dst : i64
  ^relative:
    %e2 = llvm.call @copy_cstr_end(%a, %dst) : (i64,i64) -> i64
    %sl = llvm.call @ensure_trailing_slash(%dst) : (i64) -> i64
    %len = llvm.call @cstr_len(%dst) : (i64) -> i64
    %at = arith.addi %dst, %len : i64
    %e3 = llvm.call @copy_cstr_end(%b, %at) : (i64,i64) -> i64
    llvm.return %dst : i64
  }

  // Keep a local name anchored when cwd changes (do not collapse symlink
  // components). The destination is a distinct 4096-byte path buffer.
  llvm.func @prepare_document_path(%src: i64, %dst: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %slash = llvm.mlir.constant(47 : i64) : i64
    %limit = llvm.mlir.constant(4096 : i64) : i64
    %invalid = llvm.mlir.constant(-22 : i64) : i64
    %long = llvm.mlir.constant(-36 : i64) : i64
    %length = llvm.call @strlen(%src) : (i64) -> i64
    %empty = arith.cmpi eq, %length, %zero : i64
    cf.cond_br %empty, ^failure(%invalid : i64), ^kind
  ^kind:
    %first = llvm.call @load_byte(%src, %zero) : (i64, i64) -> i64
    %absolute = arith.cmpi eq, %first, %slash : i64
    %remote = llvm.call @remote_is(%src) : (i64) -> i64
    %remote_path = arith.cmpi ne, %remote, %zero : i64
    %standalone = arith.ori %absolute, %remote_path : i1
    cf.cond_br %standalone, ^check(%zero, %zero : i64, i64), ^cwd
  ^cwd:
    %obtained = llvm.call @sys_getcwd(%dst, %limit) : (i64, i64) -> i64
    %bad = arith.cmpi slt, %obtained, %one : i64
    cf.cond_br %bad, ^failure(%obtained : i64), ^prefix
  ^prefix:
    %cwd_length = arith.subi %obtained, %one : i64
    %root = arith.cmpi eq, %cwd_length, %one : i64
    %separator = arith.select %root, %zero, %one : i64
    cf.br ^check(%cwd_length, %separator : i64, i64)
  ^check(%prefix_bytes: i64, %separator_bytes: i64):
    %start = arith.addi %prefix_bytes, %separator_bytes : i64
    %total = arith.addi %start, %length : i64
    %fits = arith.cmpi ult, %total, %limit : i64
    cf.cond_br %fits, ^copy, ^failure(%long : i64)
  ^copy:
    %separator_needed = arith.cmpi ne, %separator_bytes, %zero : i64
    cf.cond_br %separator_needed, ^add_slash, ^append
  ^add_slash:
    %put = llvm.call @store_byte(%dst, %prefix_bytes, %slash) : (i64, i64, i64) -> i64
    cf.br ^append
  ^append:
    %at = arith.addi %dst, %start : i64
    %size = arith.addi %length, %one : i64
    %copied = llvm.call @memcpy(%at, %src, %size) : (i64, i64, i64) -> i64
    llvm.return %zero : i64
  ^failure(%errno: i64):
    %message = llvm.mlir.addressof @m_path_unavailable : !llvm.ptr
    %message_length = llvm.mlir.constant(27 : i64) : i64
    %status = llvm.call @set_status_global(%message, %message_length) : (!llvm.ptr, i64) -> i64
    llvm.return %errno : i64
  }

  llvm.mlir.global internal constant @m_path_unavailable("Could not resolve file path") : !llvm.array<27 x i8>

  llvm.func @monotonic_millis() -> i64 {
    %two = llvm.mlir.constant(2 : i64) : i64
    %storage = llvm.alloca %two x i64 : (i64) -> !llvm.ptr
    %timespec = llvm.ptrtoint %storage : !llvm.ptr to i64
    %clock_gettime = llvm.mlir.constant(228 : i64) : i64
    %monotonic = llvm.mlir.constant(1 : i64) : i64
    %zero = llvm.mlir.constant(0 : i64) : i64
    %rc = vl.syscall %clock_gettime(%monotonic, %timespec) : i64
    %failed = arith.cmpi slt, %rc, %zero : i64
    cf.cond_br %failed, ^done(%rc : i64), ^convert
  ^convert:
    %eight = llvm.mlir.constant(8 : i64) : i64
    %nsp = arith.addi %timespec, %eight : i64
    %sec = llvm.call @ld64(%timespec) : (i64) -> i64
    %ns = llvm.call @ld64(%nsp) : (i64) -> i64
    %thousand = llvm.mlir.constant(1000 : i64) : i64
    %million = llvm.mlir.constant(1000000 : i64) : i64
    %whole = arith.muli %sec, %thousand : i64
    %fraction = arith.divui %ns, %million : i64
    %ms = arith.addi %whole, %fraction : i64
    cf.br ^done(%ms : i64)
  ^done(%result: i64):
    llvm.return %result : i64
  }

  // Wait for one descriptor with an absolute monotonic deadline, including
  // across signals. Return 0 on timeout or a raw poll result.
  llvm.func @poll_until(%fd: i64, %events: i64, %deadline: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %bits = llvm.mlir.constant(32 : i64) : i64
    %mask = arith.shli %events, %bits : i64
    %spec = arith.ori %fd, %mask : i64
    %slot = llvm.alloca %one x i64 : (i64) -> !llvm.ptr
    %addr = llvm.ptrtoint %slot : !llvm.ptr to i64
    llvm.store %spec, %slot : i64, !llvm.ptr
    cf.br ^check_time
  ^check_time:
    %now = llvm.call @monotonic_millis() : () -> i64
    %failed = arith.cmpi slt, %now, %zero : i64
    cf.cond_br %failed, ^done(%now : i64), ^remaining
  ^remaining:
    %ms = arith.subi %deadline, %now : i64
    %expired = arith.cmpi sle, %ms, %zero : i64
    cf.cond_br %expired, ^done(%zero : i64), ^wait
  ^wait:
    %poll = llvm.mlir.constant(7 : i64) : i64
    %ready = vl.syscall %poll(%addr, %one, %ms) : i64
    %eintr = llvm.mlir.constant(-4 : i64) : i64
    %retry = arith.cmpi eq, %ready, %eintr : i64
    cf.cond_br %retry, ^check_time, ^done(%ready : i64)
  ^done(%result: i64):
    llvm.return %result : i64
  }

// ---------------------------------------------------------------------------
// Oil: entry storage, directory scanning and listing construction

  // Compare one full unaligned SSE2-width block. On little-endian x86 the
  // first byte corresponds to the least significant bit of the match mask.
  llvm.func internal @byte_match_mask(%buf: i64, %offset: i64, %needle: vector<16xi8>) -> i16 {
    %zero = llvm.mlir.constant(dense<0> : vector<16xi8>) : vector<16xi8>
    %mask = llvm.call @byte_match_mask_or(%buf, %offset, %needle, %zero) : (i64,i64,vector<16xi8>,vector<16xi8>) -> i16
    llvm.return %mask : i16
  }

  // OR selected bits into each byte before comparing. The target already
  // has those bits set; a zero mask specializes to an exact byte search.
  llvm.func internal @byte_match_mask_or(%buf: i64, %offset: i64, %needle: vector<16xi8>, %bits: vector<16xi8>) -> i16 {
    %ptr = llvm.inttoptr %buf : i64 to !llvm.ptr
    %addr = llvm.getelementptr %ptr[%offset] : (!llvm.ptr,i64) -> !llvm.ptr,i8
    %bytes = llvm.load %addr {alignment = 1 : i64} : !llvm.ptr -> vector<16xi8>
    %candidate = arith.ori %bytes, %bits : vector<16xi8>
    %matches = arith.cmpi eq, %candidate, %needle : vector<16xi8>
    %result = llvm.bitcast %matches : vector<16xi1> to i16
    llvm.return %result : i16
  }

  // Both operands contain n bytes. Reuse the last full block for the tail
  // so that neither unaligned load crosses the supplied bounds.
  llvm.func internal @bytes_equal(%a: i64, %b: i64, %n: i64) -> i1 {
    %zero = arith.constant 0 : i64
    %width = arith.constant 16 : i64
    %short = arith.cmpi ult, %n, %width : i64
    cf.cond_br %short, ^check_word, ^long
  ^check_word:
    %word = arith.constant 8 : i64
    %word_fits = arith.cmpi uge, %n, %word : i64
    cf.cond_br %word_fits, ^first_word, ^scalar
  ^first_word:
    %ap = llvm.inttoptr %a : i64 to !llvm.ptr
    %bp = llvm.inttoptr %b : i64 to !llvm.ptr
    %av = llvm.load %ap {alignment = 1 : i64} : !llvm.ptr -> i64
    %bv = llvm.load %bp {alignment = 1 : i64} : !llvm.ptr -> i64
    %same_word = arith.cmpi eq, %av, %bv : i64
    %extra = arith.cmpi ugt, %n, %word : i64
    %test_tail = arith.andi %same_word, %extra : i1
    cf.cond_br %test_tail, ^last_word, ^out(%same_word : i1)
  ^last_word:
    %at = arith.subi %n, %word : i64
    %atp = llvm.getelementptr %ap[%at] : (!llvm.ptr,i64) -> !llvm.ptr, i8
    %btp = llvm.getelementptr %bp[%at] : (!llvm.ptr,i64) -> !llvm.ptr, i8
    %atv = llvm.load %atp {alignment = 1 : i64} : !llvm.ptr -> i64
    %btv = llvm.load %btp {alignment = 1 : i64} : !llvm.ptr -> i64
    %same_tail = arith.cmpi eq, %atv, %btv : i64
    cf.br ^out(%same_tail : i1)
  ^scalar:
    %same = llvm.call @str_eq_n(%a, %b, %n) : (i64,i64,i64) -> i64
    %eq = arith.cmpi ne, %same, %zero : i64
    llvm.return %eq : i1
  ^long:
    %last = arith.subi %n, %width : i64
    %all = arith.constant -1 : i16
    cf.br ^compare(%zero : i64)
  ^compare(%offset: i64):
    %addr = arith.addi %b, %offset : i64
    %ptr = llvm.inttoptr %addr : i64 to !llvm.ptr
    %bytes = llvm.load %ptr {alignment = 1 : i64} : !llvm.ptr -> vector<16xi8>
    %mask = llvm.call @byte_match_mask(%a, %offset, %bytes) : (i64,i64,vector<16xi8>) -> i16
    %full_match = arith.cmpi eq, %mask, %all : i16
    cf.cond_br %full_match, ^step, ^out(%full_match : i1)
  ^step:
    %done = arith.cmpi eq, %offset, %last : i64
    %advanced = arith.addi %offset, %width : i64
    %next = arith.minui %advanced, %last : i64
    cf.cond_br %done, ^out(%full_match : i1), ^compare(%next : i64)
  ^out(%result: i1):
    llvm.return %result : i1
  }

  llvm.func @count_lf(%buf: i64, %len: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %width = llvm.mlir.constant(16 : i64) : i64
    %lf = llvm.mlir.constant(10 : i64) : i64
    %needles = llvm.mlir.constant(dense<10> : vector<16xi8>) : vector<16xi8>
    cf.br ^chunk(%zero, %zero : i64,i64)
  ^chunk(%at: i64, %count: i64):
    %left = arith.subi %len, %at : i64
    %full = arith.cmpi uge, %left, %width : i64
    cf.cond_br %full, ^vector, ^tail(%at, %count : i64,i64)
  ^vector:
    %mask = llvm.call @byte_match_mask(%buf, %at, %needles) : (i64,i64,vector<16xi8>) -> i16
    %hits = llvm.intr.ctpop(%mask) : (i16) -> i16
    %wide = arith.extui %hits : i16 to i64
    %next_count = arith.addi %count, %wide : i64
    %next = arith.addi %at, %width : i64
    cf.br ^chunk(%next, %next_count : i64,i64)
  ^tail(%i: i64, %total: i64):
    %done = arith.cmpi eq, %i, %len : i64
    cf.cond_br %done, ^out, ^scalar
  ^scalar:
    %b = llvm.call @load_byte(%buf, %i) : (i64,i64) -> i64
    %is = arith.cmpi eq, %b, %lf : i64
    %add = arith.extui %is : i1 to i64
    %sum = arith.addi %total, %add : i64
    %after = arith.addi %i, %one : i64
    cf.br ^tail(%after, %sum : i64,i64)
  ^out:
    llvm.return %total : i64
  }

  // The first occurrence of a byte in [pos, lim), or lim if not found.
  llvm.func @scan_byte_to(%buf: i64, %pos: i64, %lim: i64, %target: i64) -> i64 {
    %zero = arith.constant 0 : i64
    %found = llvm.call @scan_byte_to_or(%buf, %pos, %lim, %target, %zero) : (i64,i64,i64,i64,i64) -> i64
    llvm.return %found : i64
  }

  llvm.func internal @scan_byte_to_or(%buf: i64, %pos: i64, %lim: i64, %target: i64, %bits: i64) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %width = llvm.mlir.constant(16 : i64) : i64
    %zero_bit = llvm.mlir.constant(0 : i16) : i16
    %zero_lane = llvm.mlir.constant(0 : i32) : i32
    %available = arith.cmpi ult, %pos, %lim : i64
    cf.cond_br %available, ^check_width, ^out(%lim : i64)
  ^check_width:
    %remaining = arith.subi %lim, %pos : i64
    %short = arith.cmpi ult, %remaining, %width : i64
    cf.cond_br %short, ^tail(%pos : i64), ^broadcast
  ^broadcast:
    %byte = arith.trunci %target : i64 to i8
    %undef = llvm.mlir.undef : vector<16xi8>
    %seed = llvm.insertelement %byte, %undef[%zero_lane : i32] : vector<16xi8>
    %needles = llvm.shufflevector %seed, %seed [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] : vector<16xi8>
    %mask_byte = arith.trunci %bits : i64 to i8
    %mask_seed = llvm.insertelement %mask_byte, %undef[%zero_lane : i32] : vector<16xi8>
    %masks = llvm.shufflevector %mask_seed, %mask_seed [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] : vector<16xi8>
    cf.br ^chunk(%pos : i64)
  ^chunk(%at: i64):
    %mask = llvm.call @byte_match_mask_or(%buf, %at, %needles, %masks) : (i64,i64,vector<16xi8>,vector<16xi8>) -> i16
    %any = arith.cmpi ne, %mask, %zero_bit : i16
    cf.cond_br %any, ^match, ^advance
  ^match:
    %bit = "llvm.intr.cttz"(%mask) <{is_zero_poison = true}> : (i16) -> i16
    %lane = arith.extui %bit : i16 to i64
    %first = arith.addi %at, %lane : i64
    cf.br ^out(%first : i64)
  ^advance:
    %after = arith.addi %at, %width : i64
    %left = arith.subi %lim, %after : i64
    %full = arith.cmpi uge, %left, %width : i64
    cf.cond_br %full, ^chunk(%after : i64), ^tail(%after : i64)
  ^tail(%i: i64):
    %done = arith.cmpi eq, %i, %lim : i64
    cf.cond_br %done, ^out(%lim : i64), ^scalar
  ^scalar:
    %b = llvm.call @load_byte(%buf, %i) : (i64,i64) -> i64
    %candidate = arith.ori %b, %bits : i64
    %hit = arith.cmpi eq, %candidate, %target : i64
    %next = arith.addi %i, %one : i64
    cf.cond_br %hit, ^out(%i : i64), ^tail(%next : i64)
  ^out(%r: i64):
    llvm.return %r : i64
  }

  // The last occurrence of a byte in [lo, hi), or -1 if not found.
  llvm.func internal @scan_byte_reverse(%buf: i64, %lo: i64, %hi: i64, %byte: i8) -> i64 {
    %zero = arith.constant 0 : i8
    %found = llvm.call @scan_byte_reverse_or(%buf, %lo, %hi, %byte, %zero) : (i64,i64,i64,i8,i8) -> i64
    llvm.return %found : i64
  }

  llvm.func internal @scan_byte_reverse_or(%buf: i64, %lo: i64, %hi: i64, %byte: i8, %bits: i8) -> i64 {
    %one = arith.constant 1 : i64
    %width = arith.constant 16 : i64
    %last_lane = arith.constant 15 : i16
    %zero_bits = arith.constant 0 : i16
    %lane0 = arith.constant 0 : i32
    %span = arith.subi %hi, %lo : i64
    %full = arith.cmpi uge, %span, %width : i64
    cf.cond_br %full, ^broadcast, ^tail(%hi : i64)
  ^broadcast:
    %undef = llvm.mlir.undef : vector<16xi8>
    %seed = llvm.insertelement %byte, %undef[%lane0 : i32] : vector<16xi8>
    %needles = llvm.shufflevector %seed, %seed [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] : vector<16xi8>
    %mask_seed = llvm.insertelement %bits, %undef[%lane0 : i32] : vector<16xi8>
    %masks = llvm.shufflevector %mask_seed, %mask_seed [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] : vector<16xi8>
    cf.br ^chunk(%hi : i64)
  ^chunk(%end: i64):
    %start = arith.subi %end, %width : i64
    %mask = llvm.call @byte_match_mask_or(%buf, %start, %needles, %masks) : (i64,i64,vector<16xi8>,vector<16xi8>) -> i16
    %any = arith.cmpi ne, %mask, %zero_bits : i16
    cf.cond_br %any, ^match, ^advance
  ^match:
    %leading = "llvm.intr.ctlz"(%mask) <{is_zero_poison = true}> : (i16) -> i16
    %bit = arith.subi %last_lane, %leading : i16
    %lane = arith.extui %bit : i16 to i64
    %last = arith.addi %start, %lane : i64
    llvm.return %last : i64
  ^advance:
    %left = arith.subi %start, %lo : i64
    %another = arith.cmpi uge, %left, %width : i64
    cf.cond_br %another, ^chunk(%start : i64), ^tail(%start : i64)
  ^tail(%pos: i64):
    %done = arith.cmpi eq, %pos, %lo : i64
    cf.cond_br %done, ^miss, ^scalar
  ^scalar:
    %prev = arith.subi %pos, %one : i64
    %raw = llvm.call @load_byte(%buf, %prev) : (i64,i64) -> i64
    %value = arith.trunci %raw : i64 to i8
    %candidate = arith.ori %value, %bits : i8
    %hit = arith.cmpi eq, %candidate, %byte : i8
    cf.cond_br %hit, ^scalar_match, ^tail(%prev : i64)
  ^scalar_match:
    llvm.return %prev : i64
  ^miss:
    %none = arith.constant -1 : i64
    llvm.return %none : i64
  }

  llvm.func @decode_hex_pairs(%src: i64, %len: i64, %dst: i64, %uri: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %three = llvm.mlir.constant(3 : i64) : i64
    %c16 = llvm.mlir.constant(16 : i64) : i64
    %c37 = llvm.mlir.constant(37 : i64) : i64
    %isuri = arith.cmpi ne, %uri, %z : i64
    cf.cond_br %isuri, ^loop(%z, %z : i64, i64), ^hexcheck
  ^hexcheck:
    %odd = arith.andi %len, %one : i64
    %bad = arith.cmpi ne, %odd, %z : i64
    cf.cond_br %bad, ^fail, ^loop(%z, %z : i64, i64)
  ^loop(%i: i64, %o: i64):
    %done = arith.cmpi uge, %i, %len : i64
    cf.cond_br %done, ^fin(%o : i64), ^body(%i, %o : i64, i64)
  ^body(%j: i64, %out: i64):
    %b = llvm.call @load_byte(%src, %j) : (i64, i64) -> i64
    %ispct = arith.cmpi eq, %b, %c37 : i64
    %doUri = arith.andi %isuri, %ispct : i1
    cf.cond_br %doUri, ^pct(%j, %out : i64, i64), ^notpct(%j, %out, %b, %isuri : i64, i64, i64, i1)
  ^notpct(%j9: i64, %out6: i64, %b3: i64, %u3: i1):
    cf.cond_br %u3, ^raw(%j9, %out6, %b3 : i64, i64, i64), ^pair(%j9, %out6 : i64, i64)
  ^raw(%j10: i64, %out7: i64, %b4: i64):
    %zero_byte = arith.cmpi eq, %b4, %z : i64
    cf.cond_br %zero_byte, ^fail, ^emit(%j10, %out7, %b4 : i64, i64, i64)
  ^pct(%j2: i64, %out2: i64):
    %remaining = arith.subi %len, %j2 : i64
    %enough = arith.cmpi uge, %remaining, %three : i64
    cf.cond_br %enough, ^pct_digits, ^fail
  ^pct_digits:
    %first = arith.addi %j2, %one : i64
    %after_pct = arith.addi %j2, %three : i64
    cf.br ^decode_pair(%first, %out2, %after_pct : i64, i64, i64)
  ^pair(%j6: i64, %out4: i64):
    %after_pair = arith.addi %j6, %two : i64
    cf.br ^decode_pair(%j6, %out4, %after_pair : i64, i64, i64)
  ^decode_pair(%start: i64, %output: i64, %after: i64):
    %j3 = arith.addi %start, %one : i64
    %h1 = llvm.call @load_byte(%src, %start) : (i64, i64) -> i64
    %h2 = llvm.call @load_byte(%src, %j3) : (i64, i64) -> i64
    %v1 = llvm.call @hex_value(%h1) : (i64) -> i64
    %v2 = llvm.call @hex_value(%h2) : (i64) -> i64
    %hi_ok = arith.cmpi sge, %v1, %z : i64
    %lo_ok = arith.cmpi sge, %v2, %z : i64
    %digits_ok = arith.andi %hi_ok, %lo_ok : i1
    %mul = arith.muli %v1, %c16 : i64
    %val = arith.addi %mul, %v2 : i64
    %not_null = arith.cmpi ne, %val, %z : i64
    %valid = arith.andi %digits_ok, %not_null : i1
    cf.cond_br %valid, ^write(%after, %output, %val : i64, i64, i64), ^fail
  ^emit(%j11: i64, %o8: i64, %byte: i64):
    %after_raw = arith.addi %j11, %one : i64
    cf.br ^write(%after_raw, %o8, %byte : i64, i64, i64)
  ^write(%next: i64, %out_index: i64, %value: i64):
    %d = arith.addi %dst, %out_index : i64
    %st = llvm.call @store_byte(%d, %z, %value) : (i64, i64, i64) -> i64
    %next_out = arith.addi %out_index, %one : i64
    cf.br ^loop(%next, %next_out : i64, i64)
  ^fin(%o6: i64):
    %za = arith.addi %dst, %o6 : i64
    %zst = llvm.call @store_byte(%za, %z, %z) : (i64,i64,i64) -> i64
    llvm.return %o6 : i64
  ^fail:
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    llvm.return %m1 : i64
  }

