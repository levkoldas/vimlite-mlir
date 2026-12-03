  llvm.func @oil_change_cwd() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c47 = llvm.mlir.constant(47 : i64) : i64
    %ocp = llvm.mlir.addressof @g_oil_cwd : !llvm.ptr
    %cwd = llvm.load %ocp : !llvm.ptr -> i64
    %b0 = llvm.call @load_byte(%cwd, %c0) : (i64,i64) -> i64
    %abs = arith.cmpi eq, %b0, %c47 : i64
    cf.cond_br %abs, ^do, ^fail
  ^do:
    %r = llvm.call @sys_chdir(%cwd) : (i64) -> i64
    %bad = arith.cmpi slt, %r, %c0 : i64
    cf.cond_br %bad, ^fail, ^ok
  ^ok:
    llvm.call @term_cwd_changed() : () -> ()
    %mp = llvm.mlir.addressof @m_oil_cwd_changed : !llvm.ptr
    %c33 = llvm.mlir.constant(33 : i64) : i64
    %st = llvm.call @set_status_global(%mp, %c33) : (!llvm.ptr,i64) -> i64
    llvm.return %c0 : i64
  ^fail:
    %mp2 = llvm.mlir.addressof @m_oil_cwd_failed : !llvm.ptr
    %c42 = llvm.mlir.constant(42 : i64) : i64
    %st2 = llvm.call @set_status_global(%mp2, %c42) : (!llvm.ptr,i64) -> i64
    llvm.return %c0 : i64
  }

  llvm.func @oil_open_cwd() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %ng = llvm.call @oil_nav_guard() : () -> i64
    %blocked = arith.cmpi ne, %ng, %c0 : i64
    cf.cond_br %blocked, ^done, ^begin
  ^begin:
    %tab = llvm.call @tab_oil_cwd() : () -> i64
    %has = arith.cmpi ne, %tab, %c0 : i64
    cf.cond_br %has, ^reset(%tab : i64), ^getcwd
  ^getcwd:
    %capacity = llvm.mlir.constant(4096 : i64) : i64
    %pp = llvm.mlir.addressof @g_oil_path2 : !llvm.ptr
    %scratch = llvm.load %pp : !llvm.ptr -> i64
    %r = llvm.call @sys_getcwd(%scratch, %capacity) : (i64, i64) -> i64
    %bad = arith.cmpi sle, %r, %c0 : i64
    cf.cond_br %bad, ^done, ^reset(%scratch : i64)
  ^reset(%path: i64):
    %hp = llvm.mlir.addressof @g_oil_show_hidden : !llvm.ptr
    llvm.store %c0, %hp : i64, !llvm.ptr
    %ld = llvm.call @oil_open_listing(%path, %c0) : (i64,i64) -> i64
    cf.br ^done
  ^done:
    llvm.return %c0 : i64
  }

  llvm.func @oil_toggle_hidden() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %dp = llvm.mlir.addressof @g_dirty : !llvm.ptr
    %d = llvm.load %dp : !llvm.ptr -> i64
    %dirty = arith.cmpi ne, %d, %c0 : i64
    cf.cond_br %dirty, ^unsaved, ^toggle
  ^unsaved:
    %up = llvm.mlir.addressof @m_oil_unsaved : !llvm.ptr
    %c35 = llvm.mlir.constant(35 : i64) : i64
    %st = llvm.call @set_status_global(%up, %c35) : (!llvm.ptr,i64) -> i64
    llvm.return %c0 : i64
  ^toggle:
    %hp = llvm.mlir.addressof @g_oil_show_hidden : !llvm.ptr
    %h = llvm.load %hp : !llvm.ptr -> i64
    %nh = arith.xori %h, %c1 : i64
    llvm.store %nh, %hp : i64, !llvm.ptr
    %rf = llvm.call @oil_refresh() : () -> i64
    %failed = arith.cmpi slt, %rf, %c0 : i64
    cf.cond_br %failed, ^restore, ^out
  ^restore:
    llvm.store %h, %hp : i64, !llvm.ptr
    cf.br ^out
  ^out:
    llvm.return %rf : i64
  }

  llvm.func @oil_sort_prompt_key(%k: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %sp = llvm.mlir.addressof @g_oil_sort_prompt : !llvm.ptr
    llvm.store %c0, %sp : i64, !llvm.ptr
    %clear = llvm.call @set_status_len(%c0) : (i64) -> i64
    %result = llvm.call @oil_request_sort(%k) : (i64) -> i64
    llvm.return %result : i64
  }

  llvm.func @oil_column_prompt_key(%k: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c27 = llvm.mlir.constant(27 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c2 = llvm.mlir.constant(2 : i64) : i64
    %c4 = llvm.mlir.constant(4 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c16 = llvm.mlir.constant(16 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %c64 = llvm.mlir.constant(64 : i64) : i64
    %c128 = llvm.mlir.constant(128 : i64) : i64
    %c116 = llvm.mlir.constant(116 : i64) : i64
    %c122 = llvm.mlir.constant(122 : i64) : i64
    %c112 = llvm.mlir.constant(112 : i64) : i64
    %c109 = llvm.mlir.constant(109 : i64) : i64
    %c99 = llvm.mlir.constant(99 : i64) : i64
    %c97 = llvm.mlir.constant(97 : i64) : i64
    %c105 = llvm.mlir.constant(105 : i64) : i64
    %c98 = llvm.mlir.constant(98 : i64) : i64
    %c110 = llvm.mlir.constant(110 : i64) : i64
    %mp = llvm.mlir.addressof @g_oil_custom_mask : !llvm.ptr
    %mask = llvm.load %mp : !llvm.ptr -> i64
    %esc = arith.cmpi eq, %k, %c27 : i64
    cf.cond_br %esc, ^close, ^t
  ^close:
    %sp = llvm.mlir.addressof @g_oil_column_prompt : !llvm.ptr
    llvm.store %c0, %sp : i64, !llvm.ptr
    %clear = llvm.call @set_status_len(%c0) : (i64) -> i64
    llvm.return %c0 : i64
  ^t:
    %ist = arith.cmpi eq, %k, %c116 : i64
    cf.cond_br %ist, ^bt, ^z
  ^bt:
    %nv = arith.xori %mask, %c1 : i64
    llvm.store %nv, %mp : i64, !llvm.ptr
    llvm.return %c0 : i64
  ^z:
    %isz = arith.cmpi eq, %k, %c122 : i64
    cf.cond_br %isz, ^bz, ^p
  ^bz:
    %nv2 = arith.xori %mask, %c2 : i64
    llvm.store %nv2, %mp : i64, !llvm.ptr
    llvm.return %c0 : i64
  ^p:
    %isp = arith.cmpi eq, %k, %c112 : i64
    cf.cond_br %isp, ^bp, ^m
  ^bp:
    %nv3 = arith.xori %mask, %c4 : i64
    llvm.store %nv3, %mp : i64, !llvm.ptr
    llvm.return %c0 : i64
  ^m:
    %ism = arith.cmpi eq, %k, %c109 : i64
    cf.cond_br %ism, ^bm, ^c
  ^bm:
    %nv4 = arith.xori %mask, %c8 : i64
    llvm.store %nv4, %mp : i64, !llvm.ptr
    llvm.return %c0 : i64
  ^c:
    %isc = arith.cmpi eq, %k, %c99 : i64
    cf.cond_br %isc, ^bc, ^a
  ^bc:
    %nv5 = arith.xori %mask, %c16 : i64
    llvm.store %nv5, %mp : i64, !llvm.ptr
    llvm.return %c0 : i64
  ^a:
    %isa = arith.cmpi eq, %k, %c97 : i64
    cf.cond_br %isa, ^ba, ^i
  ^ba:
    %nv6 = arith.xori %mask, %c32 : i64
    llvm.store %nv6, %mp : i64, !llvm.ptr
    llvm.return %c0 : i64
  ^i:
    %isi = arith.cmpi eq, %k, %c105 : i64
    cf.cond_br %isi, ^bi, ^b
  ^bi:
    %nv7 = arith.xori %mask, %c64 : i64
    llvm.store %nv7, %mp : i64, !llvm.ptr
    llvm.return %c0 : i64
  ^b:
    %isb = arith.cmpi eq, %k, %c98 : i64
    cf.cond_br %isb, ^bb, ^n
  ^bb:
    %nv8 = arith.xori %mask, %c128 : i64
    llvm.store %nv8, %mp : i64, !llvm.ptr
    llvm.return %c0 : i64
  ^n:
    %isn = arith.cmpi eq, %k, %c110 : i64
    cf.cond_br %isn, ^bn, ^done
  ^bn:
    llvm.store %c0, %mp : i64, !llvm.ptr
    cf.br ^done
  ^done:
    llvm.return %c0 : i64
  }

  llvm.func @oil_help_key(%k: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c2 = llvm.mlir.constant(2 : i64) : i64
    %c3 = llvm.mlir.constant(3 : i64) : i64
    %c4 = llvm.mlir.constant(4 : i64) : i64
    %c6 = llvm.mlir.constant(6 : i64) : i64
    %c21 = llvm.mlir.constant(21 : i64) : i64
    %c27 = llvm.mlir.constant(27 : i64) : i64
    %c63 = llvm.mlir.constant(63 : i64) : i64
    %c66 = llvm.mlir.constant(66 : i64) : i64
    %c68 = llvm.mlir.constant(68 : i64) : i64
    %c69 = llvm.mlir.constant(69 : i64) : i64
    %c70 = llvm.mlir.constant(70 : i64) : i64
    %c71 = llvm.mlir.constant(71 : i64) : i64
    %c72 = llvm.mlir.constant(72 : i64) : i64
    %c75 = llvm.mlir.constant(75 : i64) : i64
    %c76 = llvm.mlir.constant(76 : i64) : i64
    %c78 = llvm.mlir.constant(78 : i64) : i64
    %c80 = llvm.mlir.constant(80 : i64) : i64
    %c81 = llvm.mlir.constant(81 : i64) : i64
    %c103 = llvm.mlir.constant(103 : i64) : i64
    %c106 = llvm.mlir.constant(106 : i64) : i64
    %c107 = llvm.mlir.constant(107 : i64) : i64
    %c113 = llvm.mlir.constant(113 : i64) : i64
    %gpp = llvm.mlir.addressof @g_prefix : !llvm.ptr
    %pf = llvm.load %gpp : !llvm.ptr -> i64
    %hasp = arith.cmpi eq, %pf, %c103 : i64
    cf.cond_br %hasp, ^gpref, ^plain
  ^gpref:
    llvm.store %c0, %gpp : i64, !llvm.ptr
    %isq = arith.cmpi eq, %k, %c63 : i64
    cf.cond_br %isq, ^close, ^done
  ^plain:
    %isg = arith.cmpi eq, %k, %c103 : i64
    cf.cond_br %isg, ^setg, ^closekeys
  ^setg:
    llvm.store %c103, %gpp : i64, !llvm.ptr
    cf.br ^done
  ^closekeys:
    %esc = arith.cmpi eq, %k, %c27 : i64
    %cc = arith.cmpi eq, %k, %c3 : i64
    %q = arith.cmpi eq, %k, %c113 : i64
    %a1 = arith.ori %esc, %cc : i1
    %close = arith.ori %a1, %q : i1
    cf.cond_br %close, ^close, ^down
  ^down:
    %j = arith.cmpi eq, %k, %c106 : i64
    %dn = arith.cmpi eq, %k, %c66 : i64
    %d1 = arith.ori %j, %dn : i1
    cf.cond_br %d1, ^stepdown, ^pd
  ^pd:
    %pgdn = arith.cmpi eq, %k, %c6 : i64
    %pd = arith.cmpi eq, %k, %c78 : i64
    %p1 = arith.ori %pgdn, %pd : i1
    cf.cond_br %p1, ^pagedown, ^hd
  ^hd:
    %ctrl_d = arith.cmpi eq, %k, %c4 : i64
    cf.cond_br %ctrl_d, ^halfdown, ^up
  ^up:
    %kk = arith.cmpi eq, %k, %c107 : i64
    %uu = arith.cmpi eq, %k, %c80 : i64
    %u1 = arith.ori %kk, %uu : i1
    cf.cond_br %u1, ^stepup, ^pu
  ^pu:
    %pgup = arith.cmpi eq, %k, %c2 : i64
    %puu = arith.cmpi eq, %k, %c81 : i64
    %u2 = arith.ori %pgup, %puu : i1
    cf.cond_br %u2, ^pageup, ^hu
  ^hu:
    %ctrl_u = arith.cmpi eq, %k, %c21 : i64
    cf.cond_br %ctrl_u, ^halfup, ^done
  ^stepdown:
    %sp = llvm.mlir.addressof @g_oil_help_scroll : !llvm.ptr
    %sc = llvm.load %sp : !llvm.ptr -> i64
    %mp = llvm.mlir.addressof @g_help_max_scroll : !llvm.ptr
    %mx = llvm.load %mp : !llvm.ptr -> i64
    %at = arith.cmpi uge, %sc, %mx : i64
    cf.cond_br %at, ^done, ^inc(%sp, %sc : !llvm.ptr, i64)
  ^inc(%sp2: !llvm.ptr, %sc2: i64):
    %n = arith.addi %sc2, %c1 : i64
    llvm.store %n, %sp2 : i64, !llvm.ptr
    cf.br ^done
  ^stepup:
    %sp3 = llvm.mlir.addressof @g_oil_help_scroll : !llvm.ptr
    %sc3 = llvm.load %sp3 : !llvm.ptr -> i64
    %z = arith.cmpi eq, %sc3, %c0 : i64
    cf.cond_br %z, ^done, ^dec(%sp3, %sc3 : !llvm.ptr, i64)
  ^dec(%sp4: !llvm.ptr, %sc4: i64):
    %n2 = arith.subi %sc4, %c1 : i64
    llvm.store %n2, %sp4 : i64, !llvm.ptr
    cf.br ^done
  ^pagedown:
    %sp5 = llvm.mlir.addressof @g_oil_help_scroll : !llvm.ptr
    %sc5 = llvm.load %sp5 : !llvm.ptr -> i64
    %crp = llvm.mlir.addressof @g_help_content_rows : !llvm.ptr
    %cr = llvm.load %crp : !llvm.ptr -> i64
    %sum = arith.addi %sc5, %cr : i64
    %mp2 = llvm.mlir.addressof @g_help_max_scroll : !llvm.ptr
    %mx2 = llvm.load %mp2 : !llvm.ptr -> i64
    %over = arith.cmpi ugt, %sum, %mx2 : i64
    %val = arith.select %over, %mx2, %sum : i64
    llvm.store %val, %sp5 : i64, !llvm.ptr
    cf.br ^done
  ^halfdown:
    %crp2 = llvm.mlir.addressof @g_help_content_rows : !llvm.ptr
    %cr2 = llvm.load %crp2 : !llvm.ptr -> i64
    %half0 = arith.divui %cr2, %c2 : i64
    %hz = arith.cmpi eq, %half0, %c0 : i64
    %half = arith.select %hz, %c1, %half0 : i64
    %sp6 = llvm.mlir.addressof @g_oil_help_scroll : !llvm.ptr
    %sc6 = llvm.load %sp6 : !llvm.ptr -> i64
    %sum2 = arith.addi %sc6, %half : i64
    %mxp = llvm.mlir.addressof @g_help_max_scroll : !llvm.ptr
    %mx3 = llvm.load %mxp : !llvm.ptr -> i64
    %over2 = arith.cmpi ugt, %sum2, %mx3 : i64
    %val2 = arith.select %over2, %mx3, %sum2 : i64
    llvm.store %val2, %sp6 : i64, !llvm.ptr
    cf.br ^done
  ^pageup:
    %crp3 = llvm.mlir.addressof @g_help_content_rows : !llvm.ptr
    %cr3 = llvm.load %crp3 : !llvm.ptr -> i64
    %sp7 = llvm.mlir.addressof @g_oil_help_scroll : !llvm.ptr
    %sc7 = llvm.load %sp7 : !llvm.ptr -> i64
    %below = arith.cmpi uge, %sc7, %cr3 : i64
    %subamt = arith.select %below, %cr3, %sc7 : i64
    %new = arith.subi %sc7, %subamt : i64
    llvm.store %new, %sp7 : i64, !llvm.ptr
    cf.br ^done
  ^halfup:
    %crp4 = llvm.mlir.addressof @g_help_content_rows : !llvm.ptr
    %cr4 = llvm.load %crp4 : !llvm.ptr -> i64
    %half4 = arith.divui %cr4, %c2 : i64
    %hz2 = arith.cmpi eq, %half4, %c0 : i64
    %half5 = arith.select %hz2, %c1, %half4 : i64
    %sp8 = llvm.mlir.addressof @g_oil_help_scroll : !llvm.ptr
    %sc8 = llvm.load %sp8 : !llvm.ptr -> i64
    %en = arith.cmpi uge, %sc8, %half5 : i64
    %amt = arith.select %en, %half5, %sc8 : i64
    %new2 = arith.subi %sc8, %amt : i64
    llvm.store %new2, %sp8 : i64, !llvm.ptr
    cf.br ^done
  ^close:
    %hp = llvm.mlir.addressof @g_oil_help_active : !llvm.ptr
    llvm.store %c0, %hp : i64, !llvm.ptr
    llvm.store %c0, %gpp : i64, !llvm.ptr
    cf.br ^done
  ^done:
    llvm.return %c0 : i64
  }

  llvm.func internal @help_rule(%row: i64, %col: i64, %inner: i64) {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %plus = arith.constant 43 : i64
    %dash = arith.constant 45 : i64
    %cup = llvm.call @emit_cup(%row, %col) : (i64,i64) -> i64
    %left = llvm.call @append_char(%plus) : (i64) -> i64
    cf.br ^repeat(%zero : i64)
  ^repeat(%i: i64):
    %done = arith.cmpi eq, %i, %inner : i64
    cf.cond_br %done, ^right, ^dash
  ^dash:
    %put = llvm.call @append_char(%dash) : (i64) -> i64
    %next = arith.addi %i, %one : i64
    cf.br ^repeat(%next : i64)
  ^right:
    %last = llvm.call @append_char(%plus) : (i64) -> i64
    llvm.return
  }

  llvm.func internal @help_overlay_append() {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %two = arith.constant 2 : i64
    %three = arith.constant 3 : i64
    %four = arith.constant 4 : i64
    %seven = arith.constant 7 : i64
    %twenty = arith.constant 20 : i64
    %line_count = arith.constant 23 : i64
    %max_height = arith.constant 26 : i64
    %max_width = arith.constant 64 : i64
    %bar = arith.constant 124 : i64
    %size = arith.constant 1114 : i64
    %rp = llvm.mlir.addressof @g_rows : !llvm.ptr
    %cp = llvm.mlir.addressof @g_cols : !llvm.ptr
    %rows = llvm.load %rp : !llvm.ptr -> i64
    %cols = llvm.load %cp : !llvm.ptr -> i64
    %wide = arith.cmpi uge, %cols, %twenty : i64
    %col_margin = arith.select %wide, %four, %zero : i64
    %usable_width = arith.subi %cols, %col_margin : i64
    %width = arith.minui %usable_width, %max_width : i64
    %tall = arith.cmpi uge, %rows, %seven : i64
    %row_margin = arith.select %tall, %two, %zero : i64
    %usable_height = arith.subi %rows, %row_margin : i64
    %height = arith.minui %usable_height, %max_height : i64
    // Fit the content first: drop the hint row or the frame in tiny terminals.
    %framed = arith.cmpi uge, %width, %three : i64
    %can_hint = arith.cmpi uge, %height, %four : i64
    %hint = arith.andi %framed, %can_hint : i1
    %edge = arith.select %framed, %one, %zero : i64
    %border = arith.addi %edge, %edge : i64
    %hint_rows = arith.select %hint, %one, %zero : i64
    %overhead = arith.addi %border, %hint_rows : i64
    %inner = arith.subi %width, %border : i64
    %content = arith.subi %height, %overhead : i64
    %crp = llvm.mlir.addressof @g_help_content_rows : !llvm.ptr
    llvm.store %content, %crp : i64, !llvm.ptr
    %scroll_span = arith.maxui %line_count, %content : i64
    %max_scroll = arith.subi %scroll_span, %content : i64
    %mxp = llvm.mlir.addressof @g_help_max_scroll : !llvm.ptr
    llvm.store %max_scroll, %mxp : i64, !llvm.ptr
    %scp = llvm.mlir.addressof @g_oil_help_scroll : !llvm.ptr
    %old_scroll = llvm.load %scp : !llvm.ptr -> i64
    %scroll = arith.minui %old_scroll, %max_scroll : i64
    llvm.store %scroll, %scp : i64, !llvm.ptr
    %dx = arith.subi %cols, %width : i64
    %dy = arith.subi %rows, %height : i64
    %x0 = arith.divui %dx, %two : i64
    %y0 = arith.divui %dy, %two : i64
    %x = arith.addi %x0, %one : i64
    %y = arith.addi %y0, %one : i64
    %top = arith.addi %y, %edge : i64
    %hp = llvm.mlir.addressof @s_help_text : !llvm.ptr
    %buf = llvm.ptrtoint %hp : !llvm.ptr to i64
    cf.cond_br %framed, ^draw_top, ^seek(%zero, %scroll : i64,i64)
  ^draw_top:
    llvm.call @help_rule(%y, %x, %inner) : (i64,i64,i64) -> ()
    cf.br ^seek(%zero, %scroll : i64,i64)
  ^seek(%offset: i64, %skip: i64):
    %found = arith.cmpi eq, %skip, %zero : i64
    cf.cond_br %found, ^rows(%zero, %offset : i64,i64), ^skip_line
  ^skip_line:
    %skip_end = llvm.call @line_end_at(%buf, %size, %offset) : (i64,i64,i64) -> i64
    %skip_next = arith.addi %skip_end, %one : i64
    %remaining = arith.subi %skip, %one : i64
    cf.br ^seek(%skip_next, %remaining : i64,i64)
  ^rows(%r: i64, %at: i64):
    %done = arith.cmpi eq, %r, %content : i64
    cf.cond_br %done, ^check_hint, ^draw_line
  ^draw_line:
    %row = arith.addi %top, %r : i64
    %cup = llvm.call @emit_cup(%row, %x) : (i64,i64) -> i64
    cf.cond_br %framed, ^left, ^text
  ^left:
    %left_bar = llvm.call @append_char(%bar) : (i64) -> i64
    cf.br ^text
  ^text:
    %end = llvm.call @line_end_at(%buf, %size, %at) : (i64,i64,i64) -> i64
    %addr = arith.addi %buf, %at : i64
    %len = arith.subi %end, %at : i64
    // Help text is a built-in ASCII table.
    %bytes = arith.minui %inner, %len : i64
    %shown = llvm.call @append_output(%addr, %bytes) : (i64,i64) -> i64
    %padding = arith.subi %inner, %bytes : i64
    %blank = llvm.call @emit_spaces(%padding) : (i64) -> i64
    cf.cond_br %framed, ^right, ^next_line
  ^right:
    %right_bar = llvm.call @append_char(%bar) : (i64) -> i64
    cf.br ^next_line
  ^next_line:
    %after = arith.addi %end, %one : i64
    %next_at = arith.minui %after, %size : i64
    %next_r = arith.addi %r, %one : i64
    cf.br ^rows(%next_r, %next_at : i64,i64)
  ^check_hint:
    cf.cond_br %hint, ^draw_hint, ^check_bottom
  ^draw_hint:
    %hint_row = arith.addi %top, %content : i64
    %hint_cup = llvm.call @emit_cup(%hint_row, %x) : (i64,i64) -> i64
    %hint_left = llvm.call @append_char(%bar) : (i64) -> i64
    %fp = llvm.mlir.addressof @m_help_footer : !llvm.ptr
    %footer_size = arith.constant 51 : i64
    %footer_bytes = arith.minui %footer_size, %inner : i64
    %footer_text = llvm.call @append_global(%fp, %footer_bytes) : (!llvm.ptr,i64) -> i64
    %footer_pad = arith.subi %inner, %footer_bytes : i64
    %footer_blank = llvm.call @emit_spaces(%footer_pad) : (i64) -> i64
    %hint_right = llvm.call @append_char(%bar) : (i64) -> i64
    cf.br ^check_bottom
  ^check_bottom:
    cf.cond_br %framed, ^draw_bottom, ^out
  ^draw_bottom:
    %after_box = arith.addi %y, %height : i64
    %bottom = arith.subi %after_box, %one : i64
    llvm.call @help_rule(%bottom, %x, %inner) : (i64,i64,i64) -> ()
    cf.br ^out
  ^out:
    llvm.return
  }

  // Paint overlays before applying the cursor computed for this frame's pane.
  llvm.func internal @emit_frame_cursor(%row: i64, %col: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %hp = llvm.mlir.addressof @g_oil_help_active : !llvm.ptr
    %hv = llvm.load %hp : !llvm.ptr -> i64
    %hon = arith.cmpi ne, %hv, %c0 : i64
    %op = llvm.mlir.addressof @g_oil_active : !llvm.ptr
    %ov = llvm.load %op : !llvm.ptr -> i64
    %oon = arith.cmpi ne, %ov, %c0 : i64
    %both = arith.andi %hon, %oon : i1
    cf.cond_br %both, ^draw, ^cursor
  ^draw:
    llvm.call @help_overlay_append() : () -> ()
    cf.br ^cursor
  ^cursor:
    %cup = llvm.call @emit_cup(%row, %col) : (i64,i64) -> i64
    llvm.return %cup : i64
  }

  llvm.func @finish_render() -> i64 {
    %lc2 = llvm.call @term_link_close() : () -> i64
    llvm.call @term_frame_image_finish() : () -> ()
    %so2 = llvm.call @term_sync_off() : () -> i64
    %zero = arith.constant 0 : i64
    %errp = llvm.mlir.addressof @g_out_error : !llvm.ptr
    %err = llvm.load %errp : !llvm.ptr -> i64
    %discarded = arith.cmpi slt, %err, %zero : i64
    %f = llvm.call @flush_output() : () -> i64
    llvm.call @term_frame_result(%f, %discarded) : (i64, i1) -> ()
    llvm.return %f : i64
  }

  llvm.func @oil_show_help() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %hp = llvm.mlir.addressof @g_oil_help_active : !llvm.ptr
    llvm.store %c1, %hp : i64, !llvm.ptr
    %sp = llvm.mlir.addressof @g_oil_help_scroll : !llvm.ptr
    llvm.store %c0, %sp : i64, !llvm.ptr
    %mp = llvm.mlir.addressof @m_oil_help_open : !llvm.ptr
    %c61 = llvm.mlir.constant(61 : i64) : i64
    %st = llvm.call @set_status_global(%mp, %c61) : (!llvm.ptr,i64) -> i64
    llvm.return %c0 : i64
  }

