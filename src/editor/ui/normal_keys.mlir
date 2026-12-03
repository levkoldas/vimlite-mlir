// Normal-mode dispatch
// ---------------------------------------------------------------------------
  llvm.mlir.global internal @g_window_prefix_count(0 : i64) : i64

  llvm.func @normal_key(%k: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c27 = llvm.mlir.constant(27 : i64) : i64
    %c127 = llvm.mlir.constant(127 : i64) : i64
    %m1x = llvm.mlir.constant(-1 : i64) : i64
    %c105 = llvm.mlir.constant(105 : i64) : i64
    %c97 = llvm.mlir.constant(97 : i64) : i64
    %c65 = llvm.mlir.constant(65 : i64) : i64
    %c73 = llvm.mlir.constant(73 : i64) : i64
    %c111 = llvm.mlir.constant(111 : i64) : i64
    %c79 = llvm.mlir.constant(79 : i64) : i64
    %c104 = llvm.mlir.constant(104 : i64) : i64
    %c106 = llvm.mlir.constant(106 : i64) : i64
    %c107 = llvm.mlir.constant(107 : i64) : i64
    %c108 = llvm.mlir.constant(108 : i64) : i64
    %c48 = llvm.mlir.constant(48 : i64) : i64
    %c94 = llvm.mlir.constant(94 : i64) : i64
    %c36 = llvm.mlir.constant(36 : i64) : i64
    %c34 = llvm.mlir.constant(34 : i64) : i64
    %c121 = llvm.mlir.constant(121 : i64) : i64
    %c71 = llvm.mlir.constant(71 : i64) : i64
    %c103 = llvm.mlir.constant(103 : i64) : i64
    %c114 = llvm.mlir.constant(114 : i64) : i64
    %c100 = llvm.mlir.constant(100 : i64) : i64
    %c120 = llvm.mlir.constant(120 : i64) : i64
    %c68 = llvm.mlir.constant(68 : i64) : i64
    %c74 = llvm.mlir.constant(74 : i64) : i64
    %c119 = llvm.mlir.constant(119 : i64) : i64
    %c98 = llvm.mlir.constant(98 : i64) : i64
    %c101 = llvm.mlir.constant(101 : i64) : i64
    %c110 = llvm.mlir.constant(110 : i64) : i64
    %c78 = llvm.mlir.constant(78 : i64) : i64
    %c117 = llvm.mlir.constant(117 : i64) : i64
    %c113 = llvm.mlir.constant(113 : i64) : i64
    %c112 = llvm.mlir.constant(112 : i64) : i64
    %c118 = llvm.mlir.constant(118 : i64) : i64
    %c81 = llvm.mlir.constant(81 : i64) : i64
    %c90 = llvm.mlir.constant(90 : i64) : i64
    %c122 = llvm.mlir.constant(122 : i64) : i64
    %c64 = llvm.mlir.constant(64 : i64) : i64
    %c46 = llvm.mlir.constant(46 : i64) : i64
    %c86 = llvm.mlir.constant(86 : i64) : i64
    %c109 = llvm.mlir.constant(109 : i64) : i64
    %c39 = llvm.mlir.constant(39 : i64) : i64
    %c96 = llvm.mlir.constant(96 : i64) : i64
    %c58 = llvm.mlir.constant(58 : i64) : i64
    %c47 = llvm.mlir.constant(47 : i64) : i64
    %c63 = llvm.mlir.constant(63 : i64) : i64
    %c42 = llvm.mlir.constant(42 : i64) : i64
    %c35 = llvm.mlir.constant(35 : i64) : i64
    %c18 = llvm.mlir.constant(18 : i64) : i64
    %c15o = llvm.mlir.constant(15 : i64) : i64
    %c9i = llvm.mlir.constant(9 : i64) : i64
    %c2 = llvm.mlir.constant(2 : i64) : i64
    %c4 = llvm.mlir.constant(4 : i64) : i64
    %c6 = llvm.mlir.constant(6 : i64) : i64
    %c21 = llvm.mlir.constant(21 : i64) : i64
    %k246 = llvm.mlir.constant(246 : i64) : i64
    %k247 = llvm.mlir.constant(247 : i64) : i64
    %k248 = llvm.mlir.constant(248 : i64) : i64
    %k249 = llvm.mlir.constant(249 : i64) : i64
    %k250 = llvm.mlir.constant(250 : i64) : i64
    %k251 = llvm.mlir.constant(251 : i64) : i64
    %k252 = llvm.mlir.constant(252 : i64) : i64
    %k253 = llvm.mlir.constant(253 : i64) : i64
    %k254 = llvm.mlir.constant(254 : i64) : i64
    %rowsp = llvm.mlir.addressof @g_rows : !llvm.ptr
    %pfp = llvm.mlir.addressof @g_prefix : !llvm.ptr
    %pf = llvm.load %pfp : !llvm.ptr -> i64
    %haspfx = arith.cmpi ne, %pf, %c0 : i64
    %opp = llvm.mlir.addressof @g_op : !llvm.ptr
    %opv = llvm.load %opp : !llvm.ptr -> i64
    %opnz = arith.cmpi ne, %opv, %c0 : i64
    %plain = arith.ori %haspfx, %opnz : i1
    cf.cond_br %plain, ^prefix_or_pending, ^minuschk
  ^prefix_or_pending:
    cf.cond_br %haspfx, ^prefix, ^digitcheck
  ^minuschk:
    %c45 = llvm.mlir.constant(45 : i64) : i64
    %isminus = arith.cmpi eq, %k, %c45 : i64
    cf.cond_br %isminus, ^minus, ^digitcheck
  ^minus:
    llvm.call @reg_clear_selection() : () -> ()
    %ffp = llvm.mlir.addressof @g_oil_file_from_oil : !llvm.ptr
    %ff = llvm.load %ffp : !llvm.ptr -> i64
    %fromoil = arith.cmpi ne, %ff, %c0 : i64
    cf.cond_br %fromoil, ^backoil, ^parentopen
  ^backoil:
    %ld = llvm.call @oil_return_to_listing() : () -> i64
    llvm.return %c0 : i64
  ^parentopen:
    %od = llvm.call @oil_open_default() : () -> i64
    llvm.return %c0 : i64
  ^opkey:
    %opr = llvm.call @op_pending_key(%k) : (i64) -> i64
    llvm.return %opr : i64
  ^digitcheck:
    %d0 = llvm.mlir.constant(48 : i64) : i64
    %d9 = llvm.mlir.constant(57 : i64) : i64
    %ge = arith.cmpi uge, %k, %d0 : i64
    %le = arith.cmpi ule, %k, %d9 : i64
    %digit = arith.andi %ge, %le : i1
    cf.cond_br %digit, ^digitbody, ^postdigit
  ^digitbody:
    %cntslot = llvm.mlir.addressof @g_count : !llvm.ptr
    %count = llvm.load %cntslot : !llvm.ptr -> i64
    %has = arith.cmpi ne, %count, %c0 : i64
    %nonzero = arith.cmpi ne, %k, %d0 : i64
    %accumulate = arith.ori %has, %nonzero : i1
    cf.cond_br %accumulate, ^adddigit(%cntslot, %count, %d0 : !llvm.ptr, i64, i64), ^postdigit
  ^adddigit(%digit_slot: !llvm.ptr, %previous_count: i64, %ascii_zero: i64):
    %ten = llvm.mlir.constant(10 : i64) : i64
    %mul = arith.muli %previous_count, %ten : i64
    %dv = arith.subi %k, %ascii_zero : i64
    %nv = arith.addi %mul, %dv : i64
    // Keep decimal accumulation in range without limiting absolute line jumps.
    %count_limit = llvm.mlir.constant(999999999999999999 : i64) : i64
    %bounded = arith.minui %nv, %count_limit : i64
    llvm.store %bounded, %digit_slot : i64, !llvm.ptr
    llvm.return %c0 : i64
  ^postdigit:
    cf.cond_br %opnz, ^opkey, ^pfxorig
  ^pfxorig:
    %countp = llvm.mlir.addressof @g_count : !llvm.ptr
    %cnt = llvm.call @reg_finish_count(%countp) : (!llvm.ptr) -> i64
    %hascnt = arith.cmpi ne, %cnt, %c0 : i64
    cf.cond_br %hascnt, ^counted, ^pfpcheck
  ^counted:
    %isGkey = arith.cmpi eq, %k, %c71 : i64
    cf.cond_br %isGkey, ^lastline, ^kindcheck
  ^kindcheck:
    %kind = llvm.call @motion_kind(%k) : (i64) -> i64
    %valid = arith.cmpi ne, %kind, %c0 : i64
    cf.cond_br %valid, ^countedmotion, ^pfpcheck
  ^countedmotion:
    %mc = llvm.call @motion_apply(%cnt, %kind) : (i64, i64) -> i64
    cf.br ^done
  ^pfpcheck:
    cf.br ^dispatch
  ^prefix:
    %gpfx = arith.cmpi eq, %pf, %c103 : i64
    %mpfx = arith.cmpi eq, %pf, %c109 : i64
    %apfx = arith.cmpi eq, %pf, %c39 : i64
    %bpfx = arith.cmpi eq, %pf, %c96 : i64
    %quotepfx = arith.cmpi eq, %pf, %c34 : i64
    %zpfx = arith.cmpi eq, %pf, %c122 : i64
    llvm.store %c0, %pfp : i64, !llvm.ptr
    cf.cond_br %gpfx, ^pfx_g, ^check_m
  ^check_m:
    cf.cond_br %mpfx, ^pfx_m, ^check_a
  ^check_a:
    cf.cond_br %apfx, ^pfx_a, ^check_b
  ^check_b:
    cf.cond_br %bpfx, ^pfx_b, ^check_quote
  ^check_quote:
    cf.cond_br %quotepfx, ^pfx_quote, ^check_z
  ^check_z:
    %c23pw = llvm.mlir.constant(23 : i64) : i64
    %wpfx = arith.cmpi eq, %pf, %c23pw : i64
    cf.cond_br %zpfx, ^pfx_z, ^check_w
  ^check_w:
    cf.cond_br %wpfx, ^pfx_w, ^done
  ^pfx_w:
    %w_zero = llvm.mlir.constant(48 : i64) : i64
    %w_digit = arith.subi %k, %w_zero : i64
    %ten_digits = llvm.mlir.constant(10 : i64) : i64
    %w_numeric = arith.cmpi ult, %w_digit, %ten_digits : i64
    %w_countp = llvm.mlir.addressof @g_count : !llvm.ptr
    %w_count = llvm.load %w_countp : !llvm.ptr -> i64
    %w_has_tail = arith.cmpi ne, %w_count, %c0 : i64
    %w_nonzero = arith.cmpi ne, %w_digit, %c0 : i64
    %w_started = arith.ori %w_has_tail, %w_nonzero : i1
    %w_accumulate = arith.andi %w_numeric, %w_started : i1
    cf.cond_br %w_accumulate, ^w_add_digit, ^w_dispatch
  ^w_add_digit:
    llvm.store %pf, %pfp : i64, !llvm.ptr
    cf.br ^adddigit(%w_countp, %w_count, %w_zero : !llvm.ptr, i64, i64)
  ^w_dispatch:
    %wk_h = llvm.mlir.constant(104 : i64) : i64
    %wk_j = llvm.mlir.constant(106 : i64) : i64
    %wk_k = llvm.mlir.constant(107 : i64) : i64
    %wk_l = llvm.mlir.constant(108 : i64) : i64
    %wk_w = llvm.mlir.constant(119 : i64) : i64
    %wk_W = llvm.mlir.constant(87 : i64) : i64
    %wk_s = llvm.mlir.constant(115 : i64) : i64
    %wk_v = llvm.mlir.constant(118 : i64) : i64
    %wk_q = llvm.mlir.constant(113 : i64) : i64
    %wk_c = llvm.mlir.constant(99 : i64) : i64
    %wk_o = llvm.mlir.constant(111 : i64) : i64
    %wk_cw = llvm.mlir.constant(23 : i64) : i64
    %ish = arith.cmpi eq, %k, %wk_h : i64
    cf.cond_br %ish, ^w_left, ^w_chkj
  ^w_left:
    %wl = llvm.call @win_move_dir(%c0) : (i64) -> i64
    cf.br ^done
  ^w_chkj:
    %isj = arith.cmpi eq, %k, %wk_j : i64
    cf.cond_br %isj, ^w_down, ^w_chkk
  ^w_down:
    %wd = llvm.call @win_move_dir(%c1) : (i64) -> i64
    cf.br ^done
  ^w_chkk:
    %isk = arith.cmpi eq, %k, %wk_k : i64
    cf.cond_br %isk, ^w_up, ^w_chkl
  ^w_up:
    %wu = llvm.call @win_move_dir(%c2) : (i64) -> i64
    cf.br ^done
  ^w_chkl:
    %isl = arith.cmpi eq, %k, %wk_l : i64
    cf.cond_br %isl, ^w_right, ^w_chkw
  ^w_right:
    %c3w = llvm.mlir.constant(3 : i64) : i64
    %wr = llvm.call @win_move_dir(%c3w) : (i64) -> i64
    cf.br ^done
  ^w_chkw:
    %isw1 = arith.cmpi eq, %k, %wk_w : i64
    %isw2 = arith.cmpi eq, %k, %wk_cw : i64
    %isw = arith.ori %isw1, %isw2 : i1
    cf.cond_br %isw, ^w_next, ^w_chkW
  ^w_next:
    cf.br ^w_cycle(%c1 : i64)
  ^w_chkW:
    %isW = arith.cmpi eq, %k, %wk_W : i64
    cf.cond_br %isW, ^w_prev, ^w_chk_edge
  ^w_prev:
    cf.br ^w_cycle(%m1x : i64)
  ^w_cycle(%cycle_direction: i64):
    %leadingp = llvm.mlir.addressof @g_window_prefix_count : !llvm.ptr
    %leading = llvm.load %leadingp : !llvm.ptr -> i64
    %has_leading = arith.cmpi ne, %leading, %c0 : i64
    %both_counts = arith.andi %has_leading, %w_has_tail : i1
    cf.cond_br %both_counts, ^w_multiply, ^w_single
  ^w_multiply:
    // An ordinal over the window limit already selects the last pane.
    %limit = llvm.mlir.constant(64 : i64) : i64
    %first_factor = arith.minui %leading, %limit : i64
    %second_factor = arith.minui %w_count, %limit : i64
    %product = arith.muli %first_factor, %second_factor : i64
    cf.br ^w_focus(%product : i64)
  ^w_single:
    %single = arith.ori %leading, %w_count : i64
    cf.br ^w_focus(%single : i64)
  ^w_focus(%ordinal: i64):
    %wp = llvm.call @win_cycle(%cycle_direction, %ordinal) : (i64, i64) -> i64
    cf.br ^done
  ^w_chk_edge:
    %wk_t = llvm.mlir.constant(116 : i64) : i64
    %wk_b = llvm.mlir.constant(98 : i64) : i64
    %wk_ct = llvm.mlir.constant(20 : i64) : i64
    %wk_cb = llvm.mlir.constant(2 : i64) : i64
    %top_plain = arith.cmpi eq, %k, %wk_t : i64
    %top_control = arith.cmpi eq, %k, %wk_ct : i64
    %bottom_plain = arith.cmpi eq, %k, %wk_b : i64
    %bottom_control = arith.cmpi eq, %k, %wk_cb : i64
    %is_top = arith.ori %top_plain, %top_control : i1
    %is_bottom = arith.ori %bottom_plain, %bottom_control : i1
    %is_edge = arith.ori %is_top, %is_bottom : i1
    cf.cond_br %is_edge, ^w_edge, ^w_chks
  ^w_edge:
    llvm.call @win_focus_edge(%is_bottom) : (i1) -> ()
    cf.br ^done
  ^w_chks:
    %iss = arith.cmpi eq, %k, %wk_s : i64
    cf.cond_br %iss, ^w_hspl, ^w_chkv
  ^w_hspl:
    %whs = llvm.call @win_split(%c2, %c0, %c0) : (i64, i64, i64) -> i64
    cf.br ^done
  ^w_chkv:
    %isv = arith.cmpi eq, %k, %wk_v : i64
    cf.cond_br %isv, ^w_vspl, ^w_chkq
  ^w_vspl:
    %wvs = llvm.call @win_split(%c1, %c0, %c0) : (i64, i64, i64) -> i64
    cf.br ^done
  ^w_chkq:
    %isq = arith.cmpi eq, %k, %wk_q : i64
    cf.cond_br %isq, ^w_quit, ^w_chkc
  ^w_quit:
    %wq = llvm.call @ex_quit(%c0) : (i64) -> i64
    cf.br ^done
  ^w_chkc:
    %isc = arith.cmpi eq, %k, %wk_c : i64
    cf.cond_br %isc, ^w_close, ^w_chko
  ^w_close:
    %wcl = llvm.call @win_close(%c0) : (i64) -> i64
    cf.br ^done
  ^w_chko:
    %iswo = arith.cmpi eq, %k, %wk_o : i64
    cf.cond_br %iswo, ^w_only, ^done
  ^w_only:
    %won = llvm.call @win_only(%c0) : (i64) -> i64
    cf.br ^done
  ^pfx_z:
    %zkf = llvm.mlir.constant(102 : i64) : i64
    %zko = llvm.mlir.constant(111 : i64) : i64
    %zkc = llvm.mlir.constant(99 : i64) : i64
    %zkM = llvm.mlir.constant(77 : i64) : i64
    %zkR = llvm.mlir.constant(82 : i64) : i64
    %zkX = llvm.mlir.constant(88 : i64) : i64
    %zka = llvm.mlir.constant(97 : i64) : i64
    %zkE = llvm.mlir.constant(69 : i64) : i64
    %isf = arith.cmpi eq, %k, %zkf : i64
    %iscf = arith.cmpi eq, %k, %zkc : i64
    %isM = arith.cmpi eq, %k, %zkM : i64
    %isR = arith.cmpi eq, %k, %zkR : i64
    %isX = arith.cmpi eq, %k, %zkX : i64
    %iso = arith.cmpi eq, %k, %zko : i64
    %isa_fold = arith.cmpi eq, %k, %zka : i64
    %fcreate_open = arith.ori %isf, %iso : i1
    %fnew = arith.ori %fcreate_open, %isa_fold : i1
    %fall = arith.ori %isM, %isR : i1
    %fall2 = arith.ori %fall, %isX : i1
    %fany = arith.ori %fnew, %fall2 : i1
    %fany2 = arith.ori %fany, %iscf : i1
    %isE = arith.cmpi eq, %k, %zkE : i64
    cf.cond_br %isE, ^foldclear, ^foldcheck
  ^foldclear:
    llvm.call @fold_clear() : () -> ()
    cf.br ^done
  ^foldcheck:
    %fold_delete_one = arith.cmpi eq, %k, %c100 : i64
    %fold_delete_tree = arith.cmpi eq, %k, %c68 : i64
    %fold_delete = arith.ori %fold_delete_one, %fold_delete_tree : i1
    cf.cond_br %fold_delete, ^delete_fold, ^fold_dispatch
  ^delete_fold:
    %fold_posp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %fold_pos = llvm.load %fold_posp : !llvm.ptr -> i64
    %delete_line = llvm.call @current_line(%fold_pos) : (i64) -> i64
    llvm.call @fold_delete_at(%delete_line, %fold_delete_tree) : (i64,i1) -> ()
    cf.br ^done
  ^fold_dispatch:
    cf.cond_br %fany2, ^foldcmd, ^zquitcheck
  ^foldcmd:
    cf.cond_br %isX, ^foldrecompute, ^foldnewcheck
  ^foldrecompute:
    llvm.call @fold_recompute() : () -> ()
    cf.br ^done
  ^foldnewcheck:
    cf.cond_br %isf, ^foldnew, ^foldtoggle
  ^foldnew:
    %cpf = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %curf = llvm.load %cpf : !llvm.ptr -> i64
    %lnf = llvm.call @current_line(%curf) : (i64) -> i64
    %cntf = llvm.mlir.addressof @g_count : !llvm.ptr
    %nvf = llvm.load %cntf : !llvm.ptr -> i64
    %cnt1 = llvm.call @clamp_count(%nvf) : (i64) -> i64
    %endf = arith.addi %lnf, %cnt1 : i64
    %endx = arith.subi %endf, %c1 : i64
    llvm.call @fold_add(%lnf, %endx) : (i64, i64) -> ()
    %folded_cursor = llvm.call @fold_snap_cursor() : () -> i64
    cf.br ^done
  ^foldtoggle:
    cf.cond_br %fall, ^foldall, ^foldone
  ^foldall:
    %closed = arith.select %isM, %c1, %c0 : i64
    llvm.call @fold_all(%closed) : (i64) -> ()
    %all_cursor = llvm.call @fold_snap_cursor() : () -> i64
    cf.br ^done
  ^foldone:
    %cur_slot = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %fold_cursor = llvm.load %cur_slot : !llvm.ptr -> i64
    %fold_line = llvm.call @current_line(%fold_cursor) : (i64) -> i64
    cf.cond_br %isa_fold, ^foldtoggle_one, ^foldset(%iscf : i1)
  ^foldtoggle_one:
    %closed_end = llvm.call @fold_closed_end(%fold_line) : (i64) -> i64
    %want_close = arith.cmpi eq, %closed_end, %fold_line : i64
    cf.br ^foldset(%want_close : i1)
  ^foldset(%close_fold: i1):
    llvm.call @fold_set_at(%fold_line, %close_fold) : (i64, i1) -> ()
    %one_cursor = llvm.call @fold_snap_cursor() : () -> i64
    cf.br ^done
  ^zquitcheck:
    %zkz = llvm.mlir.constant(122 : i64) : i64
    %zkt = llvm.mlir.constant(116 : i64) : i64
    %zkb = llvm.mlir.constant(98 : i64) : i64
    %iszz = arith.cmpi eq, %k, %zkz : i64
    %iszt = arith.cmpi eq, %k, %zkt : i64
    %iszb = arith.cmpi eq, %k, %zkb : i64
    %zsc1 = arith.ori %iszz, %iszt : i1
    %zsc = arith.ori %zsc1, %iszb : i1
    cf.cond_br %zsc, ^zscroll(%iszt, %iszb : i1, i1), ^zquitcheck2
  ^zscroll(%szt: i1, %szb: i1):
    %sv1 = arith.select %szt, %c1, %c0 : i64
    %sv2 = arith.select %szb, %c2, %sv1 : i64
    %svr = llvm.call @scroll_view(%sv2) : (i64) -> i64
    cf.br ^done
  ^zquitcheck2:
    %zZ = arith.cmpi eq, %k, %c90 : i64
    cf.cond_br %zZ, ^savequit, ^checkzq
  ^checkzq:
    %zQ = arith.cmpi eq, %k, %c81 : i64
    cf.cond_br %zQ, ^forcezquit, ^done
  ^savequit:
    %if_dirty = llvm.mlir.constant(false) : i1
    %sq = llvm.call @ex_write_quit(%if_dirty, %if_dirty) : (i1,i1) -> i64
    cf.br ^finish(%sq : i64)
  ^forcezquit:
    %zq = llvm.call @ex_quit(%c1) : (i64) -> i64
    cf.br ^done
  ^pfx_quote:
    %register_cancelled = arith.cmpi eq, %k, %c27 : i64
    cf.cond_br %register_cancelled, ^done, ^register_name
  ^register_name:
    llvm.call @reg_set_name(%k) : (i64) -> ()
    cf.br ^donekeep
  ^pfx_g:
    %gg = arith.cmpi eq, %k, %c103 : i64
    cf.cond_br %gg, ^firstline, ^g_search_check
  ^g_search_check:
    %gstar = arith.cmpi eq, %k, %c42 : i64
    %ghash = arith.cmpi eq, %k, %c35 : i64
    %g_search = arith.ori %gstar, %ghash : i1
    cf.cond_br %g_search, ^g_substring, ^checkgd
  ^g_substring:
    %direction = arith.extui %ghash : i1 to i64
    %substring = arith.constant false
    %word_search = llvm.call @search_word(%direction, %substring) : (i64,i1) -> i64
    cf.br ^finish(%word_search : i64)
^checkgd:
  %isgd = arith.cmpi eq, %k, %c100 : i64
  cf.cond_br %isgd, ^lsp_def, ^pfx_gt
^lsp_def:
  %dgp = llvm.mlir.addressof @s_def_kind : !llvm.ptr
  %dgi = llvm.ptrtoint %dgp : !llvm.ptr to i64
  %dr = llvm.call @lsp_request(%dgi) : (i64) -> i64
  cf.br ^done
  ^pfx_gt:
    %c116n = llvm.mlir.constant(116 : i64) : i64
    %c84n = llvm.mlir.constant(84 : i64) : i64
    %isgt = arith.cmpi eq, %k, %c116n : i64
    cf.cond_br %isgt, ^tabnextn, ^pfx_gT
  ^tabnextn:
    %gtcp = llvm.mlir.addressof @g_count : !llvm.ptr
    %gtc = llvm.load %gtcp : !llvm.ptr -> i64
    %gthas = arith.cmpi ne, %gtc, %c0 : i64
    cf.cond_br %gthas, ^tabgoton(%gtc : i64), ^tabcyc1
  ^tabgoton(%tnr: i64):
    %tgn = llvm.call @tab_goto(%tnr) : (i64) -> i64
    cf.br ^done
  ^tabcyc1:
    %tnn = llvm.call @tab_cycle(%c1) : (i64) -> i64
    cf.br ^done
  ^pfx_gT:
    %isgT = arith.cmpi eq, %k, %c84n : i64
    cf.cond_br %isgT, ^tabprevn, ^pfx_g_more
  ^tabprevn:
    %gt_prev_countp = llvm.mlir.addressof @g_count : !llvm.ptr
    %gt_prev_count = llvm.load %gt_prev_countp : !llvm.ptr -> i64
    %gt_prev_steps = arith.maxui %gt_prev_count, %c1 : i64
    %gt_prev_delta = arith.subi %c0, %gt_prev_steps : i64
    %tpn = llvm.call @tab_cycle(%gt_prev_delta) : (i64) -> i64
    cf.br ^done
  ^pfx_g_more:
    %gk_J = llvm.mlir.constant(74 : i64) : i64
    %gk_tilde = llvm.mlir.constant(126 : i64) : i64
    %gk_u = llvm.mlir.constant(117 : i64) : i64
    %gk_U = llvm.mlir.constant(85 : i64) : i64
    %g_motion = llvm.call @g_motion_kind(%k) : (i64) -> i64
    %is_motion = arith.cmpi ne, %g_motion, %c0 : i64
    cf.cond_br %is_motion, ^g_move, ^g_chkJ
  ^g_move:
    %gmcp = llvm.mlir.addressof @g_count : !llvm.ptr
    %gmc = llvm.load %gmcp : !llvm.ptr -> i64
    %gm = llvm.call @motion_apply(%gmc, %g_motion) : (i64,i64) -> i64
    cf.br ^done
  ^g_chkJ:
    %isgJ = arith.cmpi eq, %k, %gk_J : i64
    cf.cond_br %isgJ, ^do_gJ, ^g_chkcase
  ^do_gJ:
    %gjcp = llvm.mlir.addressof @g_count : !llvm.ptr
    %gjc = llvm.load %gjcp : !llvm.ptr -> i64
    %gj_r = llvm.call @join_lines(%gjc, %c0) : (i64, i64) -> i64
    cf.br ^finish(%gj_r : i64)
  ^g_chkcase:
    %isgtil = arith.cmpi eq, %k, %gk_tilde : i64
    %isglow = arith.cmpi eq, %k, %gk_u : i64
    %isgup = arith.cmpi eq, %k, %gk_U : i64
    %gca1 = arith.ori %isgtil, %isglow : i1
    %gca = arith.ori %gca1, %isgup : i1
    cf.cond_br %gca, ^start_caseop(%isglow, %isgup : i1, i1), ^done
  ^start_caseop(%sclow: i1, %scup: i1):
    %c7op = llvm.mlir.constant(7 : i64) : i64
    %c8op = llvm.mlir.constant(8 : i64) : i64
    %c9op = llvm.mlir.constant(9 : i64) : i64
    %co1 = arith.select %sclow, %c8op, %c7op : i64
    %co2 = arith.select %scup, %c9op, %co1 : i64
    llvm.call @operator_begin(%co2) : (i64) -> ()
    cf.br ^donekeep
  ^pfx_m:
    %ms = llvm.call @mark_set(%k) : (i64) -> i64
    cf.br ^finish(%ms : i64)
  ^pfx_a:
    cf.br ^follow_mark(%c1 : i64)
  ^pfx_b:
    cf.br ^follow_mark(%c0 : i64)
  ^follow_mark(%linewise: i64):
    %mark_cancelled = arith.cmpi eq, %k, %c27 : i64
    cf.cond_br %mark_cancelled, ^done, ^mark_motion
  ^mark_motion:
    %mj = llvm.call @mark_jump(%k, %linewise) : (i64, i64) -> i64
    cf.br ^finish(%mj : i64)

  ^dispatch:
    %c99 = llvm.mlir.constant(99 : i64) : i64
    %c3 = llvm.mlir.constant(3 : i64) : i64
    %c5op = llvm.mlir.constant(5 : i64) : i64
    %gtk = llvm.mlir.constant(62 : i64) : i64
    %ltk = llvm.mlir.constant(60 : i64) : i64
    %eqk = llvm.mlir.constant(61 : i64) : i64
    %opd = arith.cmpi eq, %k, %c100 : i64
    %opy = arith.cmpi eq, %k, %c121 : i64
    %opc = arith.cmpi eq, %k, %c99 : i64
    %opgt = arith.cmpi eq, %k, %gtk : i64
    %oplt = arith.cmpi eq, %k, %ltk : i64
    %opeq = arith.cmpi eq, %k, %eqk : i64
    %opany1 = arith.ori %opd, %opy : i1
    %opany2 = arith.ori %opany1, %opc : i1
    %opany3 = arith.ori %opgt, %oplt : i1
    %opany4 = arith.ori %opany3, %opeq : i1
    %opany = arith.ori %opany2, %opany4 : i1
    cf.cond_br %opany, ^startop, ^findchecks
  ^startop:
    %opval = arith.select %opd, %c1, %c0 : i64
    %opval2 = arith.select %opy, %c2, %opval : i64
    %opval3 = arith.select %opc, %c3, %opval2 : i64
    %opval4 = arith.select %opgt, %c4, %opval3 : i64
    %opval5 = arith.select %oplt, %c5op, %opval4 : i64
    %opval6 = arith.select %opeq, %c6, %opval5 : i64
    llvm.call @operator_begin(%opval6) : (i64) -> ()
    cf.br ^donekeep
  ^findchecks:
    %fk = llvm.mlir.constant(102 : i64) : i64
    %fK = llvm.mlir.constant(70 : i64) : i64
    %tk = llvm.mlir.constant(116 : i64) : i64
    %tK = llvm.mlir.constant(84 : i64) : i64
    %comma = llvm.mlir.constant(44 : i64) : i64
    %semi = llvm.mlir.constant(59 : i64) : i64
    %f1 = arith.cmpi eq, %k, %fk : i64
    %f2 = arith.cmpi eq, %k, %fK : i64
    %t1 = arith.cmpi eq, %k, %tk : i64
    %t2 = arith.cmpi eq, %k, %tK : i64
    %cm = arith.cmpi eq, %k, %comma : i64
    %sm = arith.cmpi eq, %k, %semi : i64
    %fa = arith.ori %f1, %f2 : i1
    %tb = arith.ori %t1, %t2 : i1
    %fc = arith.ori %fa, %tb : i1
    %rep = arith.ori %cm, %sm : i1
    %findany = arith.ori %fc, %rep : i1
    cf.cond_br %findany, ^findkey, ^d1
  ^findkey:
    cf.cond_br %sm, ^repeatfwd, ^findcomma
  ^findcomma:
    cf.cond_br %cm, ^findback, ^findnew
  ^repeatfwd:
    %rf = llvm.call @find_repeat(%c0) : (i64) -> i64
    cf.br ^find_result(%rf : i64)
  ^findback:
    %rb = llvm.call @find_repeat(%c1) : (i64) -> i64
    cf.br ^find_result(%rb : i64)
  ^findnew:
    %cntp2 = llvm.mlir.addressof @g_count : !llvm.ptr
    %cnt2 = llvm.load %cntp2 : !llvm.ptr -> i64
    %cntn = llvm.call @clamp_count(%cnt2) : (i64) -> i64
    %fmx = llvm.call @find_motion(%k, %cntn) : (i64, i64) -> i64
    cf.br ^find_result(%fmx : i64)
  ^find_result(%found: i64):
    %find_status = arith.minsi %found, %c0 : i64
    cf.br ^finish(%find_status : i64)
  ^d1:
    %ci = arith.cmpi eq, %k, %c105 : i64
    cf.cond_br %ci, ^insert_i, ^d1a
  ^d1a:
    %ca = arith.cmpi eq, %k, %c97 : i64
    cf.cond_br %ca, ^positioned_insert, ^d2
  ^d2:
    %cA = arith.cmpi eq, %k, %c65 : i64
    cf.cond_br %cA, ^positioned_insert, ^dK
  ^dK:
    %c75n = llvm.mlir.constant(75 : i64) : i64
    %isK = arith.cmpi eq, %k, %c75n : i64
    cf.cond_br %isK, ^lsp_hover, ^f9check
  ^f9check:
    %c255n = llvm.mlir.constant(255 : i64) : i64
    %isF9 = arith.cmpi eq, %k, %c255n : i64
    cf.cond_br %isF9, ^lsp_comp, ^d3
  ^lsp_comp:
    %cgp = llvm.mlir.addressof @s_comp_kind : !llvm.ptr
    %cgi = llvm.ptrtoint %cgp : !llvm.ptr to i64
    %cr3 = llvm.call @lsp_request(%cgi) : (i64) -> i64
    cf.br ^done
  ^lsp_hover:
    %hgp = llvm.mlir.addressof @s_hover_kind : !llvm.ptr
    %hgi = llvm.ptrtoint %hgp : !llvm.ptr to i64
    %hr = llvm.call @lsp_request(%hgi) : (i64) -> i64
    cf.br ^done
  ^d3:
    %cI = arith.cmpi eq, %k, %c73 : i64
    cf.cond_br %cI, ^positioned_insert, ^d4
  ^d4:
    %co = arith.cmpi eq, %k, %c111 : i64
    cf.cond_br %co, ^open_o, ^d5
  ^d5:
    %cO = arith.cmpi eq, %k, %c79 : i64
    cf.cond_br %cO, ^open_O, ^d6
  ^d6:
    %ch = arith.cmpi eq, %k, %c104 : i64
    %cl = arith.cmpi eq, %k, %k251 : i64
    %chl = arith.ori %ch, %cl : i1
    cf.cond_br %chl, ^left, ^d7
  ^d7:
    %cj = arith.cmpi eq, %k, %c106 : i64
    %cd = arith.cmpi eq, %k, %k249 : i64
    %cjd = arith.ori %cj, %cd : i1
    cf.cond_br %cjd, ^down, ^d8
  ^d8:
    %ck = arith.cmpi eq, %k, %c107 : i64
    %cu = arith.cmpi eq, %k, %k248 : i64
    %cku = arith.ori %ck, %cu : i1
    cf.cond_br %cku, ^up, ^d9
  ^d9:
    %clr = arith.cmpi eq, %k, %c108 : i64
    %right_arrow = arith.cmpi eq, %k, %k250 : i64
    %right_key = arith.ori %clr, %right_arrow : i1
    cf.cond_br %right_key, ^right, ^d10
  ^d10:
    %c0k = arith.cmpi eq, %k, %c48 : i64
    %chm = arith.cmpi eq, %k, %k252 : i64
    %c0h = arith.ori %c0k, %chm : i1
    cf.cond_br %c0h, ^linestart, ^d11
  ^d11:
    %ccaret = arith.cmpi eq, %k, %c94 : i64
    cf.cond_br %ccaret, ^nonblank, ^d12
  ^d12:
    %cdollar = arith.cmpi eq, %k, %c36 : i64
    %cend = arith.cmpi eq, %k, %k253 : i64
    %cde = arith.ori %cdollar, %cend : i1
    cf.cond_br %cde, ^lineend, ^d13
  ^d13:
    %cG = arith.cmpi eq, %k, %c71 : i64
    cf.cond_br %cG, ^lastline, ^d14
  ^d14:
    %zK = arith.cmpi eq, %k, %c90 : i64
    %zK2 = arith.cmpi eq, %k, %c122 : i64
    %zany = arith.ori %zK, %zK2 : i1
    cf.cond_br %zany, ^setprefix_z, ^d14quote
  ^d14quote:
    %quoteK = arith.cmpi eq, %k, %c34 : i64
    cf.cond_br %quoteK, ^setprefix_quote, ^d14q2
  ^d14q2:
    %cqK = arith.cmpi eq, %k, %c113 : i64
    cf.cond_br %cqK, ^begin_macro, ^d14Qreplay
  ^d14Qreplay:
    %cQK = arith.cmpi eq, %k, %c81 : i64
    cf.cond_br %cQK, ^replay_last_macro, ^d14q
  ^replay_last_macro:
    llvm.call @reg_clear_selection() : () -> ()
    %rlm = llvm.call @macro_replay_recorded() : () -> i64
    cf.br ^finish(%rlm : i64)
  ^d14q:
    %cAT = arith.cmpi eq, %k, %c64 : i64
    cf.cond_br %cAT, ^play_macro, ^d14m
  ^d14m:
    %cmk = arith.cmpi eq, %k, %c109 : i64
    cf.cond_br %cmk, ^setprefix_m, ^d14a
  ^d14a:
    %cqa = arith.cmpi eq, %k, %c39 : i64
    cf.cond_br %cqa, ^setprefix_a, ^d14b
  ^d14b:
    %cqb = arith.cmpi eq, %k, %c96 : i64
    cf.cond_br %cqb, ^setprefix_b, ^d14c
  ^d14c:
    %cg = arith.cmpi eq, %k, %c103 : i64
    cf.cond_br %cg, ^setprefix_g, ^d15
  ^d15:
    %cr2 = arith.cmpi eq, %k, %c114 : i64
    cf.cond_br %cr2, ^replace_once, ^d17
  ^d17:
    %cx = arith.cmpi eq, %k, %c120 : i64
    %cdel = arith.cmpi eq, %k, %k254 : i64
    %cbs = arith.cmpi eq, %k, %c127 : i64
    %cbs2 = arith.cmpi eq, %k, %c8 : i64
    %x1 = arith.ori %cx, %cdel : i1
    %x2 = arith.ori %cbs, %cbs2 : i1
    %xall = arith.ori %x1, %x2 : i1
    cf.cond_br %xall, ^delchar, ^d18
  ^d18:
    %cD = arith.cmpi eq, %k, %c68 : i64
    cf.cond_br %cD, ^deleol, ^d19
  ^d19:
    %cJ = arith.cmpi eq, %k, %c74 : i64
    cf.cond_br %cJ, ^join, ^d20
  ^d20:
    %cw = arith.cmpi eq, %k, %c119 : i64
    cf.cond_br %cw, ^wordfwd, ^d21
  ^d21:
    %cb = arith.cmpi eq, %k, %c98 : i64
    cf.cond_br %cb, ^wordback, ^d22
  ^d22:
    %ce = arith.cmpi eq, %k, %c101 : i64
    cf.cond_br %ce, ^wordend, ^d23
  ^d23:
    %cn = arith.cmpi eq, %k, %c110 : i64
    cf.cond_br %cn, ^snext, ^d24
  ^d24:
    %cN = arith.cmpi eq, %k, %c78 : i64
    cf.cond_br %cN, ^sprev, ^d25
  ^d25:
    %cOj = arith.cmpi eq, %k, %c15o : i64
    cf.cond_br %cOj, ^jumpolder, ^d25a
  ^d25a:
    %cIj = arith.cmpi eq, %k, %c9i : i64
    cf.cond_br %cIj, ^jumpnewer, ^d25b
  ^d25b:
    %cR = arith.cmpi eq, %k, %c18 : i64
    cf.cond_br %cR, ^redo, ^d26
  ^d26:
    %cu2 = arith.cmpi eq, %k, %c117 : i64
    cf.cond_br %cu2, ^undo, ^d27
  ^d27:
    %cB = arith.cmpi eq, %k, %c2 : i64
    %cpu = arith.cmpi eq, %k, %k246 : i64
    %cBu = arith.ori %cB, %cpu : i1
    cf.cond_br %cBu, ^pageup, ^d28
  ^d28:
    %cF = arith.cmpi eq, %k, %c6 : i64
    %cpd = arith.cmpi eq, %k, %k247 : i64
    %cFd = arith.ori %cF, %cpd : i1
    cf.cond_br %cFd, ^pagedown, ^d29
  ^d29:
    %cD2 = arith.cmpi eq, %k, %c4 : i64
    cf.cond_br %cD2, ^halfdown, ^d30
  ^d30:
    %cU = arith.cmpi eq, %k, %c21 : i64
    cf.cond_br %cU, ^halfup, ^d31
  ^d31:
    %ccol = arith.cmpi eq, %k, %c58 : i64
    cf.cond_br %ccol, ^command, ^d32
  ^d32:
    %cslash = arith.cmpi eq, %k, %c47 : i64
    cf.cond_br %cslash, ^searchfwd, ^d33
  ^d33:
    %cqm = arith.cmpi eq, %k, %c63 : i64
    cf.cond_br %cqm, ^searchback, ^starcheck
  ^starcheck:
    %cstar = arith.cmpi eq, %k, %c42 : i64
    cf.cond_br %cstar, ^searchwordfwd, ^d34a
  ^d34a:
    %chash = arith.cmpi eq, %k, %c35 : i64
    cf.cond_br %chash, ^searchwordback, ^d34
  ^d34:
    %cdot = arith.cmpi eq, %k, %c46 : i64
    cf.cond_br %cdot, ^dotrepeat, ^vcheck
  ^vcheck:
    %cvblock = llvm.mlir.constant(22 : i64) : i64
    %isvb = arith.cmpi eq, %k, %cvblock : i64
    cf.cond_br %isvb, ^visualblock, ^vcheck2
  ^vcheck2:
    %cv = arith.cmpi eq, %k, %c118 : i64
    cf.cond_br %cv, ^visual, ^vlinecheck
  ^vlinecheck:
    %cvl = arith.cmpi eq, %k, %c86 : i64
    cf.cond_br %cvl, ^visualline, ^pcheck
  ^pcheck:
    %cp = arith.cmpi eq, %k, %c112 : i64
    cf.cond_br %cp, ^paste, ^ctrlwcheck
  ^ctrlwcheck:
    %c23w = llvm.mlir.constant(23 : i64) : i64
    %iscw = arith.cmpi eq, %k, %c23w : i64
    cf.cond_br %iscw, ^setprefix_w, ^ctrl6check
  ^ctrl6check:
    %c30a = llvm.mlir.constant(30 : i64) : i64
    %isc6 = arith.cmpi eq, %k, %c30a : i64
    cf.cond_br %isc6, ^altbuf, ^extra_normal
  ^extra_normal:
    %kX = llvm.mlir.constant(88 : i64) : i64
    %ks = llvm.mlir.constant(115 : i64) : i64
    %kS = llvm.mlir.constant(83 : i64) : i64
    %kC = llvm.mlir.constant(67 : i64) : i64
    %kY = llvm.mlir.constant(89 : i64) : i64
    %kP = llvm.mlir.constant(80 : i64) : i64
    %ktil = llvm.mlir.constant(126 : i64) : i64
    %kR = llvm.mlir.constant(82 : i64) : i64
    %kCA = llvm.mlir.constant(1 : i64) : i64
    %kCX = llvm.mlir.constant(24 : i64) : i64
    %kCE = llvm.mlir.constant(5 : i64) : i64
    %kCY = llvm.mlir.constant(25 : i64) : i64
    %kCG = llvm.mlir.constant(7 : i64) : i64
    %eX = arith.cmpi eq, %k, %kX : i64
    cf.cond_br %eX, ^do_X, ^en_s
  ^do_X:
    %rx = llvm.call @delete_char_before() : () -> i64
    cf.br ^shorthand_status(%rx : i64)
  ^en_s:
    %es = arith.cmpi eq, %k, %ks : i64
    cf.cond_br %es, ^do_s, ^en_S
  ^do_s:
    %rs = llvm.call @sub_chars() : () -> i64
    cf.br ^shorthand_status(%rs : i64)
  ^en_S:
    %eS = arith.cmpi eq, %k, %kS : i64
    cf.cond_br %eS, ^do_S, ^en_C
  ^do_S:
    %rS = llvm.call @sub_lines() : () -> i64
    cf.br ^shorthand_status(%rS : i64)
  ^en_C:
    %eC = arith.cmpi eq, %k, %kC : i64
    cf.cond_br %eC, ^do_C, ^en_Y
  ^do_C:
    %rC = llvm.call @change_to_eol() : () -> i64
    cf.br ^shorthand_status(%rC : i64)
  ^en_Y:
    %eY = arith.cmpi eq, %k, %kY : i64
    cf.cond_br %eY, ^do_Y, ^en_P
  ^do_Y:
    %rY = llvm.call @yank_lines_counted() : () -> i64
    cf.br ^finish(%rY : i64)
  ^en_P:
    %eP = arith.cmpi eq, %k, %kP : i64
    cf.cond_br %eP, ^do_P, ^en_til
  ^do_P:
    %put_before = arith.constant true
    %rP = llvm.call @paste_register(%put_before) : (i1) -> i64
    cf.br ^finish(%rP : i64)
  ^en_til:
    %etil = arith.cmpi eq, %k, %ktil : i64
    cf.cond_br %etil, ^do_til, ^en_R
  ^do_til:
    %rtil = llvm.call @toggle_case_chars() : () -> i64
    cf.br ^finish(%rtil : i64)
  ^en_R:
    %eR = arith.cmpi eq, %k, %kR : i64
    cf.cond_br %eR, ^do_R, ^en_CA
  ^do_R:
    %rR = llvm.call @enter_replace() : () -> i64
    cf.br ^counted_insert
  ^en_CA:
    %eCA = arith.cmpi eq, %k, %kCA : i64
    cf.cond_br %eCA, ^do_CA, ^en_CX
  ^do_CA:
    cf.br ^adjust_number(%c1 : i64)
  ^en_CX:
    %eCX = arith.cmpi eq, %k, %kCX : i64
    cf.cond_br %eCX, ^do_CX, ^en_CE
  ^do_CX:
    cf.br ^adjust_number(%m1x : i64)
  ^adjust_number(%adjustment_direction: i64):
    %number_count = llvm.call @clamp_count(%cnt) : (i64) -> i64
    %adjusted = llvm.call @inc_dec_number(%adjustment_direction, %number_count) : (i64,i64) -> i64
    %number_error = arith.minsi %adjusted, %c0 : i64
    cf.br ^finish(%number_error : i64)
  ^en_CE:
    %eCE = arith.cmpi eq, %k, %kCE : i64
    cf.cond_br %eCE, ^do_CE, ^en_CY
  ^do_CE:
    %rCE = llvm.call @scroll_line(%c1) : (i64) -> i64
    cf.br ^done
  ^en_CY:
    %eCY = arith.cmpi eq, %k, %kCY : i64
    cf.cond_br %eCY, ^do_CY, ^en_CG
  ^do_CY:
    %rCY = llvm.call @scroll_line(%m1x) : (i64) -> i64
    cf.br ^done
  ^en_CG:
    %eCG = arith.cmpi eq, %k, %kCG : i64
    cf.cond_br %eCG, ^do_CG, ^en_motion
  ^do_CG:
    %rCG = llvm.call @ex_file_info() : () -> i64
    cf.br ^done
  ^en_motion:
    %mkind = llvm.call @motion_kind(%k) : (i64) -> i64
    %mhas = arith.cmpi ne, %mkind, %c0 : i64
    cf.cond_br %mhas, ^do_motion(%mkind : i64), ^done
  ^do_motion(%mk2: i64):
    %mr = llvm.call @motion_apply(%c1, %mk2) : (i64, i64) -> i64
    cf.br ^done
  ^setprefix_w:
    %c23ws = llvm.mlir.constant(23 : i64) : i64
    llvm.store %c23ws, %pfp : i64, !llvm.ptr
    %w_prefix_count = llvm.mlir.addressof @g_window_prefix_count : !llvm.ptr
    llvm.store %cnt, %w_prefix_count : i64, !llvm.ptr
    llvm.store %c0, %countp : i64, !llvm.ptr
    cf.br ^donekeep
  ^altbuf:
    %canab = llvm.call @buf_can_abandon(%c0) : (i64) -> i64
    %abok = arith.cmpi ne, %canab, %c0 : i64
    cf.cond_br %abok, ^altbuf_go, ^altbuf_dirty
  ^altbuf_dirty:
    %mdp = llvm.mlir.addressof @m_dirty : !llvm.ptr
    %c47m = llvm.mlir.constant(47 : i64) : i64
    %mst = llvm.call @set_status_global(%mdp, %c47m) : (!llvm.ptr, i64) -> i64
    cf.br ^done
  ^altbuf_go:
    %cwpa = llvm.mlir.addressof @g_cur_win : !llvm.ptr
    %cwa = llvm.load %cwpa : !llvm.ptr -> i64
    %c88a = llvm.mlir.constant(88 : i64) : i64
    %altnr = llvm.call @win_get(%cwa, %c88a) : (i64, i64) -> i64
    %altslot = llvm.call @buf_find_by_nr(%altnr) : (i64) -> i64
    %hasaltb = arith.cmpi sge, %altslot, %c0 : i64
    cf.cond_br %hasaltb, ^altbuf_sw, ^done
  ^altbuf_sw:
    %asw = llvm.call @buf_switch_in_win(%altslot) : (i64) -> i64
    cf.br ^done

  ^insert_i:
    %a1 = llvm.call @enter_insert() : () -> i64
    cf.br ^counted_insert
  ^positioned_insert:
    %insert_cursor = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %insert_from = llvm.load %insert_cursor : !llvm.ptr -> i64
    %insert_at = llvm.call @insert_position(%insert_from, %k) : (i64,i64) -> i64
    llvm.store %insert_at, %insert_cursor : i64, !llvm.ptr
    cf.br ^insert_i
  ^counted_insert:
    llvm.call @insert_set_command(%k, %cnt) : (i64,i64) -> ()
    cf.br ^done
  ^open_o:
    %below = arith.constant true
    %a7 = llvm.call @open_row(%below) : (i1) -> i64
    cf.br ^finish(%a7 : i64)
  ^open_O:
    %above = arith.constant false
    %a8 = llvm.call @open_row(%above) : (i1) -> i64
    cf.br ^finish(%a8 : i64)
  ^left:
    %a9 = llvm.call @move_left_normal() : () -> i64
    cf.br ^done
  ^down:
    %a10 = llvm.call @move_down() : () -> i64
    cf.br ^done
  ^up:
    %a11 = llvm.call @move_up() : () -> i64
    cf.br ^done
  ^right:
    %a12 = llvm.call @move_right_normal() : () -> i64
    cf.br ^done
  ^linestart:
    %a13 = llvm.call @line_start_core() : () -> i64
    cf.br ^done
  ^nonblank:
    %a14 = llvm.call @first_nonblank_core() : () -> i64
    cf.br ^done
  ^lineend:
    %a15 = llvm.call @line_end_normal() : () -> i64
    cf.br ^done
  ^lastline:
    %gotocntp = llvm.mlir.addressof @g_count : !llvm.ptr
    %cntv = llvm.load %gotocntp : !llvm.ptr -> i64
    %hasgo = arith.cmpi ne, %cntv, %c0 : i64
    cf.cond_br %hasgo, ^gotoline(%cntv : i64), ^lastfallback
  ^lastfallback:
    %last_count = llvm.call @line_count_now() : () -> i64
    %last_row = arith.subi %last_count, %c1 : i64
    %a16 = llvm.call @goto_line_jump(%last_row) : (i64) -> i64
    cf.br ^done
  ^gotoline(%gotoCount: i64):
    %lc = llvm.call @real_line_count() : () -> i64
    %target0 = arith.subi %gotoCount, %c1 : i64
    %lastidx = arith.subi %lc, %c1 : i64
    %past = arith.cmpi ugt, %target0, %lastidx : i64
    %target = arith.select %past, %lastidx, %target0 : i64
    %goto_result = llvm.call @goto_line_jump(%target) : (i64) -> i64
    cf.br ^done
  ^firstline:
    %gotocntp2 = llvm.mlir.addressof @g_count : !llvm.ptr
    %gotocntv2 = llvm.load %gotocntp2 : !llvm.ptr -> i64
    %hasgo2 = arith.cmpi ne, %gotocntv2, %c0 : i64
    cf.cond_br %hasgo2, ^gotoline(%gotocntv2 : i64), ^firstfallback
  ^firstfallback:
    %a17 = llvm.call @goto_line_jump(%c0) : (i64) -> i64
    cf.br ^done
  ^begin_macro:
    %q_ascii = arith.constant false
    %q_reg = llvm.call @read_command_arg(%q_ascii) : (i1) -> i64
    %mq = llvm.call @macro_begin(%q_reg) : (i64) -> i64
    cf.br ^done
  ^play_macro:
    %at_ascii = arith.constant false
    %at_reg = llvm.call @read_command_arg(%at_ascii) : (i1) -> i64
    llvm.call @reg_clear_selection() : () -> ()
    %ma = llvm.call @macro_play(%at_reg) : (i64) -> i64
    cf.br ^finish(%ma : i64)
  ^setprefix_z:
    llvm.store %c122, %pfp : i64, !llvm.ptr
    cf.br ^donekeep
  ^setprefix_quote:
    llvm.store %c34, %pfp : i64, !llvm.ptr
    cf.br ^donekeep
  ^setprefix_m:
    llvm.store %c109, %pfp : i64, !llvm.ptr
    cf.br ^done
  ^setprefix_a:
    llvm.store %c39, %pfp : i64, !llvm.ptr
    cf.br ^done
  ^setprefix_b:
    llvm.store %c96, %pfp : i64, !llvm.ptr
    cf.br ^done
  ^setprefix_g:
    llvm.store %c103, %pfp : i64, !llvm.ptr
    cf.br ^donekeep
  ^replace_once:
    %replace_unicode = arith.constant true
    %replace_with = llvm.call @read_command_arg(%replace_unicode) : (i1) -> i64
    %replace_count = llvm.call @clamp_count(%cnt) : (i64) -> i64
    %rc = llvm.call @replace_char(%replace_with, %replace_count) : (i64,i64) -> i64
    %replace_error = arith.minsi %rc, %c0 : i64
    cf.br ^finish(%replace_error : i64)
  ^delchar:
    %a18 = llvm.call @delete_char_counted() : () -> i64
    cf.br ^shorthand_status(%a18 : i64)
  ^deleol:
    %standalone = arith.constant false
    %eol_count = llvm.call @clamp_count(%cnt) : (i64) -> i64
    %a19 = llvm.call @delete_to_eol(%eol_count, %standalone) : (i64,i1) -> i64
    cf.br ^shorthand_status(%a19 : i64)
  ^shorthand_status(%edit: i64):
    %edit_error = arith.minsi %edit, %c0 : i64
    cf.br ^finish(%edit_error : i64)
  ^join:
    %a21 = llvm.call @join_line() : () -> i64
    cf.br ^finish(%a21 : i64)
  ^wordfwd:
    %a22 = llvm.call @word_forward() : () -> i64
    cf.br ^done
  ^wordback:
    %a23 = llvm.call @word_backward() : () -> i64
    cf.br ^done
  ^wordend:
    %a24 = llvm.call @word_end() : () -> i64
    cf.br ^done
  ^snext:
    %a25 = llvm.call @search_next() : () -> i64
    cf.br ^finish(%a25 : i64)
  ^sprev:
    %a26 = llvm.call @search_previous() : () -> i64
    cf.br ^finish(%a26 : i64)
  ^jumpolder:
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    %jo = llvm.call @jump_step(%m1, %cnt) : (i64,i64) -> i64
    cf.br ^finish(%jo : i64)
  ^jumpnewer:
    %jn = llvm.call @jump_step(%c1, %cnt) : (i64,i64) -> i64
    cf.br ^finish(%jn : i64)
  ^redo:
    %a27 = llvm.call @redo_edit() : () -> i64
    cf.br ^finish(%a27 : i64)
  ^undo:
    %a28 = llvm.call @undo_edit() : () -> i64
    cf.br ^finish(%a28 : i64)
  ^pageup:
    %rows = llvm.load %rowsp : !llvm.ptr -> i64
    %tr = arith.subi %rows, %c2 : i64
    %neg = arith.subi %c0, %tr : i64
    %a29 = llvm.call @page_move(%neg) : (i64) -> i64
    cf.br ^done
  ^pagedown:
    %rows2 = llvm.load %rowsp : !llvm.ptr -> i64
    %tr2 = arith.subi %rows2, %c2 : i64
    %a30 = llvm.call @page_move(%tr2) : (i64) -> i64
    cf.br ^done
  ^halfdown:
    %rows3 = llvm.load %rowsp : !llvm.ptr -> i64
    %tr3 = arith.subi %rows3, %c2 : i64
    %c2h = llvm.mlir.constant(2 : i64) : i64
    %half = arith.divui %tr3, %c2h : i64
    %half0 = arith.cmpi eq, %half, %c0 : i64
    %c1h = llvm.mlir.constant(1 : i64) : i64
    %half1 = arith.select %half0, %c1h, %half : i64
    %a31 = llvm.call @page_move(%half1) : (i64) -> i64
    cf.br ^done
  ^halfup:
    %rows4 = llvm.load %rowsp : !llvm.ptr -> i64
    %tr4 = arith.subi %rows4, %c2 : i64
    %c2h2 = llvm.mlir.constant(2 : i64) : i64
    %half2 = arith.divui %tr4, %c2h2 : i64
    %halfz = arith.cmpi eq, %half2, %c0 : i64
    %c1h2 = llvm.mlir.constant(1 : i64) : i64
    %half3 = arith.select %halfz, %c1h2, %half2 : i64
    %neg2 = arith.subi %c0, %half3 : i64
    %a32 = llvm.call @page_move(%neg2) : (i64) -> i64
    cf.br ^done
  ^command:
    %a33 = llvm.call @enter_command() : () -> i64
    cf.br ^done
  ^searchfwd:
    %a34 = llvm.call @enter_search(%c0) : (i64) -> i64
    cf.br ^finish(%a34 : i64)
  ^searchback:
    %a35 = llvm.call @enter_search(%c1) : (i64) -> i64
    cf.br ^finish(%a35 : i64)
  ^searchwordfwd:
    %whole_fwd = arith.constant true
    %swf = llvm.call @search_word(%c0, %whole_fwd) : (i64,i1) -> i64
    cf.br ^finish(%swf : i64)
  ^searchwordback:
    %whole_back = arith.constant true
    %swb = llvm.call @search_word(%c1, %whole_back) : (i64,i1) -> i64
    cf.br ^finish(%swb : i64)
  ^dotrepeat:
    %dotres = llvm.call @dot_repeat() : () -> i64
    cf.br ^finish(%dotres : i64)
  ^visual:
    %ev = llvm.call @enter_visual() : () -> i64
    cf.br ^done
  ^visualblock:
    %evb = llvm.call @enter_visual_block() : () -> i64
    cf.br ^done
  ^visualline:
    %evl = llvm.call @enter_visual_linewise() : () -> i64
    cf.br ^done
  ^paste:
    %put_after = arith.constant false
    %pv = llvm.call @paste_register(%put_after) : (i1) -> i64
    cf.br ^finish(%pv : i64)
  ^done:
    cf.br ^finish(%c0 : i64)
  ^finish(%result: i64):
    %cntp = llvm.mlir.addressof @g_count : !llvm.ptr
    llvm.store %c0, %cntp : i64, !llvm.ptr
    %visualp = llvm.mlir.addressof @g_visual_active : !llvm.ptr
    %visual = llvm.load %visualp : !llvm.ptr -> i64
    %in_visual = arith.cmpi ne, %visual, %c0 : i64
    cf.cond_br %in_visual, ^return, ^clear_register
  ^clear_register:
    llvm.call @reg_clear_selection() : () -> ()
    cf.br ^return
  ^return:
    llvm.return %result : i64
  ^donekeep:
    llvm.return %c0 : i64
  }

  llvm.func internal @open_row(%below: i1) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %lf = llvm.mlir.constant(10 : i64) : i64
    %before = arith.constant false
    %after = arith.constant true
    %cp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cursor = llvm.load %cp : !llvm.ptr -> i64
    %line = llvm.call @current_line(%cursor) : (i64) -> i64
    cf.cond_br %below, ^below, ^above
  ^above:
    %start = llvm.call @line_start(%line) : (i64) -> i64
    cf.br ^insert(%start, %before : i64,i1)
  ^below:
    %last = llvm.call @fold_closed_end(%line) : (i64) -> i64
    %end = llvm.call @line_end_offset(%last) : (i64) -> i64
    %folded = arith.cmpi ugt, %last, %line : i64
    cf.cond_br %folded, ^fold_end, ^insert(%end, %after : i64,i1)
  ^fold_end:
    %docp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %doclen = llvm.load %docp : !llvm.ptr -> i64
    %terminated = arith.cmpi ult, %end, %doclen : i64
    cf.cond_br %terminated, ^before_next, ^insert(%end, %after : i64,i1)
  ^before_next:
    // Insert after the closed fold's delimiter, not inside its last row.
    %next = arith.addi %end, %one : i64
    cf.br ^insert(%next, %before : i64,i1)
  ^insert(%off: i64, %land_after: i1):
    %ins = llvm.call @insert_byte(%off, %lf, %land_after, %before) : (i64,i64,i1,i1) -> i64
    %failed = arith.cmpi slt, %ins, %zero : i64
    cf.cond_br %failed, ^error, ^land
  ^land:
    cf.cond_br %land_after, ^enter, ^land_before
  ^land_before:
    llvm.store %off, %cp : i64, !llvm.ptr
    cf.br ^enter
  ^enter:
    %entered = llvm.call @enter_insert() : () -> i64
    llvm.return %entered : i64
  ^error:
    llvm.return %ins : i64
  }
  llvm.func @sys_fcntl(%fd: i64, %cmd: i64, %arg: i64) -> i64 {
    %nr = llvm.mlir.constant(72 : i64) : i64
    %r = vl.syscall %nr(%fd, %cmd, %arg) : i64
    llvm.return %r : i64
  }
  llvm.func @sys_nanosleep(%ts: i64) -> i64 {
    %nr = llvm.mlir.constant(35 : i64) : i64
    %r = vl.syscall %nr(%ts, %ts) : i64
    llvm.return %r : i64
  }

