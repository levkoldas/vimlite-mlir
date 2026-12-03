  llvm.func @oil_reload_now() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %tvp = llvm.mlir.addressof @g_trash_view : !llvm.ptr
    %tvv = llvm.load %tvp : !llvm.ptr -> i64
    %tvon = arith.cmpi ne, %tvv, %c0 : i64
    cf.cond_br %tvon, ^trashreload, ^normalreload
  ^trashreload:
    %agp = llvm.mlir.addressof @g_trash_aggregate : !llvm.ptr
    %agv = llvm.load %agp : !llvm.ptr -> i64
    %agg = arith.cmpi ne, %agv, %c0 : i64
    cf.cond_br %agg, ^aggreload, ^normalreload
  ^aggreload:
    %al = llvm.call @oil_trash_aggregate_load() : () -> i64
    cf.br ^check_preview(%al : i64)
  ^normalreload:
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %line = llvm.call @current_line(%cur) : (i64) -> i64
    %id = llvm.call @oil_entry_at_row(%line) : (i64) -> i64
    %has_entry = arith.cmpi sge, %id, %c0 : i64
    cf.cond_br %has_entry, ^save_name, ^reload(%c0, %c0, %c0 : i64,i64,i64)
  ^save_name:
    // The old name mapping remains in the staging slot during a reload.
    %name = llvm.call @oil_name(%id) : (i64) -> i64
    %length_off = llvm.mlir.constant(120 : i64) : i64
    %len = llvm.call @oil_field(%id, %length_off) : (i64,i64) -> i64
    %kind_off = llvm.mlir.constant(8 : i64) : i64
    %kind = llvm.call @oil_field(%id, %kind_off) : (i64,i64) -> i64
    %is_dir = arith.cmpi eq, %kind, %c1 : i64
    %dir = arith.extui %is_dir : i1 to i64
    cf.br ^reload(%name, %len, %dir : i64,i64,i64)
  ^reload(%selected: i64, %selected_len: i64, %selected_dir: i64):
    %ocp = llvm.mlir.addressof @g_oil_cwd : !llvm.ptr
    %cwd = llvm.load %ocp : !llvm.ptr -> i64
    %ld = llvm.call @oil_load_listing(%cwd) : (i64) -> i64
    %failed = arith.cmpi slt, %ld, %c0 : i64
    cf.cond_br %failed, ^ret, ^restore
  ^restore:
    %by_name = arith.cmpi ne, %selected_len, %c0 : i64
    cf.cond_br %by_name, ^select_name, ^position
  ^select_name:
    %found = llvm.call @oil_select_name(%selected, %selected_len, %selected_dir) : (i64,i64,i64) -> i64
    %matched = arith.cmpi ne, %found, %c0 : i64
    cf.cond_br %matched, ^ret, ^position
  ^position:
    %cnt = llvm.call @line_count_now() : () -> i64
    %empty = arith.cmpi eq, %cnt, %c0 : i64
    cf.cond_br %empty, ^ret, ^clamp
  ^clamp:
    %last = arith.subi %cnt, %c1 : i64
    %idx = arith.minui %line, %last : i64
    %off = llvm.call @line_start(%idx) : (i64) -> i64
    llvm.store %off, %curp : i64, !llvm.ptr
    cf.br ^ret
  ^ret:
    cf.br ^check_preview(%ld : i64)
  ^check_preview(%result: i64):
    %success = arith.cmpi sge, %result, %c0 : i64
    %pvp = llvm.mlir.addressof @g_oil_preview_active : !llvm.ptr
    %preview = llvm.load %pvp : !llvm.ptr -> i64
    %active = arith.cmpi ne, %preview, %c0 : i64
    %reload_preview = arith.andi %success, %active : i1
    cf.cond_br %reload_preview, ^reload_preview, ^out
  ^reload_preview:
    %force = arith.constant true
    %refreshed = llvm.call @oil_preview_load(%force) : (i1) -> i64
    cf.br ^out
  ^out:
    llvm.return %result : i64
  }

  llvm.func internal @oil_refresh_confirm_key(%k: i64, %action: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c89 = llvm.mlir.constant(89 : i64) : i64
    %c121 = llvm.mlir.constant(121 : i64) : i64
    %fp = llvm.mlir.addressof @g_oil_refresh_confirm : !llvm.ptr
    llvm.store %c0, %fp : i64, !llvm.ptr
    %yes1 = arith.cmpi eq, %k, %c121 : i64
    %yes2 = arith.cmpi eq, %k, %c89 : i64
    %yes = arith.ori %yes1, %yes2 : i1
    cf.cond_br %yes, ^yesb, ^cancel
  ^yesb:
    %ld = llvm.call @oil_reload_action(%action) : (i64) -> i64
    llvm.return %ld : i64
  ^cancel:
    %mp = llvm.mlir.addressof @m_oil_cancelled : !llvm.ptr
    %c27 = llvm.mlir.constant(27 : i64) : i64
    %st = llvm.call @set_status_global(%mp, %c27) : (!llvm.ptr,i64) -> i64
    llvm.return %c0 : i64
  }

  llvm.func @oil_g_prefix(%k: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %gpp = llvm.mlir.addressof @g_prefix : !llvm.ptr
    llvm.store %c0, %gpp : i64, !llvm.ptr
    %c46 = llvm.mlir.constant(46 : i64) : i64
    %c63 = llvm.mlir.constant(63 : i64) : i64
    %c115 = llvm.mlir.constant(115 : i64) : i64
    %c67 = llvm.mlir.constant(67 : i64) : i64
    %c83 = llvm.mlir.constant(83 : i64) : i64
    %c77 = llvm.mlir.constant(77 : i64) : i64
    %c73 = llvm.mlir.constant(73 : i64) : i64
    %c78 = llvm.mlir.constant(78 : i64) : i64
    %c68 = llvm.mlir.constant(68 : i64) : i64
    %c126 = llvm.mlir.constant(126 : i64) : i64
    %c104 = llvm.mlir.constant(104 : i64) : i64
    %c105 = llvm.mlir.constant(105 : i64) : i64
    %c103g = llvm.mlir.constant(103 : i64) : i64
    %isgg = arith.cmpi eq, %k, %c103g : i64
    cf.cond_br %isgg, ^ggfirst, ^afterg
  ^ggfirst:
    %cp0 = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %rp0 = llvm.mlir.addressof @g_rowoff : !llvm.ptr
    llvm.store %c0, %cp0 : i64, !llvm.ptr
    llvm.store %c0, %rp0 : i64, !llvm.ptr
    llvm.return %c0 : i64
  ^afterg:
    %c92b = llvm.mlir.constant(92 : i64) : i64
    %isbs = arith.cmpi eq, %k, %c92b : i64
    cf.cond_br %isbs, ^trashview, ^chkbang
  ^trashview:
    %tvt = llvm.call @oil_trash_toggle() : () -> i64
    llvm.return %c0 : i64
  ^chkbang:
    %c33b = llvm.mlir.constant(33 : i64) : i64
    %isBang = arith.cmpi eq, %k, %c33b : i64
    cf.cond_br %isBang, ^shell, ^chkclip
  ^shell:
    %sh = llvm.call @oil_open_shell() : () -> i64
    llvm.return %c0 : i64
  ^chkclip:
    %c89 = llvm.mlir.constant(89 : i64) : i64
    %c80 = llvm.mlir.constant(80 : i64) : i64
    %isY = arith.cmpi eq, %k, %c89 : i64
    cf.cond_br %isY, ^clipy, ^chkP
  ^clipy:
    %cy = llvm.call @oil_clipboard_copy() : () -> i64
    llvm.return %c0 : i64
  ^chkP:
    %isP = arith.cmpi eq, %k, %c80 : i64
    cf.cond_br %isP, ^clipp, ^chkx
  ^clipp:
    %clipres = llvm.call @oil_clipboard_paste() : () -> i64
    llvm.return %c0 : i64
  ^chkx:
    %c120x = llvm.mlir.constant(120 : i64) : i64
    %isx = arith.cmpi eq, %k, %c120x : i64
    cf.cond_br %isx, ^external, ^chktab
  ^external:
    %xr = llvm.call @oil_open_external() : () -> i64
    llvm.return %c0 : i64
  ^chktab:
    %c84 = llvm.mlir.constant(84 : i64) : i64
    %c116t = llvm.mlir.constant(116 : i64) : i64
    %istn = arith.cmpi eq, %k, %c116t : i64
    cf.cond_br %istn, ^tabnext, ^chkprev
  ^tabnext:
    %tn = llvm.call @tab_cycle(%c1) : (i64) -> i64
    llvm.return %c0 : i64
  ^chkprev:
    %istp = arith.cmpi eq, %k, %c84 : i64
    cf.cond_br %istp, ^tabprev, ^chktilde
  ^tabprev:
    %m1d = llvm.mlir.constant(-1 : i64) : i64
    %tprevres = llvm.call @tab_cycle(%m1d) : (i64) -> i64
    llvm.return %c0 : i64
  ^chktilde:
    %istilde = arith.cmpi eq, %k, %c126 : i64
    cf.cond_br %istilde, ^settabcwd, ^dotcheck
  ^settabcwd:
    %ocp2 = llvm.mlir.addressof @g_oil_cwd : !llvm.ptr
    %cwd2 = llvm.load %ocp2 : !llvm.ptr -> i64
    %saved_cwd = llvm.call @tab_set_oil_cwd(%cwd2) : (i64) -> i1
    cf.cond_br %saved_cwd, ^cwd_saved, ^cwd_memory_error
  ^cwd_memory_error:
    %enomem = llvm.mlir.constant(-12 : i64) : i64
    %reported = llvm.call @edit_memory_error(%enomem) : (i64) -> i64
    llvm.return %c0 : i64
  ^cwd_saved:
    %mcp = llvm.mlir.addressof @m_oil_tab_cwd_changed : !llvm.ptr
    %c31 = llvm.mlir.constant(31 : i64) : i64
    %stc = llvm.call @set_status_global(%mcp, %c31) : (!llvm.ptr,i64) -> i64
    llvm.return %c0 : i64
  ^dotcheck:
    %dot = arith.cmpi eq, %k, %c46 : i64
    cf.cond_br %dot, ^hidden, ^q
  ^q:
    %isq = arith.cmpi eq, %k, %c63 : i64
    cf.cond_br %isq, ^help, ^qkeys
  ^qkeys:
    %c81q = llvm.mlir.constant(81 : i64) : i64
    %c65a = llvm.mlir.constant(65 : i64) : i64
    %c76l = llvm.mlir.constant(76 : i64) : i64
    %isQ = arith.cmpi eq, %k, %c81q : i64
    cf.cond_br %isQ, ^qfset, ^qk2
  ^qk2:
    %isA = arith.cmpi eq, %k, %c65a : i64
    cf.cond_br %isA, ^qfapp, ^qk3
  ^qk3:
    %isL = arith.cmpi eq, %k, %c76l : i64
    cf.cond_br %isL, ^locset, ^s
  ^qfset:
    %qfm = llvm.mlir.addressof @m_qf_ready : !llvm.ptr
    %c58q = llvm.mlir.constant(58 : i64) : i64
    %rq1 = llvm.call @qf_populate(%c0, %c0, %qfm, %c58q) : (i64,i64,!llvm.ptr,i64) -> i64
    cf.br ^done
  ^qfapp:
    %qfm2 = llvm.mlir.addressof @m_qf_ready : !llvm.ptr
    %c58q2 = llvm.mlir.constant(58 : i64) : i64
    %rq2 = llvm.call @qf_populate(%c0, %c1, %qfm2, %c58q2) : (i64,i64,!llvm.ptr,i64) -> i64
    cf.br ^done
  ^locset:
    %lpm = llvm.mlir.addressof @m_loc_ready : !llvm.ptr
    %c58l = llvm.mlir.constant(58 : i64) : i64
    %rl = llvm.call @qf_populate(%c1, %c0, %lpm, %c58l) : (i64,i64,!llvm.ptr,i64) -> i64
    cf.br ^done
  ^s:
    %iss = arith.cmpi eq, %k, %c115 : i64
    cf.cond_br %iss, ^sort, ^cc
  ^cc:
    %isc = arith.cmpi eq, %k, %c67 : i64
    cf.cond_br %isc, ^columns, ^d
  ^d:
    %isd = arith.cmpi eq, %k, %c68 : i64
    cf.cond_br %isd, ^trash, ^ss
  ^ss:
    %iss2 = arith.cmpi eq, %k, %c83 : i64
    cf.cond_br %iss2, ^size, ^mm
  ^mm:
    %ism = arith.cmpi eq, %k, %c77 : i64
    cf.cond_br %ism, ^mtime, ^ii
  ^ii:
    %isi = arith.cmpi eq, %k, %c73 : i64
    cf.cond_br %isi, ^case, ^nn
  ^nn:
    %isn = arith.cmpi eq, %k, %c78 : i64
    cf.cond_br %isn, ^natural, ^perm
  ^perm:
    %c82p = llvm.mlir.constant(82 : i64) : i64
    %isR = arith.cmpi eq, %k, %c82p : i64
    cf.cond_br %isR, ^permstart, ^done
  ^permstart:
    %tvp0 = llvm.mlir.addressof @g_trash_view : !llvm.ptr
    %tv0 = llvm.load %tvp0 : !llvm.ptr -> i64
    %intrash = arith.cmpi ne, %tv0, %c0 : i64
    cf.cond_br %intrash, ^permunavail, ^permok
  ^permunavail:
    %pum = llvm.mlir.addressof @m_oil_chmod_unavailable : !llvm.ptr
    %c34p = llvm.mlir.constant(34 : i64) : i64
    %pust = llvm.call @set_status_global(%pum, %c34p) : (!llvm.ptr,i64) -> i64
    cf.br ^done
  ^permok:
    %pmfp = llvm.mlir.addressof @g_oil_chmod_prompt : !llvm.ptr
    llvm.store %c1, %pmfp : i64, !llvm.ptr
    %pmlp = llvm.mlir.addressof @g_oil_chmod_len : !llvm.ptr
    llvm.store %c0, %pmlp : i64, !llvm.ptr
    %pmm = llvm.mlir.addressof @m_oil_chmod_prompt : !llvm.ptr
    %c56p = llvm.mlir.constant(56 : i64) : i64
    %pmst = llvm.call @set_status_global(%pmm, %c56p) : (!llvm.ptr,i64) -> i64
    cf.br ^done
  ^hidden:
    %t = llvm.call @oil_toggle_hidden() : () -> i64
    cf.br ^done
  ^help:
    %h = llvm.call @oil_show_help() : () -> i64
    cf.br ^done
  ^sort:
    %sp = llvm.mlir.addressof @g_oil_sort_prompt : !llvm.ptr
    llvm.store %c1, %sp : i64, !llvm.ptr
    %mp = llvm.mlir.addressof @m_oil_sort_prompt : !llvm.ptr
    %c99 = llvm.mlir.constant(99 : i64) : i64
    %st = llvm.call @set_status_global(%mp, %c99) : (!llvm.ptr,i64) -> i64
    cf.br ^done
  ^columns:
    %cp = llvm.mlir.addressof @g_oil_column_prompt : !llvm.ptr
    llvm.store %c1, %cp : i64, !llvm.ptr
    %ccp = llvm.mlir.addressof @g_oil_columns_custom : !llvm.ptr
    llvm.store %c1, %ccp : i64, !llvm.ptr
    %mp2 = llvm.mlir.addressof @m_oil_columns_prompt : !llvm.ptr
    %c104b = llvm.mlir.constant(104 : i64) : i64
    %st2 = llvm.call @set_status_global(%mp2, %c104b) : (!llvm.ptr,i64) -> i64
    cf.br ^done
  ^trash:
    %tp = llvm.mlir.addressof @g_use_trash : !llvm.ptr
    %tv = llvm.load %tp : !llvm.ptr -> i64
    %on = arith.xori %tv, %c1 : i64
    llvm.store %on, %tp : i64, !llvm.ptr
    %ison = arith.cmpi ne, %on, %c0 : i64
    cf.cond_br %ison, ^trashon, ^trashoff
  ^trashon:
    %mon = llvm.mlir.addressof @m_trash_delete_on : !llvm.ptr
    %c38 = llvm.mlir.constant(38 : i64) : i64
    %ston = llvm.call @set_status_global(%mon, %c38) : (!llvm.ptr,i64) -> i64
    cf.br ^done
  ^trashoff:
    %moff = llvm.mlir.addressof @m_trash_delete_off : !llvm.ptr
    %c29t = llvm.mlir.constant(29 : i64) : i64
    %stoff = llvm.call @set_status_global(%moff, %c29t) : (!llvm.ptr,i64) -> i64
    cf.br ^done
  ^size:
    %by_size = llvm.mlir.constant(122 : i64) : i64
    %sorted_size = llvm.call @oil_request_sort(%by_size) : (i64) -> i64
    cf.br ^done
  ^mtime:
    %by_mtime = llvm.mlir.constant(109 : i64) : i64
    %sorted_time = llvm.call @oil_request_sort(%by_mtime) : (i64) -> i64
    cf.br ^done
  ^case:
    %by_case = llvm.mlir.constant(73 : i64) : i64
    %sorted_case = llvm.call @oil_request_sort(%by_case) : (i64) -> i64
    cf.br ^done
  ^natural:
    %by_natural = llvm.mlir.constant(78 : i64) : i64
    %sorted_natural = llvm.call @oil_request_sort(%by_natural) : (i64) -> i64
    cf.br ^done
  ^done:
    llvm.return %c0 : i64
  }

  llvm.func @oil_preview_key(%k: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c2 = llvm.mlir.constant(2 : i64) : i64
    %c4 = llvm.mlir.constant(4 : i64) : i64
    %c6 = llvm.mlir.constant(6 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c10 = llvm.mlir.constant(10 : i64) : i64
    %c12 = llvm.mlir.constant(12 : i64) : i64
    %c13 = llvm.mlir.constant(13 : i64) : i64
    %c16 = llvm.mlir.constant(16 : i64) : i64
    %c21 = llvm.mlir.constant(21 : i64) : i64
    %c27 = llvm.mlir.constant(27 : i64) : i64
    %c72 = llvm.mlir.constant(72 : i64) : i64
    %c76 = llvm.mlir.constant(76 : i64) : i64
    %c106 = llvm.mlir.constant(106 : i64) : i64
    %c107 = llvm.mlir.constant(107 : i64) : i64
    %c122 = llvm.mlir.constant(122 : i64) : i64
    %c248 = llvm.mlir.constant(248 : i64) : i64
    %c249 = llvm.mlir.constant(249 : i64) : i64
    %zp = llvm.mlir.addressof @g_oil_preview_z : !llvm.ptr
    %zv = llvm.load %zp : !llvm.ptr -> i64
    %zon = arith.cmpi ne, %zv, %c0 : i64
    cf.cond_br %zon, ^zkey, ^normal
  ^zkey:
    llvm.store %c0, %zp : i64, !llvm.ptr
    %isL = arith.cmpi eq, %k, %c76 : i64
    cf.cond_br %isL, ^zright, ^zleftchk
  ^zright:
    %cop = llvm.mlir.addressof @g_oil_preview_coloff : !llvm.ptr
    %co = llvm.load %cop : !llvm.ptr -> i64
    %nco = arith.addi %co, %c16 : i64
    %maxline = llvm.call @preview_max_line() : () -> i64
    %cols = llvm.call @win_width() : () -> i64
    %left = llvm.call @oil_preview_left_width(%cols) : (i64) -> i64
    %preview_span = arith.subi %cols, %left : i64
    %split = arith.cmpi ne, %preview_span, %c0 : i64
    %right = arith.subi %preview_span, %c1 : i64
    %rw4 = arith.select %split, %right, %cols : i64
    %maxco = arith.subi %maxline, %rw4 : i64
    %negmax = arith.cmpi slt, %maxco, %c0 : i64
    %maxco2 = arith.select %negmax, %c0, %maxco : i64
    %over = arith.cmpi sgt, %nco, %maxco2 : i64
    %v2 = arith.select %over, %maxco2, %nco : i64
    llvm.store %v2, %cop : i64, !llvm.ptr
    llvm.return %c0 : i64
  ^zleftchk:
    %isH = arith.cmpi eq, %k, %c72 : i64
    cf.cond_br %isH, ^zleft, ^ret
  ^zleft:
    %cop2 = llvm.mlir.addressof @g_oil_preview_coloff : !llvm.ptr
    %co2 = llvm.load %cop2 : !llvm.ptr -> i64
    %nco2 = arith.subi %co2, %c16 : i64
    %neg = arith.cmpi slt, %nco2, %c0 : i64
    %v = arith.select %neg, %c0, %nco2 : i64
    llvm.store %v, %cop2 : i64, !llvm.ptr
    llvm.return %c0 : i64
  ^normal:
    %istoggle = arith.cmpi eq, %k, %c16 : i64
    cf.cond_br %istoggle, ^close, ^chkesc
  ^close:
    %cl = llvm.call @oil_preview_close() : () -> i64
    llvm.return %c0 : i64
  ^chkesc:
    %isesc = arith.cmpi eq, %k, %c27 : i64
    cf.cond_br %isesc, ^close, ^chkrefresh
  ^chkrefresh:
    %refresh = arith.cmpi eq, %k, %c12 : i64
    cf.cond_br %refresh, ^refresh, ^chkz
  ^refresh:
    %refreshed = llvm.call @oil_refresh() : () -> i64
    llvm.return %c0 : i64
  ^chkz:
    %isz = arith.cmpi eq, %k, %c122 : i64
    cf.cond_br %isz, ^setz, ^chkenter
  ^setz:
    llvm.store %c1, %zp : i64, !llvm.ptr
    llvm.return %c0 : i64
  ^chkenter:
    %isent = arith.cmpi eq, %k, %c13 : i64
    %isent2 = arith.cmpi eq, %k, %c10 : i64
    %ent = arith.ori %isent, %isent2 : i1
    cf.cond_br %ent, ^openfile, ^chkdown
  ^openfile:
    %cl2 = llvm.call @oil_preview_close() : () -> i64
    %sel = llvm.call @oil_select() : () -> i64
    llvm.return %c0 : i64
  ^chkdown:
    %isdown = arith.cmpi eq, %k, %c106 : i64
    %isdown2 = arith.cmpi eq, %k, %c249 : i64
    %dn = arith.ori %isdown, %isdown2 : i1
    cf.cond_br %dn, ^move, ^chkup
  ^chkup:
    %isup = arith.cmpi eq, %k, %c107 : i64
    %isup2 = arith.cmpi eq, %k, %c248 : i64
    %up = arith.ori %isup, %isup2 : i1
    cf.cond_br %up, ^move, ^chkpage
  ^move:
    %mv = llvm.call @normal_key(%k) : (i64) -> i64
    %force = arith.constant false
    %ld = llvm.call @oil_preview_load(%force) : (i1) -> i64
    llvm.return %c0 : i64
  ^chkpage:
    %tr = llvm.call @win_text_rows() : () -> i64
    %half = arith.divui %tr, %c2 : i64
    %isf = arith.cmpi eq, %k, %c6 : i64
    cf.cond_br %isf, ^pagef, ^chkb
  ^pagef:
    %m1 = llvm.call @oil_preview_move(%tr, %tr) : (i64, i64) -> i64
    llvm.return %c0 : i64
  ^chkb:
    %isb = arith.cmpi eq, %k, %c2 : i64
    cf.cond_br %isb, ^pageb, ^chkd
  ^pageb:
    %negtr = arith.subi %c0, %tr : i64
    %m2 = llvm.call @oil_preview_move(%negtr, %tr) : (i64, i64) -> i64
    llvm.return %c0 : i64
  ^chkd:
    %isd = arith.cmpi eq, %k, %c4 : i64
    cf.cond_br %isd, ^paged, ^chku
  ^paged:
    %m3 = llvm.call @oil_preview_move(%half, %tr) : (i64, i64) -> i64
    llvm.return %c0 : i64
  ^chku:
    %isu = arith.cmpi eq, %k, %c21 : i64
    cf.cond_br %isu, ^pageu, ^ret
  ^pageu:
    %negh = arith.subi %c0, %half : i64
    %m4 = llvm.call @oil_preview_move(%negh, %tr) : (i64, i64) -> i64
    llvm.return %c0 : i64
  ^ret:
    llvm.return %c0 : i64
  }

  llvm.func @oil_chmod_prompt_key(%k: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c13 = llvm.mlir.constant(13 : i64) : i64
    %c10 = llvm.mlir.constant(10 : i64) : i64
    %c27 = llvm.mlir.constant(27 : i64) : i64
    %c48 = llvm.mlir.constant(48 : i64) : i64
    %c55 = llvm.mlir.constant(55 : i64) : i64
    %c127 = llvm.mlir.constant(127 : i64) : i64
    %c8b = llvm.mlir.constant(8 : i64) : i64
    %c4 = llvm.mlir.constant(4 : i64) : i64
    %c4096 = llvm.mlir.constant(4096 : i64) : i64
    %fp = llvm.mlir.addressof @g_oil_chmod_prompt : !llvm.ptr
    %lp = llvm.mlir.addressof @g_oil_chmod_len : !llvm.ptr
    %bp = llvm.mlir.addressof @g_oil_chmod_buf : !llvm.ptr
    %buf = llvm.load %bp : !llvm.ptr -> i64
    %len = llvm.load %lp : !llvm.ptr -> i64
    %esc = arith.cmpi eq, %k, %c27 : i64
    cf.cond_br %esc, ^cancel, ^n1
  ^n1:
    %ent = arith.cmpi eq, %k, %c13 : i64
    %ent2 = arith.cmpi eq, %k, %c10 : i64
    %entany = arith.ori %ent, %ent2 : i1
    cf.cond_br %entany, ^submit, ^n2
  ^n2:
    %bs = arith.cmpi eq, %k, %c127 : i64
    %bs2 = arith.cmpi eq, %k, %c8b : i64
    %bsany = arith.ori %bs, %bs2 : i1
    cf.cond_br %bsany, ^back, ^n3
  ^n3:
    %dig = arith.cmpi uge, %k, %c48 : i64
    %dig2 = arith.cmpi ule, %k, %c55 : i64
    %isdig = arith.andi %dig, %dig2 : i1
    cf.cond_br %isdig, ^append, ^done
  ^append:
    %full = arith.cmpi uge, %len, %c4 : i64
    cf.cond_br %full, ^done, ^storech
  ^storech:
    %st = llvm.call @store_byte(%buf, %len, %k) : (i64,i64,i64) -> i64
    %nl = arith.addi %len, %c1 : i64
    llvm.store %nl, %lp : i64, !llvm.ptr
    cf.br ^done
  ^back:
    %z = arith.cmpi eq, %len, %c0 : i64
    cf.cond_br %z, ^done, ^dec
  ^dec:
    %n = arith.subi %len, %c1 : i64
    llvm.store %n, %lp : i64, !llvm.ptr
    cf.br ^done
  ^cancel:
    llvm.store %c0, %fp : i64, !llvm.ptr
    %mp = llvm.mlir.addressof @m_oil_cancelled : !llvm.ptr
    %c27s = llvm.mlir.constant(27 : i64) : i64
    %stc = llvm.call @set_status_global(%mp, %c27s) : (!llvm.ptr,i64) -> i64
    cf.br ^done
  ^submit:
    %z2 = arith.cmpi eq, %len, %c0 : i64
    cf.cond_br %z2, ^cancel, ^collect
  ^collect:
    cf.br ^colloop(%c0, %c0, %len : i64, i64, i64)
  ^colloop(%i: i64, %val: i64, %ln: i64):
    %donec = arith.cmpi uge, %i, %ln : i64
    cf.cond_br %donec, ^stage(%val : i64), ^collbody
  ^collbody:
    %ch = llvm.call @load_byte(%buf, %i) : (i64,i64) -> i64
    %d = arith.subi %ch, %c48 : i64
    %v1 = arith.muli %val, %c8 : i64
    %v2 = arith.addi %v1, %d : i64
    %i1 = arith.addi %i, %c1 : i64
    cf.br ^colloop(%i1, %v2, %ln : i64, i64, i64)
  ^stage(%mode: i64):
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %line = llvm.call @current_line(%cur) : (i64) -> i64
    %hp = llvm.mlir.addressof @g_oil_has_parent : !llvm.ptr
    %hpv = llvm.load %hp : !llvm.ptr -> i64
    %ln0 = arith.cmpi eq, %line, %c0 : i64
    %par0 = arith.cmpi ne, %hpv, %c0 : i64
    %parentrow = arith.andi %ln0, %par0 : i1
    cf.cond_br %parentrow, ^cancel, ^ident
  ^ident:
    %op = llvm.mlir.addressof @g_oil_line_origin : !llvm.ptr
    %ob = llvm.load %op : !llvm.ptr -> i64
    %off = arith.muli %line, %c8 : i64
    %oa = arith.addi %ob, %off : i64
    %id = llvm.call @ld64(%oa) : (i64) -> i64
    %neg = arith.cmpi slt, %id, %c0 : i64
    cf.cond_br %neg, ^missing, ^record(%id, %mode : i64, i64)
  ^missing:
    %mm = llvm.mlir.addressof @m_oil_chmod_missing : !llvm.ptr
    %c45m = llvm.mlir.constant(45 : i64) : i64
    %ms = llvm.call @set_status_global(%mm, %c45m) : (!llvm.ptr,i64) -> i64
    llvm.store %c0, %fp : i64, !llvm.ptr
    cf.br ^done
  ^record(%id2: i64, %mode2: i64):
    %cntp = llvm.mlir.addressof @g_oil_chmod_count : !llvm.ptr
    %cnt = llvm.load %cntp : !llvm.ptr -> i64
    cf.br ^find(%c0 : i64)
  ^find(%fi: i64):
    %fdone = arith.cmpi uge, %fi, %cnt : i64
    cf.cond_br %fdone, ^appendnew, ^fcmp(%fi : i64)
  ^fcmp(%fi2: i64):
    %ip0 = llvm.mlir.addressof @g_oil_chmod_ids : !llvm.ptr
    %ib0 = llvm.load %ip0 : !llvm.ptr -> i64
    %fo = arith.muli %fi2, %c8 : i64
    %fa = arith.addi %ib0, %fo : i64
    %fid = llvm.call @ld64(%fa) : (i64) -> i64
    %sameid = arith.cmpi eq, %fid, %id2 : i64
    cf.cond_br %sameid, ^replace(%fi2 : i64), ^fnext(%fi2 : i64)
  ^fnext(%fi3: i64):
    %fn = arith.addi %fi3, %c1 : i64
    cf.br ^find(%fn : i64)
  ^replace(%fi4: i64):
    %mp0 = llvm.mlir.addressof @g_oil_chmod_modes : !llvm.ptr
    %mb0 = llvm.load %mp0 : !llvm.ptr -> i64
    %ro = arith.muli %fi4, %c8 : i64
    %ra = arith.addi %mb0, %ro : i64
    %rs = llvm.call @st64(%ra, %mode2) : (i64,i64) -> i64
    llvm.store %c0, %fp : i64, !llvm.ptr
    %rmsg = llvm.mlir.addressof @m_oil_chmod_staged : !llvm.ptr
    %c38r = llvm.mlir.constant(38 : i64) : i64
    %rst = llvm.call @set_status_global(%rmsg, %c38r) : (!llvm.ptr,i64) -> i64
    cf.br ^done
  ^appendnew:
    %need = arith.addi %cnt, %c1 : i64
    %need8 = arith.muli %need, %c8 : i64
    %ip = llvm.mlir.addressof @g_oil_chmod_ids : !llvm.ptr
    %ic = llvm.mlir.addressof @g_oil_chmod_cap : !llvm.ptr
    %er1 = llvm.call @ensure_mapping(%ip, %ic, %need8) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %mp2 = llvm.mlir.addressof @g_oil_chmod_modes : !llvm.ptr
    %mc = llvm.mlir.addressof @g_oil_chmod_modes_cap : !llvm.ptr
    %er2 = llvm.call @ensure_mapping(%mp2, %mc, %need8) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %ib = llvm.load %ip : !llvm.ptr -> i64
    %mb = llvm.load %mp2 : !llvm.ptr -> i64
    %io = arith.muli %cnt, %c8 : i64
    %ia = arith.addi %ib, %io : i64
    %s1 = llvm.call @st64(%ia, %id2) : (i64,i64) -> i64
    %ma = arith.addi %mb, %io : i64
    %s2 = llvm.call @st64(%ma, %mode2) : (i64,i64) -> i64
    %nc = arith.addi %cnt, %c1 : i64
    llvm.store %nc, %cntp : i64, !llvm.ptr
    llvm.store %c0, %fp : i64, !llvm.ptr
    %mp3 = llvm.mlir.addressof @m_oil_chmod_staged : !llvm.ptr
    %c38 = llvm.mlir.constant(38 : i64) : i64
    %stp = llvm.call @set_status_global(%mp3, %c38) : (!llvm.ptr,i64) -> i64
    cf.br ^done
  ^done:
    llvm.return %c0 : i64
  }

  llvm.func @oil_key(%k: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c3 = llvm.mlir.constant(3 : i64) : i64
    %c10 = llvm.mlir.constant(10 : i64) : i64
    %c12 = llvm.mlir.constant(12 : i64) : i64
    %c13 = llvm.mlir.constant(13 : i64) : i64
    %c58 = llvm.mlir.constant(58 : i64) : i64
    %c45 = llvm.mlir.constant(45 : i64) : i64
    %c95 = llvm.mlir.constant(95 : i64) : i64
    %c96 = llvm.mlir.constant(96 : i64) : i64
    %c103 = llvm.mlir.constant(103 : i64) : i64
    %c113 = llvm.mlir.constant(113 : i64) : i64
    %c121 = llvm.mlir.constant(121 : i64) : i64
    %c112 = llvm.mlir.constant(112 : i64) : i64
    %hp = llvm.mlir.addressof @g_oil_help_active : !llvm.ptr
    %hv = llvm.load %hp : !llvm.ptr -> i64
    %help = arith.cmpi ne, %hv, %c0 : i64
    cf.cond_br %help, ^helpk, ^rf
  ^helpk:
    %hr = llvm.call @oil_help_key(%k) : (i64) -> i64
    llvm.return %c0 : i64
  ^rf:
    %rfp = llvm.mlir.addressof @g_oil_refresh_confirm : !llvm.ptr
    %rfv = llvm.load %rfp : !llvm.ptr -> i64
    %rfon = arith.cmpi ne, %rfv, %c0 : i64
    cf.cond_br %rfon, ^rfk, ^pvchk
  ^rfk:
    %rr = llvm.call @oil_refresh_confirm_key(%k, %rfv) : (i64,i64) -> i64
    llvm.return %c0 : i64
  ^pvchk:
    %pvp = llvm.mlir.addressof @g_oil_preview_active : !llvm.ptr
    %pvv = llvm.load %pvp : !llvm.ptr -> i64
    %pvon = arith.cmpi ne, %pvv, %c0 : i64
    cf.cond_br %pvon, ^pvk, ^cf
  ^pvk:
    %pkr = llvm.call @oil_preview_key(%k) : (i64) -> i64
    llvm.return %c0 : i64
  ^cf:
    %cfp = llvm.mlir.addressof @g_oil_confirm_pending : !llvm.ptr
    %cfv = llvm.load %cfp : !llvm.ptr -> i64
    %cfon = arith.cmpi ne, %cfv, %c0 : i64
    cf.cond_br %cfon, ^cfk, ^sp
  ^cfk:
    %cr = llvm.call @oil_confirm_key(%k) : (i64) -> i64
    llvm.return %c0 : i64
  ^sp:
    %spp = llvm.mlir.addressof @g_oil_sort_prompt : !llvm.ptr
    %spv = llvm.load %spp : !llvm.ptr -> i64
    %spon = arith.cmpi ne, %spv, %c0 : i64
    cf.cond_br %spon, ^spk, ^cp
  ^spk:
    %sr = llvm.call @oil_sort_prompt_key(%k) : (i64) -> i64
    llvm.return %c0 : i64
  ^cp:
    %cpp = llvm.mlir.addressof @g_oil_column_prompt : !llvm.ptr
    %cpv = llvm.load %cpp : !llvm.ptr -> i64
    %cpon = arith.cmpi ne, %cpv, %c0 : i64
    cf.cond_br %cpon, ^cpk, ^permchk
  ^cpk:
    %cpr = llvm.call @oil_column_prompt_key(%k) : (i64) -> i64
    llvm.return %c0 : i64
  ^permchk:
    %pmp = llvm.mlir.addressof @g_oil_chmod_prompt : !llvm.ptr
    %pmv = llvm.load %pmp : !llvm.ptr -> i64
    %pmon = arith.cmpi ne, %pmv, %c0 : i64
    cf.cond_br %pmon, ^permk, ^prefix
  ^permk:
    %pkx = llvm.call @oil_chmod_prompt_key(%k) : (i64) -> i64
    llvm.return %c0 : i64
  ^prefix:
    %pfp = llvm.mlir.addressof @g_prefix : !llvm.ptr
    %pf = llvm.load %pfp : !llvm.ptr -> i64
    %hasp = arith.cmpi ne, %pf, %c0 : i64
    cf.cond_br %hasp, ^pfk, ^dispatch
  ^pfk:
    %isg = arith.cmpi eq, %pf, %c103 : i64
    cf.cond_br %isg, ^gpfx, ^normalpfx
  ^gpfx:
    %gr = llvm.call @oil_g_prefix(%k) : (i64) -> i64
    llvm.return %c0 : i64
  ^normalpfx:
    %nr = llvm.call @normal_key(%k) : (i64) -> i64
    llvm.return %nr : i64
  ^dispatch:
    %ent = arith.cmpi eq, %k, %c13 : i64
    %ent2 = arith.cmpi eq, %k, %c10 : i64
    %entany = arith.ori %ent, %ent2 : i1
    cf.cond_br %entany, ^sel, ^d1
  ^d1:
    %minus = arith.cmpi eq, %k, %c45 : i64
    cf.cond_br %minus, ^par, ^d2
  ^d2:
    %us = arith.cmpi eq, %k, %c95 : i64
    cf.cond_br %us, ^opencwd, ^d3
  ^d3:
    %bt = arith.cmpi eq, %k, %c96 : i64
    cf.cond_br %bt, ^chcwd, ^d4
  ^d4:
    %ref = arith.cmpi eq, %k, %c12 : i64
    cf.cond_br %ref, ^refresh, ^d5
  ^d5:
    %g = arith.cmpi eq, %k, %c103 : i64
    cf.cond_br %g, ^setg, ^d6
  ^d6:
    %ctrlc = arith.cmpi eq, %k, %c3 : i64
    cf.cond_br %ctrlc, ^close, ^d7
  ^d7:
    %colon = arith.cmpi eq, %k, %c58 : i64
    cf.cond_br %colon, ^cmd, ^pvopen
  ^pvopen:
    %c16p = llvm.mlir.constant(16 : i64) : i64
    %isp = arith.cmpi eq, %k, %c16p : i64
    cf.cond_br %isp, ^pvtoggle, ^splk
  ^splk:
    %c20t = llvm.mlir.constant(20 : i64) : i64
    %ist = arith.cmpi eq, %k, %c20t : i64
    cf.cond_br %ist, ^tabopen, ^splk2
  ^tabopen:
    %to = llvm.call @oil_tab_open() : () -> i64
    llvm.return %c0 : i64
  ^splk2:
    %c19s = llvm.mlir.constant(19 : i64) : i64
    %iss = arith.cmpi eq, %k, %c19s : i64
    cf.cond_br %iss, ^splitv, ^splh
  ^splitv:
    %so1 = llvm.call @oil_edit_split_open(%c1) : (i64) -> i64
    llvm.return %c0 : i64
  ^splh:
    %c8h = llvm.mlir.constant(8 : i64) : i64
    %ish = arith.cmpi eq, %k, %c8h : i64
    cf.cond_br %ish, ^splith, ^d8
  ^splith:
    %c2s = llvm.mlir.constant(2 : i64) : i64
    %so2 = llvm.call @oil_edit_split_open(%c2s) : (i64) -> i64
    llvm.return %c0 : i64
  ^pvtoggle:
    %pt = llvm.call @oil_preview_toggle() : () -> i64
    llvm.return %c0 : i64
  ^d8:
    %q = arith.cmpi eq, %k, %c113 : i64
    cf.cond_br %q, ^quit, ^d9
  ^d9:
    %yp = arith.cmpi eq, %k, %c121 : i64
    %pp = arith.cmpi eq, %k, %c112 : i64
    %ypor = arith.ori %yp, %pp : i1
    cf.cond_br %ypor, ^yankpaste, ^delegate

  ^sel:
    %s = llvm.call @oil_select() : () -> i64
    llvm.return %c0 : i64
  ^par:
    %p = llvm.call @oil_parent() : () -> i64
    llvm.return %c0 : i64
  ^opencwd:
    %o = llvm.call @oil_open_cwd() : () -> i64
    llvm.return %c0 : i64
  ^chcwd:
    %cc = llvm.call @oil_change_cwd() : () -> i64
    llvm.return %c0 : i64
  ^refresh:
    %r = llvm.call @oil_refresh() : () -> i64
    llvm.return %c0 : i64
  ^setg:
    llvm.store %c103, %pfp : i64, !llvm.ptr
    llvm.return %c0 : i64
  ^close:
    %cl = llvm.call @oil_close() : () -> i64
    llvm.return %c0 : i64
  ^cmd:
    %ec = llvm.call @enter_command() : () -> i64
    llvm.return %c0 : i64
  ^quit:
    %dp = llvm.mlir.addressof @g_dirty : !llvm.ptr
    %dv = llvm.load %dp : !llvm.ptr -> i64
    %dirty = arith.cmpi ne, %dv, %c0 : i64
    cf.cond_br %dirty, ^unsaved, ^close
  ^unsaved:
    %up = llvm.mlir.addressof @m_oil_unsaved : !llvm.ptr
    %c35 = llvm.mlir.constant(35 : i64) : i64
    %st = llvm.call @set_status_global(%up, %c35) : (!llvm.ptr,i64) -> i64
    llvm.return %c0 : i64
  ^yankpaste:
    %yp2 = arith.cmpi eq, %k, %c121 : i64
    cf.cond_br %yp2, ^yank, ^paste
  ^yank:
    %y = llvm.call @oil_yank_entry() : () -> i64
    llvm.return %c0 : i64
  ^paste:
    %p2 = llvm.call @oil_paste_entry() : () -> i64
    llvm.return %c0 : i64
  ^delegate:
    %n = llvm.call @normal_key(%k) : (i64) -> i64
    llvm.return %n : i64
  }

  llvm.func @oil_yank_entry() -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %eight = llvm.mlir.constant(8 : i64) : i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %line = llvm.call @current_line(%cur) : (i64) -> i64
    %id = llvm.call @oil_entry_at_row(%line) : (i64) -> i64
    %valid = arith.cmpi sge, %id, %zero : i64
    cf.cond_br %valid, ^reserve_name, ^bad
  ^reserve_name:
    %name = llvm.call @oil_name(%id) : (i64) -> i64
    %len = llvm.call @strlen(%name) : (i64) -> i64
    %np = llvm.mlir.addressof @g_oil_yank_name : !llvm.ptr
    %nc = llvm.mlir.addressof @g_oil_yank_cap : !llvm.ptr
    %name_bytes = arith.addi %len, %one : i64
    %grown = llvm.call @ensure_mapping(%np, %nc, %name_bytes) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %name_bad = arith.cmpi slt, %grown, %zero : i64
    cf.cond_br %name_bad, ^memory(%grown : i64), ^reserve_path
  ^reserve_path:
    %cwdp = llvm.mlir.addressof @g_oil_cwd : !llvm.ptr
    %cwd = llvm.load %cwdp : !llvm.ptr -> i64
    %cwd_len = llvm.call @strlen(%cwd) : (i64) -> i64
    %sum = arith.addi %len, %cwd_len : i64
    %need = arith.addi %sum, %two : i64
    %pp = llvm.mlir.addressof @g_oil_yank_path : !llvm.ptr
    %pc = llvm.mlir.addressof @g_oil_yank_path_cap : !llvm.ptr
    %path_grown = llvm.call @ensure_mapping(%pp, %pc, %need) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %path_bad = arith.cmpi slt, %path_grown, %zero : i64
    cf.cond_br %path_bad, ^memory(%path_grown : i64), ^publish
  ^publish:
    %name_dst = llvm.load %np : !llvm.ptr -> i64
    %copy = llvm.call @memcpy(%name_dst, %name, %name_bytes) : (i64,i64,i64) -> i64
    %path = llvm.load %pp : !llvm.ptr -> i64
    %joined = llvm.call @path_join(%path, %cwd, %name) : (i64,i64,i64) -> i64
    %kind = llvm.call @oil_field(%id, %eight) : (i64,i64) -> i64
    %tp = llvm.mlir.addressof @g_oil_yank_type : !llvm.ptr
    llvm.store %kind, %tp : i64, !llvm.ptr
    %scheme = llvm.call @remote_is(%cwd) : (i64) -> i64
    %trashp = llvm.mlir.addressof @g_trash_view : !llvm.ptr
    %trash = llvm.load %trashp : !llvm.ptr -> i64
    %other = arith.ori %scheme, %trash : i64
    %local = arith.cmpi eq, %other, %zero : i64
    cf.cond_br %local, ^identity, ^finish(%zero, %zero : i64,i64)
  ^identity:
    %ino_off = llvm.mlir.constant(104 : i64) : i64
    %dev_off = llvm.mlir.constant(112 : i64) : i64
    %ino = llvm.call @oil_field(%id, %ino_off) : (i64,i64) -> i64
    %dev = llvm.call @oil_field(%id, %dev_off) : (i64,i64) -> i64
    cf.br ^finish(%ino, %dev : i64,i64)
  ^finish(%inode: i64, %device: i64):
    %ip = llvm.mlir.addressof @g_oil_yank_inode : !llvm.ptr
    %dp = llvm.mlir.addressof @g_oil_yank_device : !llvm.ptr
    llvm.store %inode, %ip : i64, !llvm.ptr
    llvm.store %device, %dp : i64, !llvm.ptr
    %vp = llvm.mlir.addressof @g_oil_yank_valid : !llvm.ptr
    llvm.store %one, %vp : i64, !llvm.ptr
    %msg = llvm.mlir.addressof @m_oil_copied : !llvm.ptr
    %length = llvm.mlir.constant(29 : i64) : i64
    %status = llvm.call @set_status_global(%msg, %length) : (!llvm.ptr,i64) -> i64
    llvm.return %zero : i64
  ^memory(%error: i64):
    %err = llvm.call @edit_memory_error(%error) : (i64) -> i64
    llvm.return %err : i64
  ^bad:
    %m = llvm.mlir.addressof @m_oil_copy_invalid : !llvm.ptr
    %n = llvm.mlir.constant(37 : i64) : i64
    %st = llvm.call @set_status_global(%m, %n) : (!llvm.ptr,i64) -> i64
    llvm.return %zero : i64
  }

  llvm.func @oil_paste_entry() -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %three = llvm.mlir.constant(3 : i64) : i64
    %eight = llvm.mlir.constant(8 : i64) : i64
    %sixteen = llvm.mlir.constant(16 : i64) : i64
    %header = llvm.mlir.constant(24 : i64) : i64
    %lf = llvm.mlir.constant(10 : i64) : i64
    %slash = llvm.mlir.constant(47 : i64) : i64
    %vp = llvm.mlir.addressof @g_oil_yank_valid : !llvm.ptr
    %v = llvm.load %vp : !llvm.ptr -> i64
    %valid = arith.cmpi ne, %v, %zero : i64
    cf.cond_br %valid, ^check_origins, ^bad
  ^check_origins:
    %ocp = llvm.mlir.addressof @g_oil_line_origin_count : !llvm.ptr
    %origins = llvm.load %ocp : !llvm.ptr -> i64
    %rows = llvm.call @line_count_now() : () -> i64
    %aligned = arith.cmpi eq, %origins, %rows : i64
    cf.cond_br %aligned, ^reserve, ^bad
  ^reserve:
    %yp = llvm.mlir.addressof @g_oil_yank_name : !llvm.ptr
    %name = llvm.load %yp : !llvm.ptr -> i64
    %name_len = llvm.call @strlen(%name) : (i64) -> i64
    %scratch = llvm.mlir.addressof @g_pt_io : !llvm.ptr
    %scratch_cap = llvm.mlir.addressof @g_pt_io_cap : !llvm.ptr
    %doubled = arith.muli %name_len, %two : i64
    %text_need = arith.addi %doubled, %two : i64
    %text = llvm.call @ensure_mapping(%scratch, %scratch_cap, %text_need) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %text_bad = arith.cmpi slt, %text, %zero : i64
    cf.cond_br %text_bad, ^memory(%text : i64), ^paths
  ^paths:
    %ypathp = llvm.mlir.addressof @g_oil_yank_path : !llvm.ptr
    %ypath = llvm.load %ypathp : !llvm.ptr -> i64
    %len = llvm.call @strlen(%ypath) : (i64) -> i64
    %paths = llvm.mlir.addressof @g_oil_copy_paths : !llvm.ptr
    %pcap = llvm.mlir.addressof @g_oil_copy_paths_cap : !llvm.ptr
    %usedp = llvm.mlir.addressof @g_oil_copy_paths_len : !llvm.ptr
    %used = llvm.load %usedp : !llvm.ptr -> i64
    %path_off = arith.addi %used, %header : i64
    %path_bytes = arith.addi %len, %one : i64
    %need = arith.addi %path_off, %path_bytes : i64
    %grow = llvm.call @ensure_mapping(%paths, %pcap, %need) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %grow_bad = arith.cmpi slt, %grow, %zero : i64
    cf.cond_br %grow_bad, ^memory(%grow : i64), ^origin_space
  ^origin_space:
    %space = llvm.call @oil_origin_ensure(%origins) : (i64) -> i64
    %space_bad = arith.cmpi slt, %space, %zero : i64
    cf.cond_br %space_bad, ^memory(%space : i64), ^stage
  ^stage:
    %typep = llvm.mlir.addressof @g_oil_yank_type : !llvm.ptr
    %kind = llvm.load %typep : !llvm.ptr -> i64
    %ip = llvm.mlir.addressof @g_oil_yank_inode : !llvm.ptr
    %inode = llvm.load %ip : !llvm.ptr -> i64
    %devp = llvm.mlir.addressof @g_oil_yank_device : !llvm.ptr
    %device = llvm.load %devp : !llvm.ptr -> i64
    %base = llvm.load %paths : !llvm.ptr -> i64
    %rec = arith.addi %base, %used : i64
    %rec_ino = arith.addi %rec, %eight : i64
    %rec_dev = arith.addi %rec, %sixteen : i64
    %wkind = llvm.call @st64(%rec, %kind) : (i64,i64) -> i64
    %wino = llvm.call @st64(%rec_ino, %inode) : (i64,i64) -> i64
    %wdev = llvm.call @st64(%rec_dev, %device) : (i64,i64) -> i64
    %dst = arith.addi %base, %path_off : i64
    %copy = llvm.call @memcpy(%dst, %ypath, %path_bytes) : (i64,i64,i64) -> i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %line = llvm.call @current_line(%cur) : (i64) -> i64
    %offset = llvm.call @line_end_offset(%line) : (i64) -> i64
    %docp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %doclen = llvm.load %docp : !llvm.ptr -> i64
    %empty = arith.cmpi eq, %doclen, %zero : i64
    %buf = llvm.load %scratch : !llvm.ptr -> i64
    cf.cond_br %empty, ^encode(%zero : i64), ^newline
  ^newline:
    %written = llvm.call @store_byte(%buf, %zero, %lf) : (i64,i64,i64) -> i64
    cf.br ^encode(%one : i64)
  ^encode(%prefix: i64):
    %text_start = arith.addi %buf, %prefix : i64
    %encoded = llvm.call @oil_encode_name(%text_start, %name, %name_len) : (i64,i64,i64) -> i64
    %body = arith.addi %prefix, %encoded : i64
    %isdir = arith.cmpi eq, %kind, %one : i64
    cf.cond_br %isdir, ^directory, ^snapshot(%body : i64)
  ^directory:
    %marked = llvm.call @store_byte(%buf, %body, %slash) : (i64,i64,i64) -> i64
    %with_slash = arith.addi %body, %one : i64
    cf.br ^snapshot(%with_slash : i64)
  ^snapshot(%amount: i64):
    %preserve_rows = arith.constant false
    %edit = llvm.call @pt_replace_with_undo(%offset, %zero, %buf, %amount, %preserve_rows) : (i64,i64,i64,i64,i1) -> i64
    %edit_bad = arith.cmpi slt, %edit, %zero : i64
    cf.cond_br %edit_bad, ^memory(%edit : i64), ^origin
  ^origin:
    llvm.store %need, %usedp : i64, !llvm.ptr
    %tag = arith.addi %used, %three : i64
    %source = arith.subi %zero, %tag : i64
    cf.cond_br %empty, ^first_row, ^add_row
  ^first_row:
    %op = llvm.mlir.addressof @g_oil_line_origin : !llvm.ptr
    %ob = llvm.load %op : !llvm.ptr -> i64
    %origin_write = llvm.call @st64(%ob, %source) : (i64,i64) -> i64
    cf.br ^publish
  ^add_row:
    %row = arith.addi %line, %one : i64
    %origin_inserted = llvm.call @oil_origin_insert(%row, %source) : (i64,i64) -> i64
    cf.br ^publish
  ^publish:
    %cursor = arith.addi %offset, %prefix : i64
    llvm.store %cursor, %curp : i64, !llvm.ptr
    %inv = llvm.call @col_cache_invalidate() : () -> i64
    %dp = llvm.mlir.addressof @g_dirty : !llvm.ptr
    llvm.store %one, %dp : i64, !llvm.ptr
    %msg = llvm.mlir.addressof @m_oil_copy_staged : !llvm.ptr
    %n = llvm.mlir.constant(40 : i64) : i64
    %status = llvm.call @set_status_global(%msg, %n) : (!llvm.ptr,i64) -> i64
    cf.br ^out(%zero : i64)
  ^memory(%error: i64):
    %err = llvm.call @edit_memory_error(%error) : (i64) -> i64
    cf.br ^out(%err : i64)
  ^bad:
    %m = llvm.mlir.addressof @m_oil_copy_invalid : !llvm.ptr
    %ml = llvm.mlir.constant(37 : i64) : i64
    %st = llvm.call @set_status_global(%m, %ml) : (!llvm.ptr,i64) -> i64
    cf.br ^out(%zero : i64)
  ^out(%r: i64):
    llvm.return %r : i64
  }

  llvm.mlir.global internal @g_oil_yank_inode(0 : i64) : i64
  llvm.mlir.global internal @g_oil_yank_device(0 : i64) : i64

