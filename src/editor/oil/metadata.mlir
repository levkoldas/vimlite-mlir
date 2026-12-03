  llvm.func @append_repeat(%ch: i64, %count: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    cf.br ^loop(%c0 : i64)
  ^loop(%i: i64):
    %done = arith.cmpi uge, %i, %count : i64
    cf.cond_br %done, ^out, ^emit
  ^emit:
    %a = llvm.call @append_char(%ch) : (i64) -> i64
    %n = arith.addi %i, %c1 : i64
    cf.br ^loop(%n : i64)
  ^out:
    llvm.return %c0 : i64
  }

  llvm.func @append_fixed(%value: i64, %width: i64, %pad: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c10 = llvm.mlir.constant(10 : i64) : i64
    %c48 = llvm.mlir.constant(48 : i64) : i64
    %np = llvm.mlir.addressof @g_numbuf : !llvm.ptr
    %buf = llvm.load %np : !llvm.ptr -> i64
    cf.br ^fill(%c0 : i64)
  ^fill(%i: i64):
    %done = arith.cmpi uge, %i, %width : i64
    cf.cond_br %done, ^digit(%value, %width : i64, i64), ^putpad
  ^putpad:
    %addr = arith.addi %buf, %i : i64
    %st = llvm.call @store_byte(%addr, %c0, %pad) : (i64,i64,i64) -> i64
    %n = arith.addi %i, %c1 : i64
    cf.br ^fill(%n : i64)
  ^digit(%v: i64, %pos: i64):
    %pzero = arith.cmpi eq, %pos, %c0 : i64
    cf.cond_br %pzero, ^overflow, ^store
  ^store:
    %rem = arith.remui %v, %c10 : i64
    %ch = arith.addi %rem, %c48 : i64
    %idx = arith.subi %pos, %c1 : i64
    %addr2 = arith.addi %buf, %idx : i64
    %st2 = llvm.call @store_byte(%addr2, %c0, %ch) : (i64,i64,i64) -> i64
    %next = arith.divui %v, %c10 : i64
    %finished = arith.cmpi eq, %next, %c0 : i64
    cf.cond_br %finished, ^emit, ^digit(%next, %idx : i64, i64)
  ^overflow:
    %c62 = llvm.mlir.constant(62 : i64) : i64
    %st3 = llvm.call @store_byte(%buf, %c0, %c62) : (i64,i64,i64) -> i64
    cf.br ^emit
  ^emit:
    %ap = llvm.call @append_output(%buf, %width) : (i64,i64) -> i64
    llvm.return %c0 : i64
  }

  llvm.func @append_perms(%mode: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c3 = llvm.mlir.constant(3 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c9 = llvm.mlir.constant(9 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %c45 = llvm.mlir.constant(45 : i64) : i64
    %c83 = llvm.mlir.constant(83 : i64) : i64
    %c84 = llvm.mlir.constant(84 : i64) : i64
    %c115 = llvm.mlir.constant(115 : i64) : i64
    %c116 = llvm.mlir.constant(116 : i64) : i64
    %np = llvm.mlir.addressof @g_numbuf : !llvm.ptr
    %buf = llvm.load %np : !llvm.ptr -> i64
    %rp = llvm.mlir.addressof @s_permchars : !llvm.ptr
    %chars = llvm.ptrtoint %rp : !llvm.ptr to i64
    cf.br ^loop(%c0 : i64)
  ^loop(%i: i64):
    %done = arith.cmpi uge, %i, %c9 : i64
    cf.cond_br %done, ^emit, ^bit
  ^bit:
    %shift = arith.subi %c8, %i : i64
    %mask = arith.shli %c1, %shift : i64
    %has = arith.andi %mode, %mask : i64
    %set = arith.cmpi ne, %has, %c0 : i64
    %position = arith.remui %shift, %c3 : i64
    %can_be_special = arith.cmpi eq, %position, %c0 : i64
    cf.cond_br %can_be_special, ^special, ^ordinary
  ^special:
    %group = arith.divui %shift, %c3 : i64
    %special_shift = arith.addi %c9, %group : i64
    %special_bit = arith.shli %c1, %special_shift : i64
    %special_mode = arith.andi %mode, %special_bit : i64
    %is_special = arith.cmpi ne, %special_mode, %c0 : i64
    cf.cond_br %is_special, ^override, ^ordinary
  ^override:
    %sticky = arith.cmpi eq, %group, %c0 : i64
    %lower = arith.select %sticky, %c116, %c115 : i64
    %upper = arith.select %sticky, %c84, %c83 : i64
    %letter = arith.select %set, %lower, %upper : i64
    cf.br ^store(%letter : i64)
  ^ordinary:
    cf.cond_br %set, ^read, ^store(%c45 : i64)
  ^read:
    %base = llvm.call @load_byte(%chars, %i) : (i64,i64) -> i64
    cf.br ^store(%base : i64)
  ^store(%char: i64):
    %st = llvm.call @store_byte(%buf, %i, %char) : (i64,i64,i64) -> i64
    %next = arith.addi %i, %c1 : i64
    cf.br ^loop(%next : i64)
  ^emit:
    %ap = llvm.call @append_output(%buf, %c9) : (i64,i64) -> i64
    %sp2 = llvm.call @append_char(%c32) : (i64) -> i64
    llvm.return %c0 : i64
  }

  llvm.func internal @append_oil_time(%record: i64, %off: i64, %statx_bit: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c96 = llvm.mlir.constant(96 : i64) : i64
    %c9 = llvm.mlir.constant(9 : i64) : i64
    %c10 = llvm.mlir.constant(10 : i64) : i64
    %c20 = llvm.mlir.constant(20 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %c45 = llvm.mlir.constant(45 : i64) : i64
    %c48 = llvm.mlir.constant(48 : i64) : i64
    %c46 = llvm.mlir.constant(46 : i64) : i64
    %validp = arith.addi %record, %c96 : i64
    %valid = llvm.call @ld64(%validp) : (i64) -> i64
    %available = arith.andi %valid, %statx_bit : i64
    %ok = arith.cmpi ne, %available, %c0 : i64
    cf.cond_br %ok, ^known, ^unknown
  ^known:
    %sec_at = arith.addi %record, %off : i64
    %nsec_at = arith.addi %sec_at, %c8 : i64
    %sec = llvm.call @ld64(%sec_at) : (i64) -> i64
    %nsec = llvm.call @ld64(%nsec_at) : (i64) -> i64
    %negative = arith.cmpi slt, %sec, %c0 : i64
    cf.cond_br %negative, ^before_epoch, ^number(%sec, %nsec, %c10 : i64, i64, i64)
  ^before_epoch:
    // Convert the negative timespec to a signed decimal, reserving one
    // character for its sign without widening the column.
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %billion = llvm.mlir.constant(1000000000 : i64) : i64
    %fraction = arith.cmpi ne, %nsec, %c0 : i64
    %adjust = arith.select %fraction, %c1, %c0 : i64
    %whole = arith.subi %c0, %sec : i64
    %magnitude = arith.subi %whole, %adjust : i64
    %remaining = arith.subi %billion, %nsec : i64
    %fractional = arith.select %fraction, %remaining, %c0 : i64
    %sign = llvm.call @append_char(%c45) : (i64) -> i64
    cf.br ^number(%magnitude, %fractional, %c9 : i64, i64, i64)
  ^number(%seconds: i64, %nanoseconds: i64, %width: i64):
    %a = llvm.call @append_fixed(%seconds, %width, %c48) : (i64,i64,i64) -> i64
    %dot = llvm.call @append_char(%c46) : (i64) -> i64
    %b = llvm.call @append_fixed(%nanoseconds, %c9, %c48) : (i64,i64,i64) -> i64
    %sp = llvm.call @append_char(%c32) : (i64) -> i64
    llvm.return %c0 : i64
  ^unknown:
    %r = llvm.call @append_repeat(%c45, %c20) : (i64,i64) -> i64
    %sp2 = llvm.call @append_char(%c32) : (i64) -> i64
    llvm.return %c0 : i64
  }

  llvm.func internal @oil_ext_icon(%name: i64, %len: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c45 = llvm.mlir.constant(45 : i64) : i64
    %c46 = llvm.mlir.constant(46 : i64) : i64
    %c116 = llvm.mlir.constant(116 : i64) : i64
    %c120 = llvm.mlir.constant(120 : i64) : i64
    %c109 = llvm.mlir.constant(109 : i64) : i64
    %c99 = llvm.mlir.constant(99 : i64) : i64
    %c104 = llvm.mlir.constant(104 : i64) : i64
    %c112 = llvm.mlir.constant(112 : i64) : i64
    %c106 = llvm.mlir.constant(106 : i64) : i64
    %c114 = llvm.mlir.constant(114 : i64) : i64
    %c103 = llvm.mlir.constant(103 : i64) : i64
    %c121 = llvm.mlir.constant(121 : i64) : i64
    %c111 = llvm.mlir.constant(111 : i64) : i64
    %c110 = llvm.mlir.constant(110 : i64) : i64
    %c123 = llvm.mlir.constant(123 : i64) : i64
    %c100 = llvm.mlir.constant(100 : i64) : i64
    %c115 = llvm.mlir.constant(115 : i64) : i64
    %c35 = llvm.mlir.constant(35 : i64) : i64
    cf.br ^scan(%len : i64)
  ^scan(%i: i64):
    %z = arith.cmpi eq, %i, %c0 : i64
    cf.cond_br %z, ^unknown, ^peek(%i : i64)
  ^peek(%i2: i64):
    %idx = arith.subi %i2, %c1 : i64
    %addr = arith.addi %name, %idx : i64
    %b = llvm.call @load_byte(%addr, %c0) : (i64,i64) -> i64
    %is = arith.cmpi eq, %b, %c46 : i64
    cf.cond_br %is, ^ext(%idx : i64), ^next(%idx : i64)
  ^next(%i3: i64):
    cf.br ^scan(%i3 : i64)
  ^ext(%dot: i64):
    %start = arith.addi %dot, %c1 : i64
    %p = arith.addi %name, %start : i64
    %l = arith.subi %len, %start : i64
    %c2 = llvm.mlir.constant(2 : i64) : i64
    %c3 = llvm.mlir.constant(3 : i64) : i64
    %is2 = arith.cmpi eq, %l, %c2 : i64
    %is3 = arith.cmpi eq, %l, %c3 : i64
    cf.cond_br %is2, ^len2(%p : i64), ^len3(%p : i64)
  ^len2(%p2: i64):
    %la = llvm.call @load_byte(%p2, %c0) : (i64,i64) -> i64
    %lb = llvm.call @load_byte(%p2, %c1) : (i64,i64) -> i64
    %istxt = arith.cmpi eq, %la, %c116 : i64
    %istxt2 = arith.cmpi eq, %lb, %c120 : i64
    %txt = arith.andi %istxt, %istxt2 : i1
    cf.cond_br %txt, ^icon(%c116 : i64), ^two_other(%la, %lb : i64, i64)
  ^two_other(%a2: i64, %b2: i64):
    %ismd = arith.cmpi eq, %a2, %c109 : i64
    %isd = arith.cmpi eq, %b2, %c100 : i64
    %md = arith.andi %ismd, %isd : i1
    cf.cond_br %md, ^icon(%c35 : i64), ^two_c(%a2, %b2 : i64, i64)
  ^two_c(%a3: i64, %b3: i64):
    %iscc = arith.cmpi eq, %a3, %c99 : i64
    cf.cond_br %iscc, ^icon(%c99 : i64), ^two_h(%a3, %b3 : i64, i64)
  ^two_h(%a4: i64, %b4: i64):
    %ish = arith.cmpi eq, %a4, %c104 : i64
    cf.cond_br %ish, ^icon(%c104 : i64), ^two_py(%a4, %b4 : i64, i64)
  ^two_py(%a5: i64, %b5: i64):
    %isp = arith.cmpi eq, %a5, %c112 : i64
    %isy = arith.cmpi eq, %b5, %c121 : i64
    %py = arith.andi %isp, %isy : i1
    cf.cond_br %py, ^icon(%c112 : i64), ^two_js(%a5, %b5 : i64, i64)
  ^two_js(%a6: i64, %b6: i64):
    %isj = arith.cmpi eq, %a6, %c106 : i64
    %iss = arith.cmpi eq, %b6, %c115 : i64
    %js = arith.andi %isj, %iss : i1
    cf.cond_br %js, ^icon(%c106 : i64), ^two_rs(%a6, %b6 : i64, i64)
  ^two_rs(%a7: i64, %b7: i64):
    %isr = arith.cmpi eq, %a7, %c114 : i64
    %iss2 = arith.cmpi eq, %b7, %c115 : i64
    %rs = arith.andi %isr, %iss2 : i1
    cf.cond_br %rs, ^icon(%c114 : i64), ^two_go(%a7, %b7 : i64, i64)
  ^two_go(%a8: i64, %b8: i64):
    %isg = arith.cmpi eq, %a8, %c103 : i64
    %iso = arith.cmpi eq, %b8, %c111 : i64
    %go = arith.andi %isg, %iso : i1
    cf.cond_br %go, ^icon(%c103 : i64), ^unknown
  ^len3(%p3: i64):
    %a9 = llvm.call @load_byte(%p3, %c0) : (i64,i64) -> i64
    %b9 = llvm.call @load_byte(%p3, %c1) : (i64,i64) -> i64
    %c9b = llvm.call @load_byte(%p3, %c2) : (i64,i64) -> i64
    %ist3 = arith.cmpi eq, %a9, %c116 : i64
    %isx3 = arith.cmpi eq, %b9, %c120 : i64
    %ist4 = arith.cmpi eq, %c9b, %c116 : i64
    %tx1 = arith.andi %ist3, %isx3 : i1
    %txt3 = arith.andi %tx1, %ist4 : i1
    cf.cond_br %txt3, ^icon(%c116 : i64), ^len3_json(%a9, %b9, %c9b : i64, i64, i64)
  ^len3_json(%a9j: i64, %b9j: i64, %c9j: i64):
    %isj3 = arith.cmpi eq, %a9j, %c106 : i64
    %iss3 = arith.cmpi eq, %b9j, %c115 : i64
    %isn3 = arith.cmpi eq, %c9j, %c110 : i64
    %js1 = arith.andi %isj3, %iss3 : i1
    %json3 = arith.andi %js1, %isn3 : i1
    cf.cond_br %json3, ^icon(%c123 : i64), ^len3_md(%a9j, %b9j, %c9j : i64, i64, i64)
  ^len3_md(%a10: i64, %b10: i64, %c10: i64):
    %ismd3 = arith.cmpi eq, %a10, %c109 : i64
    %isd3 = arith.cmpi eq, %b10, %c100 : i64
    %md3 = arith.andi %ismd3, %isd3 : i1
    cf.cond_br %md3, ^icon(%c35 : i64), ^unknown
  ^unknown:
    llvm.return %c45 : i64
  ^icon(%ch: i64):
    llvm.return %ch : i64
  }

  // Untracked rows have no filesystem identity, even if their draft name
  // happens to match another entry. Only the synthetic parent needs a lookup.
  llvm.func internal @oil_meta_record(%id: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %parent = llvm.mlir.constant(-2 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c16 = llvm.mlir.constant(16 : i64) : i64
    %c24 = llvm.mlir.constant(24 : i64) : i64
    %c28 = llvm.mlir.constant(28 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %c40 = llvm.mlir.constant(40 : i64) : i64
    %c48 = llvm.mlir.constant(48 : i64) : i64
    %c56 = llvm.mlir.constant(56 : i64) : i64
    %c64 = llvm.mlir.constant(64 : i64) : i64
    %c72 = llvm.mlir.constant(72 : i64) : i64
    %c80 = llvm.mlir.constant(80 : i64) : i64
    %c88 = llvm.mlir.constant(88 : i64) : i64
    %c96 = llvm.mlir.constant(96 : i64) : i64
    %c104 = llvm.mlir.constant(104 : i64) : i64
    %c112 = llvm.mlir.constant(112 : i64) : i64
    %c120 = llvm.mlir.constant(120 : i64) : i64
    %c128 = llvm.mlir.constant(128 : i64) : i64
    %cm100 = llvm.mlir.constant(-100 : i64) : i64
    %cmask = llvm.mlir.constant(4095 : i64) : i64
    %valid = arith.cmpi sge, %id, %c0 : i64
    cf.cond_br %valid, ^fromrec, ^synthetic
  ^fromrec:
    %op = llvm.mlir.addressof @g_oil_orig : !llvm.ptr
    %base = llvm.load %op : !llvm.ptr -> i64
    %off = arith.muli %id, %c128 : i64
    %record = arith.addi %base, %off : i64
    llvm.return %record : i64
  ^synthetic:
    %is_parent = arith.cmpi eq, %id, %parent : i64
    cf.cond_br %is_parent, ^parent_path, ^unknownlive
  ^parent_path:
    %ocp = llvm.mlir.addressof @g_oil_cwd : !llvm.ptr
    %cwd = llvm.load %ocp : !llvm.ptr -> i64
    %remote = llvm.call @remote_is(%cwd) : (i64) -> i64
    %remote_path = arith.cmpi ne, %remote, %c0 : i64
    cf.cond_br %remote_path, ^unknownlive, ^parent_length
  ^parent_length:
    %length = llvm.call @strlen(%cwd) : (i64) -> i64
    %max = llvm.mlir.constant(4092 : i64) : i64
    %fits = arith.cmpi ule, %length, %max : i64
    cf.cond_br %fits, ^stat_live, ^unknownlive
  ^stat_live:
    %fp = llvm.mlir.addressof @g_oil_fullpath : !llvm.ptr
    %full = llvm.load %fp : !llvm.ptr -> i64
    %dir = llvm.call @memcpy(%full, %cwd, %length) : (i64,i64,i64) -> i64
    %dots = llvm.mlir.addressof @s_dotdot : !llvm.ptr
    %suffix = llvm.ptrtoint %dots : !llvm.ptr to i64
    %at = arith.addi %full, %length : i64
    %four = llvm.mlir.constant(4 : i64) : i64
    %joined = llvm.call @memcpy(%at, %suffix, %four) : (i64,i64,i64) -> i64
    %sp = llvm.mlir.addressof @g_oil_statx : !llvm.ptr
    %stb = llvm.load %sp : !llvm.ptr -> i64
    %r = llvm.call @sys_statx(%cm100, %full, %c0, %cmask, %stb) : (i64,i64,i64,i64,i64) -> i64
    %bad = arith.cmpi slt, %r, %c0 : i64
    cf.cond_br %bad, ^unknownlive, ^filllive(%stb : i64)
  ^unknownlive:
    llvm.return %c0 : i64
  ^filllive(%stb2: i64):
    %mo = arith.addi %stb2, %c28 : i64
    %lmode2 = llvm.call @ld16(%mo) : (i64) -> i64
    %so = arith.addi %stb2, %c40 : i64
    %lsize2 = llvm.call @ld64(%so) : (i64) -> i64
    %lmtsp = arith.addi %stb2, %c112 : i64
    %lmtsv = llvm.call @ld64(%lmtsp) : (i64) -> i64
    %lmtnp = arith.addi %stb2, %c120 : i64
    %lmtnv = llvm.call @ld32(%lmtnp) : (i64) -> i64
    %lctsp = arith.addi %stb2, %c96 : i64
    %lctsv = llvm.call @ld64(%lctsp) : (i64) -> i64
    %lctnp = arith.addi %stb2, %c104 : i64
    %lctnv = llvm.call @ld32(%lctnp) : (i64) -> i64
    %latsp = arith.addi %stb2, %c64 : i64
    %latsv = llvm.call @ld64(%latsp) : (i64) -> i64
    %latnp = arith.addi %stb2, %c72 : i64
    %latnv = llvm.call @ld32(%latnp) : (i64) -> i64
    %lbtsp = arith.addi %stb2, %c80 : i64
    %lbtsv = llvm.call @ld64(%lbtsp) : (i64) -> i64
    %lbtnp = arith.addi %stb2, %c88 : i64
    %lbtnv = llvm.call @ld32(%lbtnp) : (i64) -> i64
    %lmaskv = llvm.call @ld32(%stb2) : (i64) -> i64
    %tp = llvm.mlir.addressof @g_oil_tmp : !llvm.ptr
    %tmp = llvm.load %tp : !llvm.ptr -> i64
    %a8c = arith.addi %tmp, %c8 : i64
    %q1 = llvm.call @st64(%a8c, %c1) : (i64,i64) -> i64
    %a16c = arith.addi %tmp, %c16 : i64
    %q2 = llvm.call @st64(%a16c, %lmode2) : (i64,i64) -> i64
    %a24c = arith.addi %tmp, %c24 : i64
    %q3 = llvm.call @st64(%a24c, %lsize2) : (i64,i64) -> i64
    %a32c = arith.addi %tmp, %c32 : i64
    %q4 = llvm.call @st64(%a32c, %lmtsv) : (i64,i64) -> i64
    %a40c = arith.addi %tmp, %c40 : i64
    %q5 = llvm.call @st64(%a40c, %lmtnv) : (i64,i64) -> i64
    %a48c = arith.addi %tmp, %c48 : i64
    %q6 = llvm.call @st64(%a48c, %lctsv) : (i64,i64) -> i64
    %a56c = arith.addi %tmp, %c56 : i64
    %q7 = llvm.call @st64(%a56c, %lctnv) : (i64,i64) -> i64
    %a64c = arith.addi %tmp, %c64 : i64
    %q8 = llvm.call @st64(%a64c, %latsv) : (i64,i64) -> i64
    %a72c = arith.addi %tmp, %c72 : i64
    %q9 = llvm.call @st64(%a72c, %latnv) : (i64,i64) -> i64
    %a80c = arith.addi %tmp, %c80 : i64
    %q10 = llvm.call @st64(%a80c, %lbtsv) : (i64,i64) -> i64
    %a88c = arith.addi %tmp, %c88 : i64
    %q11 = llvm.call @st64(%a88c, %lbtnv) : (i64,i64) -> i64
    %a96c = arith.addi %tmp, %c96 : i64
    %q12 = llvm.call @st64(%a96c, %lmaskv) : (i64,i64) -> i64
    llvm.return %tmp : i64
  }

  llvm.mlir.global internal constant @oil_meta_unknown() : !llvm.array<13 x i64> {
    %zero = llvm.mlir.zero : !llvm.array<13 x i64>
    llvm.return %zero : !llvm.array<13 x i64>
  }

  llvm.func @oil_columns_width() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c4 = llvm.mlir.constant(4 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c16 = llvm.mlir.constant(16 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %c64 = llvm.mlir.constant(64 : i64) : i64
    %c128 = llvm.mlir.constant(128 : i64) : i64
    %c2 = llvm.mlir.constant(2 : i64) : i64
    %c3 = llvm.mlir.constant(3 : i64) : i64
    %c5 = llvm.mlir.constant(5 : i64) : i64
    %c6 = llvm.mlir.constant(6 : i64) : i64
    %c7 = llvm.mlir.constant(7 : i64) : i64
    %c9 = llvm.mlir.constant(9 : i64) : i64
    %c10 = llvm.mlir.constant(10 : i64) : i64
    %c11 = llvm.mlir.constant(11 : i64) : i64
    %c13 = llvm.mlir.constant(13 : i64) : i64
    %c21 = llvm.mlir.constant(21 : i64) : i64
    %cp = llvm.mlir.addressof @g_oil_columns_custom : !llvm.ptr
    %cust = llvm.load %cp : !llvm.ptr -> i64
    %isc = arith.cmpi ne, %cust, %c0 : i64
    cf.cond_br %isc, ^custom, ^mode
  ^custom:
    %mp = llvm.mlir.addressof @g_oil_custom_mask : !llvm.ptr
    %mask = llvm.load %mp : !llvm.ptr -> i64
    cf.br ^accum(%c0, %mask : i64, i64)
  ^accum(%w: i64, %m: i64):
    %b1 = arith.andi %m, %c1 : i64
    %b2 = arith.andi %m, %c2 : i64
    %b4 = arith.andi %m, %c4 : i64
    %b8 = arith.andi %m, %c8 : i64
    %b16 = arith.andi %m, %c16 : i64
    %b32 = arith.andi %m, %c32 : i64
    %b64 = arith.andi %m, %c64 : i64
    %b128 = arith.andi %m, %c128 : i64
    %t1 = arith.cmpi ne, %b1, %c0 : i64
    %t2 = arith.cmpi ne, %b2, %c0 : i64
    %t4 = arith.cmpi ne, %b4, %c0 : i64
    %t8 = arith.cmpi ne, %b8, %c0 : i64
    %t16 = arith.cmpi ne, %b16, %c0 : i64
    %t32 = arith.cmpi ne, %b32, %c0 : i64
    %t64 = arith.cmpi ne, %b64, %c0 : i64
    %t128 = arith.cmpi ne, %b128, %c0 : i64
    %w1 = arith.select %t1, %c2, %c0 : i64
    %w2 = arith.select %t2, %c11, %c0 : i64
    %w4 = arith.select %t4, %c10, %c0 : i64
    %w8 = arith.select %t8, %c21, %c0 : i64
    %w16 = arith.select %t16, %c21, %c0 : i64
    %w32 = arith.select %t32, %c21, %c0 : i64
    %w64 = arith.select %t64, %c2, %c0 : i64
    %w128 = arith.select %t128, %c21, %c0 : i64
    %s1 = arith.addi %w1, %w2 : i64
    %s2 = arith.addi %s1, %w4 : i64
    %s3 = arith.addi %s2, %w8 : i64
    %s4 = arith.addi %s3, %w16 : i64
    %s5 = arith.addi %s4, %w32 : i64
    %s6 = arith.addi %s5, %w64 : i64
    %s7 = arith.addi %s6, %w128 : i64
    llvm.return %s7 : i64
  ^mode:
    %mp2 = llvm.mlir.addressof @g_oil_column_mode : !llvm.ptr
    %mode = llvm.load %mp2 : !llvm.ptr -> i64
    %is1 = arith.cmpi eq, %mode, %c1 : i64
    %is2 = arith.cmpi eq, %mode, %c2 : i64
    %is3b = arith.cmpi eq, %mode, %c3 : i64
    %is4b = arith.cmpi eq, %mode, %c4 : i64
    %is5b = arith.cmpi eq, %mode, %c5 : i64
    %is6b = arith.cmpi eq, %mode, %c6 : i64
    %is7b = arith.cmpi eq, %mode, %c7 : i64
    %is8b = arith.cmpi eq, %mode, %c8 : i64
    %is9b = arith.cmpi eq, %mode, %c9 : i64
    %w0 = arith.select %is5b, %c21, %c0 : i64
    %w1b = arith.select %is6b, %c21, %w0 : i64
    %w2b = arith.select %is7b, %c21, %w1b : i64
    %w3b = arith.select %is9b, %c21, %w2b : i64
    %w4b = arith.select %is8b, %c2, %w3b : i64
    %w5b = arith.select %is4b, %c10, %w4b : i64
    %w6b = arith.select %is1, %c2, %w5b : i64
    %w7b = arith.select %is2, %c11, %w6b : i64
    %w8b = arith.select %is3b, %c13, %w7b : i64
    llvm.return %w8b : i64
  }

  llvm.func @render_oil_columns(%idx: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c2 = llvm.mlir.constant(2 : i64) : i64
    %c4 = llvm.mlir.constant(4 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c16 = llvm.mlir.constant(16 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %c64 = llvm.mlir.constant(64 : i64) : i64
    %c128 = llvm.mlir.constant(128 : i64) : i64
    %c32ch = llvm.mlir.constant(32 : i64) : i64
    %c47 = llvm.mlir.constant(47 : i64) : i64
    %c64ch = llvm.mlir.constant(100 : i64) : i64
    %c108 = llvm.mlir.constant(108 : i64) : i64
    %c102 = llvm.mlir.constant(102 : i64) : i64
    %c3 = llvm.mlir.constant(3 : i64) : i64
    %c5 = llvm.mlir.constant(5 : i64) : i64
    %c6 = llvm.mlir.constant(6 : i64) : i64
    %c7 = llvm.mlir.constant(7 : i64) : i64
    %c9 = llvm.mlir.constant(9 : i64) : i64
    %c11 = llvm.mlir.constant(11 : i64) : i64
    %c10 = llvm.mlir.constant(10 : i64) : i64
    %c21 = llvm.mlir.constant(21 : i64) : i64
    %c42 = llvm.mlir.constant(42 : i64) : i64
    %c64c = llvm.mlir.constant(64 : i64) : i64
    %c73 = llvm.mlir.constant(73 : i64) : i64
    %c239 = llvm.mlir.constant(239 : i64) : i64
    %c129 = llvm.mlir.constant(129 : i64) : i64
    %c187 = llvm.mlir.constant(187 : i64) : i64
    %c24 = llvm.mlir.constant(24 : i64) : i64
    %c48 = llvm.mlir.constant(48 : i64) : i64
    %c80 = llvm.mlir.constant(80 : i64) : i64
    %w = llvm.call @oil_columns_width() : () -> i64
    %zero = arith.cmpi eq, %w, %c0 : i64
    cf.cond_br %zero, ^done(%c0 : i64), ^metadata
  ^metadata:
    %id = llvm.call @oil_entry_at_row(%idx) : (i64) -> i64
    %record = llvm.call @oil_meta_record(%id) : (i64) -> i64
    %has_metadata = arith.cmpi ne, %record, %c0 : i64
    %unknownp = llvm.mlir.addressof @oil_meta_unknown : !llvm.ptr
    %unknown = llvm.ptrtoint %unknownp : !llvm.ptr to i64
    %meta = arith.select %has_metadata, %record, %unknown : i64
    %mf = arith.addi %meta, %c8 : i64
    %typ = llvm.call @ld64(%mf) : (i64) -> i64
    %islink = arith.cmpi eq, %typ, %c2 : i64
    %parent = llvm.mlir.constant(-2 : i64) : i64
    %isparent = arith.cmpi eq, %id, %parent : i64
    %dirtype = arith.cmpi eq, %typ, %c1 : i64
    %isdir = arith.ori %isparent, %dirtype : i1
    %mdp = arith.addi %meta, %c16 : i64
    %mode = llvm.call @ld64(%mdp) : (i64) -> i64
    %smaskp = llvm.mlir.addressof @g_oil_custom_mask : !llvm.ptr
    %smask = llvm.load %smaskp : !llvm.ptr -> i64
    %custp = llvm.mlir.addressof @g_oil_columns_custom : !llvm.ptr
    %cust = llvm.load %custp : !llvm.ptr -> i64
    %iscust = arith.cmpi ne, %cust, %c0 : i64
    %modep = llvm.mlir.addressof @g_oil_column_mode : !llvm.ptr
    %cmode = llvm.load %modep : !llvm.ptr -> i64
    %mask = arith.select %iscust, %smask, %c0 : i64
    cf.cond_br %iscust, ^m1(%mask : i64), ^legacy(%cmode : i64)
  ^legacy(%cm: i64):
    %l1 = arith.cmpi eq, %cm, %c1 : i64
    %l2 = arith.cmpi eq, %cm, %c2 : i64
    %l3 = arith.cmpi eq, %cm, %c3 : i64
    %l4 = arith.cmpi eq, %cm, %c4 : i64
    %l5 = arith.cmpi eq, %cm, %c5 : i64
    %l6 = arith.cmpi eq, %cm, %c6 : i64
    %l7 = arith.cmpi eq, %cm, %c7 : i64
    %l8 = arith.cmpi eq, %cm, %c8 : i64
    %l9 = arith.cmpi eq, %cm, %c9 : i64
    %mb1 = arith.select %l1, %c1, %c0 : i64
    %mb2 = arith.select %l2, %c2, %mb1 : i64
    %mb3 = arith.select %l3, %c3, %mb2 : i64
    %mb4 = arith.select %l4, %c4, %mb3 : i64
    %mb5 = arith.select %l5, %c8, %mb4 : i64
    %mb6 = arith.select %l6, %c16, %mb5 : i64
    %mb7 = arith.select %l7, %c32, %mb6 : i64
    %mb8 = arith.select %l8, %c64, %mb7 : i64
    %mb9 = arith.select %l9, %c128, %mb8 : i64
    cf.br ^m1(%mb9 : i64)
  ^m1(%mask2: i64):
    cf.br ^bit1(%mask2 : i64)
  ^bit1(%m: i64):
    %has1 = arith.andi %m, %c1 : i64
    %on = arith.cmpi ne, %has1, %c0 : i64
    cf.cond_br %on, ^emit_type(%m : i64), ^bit2(%m : i64)
  ^emit_type(%m2: i64):
    %cc = arith.select %islink, %c108, %c102 : i64
    %cc2 = arith.select %isdir, %c64ch, %cc : i64
    %a = llvm.call @append_char(%cc2) : (i64) -> i64
    %b = llvm.call @append_char(%c32ch) : (i64) -> i64
    cf.br ^bit2(%m2 : i64)
  ^bit2(%m3: i64):
    %has2 = arith.andi %m3, %c2 : i64
    %on2 = arith.cmpi ne, %has2, %c0 : i64
    cf.cond_br %on2, ^emit_size(%m3 : i64), ^bit4(%m3 : i64)
  ^emit_size(%m4: i64):
    %validity_off = llvm.mlir.constant(96 : i64) : i64
    %statx_size = llvm.mlir.constant(512 : i64) : i64
    %validity_at = arith.addi %meta, %validity_off : i64
    %validity = llvm.call @ld64(%validity_at) : (i64) -> i64
    %size_bit = arith.andi %validity, %statx_size : i64
    %size_known = arith.cmpi ne, %size_bit, %c0 : i64
    cf.cond_br %size_known, ^known_size, ^unknown_size
  ^known_size:
    %szp = arith.addi %meta, %c24 : i64
    %size = llvm.call @ld64(%szp) : (i64) -> i64
    %es1 = llvm.call @append_fixed(%size, %c10, %c32ch) : (i64,i64,i64) -> i64
    %es2 = llvm.call @append_char(%c32ch) : (i64) -> i64
    cf.br ^bit4(%m4 : i64)
  ^unknown_size:
    %es3 = llvm.call @append_repeat(%c32ch, %c11) : (i64,i64) -> i64
    cf.br ^bit4(%m4 : i64)
  ^bit4(%m5: i64):
    %has3 = arith.andi %m5, %c4 : i64
    %on3 = arith.cmpi ne, %has3, %c0 : i64
    cf.cond_br %on3, ^emit_perms(%m5 : i64), ^bit8(%m5 : i64)
  ^emit_perms(%m6: i64):
    %a3 = llvm.call @append_perms(%mode) : (i64) -> i64
    cf.br ^bit8(%m6 : i64)
  ^bit8(%m7: i64):
    %has4 = arith.andi %m7, %c8 : i64
    %on4 = arith.cmpi ne, %has4, %c0 : i64
    cf.cond_br %on4, ^emit_mt(%m7 : i64), ^bit16(%m7 : i64)
  ^emit_mt(%m8: i64):
    %a4 = llvm.call @append_oil_time(%meta, %c32, %c64) : (i64,i64,i64) -> i64
    cf.br ^bit16(%m8 : i64)
  ^bit16(%m9: i64):
    %has5 = arith.andi %m9, %c16 : i64
    %on5 = arith.cmpi ne, %has5, %c0 : i64
    cf.cond_br %on5, ^emit_ct(%m9 : i64), ^bit32(%m9 : i64)
  ^emit_ct(%m10: i64):
    %a5 = llvm.call @append_oil_time(%meta, %c48, %c128) : (i64,i64,i64) -> i64
    cf.br ^bit32(%m10 : i64)
  ^bit32(%m11: i64):
    %has6 = arith.andi %m11, %c32 : i64
    %on6 = arith.cmpi ne, %has6, %c0 : i64
    cf.cond_br %on6, ^emit_at(%m11 : i64), ^bit64(%m11 : i64)
  ^emit_at(%m12: i64):
    %a6 = llvm.call @append_oil_time(%meta, %c64, %c32) : (i64,i64,i64) -> i64
    cf.br ^bit64(%m12 : i64)
  ^bit64(%m13: i64):
    %has7 = arith.andi %m13, %c64 : i64
    %on7 = arith.cmpi ne, %has7, %c0 : i64
    cf.cond_br %on7, ^emit_icon(%m13 : i64), ^bit128(%m13 : i64)
  ^emit_icon(%m14: i64):
    %nfp = llvm.mlir.addressof @g_oil_nerd_font : !llvm.ptr
    %nf = llvm.load %nfp : !llvm.ptr -> i64
    %nerd = arith.cmpi ne, %nf, %c0 : i64
    cf.cond_br %nerd, ^nerd_icon, ^ascii_icon
  ^ascii_icon:
    cf.cond_br %islink, ^icon_at(%m14 : i64), ^icon_dircheck
  ^icon_at(%m15: i64):
    %ia1 = llvm.call @append_char(%c64c) : (i64) -> i64
    %ia2 = llvm.call @append_char(%c32ch) : (i64) -> i64
    cf.br ^bit128(%m15 : i64)
  ^icon_dircheck:
    cf.cond_br %isdir, ^icon_dir(%m14 : i64), ^icon_exec
  ^icon_dir(%m16: i64):
    %id1 = llvm.call @append_char(%c47) : (i64) -> i64
    %id2 = llvm.call @append_char(%c32ch) : (i64) -> i64
    cf.br ^bit128(%m16 : i64)
  ^icon_exec:
    %ex = arith.andi %mode, %c73 : i64
    %isex = arith.cmpi ne, %ex, %c0 : i64
    cf.cond_br %isex, ^icon_star(%m14 : i64), ^icon_name
  ^icon_star(%m17: i64):
    %ist1 = llvm.call @append_char(%c42) : (i64) -> i64
    %ist2 = llvm.call @append_char(%c32ch) : (i64) -> i64
    cf.br ^bit128(%m17 : i64)
  ^icon_name:
    %start = llvm.call @line_start(%idx) : (i64) -> i64
    %lc = llvm.call @line_count_now() : () -> i64
    %nxt = arith.addi %idx, %c1 : i64
    %has = arith.cmpi ult, %nxt, %lc : i64
    cf.cond_br %has, ^icon_mid, ^icon_last
  ^icon_mid:
    %nstart = llvm.call @line_start(%nxt) : (i64) -> i64
    %end = arith.subi %nstart, %c1 : i64
    cf.br ^icon_ext(%end : i64)
  ^icon_last:
    %dlp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %dl = llvm.load %dlp : !llvm.ptr -> i64
    cf.br ^icon_ext(%dl : i64)
  ^icon_ext(%end2: i64):
    %base = llvm.call @pt_borrow_text() : () -> i64
    %name = arith.addi %base, %start : i64
    %len = arith.subi %end2, %start : i64
    %ic = llvm.call @oil_ext_icon(%name, %len) : (i64,i64) -> i64
    %ie1 = llvm.call @append_char(%ic) : (i64) -> i64
    %ie2 = llvm.call @append_char(%c32ch) : (i64) -> i64
    cf.br ^bit128(%m14 : i64)
  ^nerd_icon:
    cf.cond_br %isdir, ^nerd_folder(%m14 : i64), ^ascii_icon
  ^nerd_folder(%m19: i64):
    %e1 = llvm.call @append_char(%c239) : (i64) -> i64
    %e2 = llvm.call @append_char(%c129) : (i64) -> i64
    %e3 = llvm.call @append_char(%c187) : (i64) -> i64
    cf.br ^bit128(%m19 : i64)
  ^bit128(%m20: i64):
    %has8 = arith.andi %m20, %c128 : i64
    %on8 = arith.cmpi ne, %has8, %c0 : i64
    cf.cond_br %on8, ^emit_bt(%m20 : i64), ^done(%w : i64)
  ^emit_bt(%m21: i64):
    %statx_btime = llvm.mlir.constant(2048 : i64) : i64
    %a11 = llvm.call @append_oil_time(%meta, %c80, %statx_btime) : (i64,i64,i64) -> i64
    cf.br ^done(%w : i64)
  ^done(%ww: i64):
    llvm.return %ww : i64
  }

