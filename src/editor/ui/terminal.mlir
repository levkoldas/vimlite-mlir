// ---------------------------------------------------------------------------
// Terminal setup and input
// ---------------------------------------------------------------------------
  llvm.func @append_global(%src: !llvm.ptr, %len: i64) -> i64 {
    %a = llvm.ptrtoint %src : !llvm.ptr to i64
    %r = llvm.call @append_output(%a, %len) : (i64,i64) -> i64
    llvm.return %r : i64
  }

  llvm.func @set_status_global(%src: !llvm.ptr, %len: i64) -> i64 {
    %a = llvm.ptrtoint %src : !llvm.ptr to i64
    %r = llvm.call @set_status(%a, %len) : (i64,i64) -> i64
    llvm.return %r : i64
  }

// ---------------------------------------------------------------------------
// Terminal capabilities.  A capability is only enabled when the terminal
// advertised it (or the user forced it with VIMLITE_TERM_CAPS); an unknown
// terminal keeps the original byte-oriented behavior.
// ---------------------------------------------------------------------------
  llvm.func @term_cap(%bit: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %p = llvm.mlir.addressof @g_term_caps : !llvm.ptr
    %caps = llvm.load %p : !llvm.ptr -> i64
    %m = arith.andi %caps, %bit : i64
    %on1 = arith.cmpi ne, %m, %c0 : i64
    %on = llvm.zext %on1 : i1 to i64
    llvm.return %on : i64
  }

  llvm.func @term_enabled(%bit: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %p = llvm.mlir.addressof @g_term_enabled : !llvm.ptr
    %en = llvm.load %p : !llvm.ptr -> i64
    %m = arith.andi %en, %bit : i64
    %on1e = arith.cmpi ne, %m, %c0 : i64
    %one = llvm.zext %on1e : i1 to i64
    llvm.return %one : i64
  }

  llvm.func @term_token_eq(%p: i64, %n: i64, %name: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %len = llvm.call @cstr_len(%name) : (i64) -> i64
    %same = arith.cmpi eq, %n, %len : i64
    cf.cond_br %same, ^compare, ^no
  ^compare:
    %eq = llvm.call @str_eq_n(%p, %name, %len) : (i64,i64,i64) -> i64
    llvm.return %eq : i64
  ^no:
    llvm.return %zero : i64
  }

  llvm.func @term_env_list_has(%value: i64, %name: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c44 = llvm.mlir.constant(44 : i64) : i64
    %missing = arith.cmpi eq, %value, %c0 : i64
    cf.cond_br %missing, ^no, ^start
  ^start:
    %total = llvm.call @cstr_len(%value) : (i64) -> i64
    cf.br ^outer(%c0 : i64)
  ^outer(%i: i64):
    %done = arith.cmpi uge, %i, %total : i64
    cf.cond_br %done, ^no, ^inner(%i : i64)
  ^inner(%j: i64):
    %b = llvm.call @load_byte(%value, %j) : (i64,i64) -> i64
    %iscomma = arith.cmpi eq, %b, %c44 : i64
    %isnul = arith.cmpi eq, %b, %c0 : i64
    %stop = arith.ori %iscomma, %isnul : i1
    cf.cond_br %stop, ^test(%i, %j : i64, i64), ^innernext(%j : i64)
  ^innernext(%j2: i64):
    %j3 = arith.addi %j2, %c1 : i64
    cf.br ^inner(%j3 : i64)
  ^test(%start: i64, %end: i64):
    %tlen = arith.subi %end, %start : i64
    %tp = arith.addi %value, %start : i64
    %match = llvm.call @term_token_eq(%tp, %tlen, %name) : (i64,i64,i64) -> i64
    %yes = arith.cmpi ne, %match, %c0 : i64
    cf.cond_br %yes, ^found, ^outernext(%end : i64)
  ^outernext(%e: i64):
    %ni = arith.addi %e, %c1 : i64
    cf.br ^outer(%ni : i64)
  ^found:
    llvm.return %c1 : i64
  ^no:
    llvm.return %c0 : i64
  }

  llvm.func @term_toggle(%bit: i64, %onp: !llvm.ptr, %onlen: i64,
                         %offp: !llvm.ptr, %offlen: i64,
                         %mask: i64, %enable: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    %inmask0 = arith.andi %mask, %bit : i64
    %inmask = arith.cmpi ne, %inmask0, %c0 : i64
    %enableon = arith.cmpi ne, %enable, %c0 : i64
    %go0 = arith.andi %inmask, %enableon : i1
    cf.cond_br %go0, ^turnon, ^checkoff
  ^turnon:
    %cap = llvm.call @term_cap(%bit) : (i64) -> i64
    %yes = arith.cmpi ne, %cap, %c0 : i64
    cf.cond_br %yes, ^emiton, ^out
  ^emiton:
    %a = llvm.call @append_global(%onp, %onlen) : (!llvm.ptr,i64) -> i64
    %ep = llvm.mlir.addressof @g_term_enabled : !llvm.ptr
    %old = llvm.load %ep : !llvm.ptr -> i64
    %new = arith.ori %old, %bit : i64
    llvm.store %new, %ep : i64, !llvm.ptr
    cf.br ^out
  ^checkoff:
    %no = arith.cmpi eq, %enable, %c0 : i64
    cf.cond_br %no, ^turnoff, ^out
  ^turnoff:
    %en = llvm.call @term_enabled(%bit) : (i64) -> i64
    %was = arith.cmpi ne, %en, %c0 : i64
    cf.cond_br %was, ^emitoff, ^out
  ^emitoff:
    %b = llvm.call @append_global(%offp, %offlen) : (!llvm.ptr,i64) -> i64
    %ep2 = llvm.mlir.addressof @g_term_enabled : !llvm.ptr
    %old2 = llvm.load %ep2 : !llvm.ptr -> i64
    %notbit = arith.xori %bit, %m1 : i64
    %new2 = arith.andi %old2, %notbit : i64
    llvm.store %new2, %ep2 : i64, !llvm.ptr
    cf.br ^out
  ^out:
    llvm.return %c0 : i64
  }

  llvm.func @term_all_modes() -> i64 {
    %v = llvm.mlir.constant(8191 : i64) : i64
    llvm.return %v : i64
  }

  llvm.func @term_apply_modes(%mask: i64, %enable: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c16 = llvm.mlir.constant(16 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %alt = llvm.mlir.constant(2048 : i64) : i64
    %a1 = llvm.mlir.addressof @alt_on : !llvm.ptr
    %a2 = llvm.mlir.addressof @alt_off : !llvm.ptr
    %enabling = arith.cmpi ne, %enable, %c0 : i64
    // Kitty's keyboard stack belongs to the currently selected screen.
    cf.cond_br %enabling, ^enter_screen, ^modes
  ^enter_screen:
    %enter = llvm.call @term_toggle(%alt, %a1, %c8, %a2, %c8, %mask, %enable) : (i64,!llvm.ptr,i64,!llvm.ptr,i64,i64,i64) -> i64
    cf.br ^modes
  ^modes:
    %p1 = llvm.mlir.addressof @paste_on : !llvm.ptr
    %p2 = llvm.mlir.addressof @paste_off : !llvm.ptr
    %r1 = llvm.call @term_toggle(%c1, %p1, %c8, %p2, %c8, %mask, %enable) : (i64,!llvm.ptr,i64,!llvm.ptr,i64,i64,i64) -> i64
    %c2 = llvm.mlir.constant(2 : i64) : i64
    %m1p = llvm.mlir.addressof @mouse_on : !llvm.ptr
    %m2p = llvm.mlir.addressof @mouse_off : !llvm.ptr
    %c8m = llvm.mlir.constant(16 : i64) : i64
    %r2 = llvm.call @term_toggle(%c2, %m1p, %c8m, %m2p, %c8m, %mask, %enable) : (i64,!llvm.ptr,i64,!llvm.ptr,i64,i64,i64) -> i64
    %c6mm = llvm.mlir.constant(8 : i64) : i64
    %mm1 = llvm.mlir.addressof @mouse_motion_on : !llvm.ptr
    %mm2 = llvm.mlir.addressof @mouse_motion_off : !llvm.ptr
    %c512 = llvm.mlir.constant(512 : i64) : i64
    %r2b = llvm.call @term_toggle(%c512, %mm1, %c6mm, %mm2, %c6mm, %mask, %enable) : (i64,!llvm.ptr,i64,!llvm.ptr,i64,i64,i64) -> i64
    %c4 = llvm.mlir.constant(4 : i64) : i64
    %f1 = llvm.mlir.addressof @focus_on : !llvm.ptr
    %f2 = llvm.mlir.addressof @focus_off : !llvm.ptr
    %r3 = llvm.call @term_toggle(%c4, %f1, %c8, %f2, %c8, %mask, %enable) : (i64,!llvm.ptr,i64,!llvm.ptr,i64,i64,i64) -> i64
    %c8b = llvm.mlir.constant(8 : i64) : i64
    %k1 = llvm.mlir.addressof @kitty_push : !llvm.ptr
    %k2 = llvm.mlir.addressof @kitty_pop : !llvm.ptr
    %c5 = llvm.mlir.constant(5 : i64) : i64
    %c4k = llvm.mlir.constant(4 : i64) : i64
    %r4 = llvm.call @term_toggle(%c8b, %k1, %c5, %k2, %c4k, %mask, %enable) : (i64,!llvm.ptr,i64,!llvm.ptr,i64,i64,i64) -> i64
    %mo1 = llvm.mlir.addressof @modify_other_on : !llvm.ptr
    %mo2 = llvm.mlir.addressof @modify_other_off : !llvm.ptr
    %c7 = llvm.mlir.constant(7 : i64) : i64
    %r5 = llvm.call @term_toggle(%c16, %mo1, %c7, %mo2, %c7, %mask, %enable) : (i64,!llvm.ptr,i64,!llvm.ptr,i64,i64,i64) -> i64
    cf.cond_br %enabling, ^out, ^leave_screen
  ^leave_screen:
    %leave = llvm.call @term_toggle(%alt, %a1, %c8, %a2, %c8, %mask, %enable) : (i64,!llvm.ptr,i64,!llvm.ptr,i64,i64,i64) -> i64
    cf.br ^out
  ^out:
    llvm.return %c0 : i64
  }

  llvm.func internal @term_enable_modes() {
    %one = arith.constant 1 : i64
    %ones = arith.constant -1 : i64
    %masked = llvm.call @term_apply_disable_mask() : () -> i64
    %cp = llvm.mlir.addressof @g_term_caps : !llvm.ptr
    %ep = llvm.mlir.addressof @g_term_enabled : !llvm.ptr
    %caps = llvm.load %cp : !llvm.ptr -> i64
    %enabled = llvm.load %ep : !llvm.ptr -> i64
    %not_enabled = arith.xori %enabled, %ones : i64
    %new_modes = arith.andi %caps, %not_enabled : i64
    %set = llvm.call @term_apply_modes(%new_modes, %one) : (i64,i64) -> i64
    %flushed = llvm.call @flush_output() : () -> i64
    llvm.return
  }


  llvm.func @term_select_bit(%v: i64, %bit: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %yes = arith.cmpi ne, %v, %c0 : i64
    %r = arith.select %yes, %bit, %c0 : i64
    llvm.return %r : i64
  }

  llvm.func @term_select_not(%v: i64, %bit: i64) -> i64 {
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %yes = arith.cmpi ne, %v, %c0 : i64
    %r = arith.select %yes, %bit, %c0 : i64
    llvm.return %r : i64
  }
  llvm.func @term_apply_overrides() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c2 = llvm.mlir.constant(2 : i64) : i64
    %c4 = llvm.mlir.constant(4 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c16 = llvm.mlir.constant(16 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %c64 = llvm.mlir.constant(64 : i64) : i64
    %c128 = llvm.mlir.constant(128 : i64) : i64
    %c256 = llvm.mlir.constant(256 : i64) : i64
    %c512 = llvm.mlir.constant(512 : i64) : i64
    %graphics = llvm.mlir.constant(4352 : i64) : i64
    %c2048 = llvm.mlir.constant(2048 : i64) : i64
    %c4096 = llvm.mlir.constant(4096 : i64) : i64
    %c8191 = llvm.mlir.constant(8191 : i64) : i64
    %c17 = llvm.mlir.constant(17 : i64) : i64
    %c20 = llvm.mlir.constant(20 : i64) : i64
    %m1 = llvm.mlir.constant(-1 : i64) : i64

    %kn = llvm.mlir.addressof @s_cap_kitty : !llvm.ptr
    %ki = llvm.ptrtoint %kn : !llvm.ptr to i64
    %on1 = llvm.mlir.addressof @s_cap_osc8 : !llvm.ptr
    %oi = llvm.ptrtoint %on1 : !llvm.ptr to i64
    %pn = llvm.mlir.addressof @s_cap_osc52 : !llvm.ptr
    %pi = llvm.ptrtoint %pn : !llvm.ptr to i64
    %mn = llvm.mlir.addressof @s_cap_mouse : !llvm.ptr
    %mi = llvm.ptrtoint %mn : !llvm.ptr to i64
    %fn = llvm.mlir.addressof @s_cap_focus : !llvm.ptr
    %fi = llvm.ptrtoint %fn : !llvm.ptr to i64
    %stn = llvm.mlir.addressof @s_cap_paste : !llvm.ptr
    %sti = llvm.ptrtoint %stn : !llvm.ptr to i64
    %syn = llvm.mlir.addressof @s_cap_sync : !llvm.ptr
    %syi = llvm.ptrtoint %syn : !llvm.ptr to i64
    %gn = llvm.mlir.addressof @s_cap_graphics : !llvm.ptr
    %gi = llvm.ptrtoint %gn : !llvm.ptr to i64
    %an = llvm.mlir.addressof @s_cap_alt : !llvm.ptr
    %ai = llvm.ptrtoint %an : !llvm.ptr to i64
    %pen = llvm.mlir.addressof @s_cap_pointer : !llvm.ptr
    %pei = llvm.ptrtoint %pen : !llvm.ptr to i64
    %kin = llvm.mlir.addressof @s_cap_kittyimg : !llvm.ptr
    %kii = llvm.ptrtoint %kin : !llvm.ptr to i64
    %itn = llvm.mlir.addressof @s_cap_iterm : !llvm.ptr
    %iti = llvm.ptrtoint %itn : !llvm.ptr to i64
    %capnamep = llvm.mlir.addressof @s_env_term_caps : !llvm.ptr
    %capname = llvm.ptrtoint %capnamep : !llvm.ptr to i64
    %capval = llvm.call @env_find(%capname, %c17) : (i64,i64) -> i64
    %disnamep = llvm.mlir.addressof @s_env_term_disable : !llvm.ptr
    %disname = llvm.ptrtoint %disnamep : !llvm.ptr to i64
    %disval = llvm.call @env_find(%disname, %c20) : (i64,i64) -> i64

    %allp = llvm.mlir.addressof @s_cap_all : !llvm.ptr
    %alln = llvm.ptrtoint %allp : !llvm.ptr to i64
    %hasall = llvm.call @term_env_list_has(%capval, %alln) : (i64,i64) -> i64
    %allflag = arith.cmpi ne, %hasall, %c0 : i64
    cf.cond_br %allflag, ^all, ^individual
  ^all:
    cf.br ^disabled(%c8191 : i64)
  ^individual:
    %h1 = llvm.call @term_env_list_has(%capval, %ki) : (i64,i64) -> i64
    %b1 = llvm.call @term_select_bit(%h1, %c8) : (i64,i64) -> i64
    %h2 = llvm.call @term_env_list_has(%capval, %oi) : (i64,i64) -> i64
    %b2 = llvm.call @term_select_bit(%h2, %c64) : (i64,i64) -> i64
    %h3 = llvm.call @term_env_list_has(%capval, %pi) : (i64,i64) -> i64
    %b3 = llvm.call @term_select_bit(%h3, %c128) : (i64,i64) -> i64
    %h4 = llvm.call @term_env_list_has(%capval, %mi) : (i64,i64) -> i64
    %b4 = llvm.call @term_select_bit(%h4, %c2) : (i64,i64) -> i64
    %h5 = llvm.call @term_env_list_has(%capval, %fi) : (i64,i64) -> i64
    %b5 = llvm.call @term_select_bit(%h5, %c4) : (i64,i64) -> i64
    %h6 = llvm.call @term_env_list_has(%capval, %sti) : (i64,i64) -> i64
    %b6 = llvm.call @term_select_bit(%h6, %c1) : (i64,i64) -> i64
    %h7 = llvm.call @term_env_list_has(%capval, %syi) : (i64,i64) -> i64
    %b7 = llvm.call @term_select_bit(%h7, %c32) : (i64,i64) -> i64
    %h8 = llvm.call @term_env_list_has(%capval, %gi) : (i64,i64) -> i64
    %b8 = llvm.call @term_select_bit(%h8, %graphics) : (i64,i64) -> i64
    %h9 = llvm.call @term_env_list_has(%capval, %ai) : (i64,i64) -> i64
    %b9 = llvm.call @term_select_bit(%h9, %c2048) : (i64,i64) -> i64
    %h10 = llvm.call @term_env_list_has(%capval, %pei) : (i64,i64) -> i64
    %b10 = llvm.call @term_select_bit(%h10, %c512) : (i64,i64) -> i64
    %h11 = llvm.call @term_env_list_has(%capval, %kii) : (i64,i64) -> i64
    %b11 = llvm.call @term_select_bit(%h11, %c256) : (i64,i64) -> i64
    %h12 = llvm.call @term_env_list_has(%capval, %iti) : (i64,i64) -> i64
    %b12 = llvm.call @term_select_bit(%h12, %c4096) : (i64,i64) -> i64
    %v0 = arith.ori %b1, %b2 : i64
    %v1 = arith.ori %v0, %b3 : i64
    %v2 = arith.ori %v1, %b4 : i64
    %v3 = arith.ori %v2, %b5 : i64
    %v4 = arith.ori %v3, %b6 : i64
    %v5 = arith.ori %v4, %b7 : i64
    %v6 = arith.ori %v5, %b8 : i64
    %v7 = arith.ori %v6, %b9 : i64
    %v8b = arith.ori %v7, %b10 : i64
    %v8c = arith.ori %v8b, %b11 : i64
    %v8 = arith.ori %v8c, %b12 : i64
    cf.br ^disabled(%v8 : i64)
  ^disabled(%caps0: i64):
    %dall = llvm.call @term_env_list_has(%disval, %alln) : (i64,i64) -> i64
    %dallflag = arith.cmpi ne, %dall, %c0 : i64
    cf.cond_br %dallflag, ^none, ^disableindividual(%caps0 : i64)
  ^none:
    cf.br ^store(%c0, %c8191 : i64, i64)
  ^disableindividual(%caps1: i64):
    %dk = llvm.call @term_env_list_has(%disval, %ki) : (i64,i64) -> i64
    %notk = llvm.call @term_select_not(%dk, %c8) : (i64,i64) -> i64
    %dm = llvm.call @term_env_list_has(%disval, %mi) : (i64,i64) -> i64
    %notm = llvm.call @term_select_not(%dm, %c2) : (i64,i64) -> i64
    %df = llvm.call @term_env_list_has(%disval, %fi) : (i64,i64) -> i64
    %notf = llvm.call @term_select_not(%df, %c4) : (i64,i64) -> i64
    %dp = llvm.call @term_env_list_has(%disval, %sti) : (i64,i64) -> i64
    %notp = llvm.call @term_select_not(%dp, %c1) : (i64,i64) -> i64
    %ds = llvm.call @term_env_list_has(%disval, %syi) : (i64,i64) -> i64
    %nots = llvm.call @term_select_not(%ds, %c32) : (i64,i64) -> i64
    %do = llvm.call @term_env_list_has(%disval, %oi) : (i64,i64) -> i64
    %noto = llvm.call @term_select_not(%do, %c64) : (i64,i64) -> i64
    %d52 = llvm.call @term_env_list_has(%disval, %pi) : (i64,i64) -> i64
    %not52 = llvm.call @term_select_not(%d52, %c128) : (i64,i64) -> i64
    %da = llvm.call @term_env_list_has(%disval, %ai) : (i64,i64) -> i64
    %nota = llvm.call @term_select_not(%da, %c2048) : (i64,i64) -> i64
    %dg = llvm.call @term_env_list_has(%disval, %gi) : (i64,i64) -> i64
    %notg = llvm.call @term_select_not(%dg, %graphics) : (i64,i64) -> i64
    %dptr = llvm.call @term_env_list_has(%disval, %pei) : (i64,i64) -> i64
    %notptr = llvm.call @term_select_not(%dptr, %c512) : (i64,i64) -> i64
    %dkimg = llvm.call @term_env_list_has(%disval, %kii) : (i64,i64) -> i64
    %notkimg = llvm.call @term_select_not(%dkimg, %c256) : (i64,i64) -> i64
    %dit = llvm.call @term_env_list_has(%disval, %iti) : (i64,i64) -> i64
    %notit = llvm.call @term_select_not(%dit, %c4096) : (i64,i64) -> i64
    %notall = arith.ori %notk, %notm : i64
    %notall2 = arith.ori %notall, %notf : i64
    %notall3 = arith.ori %notall2, %notp : i64
    %notall4 = arith.ori %notall3, %nots : i64
    %notall5 = arith.ori %notall4, %noto : i64
    %notall6 = arith.ori %notall5, %not52 : i64
    %notall7 = arith.ori %notall6, %nota : i64
    %notall8 = arith.ori %notall7, %notg : i64
    %notall9 = arith.ori %notall8, %notptr : i64
    %notall10 = arith.ori %notall9, %notkimg : i64
    %notall11 = arith.ori %notall10, %notit : i64
    %invert = arith.xori %notall11, %m1 : i64
    %remaining = arith.andi %caps1, %invert : i64
    cf.br ^store(%remaining, %notall11 : i64, i64)
  ^store(%caps: i64, %disabled: i64):
    %altnamep = llvm.mlir.addressof @s_env_altscreen : !llvm.ptr
    %altname = llvm.ptrtoint %altnamep : !llvm.ptr to i64
    %altval = llvm.call @env_find(%altname, %c17) : (i64,i64) -> i64
    %onen = llvm.mlir.addressof @s_one : !llvm.ptr
    %onei = llvm.ptrtoint %onen : !llvm.ptr to i64
    %alton = llvm.call @term_env_list_has(%altval, %onei) : (i64,i64) -> i64
    %yes = arith.cmpi ne, %alton, %c0 : i64
    %withalt = arith.select %yes, %c2048, %c0 : i64
    %final = arith.ori %caps, %withalt : i64
    %cp = llvm.mlir.addressof @g_term_caps : !llvm.ptr
    llvm.store %final, %cp : i64, !llvm.ptr
    %disptr = llvm.mlir.addressof @g_term_disabled : !llvm.ptr
    llvm.store %disabled, %disptr : i64, !llvm.ptr
    llvm.return %c0 : i64
  }

  llvm.func @term_apply_disable_mask() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    %cp = llvm.mlir.addressof @g_term_caps : !llvm.ptr
    %caps = llvm.load %cp : !llvm.ptr -> i64
    %dp = llvm.mlir.addressof @g_term_disabled : !llvm.ptr
    %disabled = llvm.load %dp : !llvm.ptr -> i64
    %keep = arith.xori %disabled, %m1 : i64
    %final = arith.andi %caps, %keep : i64
    llvm.store %final, %cp : i64, !llvm.ptr
    llvm.return %c0 : i64
  }

// ---------------------------------------------------------------------------
// Capability queries.  Replies are collected before the main loop; anything
// that is not a reply is re-queued so no user keystroke is lost.
// ---------------------------------------------------------------------------
  llvm.func @term_queue_byte(%b: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %lp = llvm.mlir.addressof @g_query_len : !llvm.ptr
    %len = llvm.load %lp : !llvm.ptr -> i64
    %bp = llvm.mlir.addressof @g_query_buf : !llvm.ptr
    %cp = llvm.mlir.addressof @g_query_cap : !llvm.ptr
    %need = arith.addi %len, %c1 : i64
    %r = llvm.call @ensure_mapping(%bp, %cp, %need) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %ok = arith.cmpi sge, %r, %c0 : i64
    cf.cond_br %ok, ^put, ^out
  ^put:
    %bufp = llvm.mlir.addressof @g_query_buf : !llvm.ptr
    %buf = llvm.load %bufp : !llvm.ptr -> i64
    %s = llvm.call @store_byte(%buf, %len, %b) : (i64,i64,i64) -> i64
    llvm.store %need, %lp : i64, !llvm.ptr
    cf.br ^out
  ^out:
    llvm.return %c0 : i64
  }

  // Lookahead either consumed these slots from the queue, or drained it
  // completely before reading from stdin. In either case reuse its storage.
  llvm.func internal @term_unread(%first: i64, %second: i64) {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %two = arith.constant 2 : i64
    %pair = arith.cmpi sge, %second, %zero : i64
    %count = arith.select %pair, %two, %one : i64
    %posp = llvm.mlir.addressof @g_query_pos : !llvm.ptr
    %pos = llvm.load %posp : !llvm.ptr -> i64
    %empty = arith.cmpi eq, %pos, %zero : i64
    cf.cond_br %empty, ^reset, ^reuse
  ^reset:
    %lenp = llvm.mlir.addressof @g_query_len : !llvm.ptr
    llvm.store %count, %lenp : i64, !llvm.ptr
    cf.br ^put(%zero : i64)
  ^reuse:
    %previous = arith.subi %pos, %count : i64
    cf.br ^put(%previous : i64)
  ^put(%at: i64):
    %bufp = llvm.mlir.addressof @g_query_buf : !llvm.ptr
    %buf = llvm.load %bufp : !llvm.ptr -> i64
    %stored = llvm.call @store_byte(%buf, %at, %first) : (i64,i64,i64) -> i64
    llvm.store %at, %posp : i64, !llvm.ptr
    cf.cond_br %pair, ^put_second, ^out
  ^put_second:
    %next = arith.addi %at, %one : i64
    %stored_second = llvm.call @store_byte(%buf, %next, %second) : (i64,i64,i64) -> i64
    cf.br ^out
  ^out:
    llvm.return
  }

  llvm.func @term_parse_num(%p: i64, %end: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c10 = llvm.mlir.constant(10 : i64) : i64
    %c48 = llvm.mlir.constant(48 : i64) : i64
    %c57 = llvm.mlir.constant(57 : i64) : i64
    %max_prefix = arith.constant 922337203685477580 : i64
    %last_digit = arith.constant 7 : i64
    %invalid = arith.constant -1 : i64
    %posp = llvm.mlir.addressof @g_term_parse_pos : !llvm.ptr
    cf.br ^loop(%p, %c0 : i64, i64)
  ^loop(%i: i64, %v: i64):
    %done = arith.cmpi uge, %i, %end : i64
    cf.cond_br %done, ^out(%i, %v : i64, i64), ^body(%i, %v : i64, i64)
  ^body(%j: i64, %v2: i64):
    %b = llvm.call @load_byte(%j, %c0) : (i64,i64) -> i64
    %lo = arith.cmpi uge, %b, %c48 : i64
    %hi = arith.cmpi ule, %b, %c57 : i64
    %dig = arith.andi %lo, %hi : i1
    cf.cond_br %dig, ^acc(%j, %v2, %b : i64, i64, i64), ^out(%j, %v2 : i64, i64)
  ^acc(%j2: i64, %v3: i64, %b2: i64):
    %t = arith.muli %v3, %c10 : i64
    %d = arith.subi %b2, %c48 : i64
    %nv = arith.addi %t, %d : i64
    %prefix_large = arith.cmpi ugt, %v3, %max_prefix : i64
    %prefix_limit = arith.cmpi eq, %v3, %max_prefix : i64
    %digit_large = arith.cmpi ugt, %d, %last_digit : i64
    %at_limit = arith.andi %prefix_limit, %digit_large : i1
    %overflow = arith.ori %prefix_large, %at_limit : i1
    %value = arith.select %overflow, %invalid, %nv : i64
    %nj = arith.addi %j2, %c1 : i64
    cf.br ^loop(%nj, %value : i64, i64)
  ^out(%pos: i64, %number: i64):
    llvm.store %pos, %posp : i64, !llvm.ptr
    llvm.return %number : i64
  }

  llvm.func @term_add_cap(%bit: i64) -> i64 {
    %cp = llvm.mlir.addressof @g_term_caps : !llvm.ptr
    %old = llvm.load %cp : !llvm.ptr -> i64
    %new = arith.ori %old, %bit : i64
    llvm.store %new, %cp : i64, !llvm.ptr
    llvm.return %new : i64
  }

  llvm.func @term_parse_da1(%p: i64, %end: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c52 = llvm.mlir.constant(52 : i64) : i64
    %cap52 = llvm.mlir.constant(128 : i64) : i64
    %basic = llvm.mlir.constant(615 : i64) : i64
    %c59 = llvm.mlir.constant(59 : i64) : i64
    %posp = llvm.mlir.addressof @g_term_parse_pos : !llvm.ptr
    cf.br ^loop(%p, %basic : i64,i64)
  ^loop(%start: i64, %caps: i64):
    %v = llvm.call @term_parse_num(%start, %end) : (i64,i64) -> i64
    %after = llvm.load %posp : !llvm.ptr -> i64
    %parsed = arith.cmpi ugt, %after, %start : i64
    %finite = arith.cmpi sge, %v, %c0 : i64
    %valid = arith.andi %parsed, %finite : i1
    cf.cond_br %valid, ^parameter, ^invalid
  ^parameter:
    %is52 = arith.cmpi eq, %v, %c52 : i64
    %bit = arith.select %is52, %cap52, %c0 : i64
    %new_caps = arith.ori %caps, %bit : i64
    %more = arith.cmpi ult, %after, %end : i64
    cf.cond_br %more, ^separator, ^apply
  ^separator:
    %b = llvm.call @load_byte(%after, %c0) : (i64,i64) -> i64
    %semi = arith.cmpi eq, %b, %c59 : i64
    %next = arith.addi %after, %c1 : i64
    cf.cond_br %semi, ^loop(%next, %new_caps : i64,i64), ^invalid
  ^apply:
    %r = llvm.call @term_add_cap(%new_caps) : (i64) -> i64
    llvm.return %c1 : i64
  ^invalid:
    llvm.return %c0 : i64
  }

  llvm.func internal @term_parse_kitty_reply(%start: i64, %end: i64) -> i64 {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %kitty_caps = arith.constant 136 : i64
    %flags = llvm.call @term_parse_num(%start, %end) : (i64,i64) -> i64
    %posp = llvm.mlir.addressof @g_term_parse_pos : !llvm.ptr
    %after = llvm.load %posp : !llvm.ptr -> i64
    %parsed = arith.cmpi ugt, %after, %start : i64
    %finite = arith.cmpi sge, %flags, %zero : i64
    %complete = arith.cmpi eq, %after, %end : i64
    %numeric = arith.andi %parsed, %finite : i1
    %valid = arith.andi %numeric, %complete : i1
    cf.cond_br %valid, ^apply, ^invalid
  ^apply:
    %kp = llvm.mlir.addressof @g_kb_flags : !llvm.ptr
    llvm.store %flags, %kp : i64, !llvm.ptr
    %r = llvm.call @term_add_cap(%kitty_caps) : (i64) -> i64
    llvm.return %one : i64
  ^invalid:
    llvm.return %zero : i64
  }

  llvm.func @term_match_at(%buf: i64, %pos: i64, %len: i64,
                           %pat: !llvm.ptr, %patlen: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %pi = llvm.ptrtoint %pat : !llvm.ptr to i64
    %left = arith.subi %len, %pos : i64
    %fits = arith.cmpi uge, %left, %patlen : i64
    cf.cond_br %fits, ^loop(%c0 : i64), ^no
  ^loop(%i: i64):
    %done = arith.cmpi uge, %i, %patlen : i64
    cf.cond_br %done, ^yes, ^body(%i : i64)
  ^body(%j: i64):
    %bp = arith.addi %buf, %pos : i64
    %a = llvm.call @load_byte(%bp, %j) : (i64,i64) -> i64
    %b = llvm.call @load_byte(%pi, %j) : (i64,i64) -> i64
    %eq = arith.cmpi eq, %a, %b : i64
    cf.cond_br %eq, ^next(%j : i64), ^no
  ^next(%j2: i64):
    %n = arith.addi %j2, %c1 : i64
    cf.br ^loop(%n : i64)
  ^yes:
    llvm.return %c1 : i64
  ^no:
    llvm.return %c0 : i64
  }

  llvm.func @term_parse_replies(%buf: i64, %len: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c3 = llvm.mlir.constant(3 : i64) : i64
    %c117 = llvm.mlir.constant(117 : i64) : i64
    %c99 = llvm.mlir.constant(99 : i64) : i64
    %csi = llvm.mlir.addressof @s_rep_csi_priv : !llvm.ptr
    cf.br ^loop(%c0 : i64)
  ^loop(%i: i64):
    %done = arith.cmpi uge, %i, %len : i64
    cf.cond_br %done, ^out, ^body(%i : i64)
  ^body(%ii: i64):
    %iscsi = llvm.call @term_match_at(%buf, %ii, %len, %csi, %c3) : (i64,i64,i64,!llvm.ptr,i64) -> i64
    %yescsi = arith.cmpi ne, %iscsi, %c0 : i64
    %pstart = arith.addi %ii, %c3 : i64
    cf.cond_br %yescsi, ^csifinal(%ii, %pstart : i64, i64), ^requeueone(%ii : i64)
  ^csifinal(%start: i64, %p: i64):
    %more = arith.cmpi ult, %p, %len : i64
    cf.cond_br %more, ^csibyte, ^requeueone(%start : i64)
  ^csibyte:
    %b = llvm.call @load_byte(%buf, %p) : (i64,i64) -> i64
    %cont = llvm.call @term_reply_parameter(%b) : (i64) -> i1
    cf.cond_br %cont, ^csinext(%start, %p : i64, i64), ^csitest(%start, %p, %b : i64, i64, i64)
  ^csinext(%s2: i64, %p2: i64):
    %ncs = arith.addi %p2, %c1 : i64
    cf.br ^csifinal(%s2, %ncs : i64, i64)
  ^csitest(%s3: i64, %p3: i64, %fin: i64):
    %u = arith.cmpi eq, %fin, %c117 : i64
    %c = arith.cmpi eq, %fin, %c99 : i64
    %isreply = arith.ori %u, %c : i1
    %uis = llvm.zext %u : i1 to i64
    cf.cond_br %isreply, ^csiconsume(%s3, %p3, %uis : i64, i64, i64), ^requeueone(%s3 : i64)
  ^csiconsume(%s4: i64, %p4: i64, %isu: i64):
    %pidx = arith.addi %s4, %c3 : i64
    %paddr = arith.addi %buf, %pidx : i64
    %eaddr = arith.addi %buf, %p4 : i64
    %isuk = arith.cmpi ne, %isu, %c0 : i64
    cf.cond_br %isuk, ^kitty(%p4, %paddr, %eaddr : i64, i64, i64), ^da1(%p4, %paddr, %eaddr : i64, i64, i64)
  ^kitty(%endp: i64, %paddrk: i64, %eaddrr: i64):
    %result = llvm.call @term_parse_kitty_reply(%paddrk, %eaddrr) : (i64,i64) -> i64
    %next = arith.addi %endp, %c1 : i64
    cf.br ^loop(%next : i64)
  ^da1(%endp2: i64, %paddrd: i64, %eaddrd: i64):
    %r2 = llvm.call @term_parse_da1(%paddrd, %eaddrd) : (i64,i64) -> i64
    %next2 = arith.addi %endp2, %c1 : i64
    cf.br ^loop(%next2 : i64)
  ^requeueone(%ri: i64):
    %rb = llvm.call @load_byte(%buf, %ri) : (i64,i64) -> i64
    %rq = llvm.call @term_queue_byte(%rb) : (i64) -> i64
    %rn = arith.addi %ri, %c1 : i64
    cf.br ^loop(%rn : i64)
  ^out:
    llvm.return %c0 : i64
  }

  llvm.func internal @term_reply_parameter(%byte: i64) -> i1 {
    %zero = arith.constant 48 : i64
    %nine = arith.constant 57 : i64
    %semi = arith.constant 59 : i64
    %lo = arith.cmpi uge, %byte, %zero : i64
    %hi = arith.cmpi ule, %byte, %nine : i64
    %digit = arith.andi %lo, %hi : i1
    %separator = arith.cmpi eq, %byte, %semi : i64
    %parameter = arith.ori %digit, %separator : i1
    llvm.return %parameter : i1
  }

  // A valid DA1 finishes startup. Search backwards only over its numeric
  // suffix and apply it here; the collector returns only the preceding bytes.
  llvm.func internal @term_da1_at_end(%buf: i64, %final: i64) -> i64 {
    %one = arith.constant 1 : i64
    %two = arith.constant 2 : i64
    %three = arith.constant 3 : i64
    %four = arith.constant 4 : i64
    %missing = arith.constant -1 : i64
    %enough = arith.cmpi uge, %final, %four : i64
    cf.cond_br %enough, ^scan(%final : i64), ^out(%missing : i64)
  ^scan(%at: i64):
    %prior = arith.subi %at, %one : i64
    %byte = llvm.call @load_byte(%buf, %prior) : (i64,i64) -> i64
    %parameter = llvm.call @term_reply_parameter(%byte) : (i64) -> i1
    %room = arith.cmpi ugt, %prior, %two : i64
    %rewind = arith.andi %parameter, %room : i1
    cf.cond_br %rewind, ^scan(%prior : i64), ^candidate
  ^candidate:
    %prefix_fits = arith.cmpi uge, %prior, %two : i64
    %nonempty = arith.cmpi ult, %at, %final : i64
    %valid = arith.andi %prefix_fits, %nonempty : i1
    cf.cond_br %valid, ^prefix, ^out(%missing : i64)
  ^prefix:
    %start = arith.subi %prior, %two : i64
    %csi = llvm.mlir.addressof @s_rep_csi_priv : !llvm.ptr
    %matches = llvm.call @term_match_at(%buf, %start, %final, %csi, %three) : (i64,i64,i64,!llvm.ptr,i64) -> i64
    %yes = arith.cmpi eq, %matches, %one : i64
    cf.cond_br %yes, ^da1, ^out(%missing : i64)
  ^da1:
    %param = arith.addi %buf, %at : i64
    %end = arith.addi %buf, %final : i64
    %parsed = llvm.call @term_parse_da1(%param, %end) : (i64,i64) -> i64
    %accepted = arith.cmpi eq, %parsed, %one : i64
    %prefix_len = arith.select %accepted, %start, %missing : i64
    cf.br ^out(%prefix_len : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  llvm.mlir.global internal @g_term_raw(false) : i1

  llvm.func internal @term_collect_input(%startup: i1, %limit: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c2 = llvm.mlir.constant(2 : i64) : i64
    %rp = llvm.mlir.addressof @g_query_raw : !llvm.ptr
    %raw = llvm.load %rp : !llvm.ptr -> i64
    cf.br ^loop(%c0, %c0 : i64, i64)
  ^loop(%len: i64, %quiet: i64):
    %full = arith.cmpi uge, %len, %limit : i64
    %waited = arith.cmpi uge, %quiet, %c2 : i64
    %stop = arith.ori %full, %waited : i1
    cf.cond_br %stop, ^parse(%len : i64), ^read(%len, %quiet : i64, i64)
  ^read(%l2: i64, %q2: i64):
    %b = llvm.call @read_byte() : () -> i64
    %got = arith.cmpi sge, %b, %c0 : i64
    cf.cond_br %got, ^store(%l2, %b : i64,i64), ^check_stop(%l2, %q2, %b : i64,i64,i64)
  ^check_stop(%length: i64, %quiet_count: i64, %result: i64):
    %timeout = llvm.mlir.constant(-1 : i64) : i64
    %waiting = arith.cmpi eq, %result, %timeout : i64
    cf.cond_br %waiting, ^idle(%length, %quiet_count : i64,i64), ^parse(%length : i64)
  ^store(%l3: i64, %b2: i64):
    %s = llvm.call @store_byte(%raw, %l3, %b2) : (i64,i64,i64) -> i64
    %nl = arith.addi %l3, %c1 : i64
    %c = arith.constant 99 : i64
    %da_final = arith.cmpi eq, %b2, %c : i64
    %look_for_reply = arith.andi %startup, %da_final : i1
    cf.cond_br %look_for_reply, ^check_da, ^loop(%nl, %c0 : i64, i64)
  ^check_da:
    %prefix_len = llvm.call @term_da1_at_end(%raw, %l3) : (i64,i64) -> i64
    %received = arith.cmpi sge, %prefix_len, %c0 : i64
    cf.cond_br %received, ^parse(%prefix_len : i64), ^loop(%nl, %c0 : i64, i64)
  ^idle(%l4: i64, %q3: i64):
    %nq = arith.addi %q3, %c1 : i64
    cf.br ^loop(%l4, %nq : i64, i64)
  ^parse(%plen: i64):
    llvm.return %plen : i64
  }





  llvm.func @term_notify_status() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c256 = llvm.mlir.constant(256 : i64) : i64
    %c31 = llvm.mlir.constant(31 : i64) : i64
    %c127 = llvm.mlir.constant(127 : i64) : i64
    %fp = llvm.mlir.addressof @g_focused : !llvm.ptr
    %focused = llvm.load %fp : !llvm.ptr -> i64
    %away = arith.cmpi eq, %focused, %c0 : i64
    cf.cond_br %away, ^check, ^out
  ^check:
    %sp = llvm.mlir.addressof @g_status : !llvm.ptr
    %src = llvm.load %sp : !llvm.ptr -> i64
    %lp = llvm.mlir.addressof @g_status_len : !llvm.ptr
    %len = llvm.load %lp : !llvm.ptr -> i64
    %nonempty = arith.cmpi sgt, %len, %c0 : i64
    cf.cond_br %nonempty, ^hash, ^out
  ^hash:
    %short = arith.cmpi ule, %len, %c256 : i64
    %n = arith.select %short, %len, %c256 : i64
    cf.br ^loop(%c0, %c1 : i64, i64)
  ^loop(%i: i64, %h: i64):
    %done = arith.cmpi uge, %i, %n : i64
    cf.cond_br %done, ^compare(%h : i64), ^body(%i, %h : i64, i64)
  ^body(%j: i64, %h2: i64):
    %p = arith.addi %src, %j : i64
    %b = llvm.call @load_byte(%p, %c0) : (i64,i64) -> i64
    %lo = arith.cmpi ule, %b, %c31 : i64
    %del = arith.cmpi eq, %b, %c127 : i64
    %bad = arith.ori %lo, %del : i1
    %clean = arith.select %bad, %c0, %b : i64
    %mul = arith.muli %h2, %c31 : i64
    %nh = arith.addi %mul, %clean : i64
    %nj = arith.addi %j, %c1 : i64
    cf.br ^loop(%nj, %nh : i64, i64)
  ^compare(%hash: i64):
    %hp = llvm.mlir.addressof @g_notify_hash : !llvm.ptr
    %old = llvm.load %hp : !llvm.ptr -> i64
    %sameh = arith.cmpi eq, %hash, %old : i64
    %nlp = llvm.mlir.addressof @g_notify_len : !llvm.ptr
    %oldn = llvm.load %nlp : !llvm.ptr -> i64
    %samen = arith.cmpi eq, %n, %oldn : i64
    %same = arith.andi %sameh, %samen : i1
    cf.cond_br %same, ^out, ^emit(%hash : i64)
  ^emit(%newhash: i64):
    %a = llvm.call @append_notify(%src, %n) : (i64,i64) -> i64
    %f = llvm.call @flush_output() : () -> i64
    %sent = arith.cmpi eq, %f, %c0 : i64
    cf.cond_br %sent, ^remember, ^out
  ^remember:
    llvm.store %newhash, %hp : i64, !llvm.ptr
    llvm.store %n, %nlp : i64, !llvm.ptr
    cf.br ^out
  ^out:
    llvm.return %c0 : i64
  }
  llvm.func @term_block_signals() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c2 = llvm.mlir.constant(2 : i64) : i64
    %c16384 = llvm.mlir.constant(16384 : i64) : i64
    %sp = llvm.mlir.addressof @g_sigset : !llvm.ptr
    %mask = arith.ori %c2, %c16384 : i64
    llvm.store %mask, %sp : i64, !llvm.ptr
    %spi = llvm.ptrtoint %sp : !llvm.ptr to i64
    %r = llvm.call @sys_rt_sigprocmask(%c0, %spi, %c0, %c8) : (i64,i64,i64,i64) -> i64
    llvm.return %r : i64
  }

  llvm.func @term_child_signals() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %sp = llvm.mlir.addressof @g_sigset : !llvm.ptr
    %si = llvm.ptrtoint %sp : !llvm.ptr to i64
    %r = llvm.call @sys_rt_sigprocmask(%c1, %si, %c0, %c8) : (i64,i64,i64,i64) -> i64
    llvm.return %r : i64
  }

  llvm.func @term_signal_pending() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c16 = llvm.mlir.constant(16 : i64) : i64
    %sp = llvm.mlir.addressof @g_sigset : !llvm.ptr
    %si = llvm.ptrtoint %sp : !llvm.ptr to i64
    %tp = llvm.mlir.addressof @g_query_raw : !llvm.ptr
    %t = llvm.load %tp : !llvm.ptr -> i64
    %z = llvm.call @memset(%t, %c0, %c16) : (i64,i64,i64) -> i64
    %r = llvm.call @sys_rt_sigtimedwait(%si, %c0, %t, %c8) : (i64,i64,i64,i64) -> i64
    llvm.return %r : i64
  }

  llvm.func @term_link_run_limit(%pos: i64, %len: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %sp = llvm.mlir.addressof @g_link_start : !llvm.ptr
    %ep = llvm.mlir.addressof @g_link_end : !llvm.ptr
    %lstart = llvm.load %sp : !llvm.ptr -> i64
    %lend = llvm.load %ep : !llvm.ptr -> i64
    %runend = arith.addi %pos, %len : i64
    %valid = arith.cmpi sge, %lstart, %c0 : i64
    %after = arith.cmpi sgt, %lstart, %pos : i64
    %before = arith.cmpi ult, %lstart, %runend : i64
    %v1 = arith.andi %valid, %after : i1
    %v2 = arith.andi %v1, %before : i1
    %dstart = arith.subi %lstart, %pos : i64
    %limit1 = arith.select %v2, %dstart, %len : i64
    %end2 = arith.addi %pos, %limit1 : i64
    %atleast = arith.cmpi uge, %pos, %lstart : i64
    %on = arith.andi %valid, %atleast : i1
    %pastpos = arith.cmpi sgt, %lend, %pos : i64
    %withrun = arith.cmpi ult, %lend, %end2 : i64
    %v3 = arith.andi %on, %pastpos : i1
    %v4 = arith.andi %v3, %withrun : i1
    %dend = arith.subi %lend, %pos : i64
    %limit2 = arith.select %v4, %dend, %limit1 : i64
    llvm.return %limit2 : i64
  }

  llvm.mlir.global internal @g_oil_image_data(0 : i64) : i64
  llvm.mlir.global internal @g_oil_image_cap(0 : i64) : i64
  llvm.mlir.global internal @g_oil_image_len(0 : i64) : i64
  llvm.mlir.global internal @g_oil_image_kitty(0 : i64) : i64
  llvm.mlir.global internal @g_oil_image_generation(0 : i64) : i64
  llvm.mlir.global internal @g_kitty_frame_reuses(false) : i1
  // Kitty payload generation (0: none; -1: a short write made it unknown),
  // then iTerm row, column, width and height.
  llvm.mlir.global internal @g_image_displayed() : !llvm.struct<(i64,i64,i64,i64,i64)> {
    %empty = llvm.mlir.zero : !llvm.struct<(i64,i64,i64,i64,i64)>
    llvm.return %empty : !llvm.struct<(i64,i64,i64,i64,i64)>
  }
  llvm.mlir.global internal @g_image_frame() : !llvm.struct<(i64,i64,i64,i64,i64)> {
    %empty = llvm.mlir.zero : !llvm.struct<(i64,i64,i64,i64,i64)>
    llvm.return %empty : !llvm.struct<(i64,i64,i64,i64,i64)>
  }
  llvm.mlir.global internal constant @s_png_magic("\89PNG\0D\0A\1A\0A") : !llvm.array<8 x i8>
  llvm.mlir.global internal constant @s_jpeg_magic("\FF\D8\FF") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_kitty_img_prefix("\1B_Gf=100,a=T,q=2,C=1,p=1,I=") : !llvm.array<27 x i8>
  llvm.mlir.global internal constant @s_kitty_img_place("\1B_Ga=p,q=2,C=1,p=1,I=") : !llvm.array<21 x i8>
  llvm.mlir.global internal constant @s_kitty_img_cols(",c=") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_kitty_img_rows(",r=") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_kitty_img_more(",m=") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_kitty_img_chunk("\1B_Gm=") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @s_kitty_img_clear("\1B_Ga=d,d=N,q=2,I=") : !llvm.array<17 x i8>
  llvm.mlir.global internal constant @s_kitty_text_clear("\1B[J") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_iterm_img_prefix("\1B]1337;File=inline=1;width=") : !llvm.array<27 x i8>
  llvm.mlir.global internal constant @s_iterm_img_height(";height=") : !llvm.array<8 x i8>
  llvm.mlir.global internal constant @s_save_terminal_cursor("\1B7") : !llvm.array<2 x i8>
  llvm.mlir.global internal constant @s_restore_terminal_cursor("\1B8") : !llvm.array<2 x i8>
  llvm.mlir.global internal constant @s_terminal_csi("\1B[") : !llvm.array<2 x i8>

  // Identify local image bytes before encoding. A sixel stream has no
  // portable offset placement: DEC $ and - can return to the page margin.
  // Return 1 for a prepared image, 0 for text, or -1 for unavailable images.
  llvm.func @term_image_prepare(%data: i64, %len: i64, %complete: i1) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %three = llvm.mlir.constant(3 : i64) : i64
    %four = llvm.mlir.constant(4 : i64) : i64
    %eight = llvm.mlir.constant(8 : i64) : i64
    %no = llvm.mlir.constant(-1 : i64) : i64
    %limit = llvm.mlir.constant(262143 : i64) : i64
    %false = llvm.mlir.constant(false) : i1
    %can_png = arith.cmpi uge, %len, %eight : i64
    cf.cond_br %can_png, ^png_magic, ^jpeg_check
  ^png_magic:
    %pp = llvm.mlir.addressof @s_png_magic : !llvm.ptr
    %pn = llvm.ptrtoint %pp : !llvm.ptr to i64
    %p = llvm.call @str_eq_n(%data, %pn, %eight) : (i64, i64, i64) -> i64
    %png = arith.cmpi ne, %p, %zero : i64
    cf.cond_br %png, ^bounded(%png : i1), ^jpeg_check
  ^jpeg_check:
    %can_jpeg = arith.cmpi uge, %len, %three : i64
    cf.cond_br %can_jpeg, ^jpeg_magic, ^text
  ^jpeg_magic:
    %jp = llvm.mlir.addressof @s_jpeg_magic : !llvm.ptr
    %jn = llvm.ptrtoint %jp : !llvm.ptr to i64
    %j = llvm.call @str_eq_n(%data, %jn, %three) : (i64, i64, i64) -> i64
    %jpeg = arith.cmpi ne, %j, %zero : i64
    cf.cond_br %jpeg, ^bounded(%false : i1), ^text
  ^bounded(%is_png: i1):
    // Whole files only; after base64 the limit also fits iTerm's single OSC.
    %in_limit = arith.cmpi ule, %len, %limit : i64
    %whole = arith.andi %complete, %in_limit : i1
    cf.cond_br %whole, ^caps, ^unavailable
  ^caps:
    %kitty_bit = llvm.mlir.constant(256 : i64) : i64
    %iterm_bit = llvm.mlir.constant(4096 : i64) : i64
    %k = llvm.call @term_cap(%kitty_bit) : (i64) -> i64
    %kitty_cap = arith.cmpi ne, %k, %zero : i64
    %kitty_on = arith.andi %kitty_cap, %is_png : i1
    cf.cond_br %kitty_on, ^alloc(%one : i64), ^iterm_check
  ^iterm_check:
    %i = llvm.call @term_cap(%iterm_bit) : (i64) -> i64
    %iterm_on = arith.cmpi ne, %i, %zero : i64
    cf.cond_br %iterm_on, ^alloc(%zero : i64), ^unavailable
  ^alloc(%kitty: i64):
    %rounded = arith.addi %len, %two : i64
    %groups = arith.divui %rounded, %three : i64
    %need = arith.muli %groups, %four : i64
    %bp = llvm.mlir.addressof @g_oil_image_data : !llvm.ptr
    %cp = llvm.mlir.addressof @g_oil_image_cap : !llvm.ptr
    %rc = llvm.call @ensure_mapping(%bp, %cp, %need) : (!llvm.ptr, !llvm.ptr, i64) -> i64
    %fail = arith.cmpi slt, %rc, %zero : i64
    cf.cond_br %fail, ^unavailable, ^encode
  ^encode:
    %dst = llvm.load %bp : !llvm.ptr -> i64
    %n = llvm.call @base64_encode(%data, %len, %dst) : (i64, i64, i64) -> i64
    %lp = llvm.mlir.addressof @g_oil_image_len : !llvm.ptr
    %kp = llvm.mlir.addressof @g_oil_image_kitty : !llvm.ptr
    llvm.store %n, %lp : i64, !llvm.ptr
    llvm.store %kitty, %kp : i64, !llvm.ptr
    %gp = llvm.mlir.addressof @g_oil_image_generation : !llvm.ptr
    %generation = llvm.load %gp : !llvm.ptr -> i64
    %next_generation = arith.addi %generation, %one : i64
    llvm.store %next_generation, %gp : i64, !llvm.ptr
    llvm.return %one : i64
  ^unavailable:
    llvm.return %no : i64
  ^text:
    llvm.return %zero : i64
  }

  // Place after the pane's text and before restoring the editor's cursor.
  llvm.func @term_image_draw(%top: i64, %left: i64, %pane_width: i64, %pane_height: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %three = llvm.mlir.constant(3 : i64) : i64
    %lp = llvm.mlir.addressof @g_oil_image_len : !llvm.ptr
    %len = llvm.load %lp : !llvm.ptr -> i64
    %empty = arith.cmpi eq, %len, %zero : i64
    cf.cond_br %empty, ^out, ^check_overlay
  ^check_overlay:
    %hp = llvm.mlir.addressof @g_oil_help_active : !llvm.ptr
    %help = llvm.load %hp : !llvm.ptr -> i64
    %overlay = arith.cmpi ne, %help, %zero : i64
    cf.cond_br %overlay, ^out, ^bounds
  ^bounds:
    // Deep window splits can force minimum pane sizes after a resize.
    %srp = llvm.mlir.addressof @g_rows : !llvm.ptr
    %scp = llvm.mlir.addressof @g_cols : !llvm.ptr
    %screen_rows = llvm.load %srp : !llvm.ptr -> i64
    %screen_cols = llvm.load %scp : !llvm.ptr -> i64
    %text_end = arith.subi %screen_rows, %one : i64
    %valid_top = arith.cmpi ult, %top, %text_end : i64
    %valid_left = arith.cmpi ult, %left, %screen_cols : i64
    // get_terminal_size floors the reported row count to three.
    %tall = arith.cmpi ugt, %screen_rows, %three : i64
    %within = arith.andi %valid_top, %valid_left : i1
    %valid = arith.andi %within, %tall : i1
    cf.cond_br %valid, ^position, ^out
  ^position:
    %available_width = arith.subi %screen_cols, %left : i64
    %available_height = arith.subi %text_end, %top : i64
    %width = arith.minui %pane_width, %available_width : i64
    %height = arith.minui %pane_height, %available_height : i64
    %row = arith.addi %top, %one : i64
    %col = arith.addi %left, %one : i64
    %c = llvm.call @emit_cup(%row, %col) : (i64, i64) -> i64
    %st = llvm.mlir.addressof @osc_st : !llvm.ptr
    %kp = llvm.mlir.addressof @g_oil_image_kitty : !llvm.ptr
    %k = llvm.load %kp : !llvm.ptr -> i64
    %kitty_on = arith.cmpi ne, %k, %zero : i64
    cf.cond_br %kitty_on, ^kitty, ^iterm
  ^kitty:
    // An image number doesn't replace another application's image ID.
    %getpid = llvm.mlir.constant(39 : i64) : i64
    %number = vl.syscall %getpid() : i64
    %gp = llvm.mlir.addressof @g_oil_image_generation : !llvm.ptr
    %generation = llvm.load %gp : !llvm.ptr -> i64
    %empty_image = llvm.mlir.zero : !llvm.struct<(i64,i64,i64,i64,i64)>
    %kitty_image = llvm.insertvalue %generation, %empty_image[0] : !llvm.struct<(i64,i64,i64,i64,i64)>
    %kitty_frame = llvm.mlir.addressof @g_image_frame : !llvm.ptr
    llvm.store %kitty_image, %kitty_frame : !llvm.struct<(i64,i64,i64,i64,i64)>, !llvm.ptr
    %reusep = llvm.mlir.addressof @g_kitty_frame_reuses : !llvm.ptr
    %reuse = llvm.load %reusep : !llvm.ptr -> i1
    %prefix = llvm.mlir.addressof @s_kitty_img_prefix : !llvm.ptr
    %prefix_len = llvm.mlir.constant(27 : i64) : i64
    %place = llvm.mlir.addressof @s_kitty_img_place : !llvm.ptr
    %place_len = llvm.mlir.constant(21 : i64) : i64
    %command = arith.select %reuse, %place, %prefix : !llvm.ptr
    %command_len = arith.select %reuse, %place_len, %prefix_len : i64
    %a = llvm.call @append_global(%command, %command_len) : (!llvm.ptr, i64) -> i64
    %an = llvm.call @append_number(%number) : (i64) -> i64
    %cp = llvm.mlir.addressof @s_kitty_img_cols : !llvm.ptr
    %ac = llvm.call @append_global(%cp, %three) : (!llvm.ptr, i64) -> i64
    %aw = llvm.call @append_number(%width) : (i64) -> i64
    %rp = llvm.mlir.addressof @s_kitty_img_rows : !llvm.ptr
    %ar = llvm.call @append_global(%rp, %three) : (!llvm.ptr, i64) -> i64
    %ah = llvm.call @append_number(%height) : (i64) -> i64
    %sem = llvm.mlir.constant(59 : i64) : i64
    cf.cond_br %reuse, ^place_cached, ^send_payload
  ^place_cached:
    // A fixed placement ID replaces the old rectangle, even after a resize.
    %delimiter = llvm.call @append_char(%sem) : (i64) -> i64
    %placed = llvm.call @append_global(%st, %two) : (!llvm.ptr, i64) -> i64
    cf.br ^out
  ^send_payload:
    %bp = llvm.mlir.addressof @g_oil_image_data : !llvm.ptr
    %buf = llvm.load %bp : !llvm.ptr -> i64
    %mp = llvm.mlir.addressof @s_kitty_img_more : !llvm.ptr
    %am = llvm.call @append_global(%mp, %three) : (!llvm.ptr, i64) -> i64
    %chunk_size = llvm.mlir.constant(4096 : i64) : i64
    cf.br ^chunk(%zero : i64)
  ^chunk(%off: i64):
    %remain = arith.subi %len, %off : i64
    %size = arith.minui %remain, %chunk_size : i64
    %more = arith.cmpi ugt, %remain, %chunk_size : i64
    %flag = arith.select %more, %one, %zero : i64
    %af = llvm.call @append_number(%flag) : (i64) -> i64
    %as = llvm.call @append_char(%sem) : (i64) -> i64
    %src = arith.addi %buf, %off : i64
    %ad = llvm.call @append_output(%src, %size) : (i64, i64) -> i64
    %end = llvm.call @append_global(%st, %two) : (!llvm.ptr, i64) -> i64
    %next = arith.addi %off, %size : i64
    cf.cond_br %more, ^continue_chunk, ^out
  ^continue_chunk:
    %prefix2 = llvm.mlir.addressof @s_kitty_img_chunk : !llvm.ptr
    %five = llvm.mlir.constant(5 : i64) : i64
    %a2 = llvm.call @append_global(%prefix2, %five) : (!llvm.ptr, i64) -> i64
    cf.br ^chunk(%next : i64)
  ^iterm:
    %iterm_bp = llvm.mlir.addressof @g_oil_image_data : !llvm.ptr
    %iterm_buf = llvm.load %iterm_bp : !llvm.ptr -> i64
    %ip = llvm.mlir.addressof @s_iterm_img_prefix : !llvm.ptr
    %il = llvm.mlir.constant(27 : i64) : i64
    %ia = llvm.call @append_global(%ip, %il) : (!llvm.ptr, i64) -> i64
    %iw = llvm.call @append_number(%width) : (i64) -> i64
    %ihp = llvm.mlir.addressof @s_iterm_img_height : !llvm.ptr
    %eight = llvm.mlir.constant(8 : i64) : i64
    %ihk = llvm.call @append_global(%ihp, %eight) : (!llvm.ptr, i64) -> i64
    %ih = llvm.call @append_number(%height) : (i64) -> i64
    %colonp = llvm.mlir.addressof @s_colon : !llvm.ptr
    %ica = llvm.call @append_global(%colonp, %one) : (!llvm.ptr, i64) -> i64
    %payload = llvm.call @append_output(%iterm_buf, %len) : (i64, i64) -> i64
    %end2 = llvm.call @append_global(%st, %two) : (!llvm.ptr, i64) -> i64
    %empty_box = llvm.mlir.zero : !llvm.struct<(i64,i64,i64,i64,i64)>
    %box_row = llvm.insertvalue %row, %empty_box[1] : !llvm.struct<(i64,i64,i64,i64,i64)>
    %box_col = llvm.insertvalue %col, %box_row[2] : !llvm.struct<(i64,i64,i64,i64,i64)>
    %box_width = llvm.insertvalue %width, %box_col[3] : !llvm.struct<(i64,i64,i64,i64,i64)>
    %box = llvm.insertvalue %height, %box_width[4] : !llvm.struct<(i64,i64,i64,i64,i64)>
    %box_frame = llvm.mlir.addressof @g_image_frame : !llvm.ptr
    llvm.store %box, %box_frame : !llvm.struct<(i64,i64,i64,i64,i64)>, !llvm.ptr
    cf.br ^out
  ^out:
    llvm.return %zero : i64
  }

  llvm.func internal @term_kitty_image_clear(%generation: i64) {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %unknown = arith.cmpi slt, %generation, %zero : i64
    cf.cond_br %unknown, ^terminate, ^check
  ^terminate:
    // Finish a possibly interrupted APC before the delete aborts its upload.
    %endp = llvm.mlir.addressof @osc_st : !llvm.ptr
    %endlen = arith.constant 2 : i64
    %end_pending = llvm.call @append_global(%endp, %endlen) : (!llvm.ptr, i64) -> i64
    cf.br ^clear
  ^check:
    %on = arith.cmpi ne, %generation, %zero : i64
    cf.cond_br %on, ^clear, ^out
  ^clear:
    %getpid = llvm.mlir.constant(39 : i64) : i64
    %number = vl.syscall %getpid() : i64
    %prefix = llvm.mlir.addressof @s_kitty_img_clear : !llvm.ptr
    %len = llvm.mlir.constant(17 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %a = llvm.call @append_global(%prefix, %len) : (!llvm.ptr, i64) -> i64
    %n = llvm.call @append_number(%number) : (i64) -> i64
    %st = llvm.mlir.addressof @osc_st : !llvm.ptr
    %s = llvm.call @append_global(%st, %two) : (!llvm.ptr, i64) -> i64
    cf.br ^out
  ^out:
    llvm.return
  }

  llvm.func @term_frame_clear() -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %three = llvm.mlir.constant(3 : i64) : i64
    %four = llvm.mlir.constant(4 : i64) : i64
    %shownp = llvm.mlir.addressof @g_image_displayed : !llvm.ptr
    %shown = llvm.load %shownp : !llvm.ptr -> !llvm.struct<(i64,i64,i64,i64,i64)>
    %prior = llvm.extractvalue %shown[0] : !llvm.struct<(i64,i64,i64,i64,i64)>
    %staged = llvm.mlir.addressof @g_image_frame : !llvm.ptr
    %empty = llvm.mlir.zero : !llvm.struct<(i64,i64,i64,i64,i64)>
    llvm.store %empty, %staged : !llvm.struct<(i64,i64,i64,i64,i64)>, !llvm.ptr
    %gp = llvm.mlir.addressof @g_oil_image_generation : !llvm.ptr
    %generation = llvm.load %gp : !llvm.ptr -> i64
    %lp = llvm.mlir.addressof @g_oil_image_len : !llvm.ptr
    %len = llvm.load %lp : !llvm.ptr -> i64
    %known = arith.cmpi sgt, %prior, %zero : i64
    %same = arith.cmpi eq, %prior, %generation : i64
    %has_image = arith.cmpi ne, %len, %zero : i64
    %unchanged = arith.andi %known, %same : i1
    %reuse = arith.andi %unchanged, %has_image : i1
    %reusep = llvm.mlir.addressof @g_kitty_frame_reuses : !llvm.ptr
    llvm.store %reuse, %reusep : i1, !llvm.ptr
    cf.cond_br %reuse, ^text_only, ^clear
  ^text_only:
    // At home, ED0 erases all cells without the graphics eviction of ED2.
    %text = llvm.mlir.addressof @s_kitty_text_clear : !llvm.ptr
    %t = llvm.call @append_global(%text, %three) : (!llvm.ptr, i64) -> i64
    llvm.return %t : i64
  ^clear:
    llvm.call @term_kitty_image_clear(%prior) : (i64) -> ()
    %unknown = arith.cmpi slt, %prior, %zero : i64
    cf.cond_br %unknown, ^reset, ^full
  ^reset:
    // The home and SGR at frame start could have fallen inside the old APC.
    %home = llvm.mlir.addressof @esc_home : !llvm.ptr
    %h = llvm.call @append_global(%home, %three) : (!llvm.ptr, i64) -> i64
    %sgr = llvm.mlir.addressof @esc_reset : !llvm.ptr
    %r = llvm.call @append_global(%sgr, %four) : (!llvm.ptr, i64) -> i64
    cf.br ^full
  ^full:
    // iTerm images occupy cells, so erasing the frame erases them.
    %cl = llvm.mlir.addressof @esc_clear : !llvm.ptr
    %a = llvm.call @append_global(%cl, %four) : (!llvm.ptr, i64) -> i64
    llvm.return %a : i64
  }

  llvm.func internal @term_frame_image_finish() {
    %reusep = llvm.mlir.addressof @g_kitty_frame_reuses : !llvm.ptr
    %reuse = llvm.load %reusep : !llvm.ptr -> i1
    cf.cond_br %reuse, ^check_placement, ^out
  ^check_placement:
    %staged = llvm.mlir.addressof @g_image_frame : !llvm.ptr
    %image = llvm.load %staged : !llvm.ptr -> !llvm.struct<(i64,i64,i64,i64,i64)>
    %generation = llvm.extractvalue %image[0] : !llvm.struct<(i64,i64,i64,i64,i64)>
    %zero = arith.constant 0 : i64
    %hidden = arith.cmpi eq, %generation, %zero : i64
    cf.cond_br %hidden, ^hide, ^out
  ^hide:
    // The image no longer has a visible pane (e.g. an overlay or a resize).
    %shownp = llvm.mlir.addressof @g_image_displayed : !llvm.ptr
    %shown = llvm.load %shownp : !llvm.ptr -> !llvm.struct<(i64,i64,i64,i64,i64)>
    %prior = llvm.extractvalue %shown[0] : !llvm.struct<(i64,i64,i64,i64,i64)>
    llvm.call @term_kitty_image_clear(%prior) : (i64) -> ()
    cf.br ^out
  ^out:
    llvm.return
  }

  llvm.func internal @term_frame_result(%result: i64, %discarded: i1) {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %staged = llvm.mlir.addressof @g_image_frame : !llvm.ptr
    %image = llvm.load %staged : !llvm.ptr -> !llvm.struct<(i64,i64,i64,i64,i64)>
    %shownp = llvm.mlir.addressof @g_image_displayed : !llvm.ptr
    %sent = arith.cmpi eq, %result, %zero : i64
    cf.cond_br %sent, ^publish, ^failed
  ^publish:
    llvm.store %image, %shownp : !llvm.struct<(i64,i64,i64,i64,i64)>, !llvm.ptr
    cf.br ^out
  ^failed:
    llvm.call @term_invalidate_location() : () -> ()
    // Allocation failures send no frame bytes; short writes may have
    // transmitted or deleted an image and must not trust the old cache.
    cf.cond_br %discarded, ^out, ^short_write
  ^short_write:
    %shown = llvm.load %shownp : !llvm.ptr -> !llvm.struct<(i64,i64,i64,i64,i64)>
    %prior = llvm.extractvalue %shown[0] : !llvm.struct<(i64,i64,i64,i64,i64)>
    %next = llvm.extractvalue %image[0] : !llvm.struct<(i64,i64,i64,i64,i64)>
    %either = arith.ori %prior, %next : i64
    %involved = arith.cmpi ne, %either, %zero : i64
    cf.cond_br %involved, ^unknown, ^out
  ^unknown:
    %unknown_generation = arith.constant -1 : i64
    %unknown_image = llvm.insertvalue %unknown_generation, %shown[0] : !llvm.struct<(i64,i64,i64,i64,i64)>
    llvm.store %unknown_image, %shownp : !llvm.struct<(i64,i64,i64,i64,i64)>, !llvm.ptr
    cf.br ^out
  ^out:
    llvm.return
  }

  // On suspend/exit there is no repaint. Erase just the iTerm image cells.
  llvm.func @term_image_clear() -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %shownp = llvm.mlir.addressof @g_image_displayed : !llvm.ptr
    %shown = llvm.load %shownp : !llvm.ptr -> !llvm.struct<(i64,i64,i64,i64,i64)>
    %empty = llvm.mlir.zero : !llvm.struct<(i64,i64,i64,i64,i64)>
    llvm.store %empty, %shownp : !llvm.struct<(i64,i64,i64,i64,i64)>, !llvm.ptr
    %generation = llvm.extractvalue %shown[0] : !llvm.struct<(i64,i64,i64,i64,i64)>
    llvm.call @term_kitty_image_clear(%generation) : (i64) -> ()
    %rows = llvm.extractvalue %shown[4] : !llvm.struct<(i64,i64,i64,i64,i64)>
    %on = arith.cmpi ne, %rows, %zero : i64
    cf.cond_br %on, ^begin, ^out
  ^begin:
    // The terminal may have resized since the last paint. An out-of-range
    // CUP clamps to the screen edge, so erase only the visible intersection.
    %size = llvm.call @term_read_size() : () -> !llvm.struct<(i64,i64)>
    %screen_rows = llvm.extractvalue %size[0] : !llvm.struct<(i64,i64)>
    %screen_cols = llvm.extractvalue %size[1] : !llvm.struct<(i64,i64)>
    %row = llvm.extractvalue %shown[1] : !llvm.struct<(i64,i64,i64,i64,i64)>
    %col = llvm.extractvalue %shown[2] : !llvm.struct<(i64,i64,i64,i64,i64)>
    %visible_row = arith.cmpi ule, %row, %screen_rows : i64
    %visible_col = arith.cmpi ule, %col, %screen_cols : i64
    %visible = arith.andi %visible_row, %visible_col : i1
    cf.cond_br %visible, ^clip, ^out
  ^clip:
    %cols = llvm.extractvalue %shown[3] : !llvm.struct<(i64,i64,i64,i64,i64)>
    %last_col = arith.addi %screen_cols, %one : i64
    %available_cols = arith.subi %last_col, %col : i64
    %erase_cols = arith.minui %cols, %available_cols : i64
    %image_end = arith.addi %row, %rows : i64
    %screen_end = arith.addi %screen_rows, %one : i64
    %endrow = arith.minui %image_end, %screen_end : i64
    %save = llvm.mlir.addressof @s_save_terminal_cursor : !llvm.ptr
    %sv = llvm.call @append_global(%save, %two) : (!llvm.ptr, i64) -> i64
    %csi = llvm.mlir.addressof @s_terminal_csi : !llvm.ptr
    %x = llvm.mlir.constant(88 : i64) : i64
    cf.br ^erase(%row : i64)
  ^erase(%r: i64):
    %pos = llvm.call @emit_cup(%r, %col) : (i64, i64) -> i64
    %s = llvm.call @append_global(%csi, %two) : (!llvm.ptr, i64) -> i64
    %n = llvm.call @append_number(%erase_cols) : (i64) -> i64
    %ech = llvm.call @append_char(%x) : (i64) -> i64
    %next = arith.addi %r, %one : i64
    %more = arith.cmpi ult, %next, %endrow : i64
    cf.cond_br %more, ^erase(%next : i64), ^restore
  ^restore:
    %restore = llvm.mlir.addressof @s_restore_terminal_cursor : !llvm.ptr
    %re = llvm.call @append_global(%restore, %two) : (!llvm.ptr, i64) -> i64
    cf.br ^out
  ^out:
    llvm.return %zero : i64
  }

  llvm.func @term_link_try(%pos: i64, %end: i64, %pat: !llvm.ptr, %patlen: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c2048 = llvm.mlir.constant(2048 : i64) : i64
    %c33 = llvm.mlir.constant(33 : i64) : i64
    %c126 = llvm.mlir.constant(126 : i64) : i64
    %pp = llvm.ptrtoint %pat : !llvm.ptr to i64
    %avail = arith.subi %end, %pos : i64
    %fits = arith.cmpi uge, %avail, %patlen : i64
    cf.cond_br %fits, ^check, ^no
  ^check:
    %text = llvm.call @pt_borrow_text() : () -> i64
    %start = arith.addi %text, %pos : i64
    %eq = llvm.call @bytes_equal(%start, %pp, %patlen) : (i64,i64,i64) -> i1
    cf.cond_br %eq, ^extend, ^no
  ^extend:
    // Probe one byte past the maximum so that an exactly fitting URI is
    // accepted, but an overlong destination is never truncated.
    %probe = arith.addi %c2048, %c1 : i64
    %max_end = arith.addi %pos, %probe : i64
    %limit = arith.minui %end, %max_end : i64
    %q0 = arith.addi %pos, %patlen : i64
    cf.br ^scan(%q0 : i64)
  ^scan(%qs: i64):
    %atend = arith.cmpi uge, %qs, %limit : i64
    cf.cond_br %atend, ^found(%qs : i64), ^body(%qs : i64)
  ^body(%q2: i64):
    %b2 = llvm.call @load_byte(%text, %q2) : (i64,i64) -> i64
    %lo = arith.cmpi uge, %b2, %c33 : i64
    %hi = arith.cmpi ule, %b2, %c126 : i64
    %ok = arith.andi %lo, %hi : i1
    %c34 = llvm.mlir.constant(34 : i64) : i64
    %isquote = arith.cmpi eq, %b2, %c34 : i64
    %c39 = llvm.mlir.constant(39 : i64) : i64
    %isapos = arith.cmpi eq, %b2, %c39 : i64
    %c60 = llvm.mlir.constant(60 : i64) : i64
    %islt = arith.cmpi eq, %b2, %c60 : i64
    %c62 = llvm.mlir.constant(62 : i64) : i64
    %isgt = arith.cmpi eq, %b2, %c62 : i64
    %bad0 = arith.ori %isquote, %isapos : i1
    %bad1 = arith.ori %bad0, %islt : i1
    %bad2 = arith.ori %bad1, %isgt : i1
    %cfalse = llvm.mlir.constant(0 : i1) : i1
    %notbad = arith.cmpi eq, %bad2, %cfalse : i1
    %keep = arith.andi %ok, %notbad : i1
    cf.cond_br %keep, ^nextchar, ^found(%q2 : i64)
  ^nextchar:
    %nq = arith.addi %q2, %c1 : i64
    cf.br ^scan(%nq : i64)
  ^found(%qend: i64):
    %span = arith.subi %qend, %pos : i64
    %has_destination = arith.cmpi ugt, %span, %patlen : i64
    %fits_limit = arith.cmpi ule, %span, %c2048 : i64
    %valid = arith.andi %has_destination, %fits_limit : i1
    cf.cond_br %valid, ^save, ^no
  ^save:
    %sp = llvm.mlir.addressof @g_link_start : !llvm.ptr
    %ep = llvm.mlir.addressof @g_link_end : !llvm.ptr
    llvm.store %pos, %sp : i64, !llvm.ptr
    llvm.store %qend, %ep : i64, !llvm.ptr
    llvm.return %c1 : i64
  ^no:
    llvm.return %c0 : i64
  }

  llvm.func internal @term_link_reset(%start: i64) {
    %missing = arith.constant -1 : i64
    %sp = llvm.mlir.addressof @g_link_start : !llvm.ptr
    %ep = llvm.mlir.addressof @g_link_end : !llvm.ptr
    llvm.store %missing, %sp : i64, !llvm.ptr
    llvm.store %start, %ep : i64, !llvm.ptr
    llvm.return
  }

  // Look for starts only in the current run or before the pointer; the
  // destination itself can extend beyond that bound.
  llvm.func internal @term_link_scan(%start: i64, %limit: i64, %end: i64) {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c64 = llvm.mlir.constant(64 : i64) : i64
    %c7 = llvm.mlir.constant(7 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c6 = llvm.mlir.constant(6 : i64) : i64
    %cap = llvm.call @term_cap(%c64) : (i64) -> i64
    %on = arith.cmpi ne, %cap, %c0 : i64
    cf.cond_br %on, ^loop(%start : i64), ^miss(%end : i64)
  ^loop(%pos: i64):
    %done = arith.cmpi uge, %pos, %limit : i64
    cf.cond_br %done, ^miss(%limit : i64), ^try(%pos : i64)
  ^try(%p: i64):
    %h = llvm.mlir.addressof @s_uri_http : !llvm.ptr
    %r1 = llvm.call @term_link_try(%p, %end, %h, %c7) : (i64,i64,!llvm.ptr,i64) -> i64
    %ok1 = arith.cmpi ne, %r1, %c0 : i64
    cf.cond_br %ok1, ^out, ^try2(%p : i64)
  ^try2(%p2: i64):
    %hs = llvm.mlir.addressof @s_uri_https : !llvm.ptr
    %r = llvm.call @term_link_try(%p2, %end, %hs, %c8) : (i64,i64,!llvm.ptr,i64) -> i64
    %ok = arith.cmpi ne, %r, %c0 : i64
    cf.cond_br %ok, ^out, ^try3(%p2 : i64)
  ^try3(%px: i64):
    %fp = llvm.mlir.addressof @s_uri_ftp : !llvm.ptr
    %r3 = llvm.call @term_link_try(%px, %end, %fp, %c6) : (i64,i64,!llvm.ptr,i64) -> i64
    %ok3 = arith.cmpi ne, %r3, %c0 : i64
    cf.cond_br %ok3, ^out, ^try4(%px : i64)
  ^try4(%py: i64):
    %mp = llvm.mlir.addressof @s_uri_mailto : !llvm.ptr
    %r4 = llvm.call @term_link_try(%py, %end, %mp, %c7) : (i64,i64,!llvm.ptr,i64) -> i64
    %ok4 = arith.cmpi ne, %r4, %c0 : i64
    cf.cond_br %ok4, ^out, ^try5(%py : i64)
  ^try5(%pz: i64):
    %fip = llvm.mlir.addressof @s_uri_filelink : !llvm.ptr
    %r5 = llvm.call @term_link_try(%pz, %end, %fip, %c7) : (i64,i64,!llvm.ptr,i64) -> i64
    %ok5 = arith.cmpi ne, %r5, %c0 : i64
    cf.cond_br %ok5, ^out, ^nextchar(%pz : i64)
  ^nextchar(%p3: i64):
    %np = arith.addi %p3, %c1 : i64
    cf.br ^loop(%np : i64)
  ^miss(%resume: i64):
    llvm.call @term_link_reset(%resume) : (i64) -> ()
    cf.br ^out
  ^out:
    llvm.return
  }

  llvm.func internal @term_link_hit(%line: i64, %pos: i64) -> i1 {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %no = arith.constant false
    %start = llvm.call @line_start(%line) : (i64) -> i64
    %end = llvm.call @line_end_offset(%line) : (i64) -> i64
    %in_line = arith.cmpi ult, %pos, %end : i64
    cf.cond_br %in_line, ^begin, ^out(%no : i1)
  ^begin:
    %limit = arith.addi %pos, %one : i64
    %sp = llvm.mlir.addressof @g_link_start : !llvm.ptr
    %ep = llvm.mlir.addressof @g_link_end : !llvm.ptr
    cf.br ^scan(%start : i64)
  ^scan(%from: i64):
    llvm.call @term_link_scan(%from, %limit, %end) : (i64,i64,i64) -> ()
    %ls = llvm.load %sp : !llvm.ptr -> i64
    %valid = arith.cmpi sge, %ls, %zero : i64
    cf.cond_br %valid, ^range, ^out(%no : i1)
  ^range:
    %le = llvm.load %ep : !llvm.ptr -> i64
    %inside = arith.cmpi ult, %pos, %le : i64
    cf.cond_br %inside, ^out(%inside : i1), ^scan(%le : i64)
  ^out(%hit: i1):
    llvm.return %hit : i1
  }

  llvm.func @term_link_emit(%pos: i64, %n: i64, %end: i64, %hidden: i1) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %ap = llvm.mlir.addressof @g_link_active : !llvm.ptr
    %active = llvm.load %ap : !llvm.ptr -> i64
    %ep = llvm.mlir.addressof @g_link_end : !llvm.ptr
    %lend = llvm.load %ep : !llvm.ptr -> i64
    %past = arith.cmpi uge, %pos, %lend : i64
    %activeb = arith.cmpi ne, %active, %c0 : i64
    %both = arith.andi %activeb, %past : i1
    cf.cond_br %both, ^close, ^refresh
  ^close:
    %cl = llvm.call @append_osc8_close() : () -> i64
    llvm.store %c0, %ap : i64, !llvm.ptr
    cf.br ^refresh
  ^refresh:
    cf.cond_br %past, ^scan, ^visibility
  ^scan:
    %limit = arith.addi %pos, %n : i64
    llvm.call @term_link_scan(%pos, %limit, %end) : (i64,i64,i64) -> ()
    cf.br ^visibility
  ^visibility:
    cf.cond_br %hidden, ^out, ^open
  ^open:
    %sp = llvm.mlir.addressof @g_link_start : !llvm.ptr
    %lstart = llvm.load %sp : !llvm.ptr -> i64
    %valid = arith.cmpi sge, %lstart, %c0 : i64
    %atstart = arith.cmpi uge, %pos, %lstart : i64
    %new_end = llvm.load %ep : !llvm.ptr -> i64
    %inside = arith.cmpi ult, %pos, %new_end : i64
    %a1 = arith.andi %valid, %atstart : i1
    %a2 = arith.andi %a1, %inside : i1
    %cur = llvm.load %ap : !llvm.ptr -> i64
    %notactive = arith.cmpi eq, %cur, %c0 : i64
    %emit = arith.andi %a2, %notactive : i1
    cf.cond_br %emit, ^doemit, ^out
  ^doemit:
    %text = llvm.call @pt_borrow_text() : () -> i64
    %uri = arith.addi %text, %lstart : i64
    %len = arith.subi %new_end, %lstart : i64
    %o = llvm.call @append_osc8(%uri, %len, %lstart) : (i64,i64,i64) -> i64
    llvm.store %c1, %ap : i64, !llvm.ptr
    cf.br ^out
  ^out:
    llvm.return %c0 : i64
  }
  llvm.func @term_collect_osc52_reply() -> !llvm.struct<(i64,i64)> {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %two = arith.constant 2 : i64
    %seven = arith.constant 7 : i64
    %esc = arith.constant 27 : i64
    %backslash = arith.constant 92 : i64
    // 96 KiB accommodates the encoded form of a 64 KiB clipboard plus
    // framing and typeahead. Keep the smaller capture for startup.
    %limit = arith.constant 98304 : i64
    %rp = llvm.mlir.addressof @g_query_raw : !llvm.ptr
    %cp = llvm.mlir.addressof @g_query_raw_cap : !llvm.ptr
    %reserved = llvm.call @ensure_mapping(%rp, %cp, %limit) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %failed = arith.cmpi slt, %reserved, %zero : i64
    cf.cond_br %failed, ^out(%zero, %zero : i64,i64), ^collect
  ^collect:
    %startup = arith.constant false
    %len = llvm.call @term_collect_input(%startup, %limit) : (i1,i64) -> i64
    %raw = llvm.load %rp : !llvm.ptr -> i64
    %prefix = llvm.mlir.addressof @query_osc52 : !llvm.ptr
    cf.br ^loop(%zero, %zero, %zero : i64,i64,i64)
  ^loop(%i: i64, %text: i64, %result: i64):
    %done = arith.cmpi uge, %i, %len : i64
    cf.cond_br %done, ^out(%text, %result : i64,i64), ^check_prefix
  ^check_prefix:
    %has_prefix = llvm.call @term_match_at(%raw, %i, %len, %prefix, %seven) : (i64,i64,i64,!llvm.ptr,i64) -> i64
    %reply = arith.cmpi ne, %has_prefix, %zero : i64
    %body = arith.addi %i, %seven : i64
    cf.cond_br %reply, ^scan(%body : i64), ^requeue
  ^scan(%at: i64):
    %more = arith.cmpi ult, %at, %len : i64
    cf.cond_br %more, ^byte, ^requeue
  ^byte:
    %byte = llvm.call @load_byte(%raw, %at) : (i64,i64) -> i64
    %next = arith.addi %at, %one : i64
    %bell = arith.cmpi eq, %byte, %seven : i64
    cf.cond_br %bell, ^frame(%next : i64), ^check_escape
  ^check_escape:
    %escape = arith.cmpi eq, %byte, %esc : i64
    cf.cond_br %escape, ^check_st, ^scan(%next : i64)
  ^check_st:
    %has_next = arith.cmpi ult, %next, %len : i64
    cf.cond_br %has_next, ^st, ^requeue
  ^st:
    %byte_after_esc = llvm.call @load_byte(%raw, %next) : (i64,i64) -> i64
    %terminated = arith.cmpi eq, %byte_after_esc, %backslash : i64
    %after_st = arith.addi %at, %two : i64
    cf.cond_br %terminated, ^frame(%after_st : i64), ^requeue
  ^frame(%after: i64):
    %first = arith.cmpi eq, %result, %zero : i64
    cf.cond_br %first, ^decode, ^loop(%after, %text, %result : i64,i64,i64)
  ^decode:
    %encoded = arith.addi %raw, %body : i64
    %encoded_len = arith.subi %at, %body : i64
    // Decoding contracts toward the start of the current frame, leaving the
    // unread suffix intact. Oil consumes this view before reading again.
    %decoded = llvm.call @base64_decode(%encoded, %encoded_len, %encoded) : (i64,i64,i64) -> i64
    %used = arith.maxsi %decoded, %zero : i64
    cf.br ^loop(%after, %encoded, %used : i64,i64,i64)
  ^requeue:
    %key = llvm.call @load_byte(%raw, %i) : (i64,i64) -> i64
    %queued = llvm.call @term_queue_byte(%key) : (i64) -> i64
    %advance = arith.addi %i, %one : i64
    cf.br ^loop(%advance, %text, %result : i64,i64,i64)
  ^out(%payload: i64, %size: i64):
    %empty = llvm.mlir.undef : !llvm.struct<(i64,i64)>
    %with_payload = llvm.insertvalue %payload, %empty[0] : !llvm.struct<(i64,i64)>
    %reply_data = llvm.insertvalue %size, %with_payload[1] : !llvm.struct<(i64,i64)>
    llvm.return %reply_data : !llvm.struct<(i64,i64)>
  }
  llvm.mlir.global internal @g_term_cwd_dirty(true) : i1

  llvm.func internal @term_cwd_changed() {
    %dirty = arith.constant true
    %slot = llvm.mlir.addressof @g_term_cwd_dirty : !llvm.ptr
    llvm.store %dirty, %slot : i1, !llvm.ptr
    llvm.return
  }

  llvm.func internal @term_invalidate_location() {
    %unknown = arith.constant -1 : i64
    %lp = llvm.mlir.addressof @g_title_len : !llvm.ptr
    llvm.store %unknown, %lp : i64, !llvm.ptr
    llvm.call @term_cwd_changed() : () -> ()
    llvm.return
  }

  llvm.func internal @term_emit_cwd() {
    %slot = llvm.mlir.addressof @g_term_cwd_dirty : !llvm.ptr
    %dirty = llvm.load %slot : !llvm.ptr -> i1
    cf.cond_br %dirty, ^query, ^out
  ^query:
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %slash = arith.constant 47 : i64
    %cap = arith.constant 4096 : i64
    %clean = arith.constant false
    llvm.store %clean, %slot : i1, !llvm.ptr
    %buf = llvm.alloca %cap x i8 : (i64) -> !llvm.ptr
    %path = llvm.ptrtoint %buf : !llvm.ptr to i64
    %bytes = llvm.call @sys_getcwd(%path, %cap) : (i64,i64) -> i64
    %valid = arith.cmpi sgt, %bytes, %one : i64
    cf.cond_br %valid, ^prefix, ^out
  ^prefix:
    %first = llvm.call @load_byte(%path, %zero) : (i64,i64) -> i64
    %absolute = arith.cmpi eq, %first, %slash : i64
    cf.cond_br %absolute, ^emit, ^out
  ^emit:
    %len = arith.subi %bytes, %one : i64
    %appended = llvm.call @append_osc7(%path, %len) : (i64,i64) -> i64
    cf.br ^out
  ^out:
    llvm.return
  }

  llvm.func @term_emit_title() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %oap = llvm.mlir.addressof @g_oil_active : !llvm.ptr
    %oa = llvm.load %oap : !llvm.ptr -> i64
    %inoil = arith.cmpi ne, %oa, %c0 : i64
    %pp = llvm.mlir.addressof @g_path : !llvm.ptr
    %path = llvm.load %pp : !llvm.ptr -> i64
    %ocp = llvm.mlir.addressof @g_oil_cwd : !llvm.ptr
    %ocwd = llvm.load %ocp : !llvm.ptr -> i64
    %sel = arith.select %inoil, %ocwd, %path : i64
    %len = llvm.call @strlen(%sel) : (i64) -> i64
    %lp = llvm.mlir.addressof @g_title_len : !llvm.ptr
    %oldlen = llvm.load %lp : !llvm.ptr -> i64
    %same = arith.cmpi eq, %len, %oldlen : i64
    cf.cond_br %same, ^checkbytes, ^emit(%sel, %len : i64, i64)
  ^checkbytes:
    %bp = llvm.mlir.addressof @g_title_buf : !llvm.ptr
    %buf = llvm.load %bp : !llvm.ptr -> i64
    %eq = llvm.call @str_eq_n(%buf, %sel, %len) : (i64,i64,i64) -> i64
    %changed = arith.cmpi eq, %eq, %c0 : i64
    cf.cond_br %changed, ^emit(%sel, %len : i64, i64), ^out
  ^emit(%src: i64, %n: i64):
    %bp2 = llvm.mlir.addressof @g_title_buf : !llvm.ptr
    %buf2 = llvm.load %bp2 : !llvm.ptr -> i64
    %cp = llvm.call @copy_bytes(%buf2, %src, %n) : (i64,i64,i64) -> i64
    %z = arith.addi %buf2, %n : i64
    %zs = llvm.call @store_byte(%z, %c0, %c0) : (i64,i64,i64) -> i64
    llvm.store %n, %lp : i64, !llvm.ptr
    %t = llvm.call @append_title(%src, %n) : (i64,i64) -> i64
    cf.br ^out
  ^out:
    llvm.call @term_emit_cwd() : () -> ()
    llvm.return %c0 : i64
  }

  llvm.func @term_link_close() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %ap = llvm.mlir.addressof @g_link_active : !llvm.ptr
    %v = llvm.load %ap : !llvm.ptr -> i64
    %on = arith.cmpi ne, %v, %c0 : i64
    cf.cond_br %on, ^emit, ^out
  ^emit:
    %r = llvm.call @append_osc8_close() : () -> i64
    llvm.store %c0, %ap : i64, !llvm.ptr
    cf.br ^out
  ^out:
    llvm.return %c0 : i64
  }
  llvm.func @term_setup() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c3 = llvm.mlir.constant(3 : i64) : i64
    %c4 = llvm.mlir.constant(4 : i64) : i64
    %o = llvm.call @term_apply_overrides() : () -> i64
    %capp = llvm.mlir.addressof @g_term_caps : !llvm.ptr
    %capv = llvm.load %capp : !llvm.ptr -> i64
    %rawp = llvm.mlir.addressof @g_term_raw : !llvm.ptr
    %raw = llvm.load %rawp : !llvm.ptr -> i1
    %non_screen_mask = arith.constant -2049 : i64
    %forced_caps = arith.andi %capv, %non_screen_mask : i64
    %not_forced = arith.cmpi eq, %forced_caps, %c0 : i64
    %negotiate = arith.andi %raw, %not_forced : i1
    cf.cond_br %negotiate, ^query, ^applymodes
  ^query:
    // Kitty specifies the primary device attributes query as the end marker.
    %q1 = llvm.mlir.addressof @kitty_query : !llvm.ptr
    %a1 = llvm.call @append_global(%q1, %c4) : (!llvm.ptr,i64) -> i64
    %q2 = llvm.mlir.addressof @query_da1 : !llvm.ptr
    %a2 = llvm.call @append_global(%q2, %c3) : (!llvm.ptr,i64) -> i64
    %f = llvm.call @flush_output() : () -> i64
    %startup = arith.constant true
    %startup_limit = arith.constant 8192 : i64
    %len = llvm.call @term_collect_input(%startup, %startup_limit) : (i1,i64) -> i64
    %rp = llvm.mlir.addressof @g_query_raw : !llvm.ptr
    %raw_input = llvm.load %rp : !llvm.ptr -> i64
    %parsed = llvm.call @term_parse_replies(%raw_input, %len) : (i64,i64) -> i64
    cf.br ^applymodes
  ^applymodes:
    llvm.call @term_enable_modes() : () -> ()
    llvm.return %c0 : i64
  }

  llvm.func @term_sync_on() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %on = llvm.call @term_cap(%c32) : (i64) -> i64
    %yes = arith.cmpi ne, %on, %c0 : i64
    cf.cond_br %yes, ^checkactive, ^out
  ^checkactive:
    %ap = llvm.mlir.addressof @g_sync_active : !llvm.ptr
    %active = llvm.load %ap : !llvm.ptr -> i64
    %not = arith.cmpi eq, %active, %c0 : i64
    cf.cond_br %not, ^emit, ^out
  ^emit:
    %p = llvm.mlir.addressof @sync_on : !llvm.ptr
    %a = llvm.call @append_global(%p, %c8) : (!llvm.ptr,i64) -> i64
    llvm.store %c1, %ap : i64, !llvm.ptr
    cf.br ^out
  ^out:
    llvm.return %c0 : i64
  }

  llvm.func @term_sync_off() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %ap = llvm.mlir.addressof @g_sync_active : !llvm.ptr
    %active = llvm.load %ap : !llvm.ptr -> i64
    %yes = arith.cmpi ne, %active, %c0 : i64
    cf.cond_br %yes, ^emit, ^out
  ^emit:
    %p = llvm.mlir.addressof @sync_off : !llvm.ptr
    %a = llvm.call @append_global(%p, %c8) : (!llvm.ptr,i64) -> i64
    llvm.store %c0, %ap : i64, !llvm.ptr
    cf.br ^out
  ^out:
    llvm.return %c0 : i64
  }

  llvm.func @term_pointer(%ptr: !llvm.ptr, %len: i64, %shape: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c512 = llvm.mlir.constant(512 : i64) : i64
    %cap = llvm.call @term_cap(%c512) : (i64) -> i64
    %yes = arith.cmpi ne, %cap, %c0 : i64
    cf.cond_br %yes, ^checkshape, ^out
  ^checkshape:
    %sp = llvm.mlir.addressof @g_pointer_shape : !llvm.ptr
    %old = llvm.load %sp : !llvm.ptr -> i64
    %diff = arith.cmpi ne, %old, %shape : i64
    cf.cond_br %diff, ^emit, ^out
  ^emit:
    %c5 = llvm.mlir.constant(5 : i64) : i64
    %c2 = llvm.mlir.constant(2 : i64) : i64
    %pp = llvm.mlir.addressof @pointer_prefix : !llvm.ptr
    %pa = llvm.call @append_global(%pp, %c5) : (!llvm.ptr,i64) -> i64
    %a = llvm.call @append_global(%ptr, %len) : (!llvm.ptr,i64) -> i64
    %stp = llvm.mlir.addressof @osc_st : !llvm.ptr
    %sa = llvm.call @append_global(%stp, %c2) : (!llvm.ptr,i64) -> i64
    %f = llvm.call @flush_output() : () -> i64
    %sent = arith.cmpi eq, %f, %c0 : i64
    cf.cond_br %sent, ^remember, ^out
  ^remember:
    llvm.store %shape, %sp : i64, !llvm.ptr
    cf.br ^out
  ^out:
    llvm.return %c0 : i64
  }

  llvm.func @term_suspend() -> i64 {
    %all = llvm.call @term_all_modes() : () -> i64
    %z = llvm.mlir.constant(0 : i64) : i64
    %ic = llvm.call @term_image_clear() : () -> i64
    %m = llvm.call @term_apply_modes(%all, %z) : (i64,i64) -> i64
    %f = llvm.call @flush_output() : () -> i64
    llvm.return %f : i64
  }

  llvm.func @term_resume() -> i64 {
    llvm.call @term_invalidate_location() : () -> ()
    %all = llvm.call @term_all_modes() : () -> i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %m = llvm.call @term_apply_modes(%all, %one) : (i64,i64) -> i64
    %f = llvm.call @flush_output() : () -> i64
    llvm.return %f : i64
  }

  llvm.func @term_restore() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c10 = llvm.mlir.constant(10 : i64) : i64
    %c6 = llvm.mlir.constant(6 : i64) : i64
    %c7 = llvm.mlir.constant(7 : i64) : i64
    %c2 = llvm.mlir.constant(2 : i64) : i64
    %ic = llvm.call @term_image_clear() : () -> i64
    %all = llvm.call @term_all_modes() : () -> i64
    %m = llvm.call @term_apply_modes(%all, %c0) : (i64,i64) -> i64
    %lc = llvm.call @term_link_close() : () -> i64
    %syncoff = llvm.call @term_sync_off() : () -> i64
    %dptr = llvm.mlir.addressof @s_pointer_default : !llvm.ptr
    %pr = llvm.call @term_pointer(%dptr, %c7, %c2) : (!llvm.ptr,i64,i64) -> i64
    %lsp = llvm.call @lsp_stop() : () -> i64
    %syn = llvm.call @syntax_stop() : () -> i64
    %cp = llvm.mlir.addressof @esc_show_cursor : !llvm.ptr
    %w = llvm.call @append_global(%cp, %c10) : (!llvm.ptr,i64) -> i64
    %ro = llvm.call @raw_off() : () -> i64
    %f = llvm.call @flush_output() : () -> i64
    llvm.return %c0 : i64
  }

  llvm.func internal @term_read_size() -> !llvm.struct<(i64,i64)> {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c2 = llvm.mlir.constant(2 : i64) : i64
    %req = llvm.mlir.constant(21523 : i64) : i64
    %wp = llvm.mlir.addressof @g_winsize : !llvm.ptr
    %wsz = llvm.load %wp : !llvm.ptr -> i64
    %r = llvm.call @sys_ioctl(%c1, %req, %wsz) : (i64,i64,i64) -> i64
    %bad = arith.cmpi slt, %r, %c0 : i64
    cf.cond_br %bad, ^size(%c0, %c0 : i64, i64), ^read
  ^read:
    %rp = llvm.inttoptr %wsz : i64 to !llvm.ptr
    %rows16 = llvm.load %rp : !llvm.ptr -> i16
    %rows = llvm.zext %rows16 : i16 to i64
    %twop = arith.addi %wsz, %c2 : i64
    %cp2 = llvm.inttoptr %twop : i64 to !llvm.ptr
    %cols16 = llvm.load %cp2 : !llvm.ptr -> i16
    %cols = llvm.zext %cols16 : i16 to i64
    cf.br ^size(%rows, %cols : i64, i64)
  ^size(%height: i64, %width: i64):
    %empty = llvm.mlir.undef : !llvm.struct<(i64,i64)>
    %h = llvm.insertvalue %height, %empty[0] : !llvm.struct<(i64,i64)>
    %size = llvm.insertvalue %width, %h[1] : !llvm.struct<(i64,i64)>
    llvm.return %size : !llvm.struct<(i64,i64)>
  }

  llvm.func @get_terminal_size() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c3 = llvm.mlir.constant(3 : i64) : i64
    %c24 = llvm.mlir.constant(24 : i64) : i64
    %c80 = llvm.mlir.constant(80 : i64) : i64
    %size = llvm.call @term_read_size() : () -> !llvm.struct<(i64,i64)>
    %rows = llvm.extractvalue %size[0] : !llvm.struct<(i64,i64)>
    %cols = llvm.extractvalue %size[1] : !llvm.struct<(i64,i64)>
    %rz = arith.cmpi eq, %rows, %c0 : i64
    %cz = arith.cmpi eq, %cols, %c0 : i64
    %min_rows = arith.maxui %rows, %c3 : i64
    %rows2 = arith.select %rz, %c24, %min_rows : i64
    %cols2 = arith.select %cz, %c80, %cols : i64
    %rowp = llvm.mlir.addressof @g_rows : !llvm.ptr
    %colp = llvm.mlir.addressof @g_cols : !llvm.ptr
    %old_rows = llvm.load %rowp : !llvm.ptr -> i64
    %old_cols = llvm.load %colp : !llvm.ptr -> i64
    %height_changed = arith.cmpi ne, %rows2, %old_rows : i64
    %width_changed = arith.cmpi ne, %cols2, %old_cols : i64
    %changed = arith.ori %height_changed, %width_changed : i1
    cf.cond_br %changed, ^update, ^unchanged
  ^update:
    llvm.store %rows2, %rowp : i64, !llvm.ptr
    llvm.store %cols2, %colp : i64, !llvm.ptr
    %one = llvm.mlir.constant(1 : i64) : i64
    llvm.return %one : i64
  ^unchanged:
    llvm.return %c0 : i64
  }

  llvm.func @raw_on() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c12 = llvm.mlir.constant(12 : i64) : i64
    %c22 = llvm.mlir.constant(22 : i64) : i64
    %c23 = llvm.mlir.constant(23 : i64) : i64
    %c64 = llvm.mlir.constant(64 : i64) : i64
    %gets = llvm.mlir.constant(21505 : i64) : i64
    %sets = llvm.mlir.constant(21506 : i64) : i64
    %lflagmask = llvm.mlir.constant(-12 : i64) : i64
    // cfmakeraw input flags, plus Linux case conversion and inbound flow
    // control. Leave output processing and the saved settings untouched.
    %iflagmask = llvm.mlir.constant(-6124 : i64) : i64
    %tp = llvm.mlir.addressof @g_term : !llvm.ptr
    %term = llvm.load %tp : !llvm.ptr -> i64
    %r = llvm.call @sys_ioctl(%c0, %gets, %term) : (i64,i64,i64) -> i64
    %bad = arith.cmpi slt, %r, %c0 : i64
    cf.cond_br %bad, ^done, ^set

  ^set:
    %op = llvm.mlir.addressof @g_oldterm : !llvm.ptr
    %old = llvm.load %op : !llvm.ptr -> i64
    %cp = llvm.call @memcpy(%old, %term, %c64) : (i64,i64,i64) -> i64
    %lfaddr = arith.addi %term, %c12 : i64
    %lfp = llvm.inttoptr %lfaddr : i64 to !llvm.ptr
    %lflag = llvm.load %lfp : !llvm.ptr -> i32
    %lf64 = llvm.sext %lflag : i32 to i64
    %lfnew = arith.andi %lf64, %lflagmask : i64
    %lf32 = llvm.trunc %lfnew : i64 to i32
    llvm.store %lf32, %lfp : i32, !llvm.ptr
    %ifp = llvm.inttoptr %term : i64 to !llvm.ptr
    %iflag = llvm.load %ifp : !llvm.ptr -> i32
    %if64 = llvm.sext %iflag : i32 to i64
    %ifnew = arith.andi %if64, %iflagmask : i64
    %if32 = llvm.trunc %ifnew : i64 to i32
    llvm.store %if32, %ifp : i32, !llvm.ptr
    // poll supplies the inter-key timeout. A zero-length read now means EOF.
    %vminaddr = arith.addi %term, %c23 : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %vs = llvm.call @store_byte(%vminaddr, %c0, %c1) : (i64,i64,i64) -> i64
    %vtimeaddr = arith.addi %term, %c22 : i64
    %vt = llvm.call @store_byte(%vtimeaddr, %c0, %c0) : (i64,i64,i64) -> i64
    %r2 = llvm.call @sys_ioctl(%c0, %sets, %term) : (i64,i64,i64) -> i64
    %rawp = llvm.mlir.addressof @g_term_raw : !llvm.ptr
    %enabled = arith.cmpi sge, %r2, %c0 : i64
    llvm.store %enabled, %rawp : i1, !llvm.ptr
    cf.br ^done
  ^done:
    llvm.return %c0 : i64
  }

  llvm.func @raw_off() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %rawp = llvm.mlir.addressof @g_term_raw : !llvm.ptr
    %enabled = llvm.load %rawp : !llvm.ptr -> i1
    cf.cond_br %enabled, ^restore, ^out
  ^restore:
    %sets = llvm.mlir.constant(21506 : i64) : i64
    %op = llvm.mlir.addressof @g_oldterm : !llvm.ptr
    %old = llvm.load %op : !llvm.ptr -> i64
    %r = llvm.call @sys_ioctl(%c0, %sets, %old) : (i64,i64,i64) -> i64
    %off = arith.constant false
    llvm.store %off, %rawp : i1, !llvm.ptr
    cf.br ^out
  ^out:
    llvm.return %c0 : i64
  }

  // Buffered terminal input: -1 for a timed wait, -2 for EOF, -3 for I/O failure.
  llvm.func @read_byte() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c1024 = llvm.mlir.constant(1024 : i64) : i64
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    %qlp = llvm.mlir.addressof @g_query_len : !llvm.ptr
    %qpp = llvm.mlir.addressof @g_query_pos : !llvm.ptr
    %ql = llvm.load %qlp : !llvm.ptr -> i64
    %qp = llvm.load %qpp : !llvm.ptr -> i64
    %qavail = arith.cmpi ult, %qp, %ql : i64
    cf.cond_br %qavail, ^requeued, ^checkin
  ^requeued:
    %qbp = llvm.mlir.addressof @g_query_buf : !llvm.ptr
    %qbuf = llvm.load %qbp : !llvm.ptr -> i64
    %qb = llvm.call @load_byte(%qbuf, %qp) : (i64,i64) -> i64
    %qn = arith.addi %qp, %c1 : i64
    %drain = arith.cmpi uge, %qn, %ql : i64
    cf.cond_br %drain, ^resetqueue, ^qdone(%qn : i64)
  ^resetqueue:
    llvm.store %c0, %qlp : i64, !llvm.ptr
    llvm.store %c0, %qpp : i64, !llvm.ptr
    cf.br ^qdone(%c0 : i64)
  ^qdone(%qnext: i64):
    llvm.store %qnext, %qpp : i64, !llvm.ptr
    llvm.return %qb : i64
  ^checkin:
    %posp = llvm.mlir.addressof @g_in_pos : !llvm.ptr
    %lenp = llvm.mlir.addressof @g_in_len : !llvm.ptr
    %pos = llvm.load %posp : !llvm.ptr -> i64
    %len = llvm.load %lenp : !llvm.ptr -> i64
    %avail = arith.cmpi ult, %pos, %len : i64
    cf.cond_br %avail, ^queued, ^wait
  ^queued:
    %ip = llvm.mlir.addressof @g_in : !llvm.ptr
    %inbuf = llvm.load %ip : !llvm.ptr -> i64
    %b = llvm.call @load_byte(%inbuf, %pos) : (i64,i64) -> i64
    %pos2 = arith.addi %pos, %c1 : i64
    llvm.store %pos2, %posp : i64, !llvm.ptr
    llvm.return %b : i64
  ^wait:
    %poll = llvm.mlir.constant(7 : i64) : i64
    %millis = llvm.mlir.constant(100 : i64) : i64
    %pollin = llvm.mlir.constant(4294967296 : i64) : i64  // fd 0, POLLIN
    %slot = llvm.alloca %c1 x i64 : (i64) -> !llvm.ptr
    llvm.store %pollin, %slot : i64, !llvm.ptr
    %pollfd = llvm.ptrtoint %slot : !llvm.ptr to i64
    %ready = vl.syscall %poll(%pollfd, %c1, %millis) : i64
    %poll_ok = arith.cmpi sgt, %ready, %c0 : i64
    cf.cond_br %poll_ok, ^read, ^poll_result
  ^poll_result:
    %no_event = arith.cmpi eq, %ready, %c0 : i64
    cf.cond_br %no_event, ^timeout, ^read_error(%ready : i64)
  ^read:
    %ip2 = llvm.mlir.addressof @g_in : !llvm.ptr
    %inbuf2 = llvm.load %ip2 : !llvm.ptr -> i64
    %r = llvm.call @sys_read(%c0, %inbuf2, %c1024) : (i64,i64,i64) -> i64
    %some = arith.cmpi sgt, %r, %c0 : i64
    cf.cond_br %some, ^got, ^closed
  ^closed:
    %eof = arith.cmpi eq, %r, %c0 : i64
    cf.cond_br %eof, ^end_of_input, ^read_error(%r : i64)
  ^got:
    llvm.store %r, %lenp : i64, !llvm.ptr
    llvm.store %c1, %posp : i64, !llvm.ptr
    %b2 = llvm.call @load_byte(%inbuf2, %c0) : (i64,i64) -> i64
    llvm.return %b2 : i64
  ^end_of_input:
    %end = llvm.mlir.constant(-2 : i64) : i64
    llvm.return %end : i64
  ^read_error(%error: i64):
    %eintr = llvm.mlir.constant(-4 : i64) : i64
    %eagain = llvm.mlir.constant(-11 : i64) : i64
    %interrupted = arith.cmpi eq, %error, %eintr : i64
    %again = arith.cmpi eq, %error, %eagain : i64
    %transient = arith.ori %interrupted, %again : i1
    cf.cond_br %transient, ^timeout, ^failed
  ^failed:
    %failure = llvm.mlir.constant(-3 : i64) : i64
    llvm.return %failure : i64
  ^timeout:
    llvm.return %m1 : i64
  }

  llvm.mlir.global internal constant @m_input_ended_dirty("Input ended with unsaved changes\0A") : !llvm.array<33 x i8>
  llvm.mlir.global internal constant @m_input_read_error("Could not read editor input\0A") : !llvm.array<28 x i8>

  // Both key input and a pending paste must stop on EOF; only idle waits recur.
  llvm.func internal @term_input_check_stop(%result: i64) {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %stderr = llvm.mlir.constant(2 : i64) : i64
    %timeout = llvm.mlir.constant(-1 : i64) : i64
    %eof = llvm.mlir.constant(-2 : i64) : i64
    %signal_base = llvm.mlir.constant(128 : i64) : i64
    %sig = llvm.call @term_signal_pending() : () -> i64
    %pending = arith.cmpi sgt, %sig, %zero : i64
    cf.cond_br %pending, ^signal, ^check
  ^signal:
    %signal_status = arith.addi %signal_base, %sig : i64
    cf.br ^exit(%signal_status : i64)
  ^check:
    %idle = arith.cmpi eq, %result, %timeout : i64
    cf.cond_br %idle, ^wait_again, ^stopped
  ^stopped:
    %closed = arith.cmpi eq, %result, %eof : i64
    cf.cond_br %closed, ^check_dirty, ^error
  ^check_dirty:
    %dirty = llvm.call @buf_any_dirty() : () -> i64
    %unsaved = arith.cmpi ne, %dirty, %zero : i64
    cf.cond_br %unsaved, ^warn_dirty, ^exit(%zero : i64)
  ^warn_dirty:
    %warning = llvm.mlir.addressof @m_input_ended_dirty : !llvm.ptr
    %warning_size = llvm.mlir.constant(33 : i64) : i64
    cf.br ^report(%warning, %warning_size : !llvm.ptr,i64)
  ^error:
    %message = llvm.mlir.addressof @m_input_read_error : !llvm.ptr
    %message_size = llvm.mlir.constant(28 : i64) : i64
    cf.br ^report(%message, %message_size : !llvm.ptr,i64)
  ^report(%text: !llvm.ptr, %size: i64):
    %addr = llvm.ptrtoint %text : !llvm.ptr to i64
    %restored = llvm.call @term_restore() : () -> i64
    %written = llvm.call @write_retry(%stderr, %addr, %size) : (i64,i64,i64) -> i64
    %failed = llvm.call @sys_exit(%one) : (i64) -> i64
    llvm.unreachable
  ^exit(%status: i64):
    %reset = llvm.call @term_restore() : () -> i64
    %exit = llvm.call @sys_exit(%status) : (i64) -> i64
    llvm.unreachable
  ^wait_again:
    llvm.return
  }


  // %cp has already been checked to be a Unicode scalar.
  llvm.func internal @key_utf8_encode(%cp: i64, %dst: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %three = llvm.mlir.constant(3 : i64) : i64
    %four = llvm.mlir.constant(4 : i64) : i64
    %six = llvm.mlir.constant(6 : i64) : i64
    %c63 = llvm.mlir.constant(63 : i64) : i64
    %c128 = llvm.mlir.constant(128 : i64) : i64
    %c192 = llvm.mlir.constant(192 : i64) : i64
    %c224 = llvm.mlir.constant(224 : i64) : i64
    %c240 = llvm.mlir.constant(240 : i64) : i64
    %c2048 = llvm.mlir.constant(2048 : i64) : i64
    %c65536 = llvm.mlir.constant(65536 : i64) : i64
    %ascii = arith.cmpi ult, %cp, %c128 : i64
    cf.cond_br %ascii, ^store(%cp, %one : i64, i64), ^multi
  ^multi:
    %short = arith.cmpi ult, %cp, %c2048 : i64
    %medium = arith.cmpi ult, %cp, %c65536 : i64
    %long_len = arith.select %medium, %three, %four : i64
    %len = arith.select %short, %two, %long_len : i64
    %long_marker = arith.select %medium, %c224, %c240 : i64
    %marker = arith.select %short, %c192, %long_marker : i64
    %last = arith.subi %len, %one : i64
    cf.br ^tail(%last, %cp : i64, i64)
  ^tail(%index: i64, %rest: i64):
    %bits = arith.andi %rest, %c63 : i64
    %continuation = arith.ori %bits, %c128 : i64
    %s = llvm.call @store_byte(%dst, %index, %continuation) : (i64,i64,i64) -> i64
    %prefix = arith.shrui %rest, %six : i64
    %prev = arith.subi %index, %one : i64
    %finished = arith.cmpi eq, %prev, %zero : i64
    cf.cond_br %finished, ^lead, ^tail(%prev, %prefix : i64, i64)
  ^lead:
    %first = arith.ori %prefix, %marker : i64
    cf.br ^store(%first, %len : i64, i64)
  ^store(%b: i64, %bytes: i64):
    %s0 = llvm.call @store_byte(%dst, %zero, %b) : (i64,i64,i64) -> i64
    llvm.return %bytes : i64
  }

  // If a non-continuation interrupted the scalar, return it for reprocessing
  // as a fresh key (including Escape and new UTF-8 leads).
  llvm.func internal @key_utf8_input(%first: i64, %keep_invalid: i1) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %c64 = llvm.mlir.constant(64 : i64) : i64
    %c128 = llvm.mlir.constant(128 : i64) : i64
    %kc = llvm.mlir.constant(256 : i64) : i64
    %need = llvm.call @utf8_lead_length(%first) : (i64) -> i64
    %valid = arith.cmpi ne, %need, %zero : i64
    cf.cond_br %valid, ^buffer, ^invalid_lead
  ^invalid_lead:
    cf.cond_br %keep_invalid, ^buffer, ^ignore
  ^buffer:
    %bp = llvm.mlir.addressof @g_key_buf : !llvm.ptr
    %buf = llvm.load %bp : !llvm.ptr -> i64
    %s0 = llvm.call @store_byte(%buf, %zero, %first) : (i64,i64,i64) -> i64
    cf.cond_br %valid, ^more(%one : i64), ^publish(%zero, %one : i64,i64)
  ^more(%i: i64):
    %b = llvm.call @read_byte() : () -> i64
    %timeout = arith.constant -1 : i64
    %idle = arith.cmpi eq, %b, %timeout : i64
    cf.cond_br %idle, ^wait, ^available
  ^wait:
    llvm.call @term_input_check_stop(%b) : (i64) -> ()
    cf.br ^more(%i : i64)
  ^available:
    %stopped = arith.cmpi slt, %b, %zero : i64
    cf.cond_br %stopped, ^incomplete, ^check
  ^incomplete:
    cf.cond_br %keep_invalid, ^publish(%zero, %i : i64,i64), ^ignore
  ^check:
    %bits = arith.subi %b, %c128 : i64
    %is_tail = arith.cmpi ult, %bits, %c64 : i64
    cf.cond_br %is_tail, ^collect, ^reprocess
  ^reprocess:
    cf.cond_br %keep_invalid, ^append_incomplete, ^next_key
  ^append_incomplete:
    // Keep the collected bytes without consuming the following key.
    %appended = llvm.call @key_apply_text(%buf, %i, %zero) : (i64,i64,i64) -> i64
    cf.br ^next_key
  ^next_key:
    llvm.return %b : i64
  ^collect:
    %s = llvm.call @store_byte(%buf, %i, %b) : (i64,i64,i64) -> i64
    %next = arith.addi %i, %one : i64
    %done = arith.cmpi eq, %next, %need : i64
    cf.cond_br %done, ^validate, ^more(%next : i64)
  ^validate:
    %decoded = llvm.call @utf8_decode(%buf, %need) : (i64, i64) -> !llvm.struct<(i64,i64)>
    %cp = llvm.extractvalue %decoded[0] : !llvm.struct<(i64,i64)>
    %used = llvm.extractvalue %decoded[1] : !llvm.struct<(i64,i64)>
    %complete = arith.cmpi eq, %used, %need : i64
    %emit = arith.ori %complete, %keep_invalid : i1
    cf.cond_br %emit, ^publish(%cp, %need : i64,i64), ^ignore
  ^publish(%value: i64, %length: i64):
    %vp = llvm.mlir.addressof @g_key_value : !llvm.ptr
    %mp = llvm.mlir.addressof @g_key_mod : !llvm.ptr
    %ep = llvm.mlir.addressof @g_key_event : !llvm.ptr
    %lp = llvm.mlir.addressof @g_key_text_len : !llvm.ptr
    llvm.store %value, %vp : i64, !llvm.ptr
    llvm.store %one, %mp : i64, !llvm.ptr
    llvm.store %one, %ep : i64, !llvm.ptr
    llvm.store %length, %lp : i64, !llvm.ptr
    llvm.return %kc : i64
  ^ignore:
    llvm.return %zero : i64
  }

  llvm.func internal @key_apply_text(%src: i64, %len: i64, %bracketed: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %blocked = llvm.call @macro_input_blocked() : () -> i1
    cf.cond_br %blocked, ^ignore, ^apply
  ^apply:
    llvm.call @macro_capture(%zero, %src, %len, %bracketed) : (i64,i64,i64,i64) -> ()
    %r = llvm.call @key_insert_bytes(%src, %len, %bracketed) : (i64,i64,i64) -> i64
    llvm.return %r : i64
  ^ignore:
    llvm.return %zero : i64
  }

  llvm.func @key_insert_bytes(%src: i64, %len: i64, %bracketed: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c2 = llvm.mlir.constant(2 : i64) : i64
    %c3 = llvm.mlir.constant(3 : i64) : i64
    %c128 = llvm.mlir.constant(128 : i64) : i64
    %c4095 = llvm.mlir.constant(4095 : i64) : i64
    %mp = llvm.mlir.addressof @g_mode : !llvm.ptr
    %mode = llvm.load %mp : !llvm.ptr -> i64
    %is_command = arith.cmpi eq, %mode, %c2 : i64
    %searching = arith.cmpi eq, %mode, %c3 : i64
    %inserting = arith.cmpi eq, %mode, %c1 : i64
    %editing = arith.cmpi ule, %mode, %c1 : i64
    %pasting = arith.cmpi ne, %bracketed, %c0 : i64
    %literal = arith.andi %editing, %pasting : i1
    cf.cond_br %is_command, ^cmd, ^check_paste
  ^check_paste:
    cf.cond_br %literal, ^paste, ^check_mode
  ^paste:
    %pasted = llvm.call @insert_paste(%src, %len, %inserting) : (i64,i64,i1) -> i64
    llvm.call @cursor_repair_edit_boundary() : () -> ()
    llvm.return %pasted : i64
  ^check_mode:
    cf.cond_br %searching, ^search, ^check_insert
  ^search:
    %search_result = llvm.call @search_append_text(%src, %len) : (i64,i64) -> i64
    llvm.return %search_result : i64
  ^check_insert:
    cf.cond_br %inserting, ^loop(%c0 : i64), ^out
  ^cmd:
    %cp = llvm.mlir.addressof @g_cmd : !llvm.ptr
    %lp = llvm.mlir.addressof @g_cmd_len : !llvm.ptr
    %prompt_inserted = llvm.call @prompt_append_bounded_text(%cp, %lp, %src, %len, %c4095) : (!llvm.ptr,!llvm.ptr,i64,i64,i64) -> i1
    cf.cond_br %prompt_inserted, ^cmd_edited, ^out
  ^cmd_edited:
    llvm.call @cmd_completion_reset() : () -> ()
    cf.br ^out
  ^loop(%i: i64):
    %done = arith.cmpi uge, %i, %len : i64
    cf.cond_br %done, ^out, ^body(%i : i64)
  ^body(%j: i64):
    %p = arith.addi %src, %j : i64
    %b = llvm.call @load_byte(%p, %c0) : (i64,i64) -> i64
    %high = arith.cmpi uge, %b, %c128 : i64
    cf.cond_br %high, ^text_scalar, ^insert_byte
  ^text_scalar:
    %available = arith.subi %len, %j : i64
    %decoded = llvm.call @utf8_decode(%p, %available) : (i64,i64) -> !llvm.struct<(i64,i64)>
    %width = llvm.extractvalue %decoded[1] : !llvm.struct<(i64,i64)>
    %after_scalar = arith.addi %j, %width : i64
    %rp = llvm.mlir.addressof @g_replace : !llvm.ptr
    %replace = llvm.load %rp : !llvm.ptr -> i64
    %replacing = arith.cmpi ne, %replace, %c0 : i64
    cf.cond_br %replacing, ^replace_scalar, ^insert_scalar
  ^insert_scalar:
    %inserted = llvm.call @insert_nonascii(%p, %width) : (i64,i64) -> i64
    cf.br ^insert_result(%inserted, %after_scalar : i64,i64)
  ^replace_scalar:
    %replaced = llvm.call @insert_replace_scalar(%p, %width) : (i64,i64) -> i64
    cf.br ^insert_result(%replaced, %after_scalar : i64,i64)
  ^insert_byte:
    %r = llvm.call @insert_key(%b) : (i64) -> i64
    %after_key = arith.addi %j, %c1 : i64
    cf.br ^insert_result(%r, %after_key : i64,i64)
  ^insert_result(%result: i64, %after: i64):
    llvm.call @cursor_repair_edit_boundary() : () -> ()
    %failed = arith.cmpi slt, %result, %c0 : i64
    cf.cond_br %failed, ^insert_error, ^loop(%after : i64)
  ^insert_error:
    llvm.return %result : i64
  ^out:
    llvm.return %c0 : i64
  }

  llvm.func internal @paste_push(%b: i64, %len: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %bp = llvm.mlir.addressof @g_paste_buf : !llvm.ptr
    %cp = llvm.mlir.addressof @g_paste_cap : !llvm.ptr
    %cap = llvm.load %cp : !llvm.ptr -> i64
    %need = arith.addi %len, %one : i64
    %full = arith.cmpi uge, %len, %cap : i64
    cf.cond_br %full, ^grow, ^append
  ^grow:
    %got = llvm.call @ensure_mapping(%bp, %cp, %need) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %failed = arith.cmpi slt, %got, %zero : i64
    cf.cond_br %failed, ^out(%got : i64), ^append
  ^append:
    %buf = llvm.load %bp : !llvm.ptr -> i64
    %stored = llvm.call @store_byte(%buf, %len, %b) : (i64,i64,i64) -> i64
    cf.br ^out(%need : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  llvm.func @paste_collect() -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %three = llvm.mlir.constant(3 : i64) : i64
    %four = llvm.mlir.constant(4 : i64) : i64
    %five = llvm.mlir.constant(5 : i64) : i64
    %csi = llvm.mlir.constant(6 : i64) : i64
    %tab = llvm.mlir.constant(9 : i64) : i64
    %lf = llvm.mlir.constant(10 : i64) : i64
    %cr = llvm.mlir.constant(13 : i64) : i64
    %esc = llvm.mlir.constant(27 : i64) : i64
    %space = llvm.mlir.constant(32 : i64) : i64
    %digit0 = llvm.mlir.constant(48 : i64) : i64
    %digit1 = llvm.mlir.constant(49 : i64) : i64
    %digit2 = llvm.mlir.constant(50 : i64) : i64
    %final = llvm.mlir.constant(64 : i64) : i64
    %bracket = llvm.mlir.constant(91 : i64) : i64
    %tilde = llvm.mlir.constant(126 : i64) : i64
    %del = llvm.mlir.constant(127 : i64) : i64
    %false = arith.constant false
    %mp = llvm.mlir.addressof @g_mode : !llvm.ptr
    %mode = llvm.load %mp : !llvm.ptr -> i64
    %searching = arith.cmpi eq, %mode, %three : i64
    // A command prompt can consume at most 4095 bytes. Keep three extra
    // bytes for clipping through a four-byte UTF-8 scalar at that boundary.
    %command = arith.cmpi eq, %mode, %two : i64
    %blockp = llvm.mlir.addressof @g_block_insert : !llvm.ptr
    %block = llvm.load %blockp : !llvm.ptr -> i64
    %not_block = arith.cmpi eq, %block, %zero : i64
    %ex = arith.andi %command, %not_block : i1
    %preserve_nul = arith.ori %ex, %searching : i1
    %command_limit = arith.constant 4098 : i64
    %unlimited = arith.constant -1 : i64
    %limit = arith.select %command, %command_limit, %unlimited : i64
    cf.br ^read(%zero, %zero, %false : i64,i64,i1)
  ^read(%state: i64, %len: i64, %previous_cr: i1):
    %b = llvm.call @read_byte() : () -> i64
    %timeout = arith.cmpi slt, %b, %zero : i64
    cf.cond_br %timeout, ^sigcheck, ^check
  ^sigcheck:
    llvm.call @term_input_check_stop(%b) : (i64) -> ()
    cf.br ^read(%state, %len, %previous_cr : i64,i64,i1)
  ^check:
    // Escape restarts recognition even inside an incomplete CSI. Keep the
    // state across read timeouts: a single delimiter may span several reads.
    %escape = arith.cmpi eq, %b, %esc : i64
    cf.cond_br %escape, ^read(%one, %len, %previous_cr : i64,i64,i1), ^parse
  ^parse:
    cf.switch %state : i64, [
      default: ^skip_csi,
      0: ^literal,
      1: ^after_escape,
      2: ^after_bracket,
      3: ^after_two,
      4: ^after_zero,
      5: ^after_one
    ]
  ^after_escape:
    %opening = arith.cmpi eq, %b, %bracket : i64
    cf.cond_br %opening, ^read(%two, %len, %previous_cr : i64,i64,i1), ^literal
  ^after_bracket:
    %match_two = arith.cmpi eq, %b, %digit2 : i64
    cf.cond_br %match_two, ^read(%three, %len, %previous_cr : i64,i64,i1), ^skip_csi
  ^after_two:
    %match_zero = arith.cmpi eq, %b, %digit0 : i64
    cf.cond_br %match_zero, ^read(%four, %len, %previous_cr : i64,i64,i1), ^skip_csi
  ^after_zero:
    %match_one = arith.cmpi eq, %b, %digit1 : i64
    cf.cond_br %match_one, ^read(%five, %len, %previous_cr : i64,i64,i1), ^skip_csi
  ^after_one:
    %end = arith.cmpi eq, %b, %tilde : i64
    cf.cond_br %end, ^finish, ^skip_csi
  ^skip_csi:
    %above_space = arith.cmpi uge, %b, %space : i64
    %below_final = arith.cmpi ult, %b, %final : i64
    %body_byte = arith.andi %above_space, %below_final : i1
    cf.cond_br %body_byte, ^read(%csi, %len, %previous_cr : i64,i64,i1), ^csi_end
  ^csi_end:
    %at_final = arith.cmpi uge, %b, %final : i64
    %below_del = arith.cmpi ult, %b, %del : i64
    %is_final = arith.andi %at_final, %below_del : i1
    cf.cond_br %is_final, ^read(%zero, %len, %previous_cr : i64,i64,i1), ^literal
  ^literal:
    %is_cr = arith.cmpi eq, %b, %cr : i64
    %is_lf = arith.cmpi eq, %b, %lf : i64
    %is_tab = arith.cmpi eq, %b, %tab : i64
    %after_space = arith.cmpi uge, %b, %space : i64
    %not_del = arith.cmpi ne, %b, %del : i64
    %print = arith.andi %after_space, %not_del : i1
    %break = arith.ori %is_cr, %is_lf : i1
    %white = arith.ori %break, %is_tab : i1
    // Search supports literal NUL; Ex must see it to reject the pasted
    // command rather than silently joining the text on either side.
    %nul = arith.cmpi eq, %b, %zero : i64
    %keep_nul = arith.andi %nul, %preserve_nul : i1
    %text = arith.ori %white, %print : i1
    %allowed = arith.ori %text, %keep_nul : i1
    %paired = arith.andi %previous_cr, %is_lf : i1
    %unpaired = arith.cmpi eq, %paired, %false : i1
    %valid = arith.cmpi sge, %len, %zero : i64
    %below_limit = arith.cmpi ult, %len, %limit : i64
    %available = arith.andi %valid, %below_limit : i1
    %keep = arith.andi %allowed, %unpaired : i1
    %collect = arith.andi %keep, %available : i1
    cf.cond_br %collect, ^append, ^read(%zero, %len, %is_cr : i64,i64,i1)
  ^append:
    %byte = arith.select %is_cr, %lf, %b : i64
    %next = llvm.call @paste_push(%byte, %len) : (i64,i64) -> i64
    cf.br ^read(%zero, %next, %is_cr : i64,i64,i1)
  ^finish:
    %failed = arith.cmpi slt, %len, %zero : i64
    cf.cond_br %failed, ^error, ^apply
  ^error:
    %reported = llvm.call @edit_memory_error(%len) : (i64) -> i64
    llvm.return %reported : i64
  ^apply:
    %bp = llvm.mlir.addressof @g_paste_buf : !llvm.ptr
    %buf = llvm.load %bp : !llvm.ptr -> i64
    %r = llvm.call @key_apply_text(%buf, %len, %one) : (i64,i64,i64) -> i64
    llvm.return %r : i64
  }

  llvm.func @key_text_dispatch() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c3 = llvm.mlir.constant(3 : i64) : i64
    %ep = llvm.mlir.addressof @g_key_event : !llvm.ptr
    %ev = llvm.load %ep : !llvm.ptr -> i64
    %release = arith.cmpi eq, %ev, %c3 : i64
    cf.cond_br %release, ^out, ^checkmod
  ^checkmod:
    %mp = llvm.mlir.addressof @g_key_mod : !llvm.ptr
    %mod = llvm.load %mp : !llvm.ptr -> i64
    %plain = arith.cmpi eq, %mod, %c1 : i64
    cf.cond_br %plain, ^insert, ^out
  ^insert:
    %bp = llvm.mlir.addressof @g_key_buf : !llvm.ptr
    %buf = llvm.load %bp : !llvm.ptr -> i64
    %lp = llvm.mlir.addressof @g_key_text_len : !llvm.ptr
    %len = llvm.load %lp : !llvm.ptr -> i64
    %r = llvm.call @key_apply_text(%buf, %len, %c0) : (i64,i64,i64) -> i64
    llvm.return %r : i64
  ^out:
    llvm.return %c0 : i64
  }

  // An operator, prefix, count, or register selection belongs to its
  // original view and cursor. A mouse action is not a keyboard motion.
  llvm.func internal @mouse_command_ready() -> i1 {
    %zero = arith.constant 0 : i64
    %none = arith.constant -1 : i64
    %op = llvm.mlir.addressof @g_op : !llvm.ptr
    %pp = llvm.mlir.addressof @g_prefix : !llvm.ptr
    %cp = llvm.mlir.addressof @g_count : !llvm.ptr
    %rp = llvm.mlir.addressof @g_reg_name : !llvm.ptr
    %operator = llvm.load %op : !llvm.ptr -> i64
    %prefix = llvm.load %pp : !llvm.ptr -> i64
    %count = llvm.load %cp : !llvm.ptr -> i64
    %reg = llvm.load %rp : !llvm.ptr -> i64
    %pending = arith.ori %operator, %prefix : i64
    %partial = arith.ori %pending, %count : i64
    %keys_clear = arith.cmpi eq, %partial, %zero : i64
    %reg_clear = arith.cmpi eq, %reg, %none : i64
    %ready = arith.andi %keys_clear, %reg_clear : i1
    llvm.return %ready : i1
  }

  llvm.func @mouse_handle() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c2 = llvm.mlir.constant(2 : i64) : i64
    %c3 = llvm.mlir.constant(3 : i64) : i64
    %c4 = llvm.mlir.constant(4 : i64) : i64
    %c7 = llvm.mlir.constant(7 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %c64 = llvm.mlir.constant(64 : i64) : i64
    %pp = llvm.mlir.addressof @g_mouse_press : !llvm.ptr
    %press = llvm.load %pp : !llvm.ptr -> i64
    %down = arith.cmpi eq, %press, %c1 : i64
    cf.cond_br %down, ^body, ^out
  ^body:
    %bp = llvm.mlir.addressof @g_mouse_buttons : !llvm.ptr
    %buttons = llvm.load %bp : !llvm.ptr -> i64
    // Extended mouse buttons must not alias the primary buttons or wheel.
    %first_extra_button = arith.constant 128 : i64
    %supported = arith.cmpi ult, %buttons, %first_extra_button : i64
    cf.cond_br %supported, ^classify, ^out
  ^classify:
    %wheel = arith.andi %buttons, %c64 : i64
    %iswheel = arith.cmpi ne, %wheel, %c0 : i64
    %mp = llvm.mlir.addressof @g_mode : !llvm.ptr
    %mode = llvm.load %mp : !llvm.ptr -> i64
    %normal = arith.cmpi eq, %mode, %c0 : i64
    %insert = arith.cmpi eq, %mode, %c1 : i64
    %isvis = arith.cmpi eq, %mode, %c7 : i64
    %edit = arith.ori %normal, %insert : i1
    %movable = arith.ori %edit, %isvis : i1
    %oil = arith.cmpi eq, %mode, %c4 : i64
    %jump_mode = arith.ori %normal, %oil : i1
    %motion = arith.andi %buttons, %c32 : i64
    %not_motion = arith.cmpi eq, %motion, %c0 : i64
    %base = arith.andi %buttons, %c3 : i64
    %left_button = arith.cmpi eq, %base, %c0 : i64
    %left_press = arith.andi %not_motion, %left_button : i1
    %not_wheel = arith.cmpi eq, %wheel, %c0 : i64
    %left_click = arith.andi %left_press, %not_wheel : i1
    %jump_click = arith.andi %jump_mode, %left_click : i1
    %horizontal = arith.andi %buttons, %c2 : i64
    %vertical = arith.cmpi eq, %horizontal, %c0 : i64
    %vertical_wheel = arith.andi %iswheel, %vertical : i1
    %scrollable = arith.andi %movable, %vertical_wheel : i1
    %unpressed = arith.cmpi eq, %base, %c3 : i64
    %ismotion = arith.cmpi ne, %motion, %c0 : i64
    %motion_hover = arith.andi %unpressed, %ismotion : i1
    %hover = arith.andi %motion_hover, %not_wheel : i1
    %pointer_cap = llvm.mlir.constant(512 : i64) : i64
    %pointer = llvm.call @term_cap(%pointer_cap) : (i64) -> i64
    %pointer_on = arith.cmpi ne, %pointer, %c0 : i64
    %shape = arith.andi %hover, %pointer_on : i1
    %pressed = arith.cmpi ne, %base, %c3 : i64
    %text_press = arith.andi %pressed, %not_wheel : i1
    %can_move = arith.andi %text_press, %movable : i1
    %pane_input = arith.ori %shape, %can_move : i1
    %document_input = arith.ori %pane_input, %scrollable : i1
    %overlay_mode = arith.ori %movable, %oil : i1
    %overlay_wheel = arith.andi %overlay_mode, %vertical_wheel : i1
    %panel_input = arith.ori %jump_click, %overlay_wheel : i1
    %wanted = arith.ori %document_input, %panel_input : i1
    cf.cond_br %wanted, ^surface, ^out
  ^surface:
    %cxp = llvm.mlir.addressof @g_mouse_cx : !llvm.ptr
    %cyp = llvm.mlir.addressof @g_mouse_cy : !llvm.ptr
    %cx1 = llvm.load %cxp : !llvm.ptr -> i64
    %cy1 = llvm.load %cyp : !llvm.ptr -> i64
    %cx = arith.subi %cx1, %c1 : i64
    %screen_row = arith.subi %cy1, %c1 : i64
    // Quickfix gets first refusal on pointer events, before the pane below it.
    %no = arith.constant false
    %rowsp = llvm.mlir.addressof @g_rows : !llvm.ptr
    %rows = llvm.load %rowsp : !llvm.ptr -> i64
    %colsp = llvm.mlir.addressof @g_cols : !llvm.ptr
    %cols = llvm.load %colsp : !llvm.ptr -> i64
    %content_rows = arith.subi %rows, %c1 : i64
    %within_x = arith.cmpi ult, %cx, %cols : i64
    %within_y = arith.cmpi ult, %screen_row, %content_rows : i64
    %within = arith.andi %within_x, %within_y : i1
    cf.cond_br %within, ^quickfix, ^outside
  ^quickfix:
    %entry = llvm.call @qf_hit_test(%rows, %cols, %screen_row, %cx) : (i64,i64,i64,i64) -> i64
    %outside_panel = llvm.mlir.constant(-2 : i64) : i64
    %outside_box = arith.cmpi eq, %entry, %outside_panel : i64
    cf.cond_br %outside_box, ^underlay, ^overlay_click
  ^overlay_click:
    %on_entry = arith.cmpi sge, %entry, %c0 : i64
    %go_to_entry = arith.andi %on_entry, %jump_click : i1
    cf.cond_br %go_to_entry, ^jump_entry, ^overlay_wheel_check
  ^overlay_wheel_check:
    cf.cond_br %overlay_wheel, ^scroll_overlay, ^outside
  ^scroll_overlay:
    %direction = arith.andi %buttons, %c1 : i64
    %downward = arith.cmpi ne, %direction, %c0 : i64
    llvm.call @qf_scroll(%rows, %cols, %downward) : (i64,i64,i1) -> ()
    cf.br ^out
  ^jump_entry:
    llvm.call @qf_click(%entry) : (i64) -> ()
    cf.br ^out
  ^underlay:
    %overlay = llvm.call @oil_float_is_windowed() : () -> i1
    %can_hit = arith.cmpi eq, %overlay, %no : i1
    %in_pane = arith.andi %can_hit, %document_input : i1
    cf.cond_br %in_pane, ^hit_test, ^outside
  ^scroll:
    %upbit = arith.andi %buttons, %c1 : i64
    %isup = arith.cmpi eq, %upbit, %c0 : i64
    %neg = llvm.mlir.constant(-2 : i64) : i64
    %pos = llvm.mlir.constant(2 : i64) : i64
    %delta = arith.select %isup, %neg, %pos : i64
    %scroll_cp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %before_scroll = llvm.load %scroll_cp : !llvm.ptr -> i64
    %r = llvm.call @page_move(%delta) : (i64) -> i64
    cf.cond_br %insert, ^scroll_insert, ^scroll_visual_check
  ^scroll_visual_check:
    cf.cond_br %isvis, ^scroll_visual, ^out
  ^scroll_visual:
    llvm.call @visual_empty_moved() : () -> ()
    cf.br ^out
  ^scroll_insert:
    llvm.call @dot_insert_moved(%before_scroll) : (i64) -> ()
    cf.br ^out
  ^hit_test:
    %hit = llvm.call @win_text_at(%screen_row, %cx) : (i64,i64) -> i64
    %found = arith.cmpi sge, %hit, %c0 : i64
    cf.cond_br %found, ^focus, ^outside
  ^focus:
    %activep = llvm.mlir.addressof @g_cur_win : !llvm.ptr
    %current = llvm.load %activep : !llvm.ptr -> i64
    %same = arith.cmpi eq, %current, %hit : i64
    cf.cond_br %shape, ^hover_link_cap, ^can_edit
  ^hover_link_cap:
    %osc8 = llvm.call @term_cap(%c64) : (i64) -> i64
    %links_on = arith.cmpi ne, %osc8, %c0 : i64
    cf.cond_br %links_on, ^geometry, ^outside
  ^can_edit:
    %can_focus = arith.andi %normal, %left_click : i1
    // Wheel moves the active cursor, not the cursor in a different pane.
    %target = arith.ori %same, %can_focus : i1
    cf.cond_br %target, ^edit_mode, ^out
  ^edit_mode:
    cf.cond_br %normal, ^check_command, ^geometry
  ^check_command:
    %ready = llvm.call @mouse_command_ready() : () -> i1
    cf.cond_br %ready, ^geometry, ^out
  ^geometry:
    %width_field = llvm.mlir.constant(64 : i64) : i64
    %height_field = llvm.mlir.constant(56 : i64) : i64
    %top_field = llvm.mlir.constant(40 : i64) : i64
    %left_field = llvm.mlir.constant(48 : i64) : i64
    %pane_top = llvm.call @win_get(%hit, %top_field) : (i64,i64) -> i64
    %pane_left = llvm.call @win_get(%hit, %left_field) : (i64,i64) -> i64
    %pane_width = llvm.call @win_get(%hit, %width_field) : (i64,i64) -> i64
    %pane_height = llvm.call @win_get(%hit, %height_field) : (i64,i64) -> i64
    %text_rows = arith.subi %pane_height, %c1 : i64
    %local_col = arith.subi %cx, %pane_left : i64
    cf.cond_br %same, ^active_view, ^other_view
  ^active_view:
    %active_listing = llvm.call @render_preview_listing_width(%pane_width, %text_rows) : (i64,i64) -> i64
    %over_listing = arith.cmpi ult, %local_col, %active_listing : i64
    cf.cond_br %over_listing, ^active_text, ^outside
  ^active_text:
    cf.cond_br %scrollable, ^scroll, ^locate(%active_listing : i64)
  ^other_view:
    // Match render_window_pane: fit the saved pane against its painted
    // geometry without normalizing the cursor or changing focus first.
    %saved_buffer = llvm.call @buf_save_active() : () -> i64
    %saved_view = llvm.call @win_save_active() : () -> i64
    %fit = arith.constant true
    %loaded = llvm.call @win_load_saved_view(%hit, %fit, %no) : (i64,i1,i1) -> i64
    cf.br ^locate(%pane_width : i64)
  ^locate(%listing: i64):
    %cnt = llvm.call @line_count_now() : () -> i64
    %viewport = llvm.call @search_preview_view(%text_rows, %listing, %cnt, %same) : (i64,i64,i64,i1) -> !llvm.struct<(i64,i64)>
    %rowoff = llvm.extractvalue %viewport[0] : !llvm.struct<(i64,i64)>
    %coloff = llvm.extractvalue %viewport[1] : !llvm.struct<(i64,i64)>
    %top_row = llvm.call @fold_visible_row(%rowoff) : (i64) -> i64
    %local_row = arith.subi %screen_row, %pane_top : i64
    %visible_row = arith.addi %top_row, %local_row : i64
    %line1 = llvm.call @fold_visible_line(%visible_row) : (i64) -> i64
    %last = arith.subi %cnt, %c1 : i64
    %safe = arith.minui %line1, %last : i64
    %gutter = llvm.call @render_gutter_width(%cnt, %listing) : (i64, i64) -> i64
    %oil_width = llvm.call @render_oil_pane_columns(%listing, %gutter) : (i64, i64) -> i64
    %prefix = arith.addi %gutter, %oil_width : i64
    cf.cond_br %shape, ^check_link, ^point
  ^check_link:
    %actual_line = arith.cmpi ult, %line1, %cnt : i64
    %over_text = arith.cmpi uge, %local_col, %prefix : i64
    %hit_text = arith.andi %actual_line, %over_text : i1
    cf.cond_br %hit_text, ^point, ^hover_done(%no : i1)
  ^point:
    %from = arith.maxui %local_col, %prefix : i64
    %text_col = arith.subi %from, %prefix : i64
    %doccx = arith.addi %text_col, %coloff : i64
    %off = llvm.call @line_offset_at_column(%safe, %doccx, %no) : (i64, i64, i1) -> i64
    cf.cond_br %shape, ^link_at, ^click
  ^click:
    cf.cond_br %same, ^move_cursor, ^activate
  ^activate:
    llvm.call @win_set_focus(%hit) : (i64) -> ()
    %entered = llvm.call @buf_enter_mode() : () -> i64
    cf.br ^move_cursor
  ^move_cursor:
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %before_click = llvm.load %curp : !llvm.ptr -> i64
    llvm.store %off, %curp : i64, !llvm.ptr
    llvm.call @vertical_goal_reset() : () -> ()
    %ci = llvm.call @col_cache_invalidate() : () -> i64
    cf.cond_br %insert, ^click_insert, ^check_visual
  ^click_insert:
    llvm.call @dot_insert_moved(%before_click) : (i64) -> ()
    cf.br ^checkright
  ^check_visual:
    cf.cond_br %isvis, ^visual, ^checkright
  ^visual:
    llvm.call @visual_empty_moved() : () -> ()
    %vap = llvm.mlir.addressof @g_visual_active : !llvm.ptr
    %va = llvm.load %vap : !llvm.ptr -> i64
    %on = arith.cmpi ne, %va, %c0 : i64
    cf.cond_br %on, ^checkright, ^startvis
  ^startvis:
    llvm.store %c1, %vap : i64, !llvm.ptr
    %anp = llvm.mlir.addressof @g_visual_anchor : !llvm.ptr
    llvm.store %off, %anp : i64, !llvm.ptr
    cf.br ^checkright
  ^checkright:
    %isright = arith.cmpi eq, %base, %c2 : i64
    cf.cond_br %isright, ^help, ^out
  ^help:
    %hm = llvm.mlir.addressof @m_help_footer : !llvm.ptr
    %hn = llvm.mlir.constant(51 : i64) : i64
    %st = llvm.call @set_status_global(%hm, %hn) : (!llvm.ptr,i64) -> i64
    cf.br ^out
  ^outside:
    cf.cond_br %shape, ^choose_shape(%no : i1), ^out
  ^link_at:
    %active = llvm.call @term_link_hit(%safe, %off) : (i64,i64) -> i1
    cf.br ^hover_done(%active : i1)
  ^hover_done(%link_hit: i1):
    cf.cond_br %same, ^choose_shape(%link_hit : i1), ^restore_view
  ^restore_view:
    %restored = llvm.call @win_load_saved_view(%current, %no, %no) : (i64,i1,i1) -> i64
    cf.br ^choose_shape(%link_hit : i1)
  ^choose_shape(%link: i1):
    %onstatus = arith.cmpi eq, %cy1, %content_rows : i64
    %ssp = llvm.mlir.addressof @g_status_path_start : !llvm.ptr
    %sst = llvm.load %ssp : !llvm.ptr -> i64
    %sep = llvm.mlir.addressof @g_status_path_end : !llvm.ptr
    %sen = llvm.load %sep : !llvm.ptr -> i64
    %sc0 = arith.cmpi uge, %cx, %sst : i64
    %sc1 = arith.cmpi ult, %cx, %sen : i64
    %sc2 = arith.andi %onstatus, %sc0 : i1
    %stat = arith.andi %sc2, %sc1 : i1
    %active2 = arith.ori %link, %stat : i1
    %tptr = llvm.mlir.addressof @s_pointer_text : !llvm.ptr
    %dptr = llvm.mlir.addressof @s_pointer_default : !llvm.ptr
    %p = arith.select %active2, %tptr, %dptr : !llvm.ptr
    %n = arith.select %active2, %c4, %c7 : i64
    %s = arith.select %active2, %c1, %c2 : i64
    %r2 = llvm.call @term_pointer(%p, %n, %s) : (!llvm.ptr,i64,i64) -> i64
    cf.br ^out
  ^out:
    llvm.return %c0 : i64
  }

  llvm.func @key_map_kitty(%cp: i64, %mod: i64, %ev: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %c3 = llvm.mlir.constant(3 : i64) : i64
    %release = arith.cmpi eq, %ev, %c3 : i64
    cf.cond_br %release, ^ignore, ^publish
  ^publish:
    %vp = llvm.mlir.addressof @g_key_value : !llvm.ptr
    %mp = llvm.mlir.addressof @g_key_mod : !llvm.ptr
    %ep = llvm.mlir.addressof @g_key_event : !llvm.ptr
    llvm.store %cp, %vp : i64, !llvm.ptr
    llvm.store %mod, %mp : i64, !llvm.ptr
    llvm.store %ev, %ep : i64, !llvm.ptr
    // Navigation keys and their disambiguated numeric-keypad equivalents.
    // The lock, print-screen and pause codes are not function keys.
    cf.switch %cp : i64, [
      default: ^control,
      57349: ^ret254,
      57350: ^ret251,
      57351: ^ret250,
      57352: ^ret248,
      57353: ^ret249,
      57354: ^ret252,
      57355: ^ret253,
      57356: ^ret246,
      57357: ^ret247,
      57414: ^keypad_enter,
      57417: ^ret251,
      57418: ^ret250,
      57419: ^ret248,
      57420: ^ret249,
      57421: ^ret246,
      57422: ^ret247,
      57423: ^ret252,
      57424: ^ret253,
      57426: ^ret254
    ]
  ^keypad_enter:
    %enter = arith.constant 13 : i64
    llvm.return %enter : i64
  ^control:
    %k27 = llvm.mlir.constant(27 : i64) : i64
    %k13 = llvm.mlir.constant(13 : i64) : i64
    %k9 = llvm.mlir.constant(9 : i64) : i64
    %k127 = llvm.mlir.constant(127 : i64) : i64
    %k8 = llvm.mlir.constant(8 : i64) : i64
    %isbs127 = arith.cmpi eq, %cp, %k127 : i64
    %isbs8 = arith.cmpi eq, %cp, %k8 : i64
    %isbs = arith.ori %isbs127, %isbs8 : i1
    %mapped = arith.select %isbs, %k127, %cp : i64
    %isesc = arith.cmpi eq, %cp, %k27 : i64
    %isenter = arith.cmpi eq, %cp, %k13 : i64
    %istab = arith.cmpi eq, %cp, %k9 : i64
    %sp0 = arith.ori %isesc, %isenter : i1
    %sp1 = arith.ori %sp0, %istab : i1
    %special = arith.ori %sp1, %isbs : i1
    %k4 = llvm.mlir.constant(4 : i64) : i64
    %k97 = llvm.mlir.constant(97 : i64) : i64
    %k122 = llvm.mlir.constant(122 : i64) : i64
    %k96 = llvm.mlir.constant(96 : i64) : i64
    %modbits = arith.subi %mod, %c1 : i64
    %ctrlbits = arith.andi %modbits, %k4 : i64
    %hasctrl = arith.cmpi ne, %ctrlbits, %c0 : i64
    %clo = arith.cmpi uge, %cp, %k97 : i64
    %chi = arith.cmpi ule, %cp, %k122 : i64
    %cl0 = arith.andi %hasctrl, %clo : i1
    %ctrlkey = arith.andi %cl0, %chi : i1
    %ctrlval = arith.subi %cp, %k96 : i64
    %mod_without_locks = llvm.mlir.constant(63 : i64) : i64
    %held = arith.andi %modbits, %mod_without_locks : i64
    %shift_only = arith.cmpi eq, %held, %c1 : i64
    %is_backtab = arith.andi %istab, %shift_only : i1
    %backtab_code = llvm.mlir.constant(245 : i64) : i64
    %tab_mapping = arith.select %is_backtab, %backtab_code, %mapped : i64
    %mapped2 = arith.select %ctrlkey, %ctrlval, %tab_mapping : i64
    %special2 = arith.ori %special, %ctrlkey : i1
    cf.cond_br %special2, ^retmapped(%mapped2 : i64), ^puacheck
  ^puacheck:
    %pualo = llvm.mlir.constant(57344 : i64) : i64
    %puahi = llvm.mlir.constant(63743 : i64) : i64
    %islo = arith.cmpi uge, %cp, %pualo : i64
    %ishigh = arith.cmpi ule, %cp, %puahi : i64
    %pua = arith.andi %islo, %ishigh : i1
    cf.cond_br %pua, ^ignore, ^printable
  ^retmapped(%rmv: i64):
    llvm.return %rmv : i64
  ^printable:
    %lo = arith.cmpi uge, %cp, %c32 : i64
    %scalar = llvm.call @is_unicode_scalar(%cp) : (i64) -> i1
    %ok = arith.andi %lo, %scalar : i1
    cf.cond_br %ok, ^encode, ^ignore
  ^encode:
    %bp = llvm.mlir.addressof @g_key_buf : !llvm.ptr
    %buf = llvm.load %bp : !llvm.ptr -> i64
    %n = llvm.call @key_utf8_encode(%cp, %buf) : (i64,i64) -> i64
    %lp = llvm.mlir.addressof @g_key_text_len : !llvm.ptr
    llvm.store %n, %lp : i64, !llvm.ptr
    %kc = llvm.mlir.constant(256 : i64) : i64
    llvm.return %kc : i64
  ^ignore:
    llvm.return %c0 : i64
  ^ret251:
    %x251 = llvm.mlir.constant(251 : i64) : i64
    llvm.return %x251 : i64
  ^ret250:
    %x250 = llvm.mlir.constant(250 : i64) : i64
    llvm.return %x250 : i64
  ^ret248:
    %x248 = llvm.mlir.constant(248 : i64) : i64
    llvm.return %x248 : i64
  ^ret249:
    %x249 = llvm.mlir.constant(249 : i64) : i64
    llvm.return %x249 : i64
  ^ret246:
    %x246 = llvm.mlir.constant(246 : i64) : i64
    llvm.return %x246 : i64
  ^ret247:
    %x247 = llvm.mlir.constant(247 : i64) : i64
    llvm.return %x247 : i64
  ^ret252:
    %x252 = llvm.mlir.constant(252 : i64) : i64
    llvm.return %x252 : i64
  ^ret253:
    %x253 = llvm.mlir.constant(253 : i64) : i64
    llvm.return %x253 : i64
  ^ret254:
    %x254 = llvm.mlir.constant(254 : i64) : i64
    llvm.return %x254 : i64
  }

  llvm.func internal @csi_body_byte(%byte: i64) -> i1 {
    %space = arith.constant 32 : i64
    %del = arith.constant 127 : i64
    %above_space = arith.cmpi uge, %byte, %space : i64
    %below_del = arith.cmpi ult, %byte, %del : i64
    %framed = arith.andi %above_space, %below_del : i1
    llvm.return %framed : i1
  }

  llvm.func internal @csi_is_final(%byte: i64) -> i1 {
    %first = llvm.mlir.constant(64 : i64) : i64
    %last = llvm.mlir.constant(126 : i64) : i64
    %ge = arith.cmpi uge, %byte, %first : i64
    %le = arith.cmpi ule, %byte, %last : i64
    %final = arith.andi %ge, %le : i1
    llvm.return %final : i1
  }

  // CSI-u has three semicolon-separated groups. Colons only separate
  // alternate key codes, the event type, or the committed text's scalars.
  // The CSI final is stored at %end and serves as the separator sentinel.
  llvm.func internal @key_parse_kitty(%start: i64, %end: i64) -> i64 {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %two = arith.constant 2 : i64
    %colon = arith.constant 58 : i64
    %semi = arith.constant 59 : i64
    %text_key = arith.constant 256 : i64
    %posp = llvm.mlir.addressof @g_term_parse_pos : !llvm.ptr
    %cp = llvm.call @term_parse_num(%start, %end) : (i64,i64) -> i64
    %pos = llvm.load %posp : !llvm.ptr -> i64
    %parsed = arith.cmpi ugt, %pos, %start : i64
    %scalar = llvm.call @is_unicode_scalar(%cp) : (i64) -> i1
    %valid = arith.andi %parsed, %scalar : i1
    cf.cond_br %valid, ^alternates(%pos, %two : i64,i64), ^ignore
  ^alternates(%at: i64, %left: i64):
    %sep = llvm.call @load_byte(%at, %zero) : (i64,i64) -> i64
    %has_alt = arith.cmpi eq, %sep, %colon : i64
    cf.cond_br %has_alt, ^check_alt, ^after_key
  ^check_alt:
    %room = arith.cmpi ne, %left, %zero : i64
    cf.cond_br %room, ^skip_alt, ^ignore
  ^skip_alt:
    %alt_start = arith.addi %at, %one : i64
    %alt = llvm.call @term_parse_num(%alt_start, %end) : (i64,i64) -> i64
    %alt_end = llvm.load %posp : !llvm.ptr -> i64
    %alt_ok = llvm.call @is_unicode_scalar(%alt) : (i64) -> i1
    %remaining = arith.subi %left, %one : i64
    cf.cond_br %alt_ok, ^alternates(%alt_end, %remaining : i64,i64), ^ignore
  ^after_key:
    %has_mod = arith.cmpi eq, %sep, %semi : i64
    cf.cond_br %has_mod, ^modifiers, ^after_event(%at, %one, %one : i64,i64,i64)
  ^modifiers:
    %mod_start = arith.addi %at, %one : i64
    %raw_mod = llvm.call @term_parse_num(%mod_start, %end) : (i64,i64) -> i64
    %mod_end = llvm.load %posp : !llvm.ptr -> i64
    %default_mod = arith.cmpi eq, %mod_start, %mod_end : i64
    %mod = arith.select %default_mod, %one, %raw_mod : i64
    %mod_bits = arith.subi %mod, %one : i64
    %mod_ok = arith.cmpi ult, %mod_bits, %text_key : i64
    cf.cond_br %mod_ok, ^check_event, ^ignore
  ^check_event:
    %mod_sep = llvm.call @load_byte(%mod_end, %zero) : (i64,i64) -> i64
    %has_event = arith.cmpi eq, %mod_sep, %colon : i64
    cf.cond_br %has_event, ^event, ^after_event(%mod_end, %mod, %one : i64,i64,i64)
  ^event:
    %ev_start = arith.addi %mod_end, %one : i64
    %ev = llvm.call @term_parse_num(%ev_start, %end) : (i64,i64) -> i64
    %ev_end = llvm.load %posp : !llvm.ptr -> i64
    %event_index = arith.subi %ev, %one : i64
    %active = arith.cmpi ult, %event_index, %two : i64
    cf.cond_br %active, ^after_event(%ev_end, %mod, %ev : i64,i64,i64), ^ignore
  ^after_event(%tail: i64, %mods: i64, %event_type: i64):
    %done = arith.cmpi eq, %tail, %end : i64
    cf.cond_br %done, ^key, ^check_text
  ^key:
    %mapped = llvm.call @key_map_kitty(%cp, %mods, %event_type) : (i64,i64,i64) -> i64
    llvm.return %mapped : i64
  ^check_text:
    %field = llvm.call @load_byte(%tail, %zero) : (i64,i64) -> i64
    %has_text = arith.cmpi eq, %field, %semi : i64
    cf.cond_br %has_text, ^text_setup, ^ignore
  ^text_setup:
    %bp = llvm.mlir.addressof @g_key_buf : !llvm.ptr
    %buf = llvm.load %bp : !llvm.ptr -> i64
    cf.br ^text(%tail, %zero : i64,i64)
  ^text(%separator: i64, %written: i64):
    %begin = arith.addi %separator, %one : i64
    %point = llvm.call @term_parse_num(%begin, %end) : (i64,i64) -> i64
    %next = llvm.load %posp : !llvm.ptr -> i64
    %text_scalar = llvm.call @is_unicode_scalar(%point) : (i64) -> i1
    %printable = llvm.call @text_scalar_printable(%point) : (i64) -> i1
    %safe = arith.andi %text_scalar, %printable : i1
    cf.cond_br %safe, ^encode, ^ignore
  ^encode:
    // Each scalar takes at least as many decimal digits as UTF-8 bytes,
    // so the stored text cannot exceed the bounded CSI payload.
    %dst = arith.addi %buf, %written : i64
    %n = llvm.call @key_utf8_encode(%point, %dst) : (i64,i64) -> i64
    %total = arith.addi %written, %n : i64
    %complete = arith.cmpi eq, %next, %end : i64
    cf.cond_br %complete, ^publish_text, ^text_separator
  ^text_separator:
    %subfield = llvm.call @load_byte(%next, %zero) : (i64,i64) -> i64
    %has_next = arith.cmpi eq, %subfield, %colon : i64
    cf.cond_br %has_next, ^text(%next, %total : i64,i64), ^ignore
  ^publish_text:
    // Associated text is already composed by the terminal; modifiers must
    // not be reapplied to it (e.g. Shift or Alt on a compose key).
    %mp = llvm.mlir.addressof @g_key_mod : !llvm.ptr
    %ep = llvm.mlir.addressof @g_key_event : !llvm.ptr
    %lp = llvm.mlir.addressof @g_key_text_len : !llvm.ptr
    llvm.store %one, %mp : i64, !llvm.ptr
    llvm.store %event_type, %ep : i64, !llvm.ptr
    llvm.store %total, %lp : i64, !llvm.ptr
    llvm.return %text_key : i64
  ^ignore:
    llvm.return %zero : i64
  }

  // Read one required CSI field with its delimiter at the parse endpoint.
  llvm.func internal @csi_field(%start: i64, %end: i64, %delimiter: i64) -> i64 {
    %zero = arith.constant 0 : i64
    %invalid = arith.constant -1 : i64
    %value = llvm.call @term_parse_num(%start, %end) : (i64,i64) -> i64
    %posp = llvm.mlir.addressof @g_term_parse_pos : !llvm.ptr
    %after = llvm.load %posp : !llvm.ptr -> i64
    %digits = arith.cmpi ugt, %after, %start : i64
    cf.cond_br %digits, ^check, ^fail
  ^check:
    %byte = llvm.call @load_byte(%after, %zero) : (i64,i64) -> i64
    %matches = arith.cmpi eq, %byte, %delimiter : i64
    %result = arith.select %matches, %value, %invalid : i64
    llvm.return %result : i64
  ^fail:
    llvm.return %invalid : i64
  }

  llvm.func @read_key(%force_utf8: i1, %yield_ignored: i1) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c2 = llvm.mlir.constant(2 : i64) : i64
    %c3 = llvm.mlir.constant(3 : i64) : i64
    %c7 = llvm.mlir.constant(7 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c16 = llvm.mlir.constant(16 : i64) : i64
    %c27 = llvm.mlir.constant(27 : i64) : i64
    %c59 = llvm.mlir.constant(59 : i64) : i64
    %c58 = llvm.mlir.constant(58 : i64) : i64
    %c63 = llvm.mlir.constant(63 : i64) : i64
    %c65 = llvm.mlir.constant(65 : i64) : i64
    %c66 = llvm.mlir.constant(66 : i64) : i64
    %c67 = llvm.mlir.constant(67 : i64) : i64
    %c68 = llvm.mlir.constant(68 : i64) : i64
    %c70 = llvm.mlir.constant(70 : i64) : i64
    %c72 = llvm.mlir.constant(72 : i64) : i64
    %c73 = llvm.mlir.constant(73 : i64) : i64
    %c77 = llvm.mlir.constant(77 : i64) : i64
    %c79 = llvm.mlir.constant(79 : i64) : i64
    %c91 = llvm.mlir.constant(91 : i64) : i64
    %c92 = llvm.mlir.constant(92 : i64) : i64
    %c93 = llvm.mlir.constant(93 : i64) : i64
    %c99 = llvm.mlir.constant(99 : i64) : i64
    %c109 = llvm.mlir.constant(109 : i64) : i64
    %c117 = llvm.mlir.constant(117 : i64) : i64
    %c126 = llvm.mlir.constant(126 : i64) : i64
    %c128 = llvm.mlir.constant(128 : i64) : i64
    %c246 = llvm.mlir.constant(246 : i64) : i64
    %c247 = llvm.mlir.constant(247 : i64) : i64
    %c256 = llvm.mlir.constant(256 : i64) : i64
    %c248 = llvm.mlir.constant(248 : i64) : i64
    %c249 = llvm.mlir.constant(249 : i64) : i64
    %c250 = llvm.mlir.constant(250 : i64) : i64
    %c251 = llvm.mlir.constant(251 : i64) : i64
    %c252 = llvm.mlir.constant(252 : i64) : i64
    %c253 = llvm.mlir.constant(253 : i64) : i64
    %kpaste0 = llvm.mlir.constant(259 : i64) : i64
    %kpaste1 = llvm.mlir.constant(260 : i64) : i64
    %c254 = llvm.mlir.constant(254 : i64) : i64
    %c255 = llvm.mlir.constant(255 : i64) : i64
    %kcaps = llvm.mlir.constant(261 : i64) : i64
    %kmouse = llvm.mlir.constant(257 : i64) : i64
    %kfocus = llvm.mlir.constant(258 : i64) : i64
    %gposp = llvm.mlir.addressof @g_term_parse_pos : !llvm.ptr
    %pendp = llvm.mlir.addressof @g_pending : !llvm.ptr
    %pend = llvm.load %pendp : !llvm.ptr -> i64
    %has = arith.cmpi ne, %pend, %c0 : i64
    cf.cond_br %has, ^pending, ^read
  ^pending:
    llvm.store %c0, %pendp : i64, !llvm.ptr
    %pkp = llvm.mlir.addressof @g_pending_key : !llvm.ptr
    %pk = llvm.load %pkp : !llvm.ptr -> i64
    llvm.return %pk : i64
  ^fresh:
    // Return control after discarding input so that the main loop can
    // draw edits made earlier in this batch before reading again.
    cf.cond_br %yield_ignored, ^ignored_event, ^read
  ^ignored_event:
    %ignored_key = llvm.mlir.constant(266 : i64) : i64
    llvm.return %ignored_key : i64
  ^read:
    %b = llvm.call @read_byte() : () -> i64
    %timeout = arith.cmpi slt, %b, %c0 : i64
    cf.cond_br %timeout, ^timeoutcheck, ^plain(%b : i64)
  ^timeoutcheck:
    llvm.call @term_input_check_stop(%b) : (i64) -> ()
    %idle = arith.constant true
    %bgc = llvm.call @bg_consume(%idle) : (i1) -> i64
    %focusp = llvm.mlir.addressof @g_focused : !llvm.ptr
    %focused = llvm.load %focusp : !llvm.ptr -> i64
    %visible = arith.cmpi ne, %focused, %c0 : i64
    cf.cond_br %visible, ^idle_size, ^read
  ^idle_size:
    // The existing input timer also handles terminals without a controlling
    // process group, where no SIGWINCH would be delivered.
    %size_changed = llvm.call @get_terminal_size() : () -> i64
    %changes = arith.ori %bgc, %size_changed : i64
    %needs_frame = arith.cmpi ne, %changes, %c0 : i64
    cf.cond_br %needs_frame, ^idle_draw, ^read
  ^idle_draw:
    %rendered = llvm.call @render_current_size() : () -> i64
    cf.br ^read
  ^plain(%ch: i64):
    %isesc = arith.cmpi eq, %ch, %c27 : i64
    cf.cond_br %isesc, ^esc, ^printable(%ch : i64)
  ^printable(%b0: i64):
    %high = arith.cmpi uge, %b0, %c128 : i64
    cf.cond_br %high, ^high_byte, ^returnplain(%b0 : i64)
  ^high_byte:
    %modep = llvm.mlir.addressof @g_mode : !llvm.ptr
    %mode = llvm.load %modep : !llvm.ptr -> i64
    %command_prompt = arith.cmpi eq, %mode, %c2 : i64
    %search_prompt = arith.cmpi eq, %mode, %c3 : i64
    %raw_prompt = arith.ori %command_prompt, %search_prompt : i1
    %insert = arith.cmpi eq, %mode, %c1 : i64
    %replacep = llvm.mlir.addressof @g_replace : !llvm.ptr
    %replace = llvm.load %replacep : !llvm.ptr -> i64
    %replacing = arith.cmpi ne, %replace, %c0 : i64
    %raw_replace = arith.andi %insert, %replacing : i1
    %keep_invalid = arith.ori %raw_prompt, %raw_replace : i1
    %decode = arith.ori %force_utf8, %keep_invalid : i1
    cf.cond_br %decode, ^utf8(%b0, %keep_invalid : i64,i1), ^text_caps
  ^text_caps:
    %kb = llvm.call @term_cap(%c8) : (i64) -> i64
    %mb = llvm.call @term_cap(%c16) : (i64) -> i64
    %any = arith.ori %kb, %mb : i64
    %on = arith.cmpi ne, %any, %c0 : i64
    cf.cond_br %on, ^utf8(%b0, %keep_invalid : i64,i1), ^legacy_text
  ^legacy_text:
    // Legacy Insert accepts raw bytes, but they are never command keys.
    cf.cond_br %insert, ^utf8(%b0, %insert : i64,i1), ^fresh
  ^utf8(%lead: i64, %preserve_invalid: i1):
    %rutf8 = llvm.call @key_utf8_input(%lead, %preserve_invalid) : (i64,i1) -> i64
    %is_utf8 = arith.cmpi eq, %rutf8, %c256 : i64
    cf.cond_br %is_utf8, ^returnkey(%rutf8 : i64), ^recover_utf8
  ^recover_utf8:
    %ignored = arith.cmpi eq, %rutf8, %c0 : i64
    cf.cond_br %ignored, ^fresh, ^plain(%rutf8 : i64)
  ^returnplain(%v: i64):
    llvm.return %v : i64

  ^esc:
    %b2 = llvm.call @read_byte() : () -> i64
    %t = arith.cmpi slt, %b2, %c0 : i64
    cf.cond_br %t, ^justesc, ^esc2(%b2 : i64)
  ^esc2(%b2v: i64):
    %isbracket = arith.cmpi eq, %b2v, %c91 : i64
    %isO = arith.cmpi eq, %b2v, %c79 : i64
    %isOSC = arith.cmpi eq, %b2v, %c93 : i64
    cf.cond_br %isbracket, ^csiscan, ^notcsi(%b2v : i64)
  ^notcsi(%b2x: i64):
    cf.cond_br %isO, ^ss3, ^notss3(%b2x : i64)
  ^notss3(%b2y: i64):
    cf.cond_br %isOSC, ^oscscan, ^pushback(%b2y : i64)
  ^pushback(%pb: i64):
    %no_second = arith.constant -1 : i64
    llvm.call @term_unread(%pb, %no_second) : (i64,i64) -> ()
    cf.br ^justesc

  ^csiscan:
    %cbp = llvm.mlir.addressof @g_csi_buf : !llvm.ptr
    %scratch = llvm.load %cbp : !llvm.ptr -> i64
    cf.br ^csiloop(%c0 : i64)
  ^csiloop(%n: i64):
    %b3 = llvm.call @read_byte() : () -> i64
    %bad = arith.cmpi slt, %b3, %c0 : i64
    cf.cond_br %bad, ^csi_wait, ^csi_escape(%n, %b3 : i64,i64)
  ^csi_wait:
    llvm.call @term_input_check_stop(%b3) : (i64) -> ()
    cf.br ^csiloop(%n : i64)
  ^csi_escape(%index: i64, %byte: i64):
    %new_escape = arith.cmpi eq, %byte, %c27 : i64
    cf.cond_br %new_escape, ^esc, ^csichar(%index, %byte : i64,i64)
  ^csichar(%n2: i64, %cch: i64):
    %framed = llvm.call @csi_body_byte(%cch) : (i64) -> i1
    cf.cond_br %framed, ^csi_room, ^plain(%cch : i64)
  ^csi_room:
    %isfinal = llvm.call @csi_is_final(%cch) : (i64) -> i1
    %room = arith.cmpi ult, %n2, %c256 : i64
    cf.cond_br %room, ^storeparam, ^discard_check(%isfinal : i1)
  ^storeparam:
    %s = llvm.call @store_byte(%scratch, %n2, %cch) : (i64,i64,i64) -> i64
    cf.cond_br %isfinal, ^dispatchcsi(%n2, %cch : i64,i64), ^csiloopnext(%n2 : i64)
  // Discard the oversized tail, but recover on control bytes as in CSI above.
  ^discard_check(%sequence_done: i1):
    cf.cond_br %sequence_done, ^fresh, ^discard_read
  ^discard_read:
    %tail = llvm.call @read_byte() : () -> i64
    %tail_timeout = arith.cmpi slt, %tail, %c0 : i64
    cf.cond_br %tail_timeout, ^discard_timeout, ^discard_escape
  ^discard_timeout:
    llvm.call @term_input_check_stop(%tail) : (i64) -> ()
    cf.br ^fresh
  ^discard_escape:
    %restart = arith.cmpi eq, %tail, %c27 : i64
    cf.cond_br %restart, ^esc, ^discard_frame
  ^discard_frame:
    %tail_framed = llvm.call @csi_body_byte(%tail) : (i64) -> i1
    cf.cond_br %tail_framed, ^discard_final, ^plain(%tail : i64)
  ^discard_final:
    %tail_final = llvm.call @csi_is_final(%tail) : (i64) -> i1
    cf.br ^discard_check(%tail_final : i1)
  ^csiloopnext(%n4: i64):
    %nn = arith.addi %n4, %c1 : i64
    cf.br ^csiloop(%nn : i64)

  ^dispatchcsi(%cnt: i64, %fin: i64):
    %isA = arith.cmpi eq, %fin, %c65 : i64
    %isB = arith.cmpi eq, %fin, %c66 : i64
    %isC = arith.cmpi eq, %fin, %c67 : i64
    %isD = arith.cmpi eq, %fin, %c68 : i64
    %isH = arith.cmpi eq, %fin, %c72 : i64
    %isF = arith.cmpi eq, %fin, %c70 : i64
    %s1 = arith.ori %isA, %isB : i1
    %s2 = arith.ori %s1, %isC : i1
    %s3 = arith.ori %s2, %isD : i1
    %s4 = arith.ori %s3, %isH : i1
    %s5 = arith.ori %s4, %isF : i1
    cf.cond_br %s5, ^legacyarrows(%isA, %isB, %isC, %isD, %isH, %isF : i1, i1, i1, i1, i1, i1), ^fkeycheck(%cnt, %fin : i64, i64)
  ^fkeycheck(%fcnt: i64, %ffin: i64):
    %f1 = arith.constant 262 : i64
    %f2 = arith.constant 263 : i64
    %f4 = arith.constant 265 : i64
    // CSI R is a cursor-position report, not an F3 key.
    cf.switch %ffin : i64, [
      default: ^specialcsi(%fcnt, %ffin : i64,i64),
      80: ^returnkey(%f1 : i64),
      81: ^returnkey(%f2 : i64),
      83: ^returnkey(%f4 : i64)
    ]
  ^legacyarrows(%a: i1, %lab: i1, %c: i1, %d: i1, %h: i1, %f: i1):
    %r1 = arith.select %a, %c248, %c0 : i64
    %r2 = arith.select %lab, %c249, %r1 : i64
    %r3 = arith.select %c, %c250, %r2 : i64
    %r4 = arith.select %d, %c251, %r3 : i64
    %r5 = arith.select %h, %c252, %r4 : i64
    %r6 = arith.select %f, %c253, %r5 : i64
    llvm.return %r6 : i64
  ^specialcsi(%cnt2: i64, %fin2: i64):
    %tilde = arith.cmpi eq, %fin2, %c126 : i64
    %u = arith.cmpi eq, %fin2, %c117 : i64
    %M = arith.cmpi eq, %fin2, %c77 : i64
    %m = arith.cmpi eq, %fin2, %c109 : i64
    %mf = arith.ori %M, %m : i1
    cf.cond_br %tilde, ^tildecsi(%cnt2 : i64), ^checku(%cnt2, %fin2, %u, %mf : i64, i64, i1, i1)
  ^checku(%cnt3: i64, %fin3: i64, %u2: i1, %mf2: i1):
    cf.cond_br %u2, ^ucsi(%cnt3 : i64), ^checkmouse(%cnt3, %fin3, %mf2 : i64, i64, i1)
  ^checkmouse(%cnt4: i64, %fin4: i64, %mf3: i1):
    %first = arith.addi %scratch, %c0 : i64
    %prefix = llvm.call @load_byte(%first, %c0) : (i64,i64) -> i64
    %c60m = llvm.mlir.constant(60 : i64) : i64
    %islt = arith.cmpi eq, %prefix, %c60m : i64
    %ismouse = arith.andi %mf3, %islt : i1
    cf.cond_br %ismouse, ^sgrmouse(%cnt4, %fin4 : i64, i64), ^checkfocus(%cnt4, %fin4 : i64, i64)
  ^checkfocus(%cnt5: i64, %fin5: i64):
    %empty = arith.cmpi eq, %cnt5, %c0 : i64
    %backtab_final = llvm.mlir.constant(90 : i64) : i64
    %is_backtab_csi = arith.cmpi eq, %fin5, %backtab_final : i64
    %is_bare_backtab = arith.andi %empty, %is_backtab_csi : i1
    cf.cond_br %is_bare_backtab, ^return_backtab, ^focus_codes
  ^return_backtab:
    %backtab_key = llvm.mlir.constant(245 : i64) : i64
    llvm.return %backtab_key : i64
  ^focus_codes:
    %isI = arith.cmpi eq, %fin5, %c73 : i64
    %isOf = arith.cmpi eq, %fin5, %c79 : i64
    %iof = arith.ori %isI, %isOf : i1
    %yesf = arith.andi %empty, %iof : i1
    %isI64 = llvm.zext %isI : i1 to i64
    cf.cond_br %yesf, ^focus(%isI64 : i64), ^checkreply(%cnt5, %fin5 : i64, i64)
  ^focus(%enter: i64):
    %fp = llvm.mlir.addressof @g_focused : !llvm.ptr
    llvm.store %enter, %fp : i64, !llvm.ptr
    %yesf2 = arith.cmpi ne, %enter, %c0 : i64
    cf.cond_br %yesf2, ^force, ^focusdone
  ^force:
    %frc = llvm.mlir.addressof @g_force_render : !llvm.ptr
    llvm.store %c1, %frc : i64, !llvm.ptr
    cf.br ^focusdone
  ^focusdone:
    llvm.return %kfocus : i64
  ^checkreply(%cnt6: i64, %fin6: i64):
    %f0 = llvm.call @load_byte(%scratch, %c0) : (i64,i64) -> i64
    %isq = arith.cmpi eq, %f0, %c63 : i64
    %isc = arith.cmpi eq, %fin6, %c99 : i64
    %bothc = arith.andi %isq, %isc : i1
    cf.cond_br %bothc, ^device_attributes, ^fresh
  ^device_attributes:
    %params = arith.addi %scratch, %c1 : i64
    %reply_end = arith.addi %scratch, %cnt6 : i64
    %caps = llvm.call @term_parse_da1(%params, %reply_end) : (i64,i64) -> i64
    cf.br ^reply_done(%caps : i64)
  ^reply_done(%parsed_reply: i64):
    %accepted = arith.cmpi ne, %parsed_reply, %c0 : i64
    cf.cond_br %accepted, ^enable_reply_modes, ^fresh
  ^enable_reply_modes:
    llvm.call @term_enable_modes() : () -> ()
    llvm.return %kcaps : i64

  ^tildecsi(%cnt8: i64):
    %scratchEnd = arith.addi %scratch, %cnt8 : i64
    %tval = llvm.call @term_parse_num(%scratch, %scratchEnd) : (i64,i64) -> i64
    %c200 = llvm.mlir.constant(200 : i64) : i64
    %c201 = llvm.mlir.constant(201 : i64) : i64
    %tilde_pos = llvm.load %gposp : !llvm.ptr -> i64
    %no_tail = arith.cmpi eq, %tilde_pos, %scratchEnd : i64
    %marker_size = arith.cmpi eq, %cnt8, %c3 : i64
    %bare = arith.andi %no_tail, %marker_size : i1
    %is200 = arith.cmpi eq, %tval, %c200 : i64
    %begin = arith.andi %bare, %is200 : i1
    cf.cond_br %begin, ^pastebegin, ^check201(%tval : i64)
  ^check201(%tv2: i64):
    %is201 = arith.cmpi eq, %tv2, %c201 : i64
    %end_paste = arith.andi %bare, %is201 : i1
    cf.cond_br %end_paste, ^pasteend, ^checkmodkey(%tv2 : i64)
  ^pastebegin:
    llvm.return %kpaste0 : i64
  ^pasteend:
    llvm.return %kpaste1 : i64
  ^checkmodkey(%tv3: i64):
    %is27 = arith.cmpi eq, %tv3, %c27 : i64
    cf.cond_br %is27, ^modifyother(%cnt8 : i64), ^legacyt(%tv3 : i64)
  ^modifyother(%cnt9: i64):
    %mp1 = llvm.load %gposp : !llvm.ptr -> i64
    %separator = llvm.call @load_byte(%mp1, %c0) : (i64,i64) -> i64
    %has_mod = arith.cmpi eq, %separator, %c59 : i64
    cf.cond_br %has_mod, ^mod_fields, ^fresh
  ^mod_fields:
    %amp = arith.addi %mp1, %c1 : i64
    %endM = arith.addi %scratch, %cnt9 : i64
    %md = llvm.call @csi_field(%amp, %endM, %c59) : (i64,i64,i64) -> i64
    %mod_bits = arith.subi %md, %c1 : i64
    %mod_ok = arith.cmpi ult, %mod_bits, %c256 : i64
    cf.cond_br %mod_ok, ^modified_code, ^fresh
  ^modified_code:
    %mp2 = llvm.load %gposp : !llvm.ptr -> i64
    %acp = arith.addi %mp2, %c1 : i64
    %cp2 = llvm.call @csi_field(%acp, %endM, %c126) : (i64,i64,i64) -> i64
    %rmod = llvm.call @key_map_kitty(%cp2, %md, %c1) : (i64,i64,i64) -> i64
    %zero = arith.cmpi eq, %rmod, %c0 : i64
    cf.cond_br %zero, ^fresh, ^returnkey(%rmod : i64)
  ^legacyt(%val: i64):
    // CSI 2~ has no editor action; only CSI 3~ is Delete.
    cf.switch %val : i64, [
      default: ^fresh,
      1: ^returnkey(%c252 : i64),
      3: ^returnkey(%c254 : i64),
      4: ^returnkey(%c253 : i64),
      5: ^returnkey(%c246 : i64),
      6: ^returnkey(%c247 : i64),
      7: ^returnkey(%c252 : i64),
      8: ^returnkey(%c253 : i64),
      20: ^returnkey(%c255 : i64)
    ]

  ^ucsi(%cnt10: i64):
    %f0u = llvm.call @load_byte(%scratch, %c0) : (i64,i64) -> i64
    %isq2 = arith.cmpi eq, %f0u, %c63 : i64
    cf.cond_br %isq2, ^kittyreply(%cnt10 : i64), ^kittykey(%cnt10 : i64)
  ^kittyreply(%cnt11: i64):
    %c3p = arith.addi %scratch, %c1 : i64
    %endK = arith.addi %scratch, %cnt11 : i64
    %reply = llvm.call @term_parse_kitty_reply(%c3p, %endK) : (i64,i64) -> i64
    cf.br ^reply_done(%reply : i64)
  ^kittykey(%cnt12: i64):
    %endK2 = arith.addi %scratch, %cnt12 : i64
    %rk2 = llvm.call @key_parse_kitty(%scratch, %endK2) : (i64,i64) -> i64
    %zero2 = arith.cmpi eq, %rk2, %c0 : i64
    cf.cond_br %zero2, ^fresh, ^returnkey(%rk2 : i64)
  ^returnkey(%kk: i64):
    llvm.return %kk : i64

  ^sgrmouse(%cnt13: i64, %fin7: i64):
    %btnp = arith.addi %scratch, %c1 : i64
    %endS = arith.addi %scratch, %cnt13 : i64
    %btn = llvm.call @csi_field(%btnp, %endS, %c59) : (i64,i64,i64) -> i64
    %valid_button = arith.cmpi sge, %btn, %c0 : i64
    cf.cond_br %valid_button, ^mouse_x, ^fresh
  ^mouse_x:
    %mp1s = llvm.load %gposp : !llvm.ptr -> i64
    %axp = arith.addi %mp1s, %c1 : i64
    %cx = llvm.call @csi_field(%axp, %endS, %c59) : (i64,i64,i64) -> i64
    %valid_x = arith.cmpi sgt, %cx, %c0 : i64
    cf.cond_br %valid_x, ^mouse_y, ^fresh
  ^mouse_y:
    %mp2s = llvm.load %gposp : !llvm.ptr -> i64
    %ayp = arith.addi %mp2s, %c1 : i64
    %mcy = llvm.call @csi_field(%ayp, %endS, %fin7) : (i64,i64,i64) -> i64
    %valid_y = arith.cmpi sgt, %mcy, %c0 : i64
    cf.cond_br %valid_y, ^publish_mouse, ^fresh
  ^publish_mouse:
    %ispress = arith.cmpi eq, %fin7, %c77 : i64
    %ispress64 = llvm.zext %ispress : i1 to i64
    %bp = llvm.mlir.addressof @g_mouse_buttons : !llvm.ptr
    %xp = llvm.mlir.addressof @g_mouse_cx : !llvm.ptr
    %yp = llvm.mlir.addressof @g_mouse_cy : !llvm.ptr
    %prp = llvm.mlir.addressof @g_mouse_press : !llvm.ptr
    llvm.store %btn, %bp : i64, !llvm.ptr
    llvm.store %cx, %xp : i64, !llvm.ptr
    llvm.store %mcy, %yp : i64, !llvm.ptr
    llvm.store %ispress64, %prp : i64, !llvm.ptr
    llvm.return %kmouse : i64

  ^ss3:
    %ssb = llvm.call @read_byte() : () -> i64
    %ssst = arith.cmpi slt, %ssb, %c0 : i64
    cf.cond_br %ssst, ^ss3_incomplete, ^ss3char(%ssb : i64)
  ^ss3_incomplete:
    %ss3_single = arith.constant -1 : i64
    llvm.call @term_unread(%c79, %ss3_single) : (i64,i64) -> ()
    cf.br ^justesc
  ^ss3char(%sc: i64):
    %ssA = arith.cmpi eq, %sc, %c65 : i64
    %ssB = arith.cmpi eq, %sc, %c66 : i64
    %ssC = arith.cmpi eq, %sc, %c67 : i64
    %ssD = arith.cmpi eq, %sc, %c68 : i64
    %ssH = arith.cmpi eq, %sc, %c72 : i64
    %ssF = arith.cmpi eq, %sc, %c70 : i64
    %ssr1 = arith.select %ssA, %c248, %c0 : i64
    %ssr2 = arith.select %ssB, %c249, %ssr1 : i64
    %ssr3 = arith.select %ssC, %c250, %ssr2 : i64
    %ssr4 = arith.select %ssD, %c251, %ssr3 : i64
    %ssr5 = arith.select %ssH, %c252, %ssr4 : i64
    %ssr6 = arith.select %ssF, %c253, %ssr5 : i64
    %ss_enter = arith.cmpi eq, %sc, %c77 : i64
    %return_code = arith.constant 13 : i64
    %ss_key = arith.select %ss_enter, %return_code, %ssr6 : i64
    %ssknown = arith.cmpi ne, %ss_key, %c0 : i64
    cf.cond_br %ssknown, ^returnkey(%ss_key : i64), ^ss3fn(%sc : i64)
  ^ss3fn(%fc: i64):
    %c80 = llvm.mlir.constant(80 : i64) : i64
    %c81 = llvm.mlir.constant(81 : i64) : i64
    %c82 = llvm.mlir.constant(82 : i64) : i64
    %c83 = llvm.mlir.constant(83 : i64) : i64
    %isP = arith.cmpi eq, %fc, %c80 : i64
    %isQ = arith.cmpi eq, %fc, %c81 : i64
    %isR = arith.cmpi eq, %fc, %c82 : i64
    %isS = arith.cmpi eq, %fc, %c83 : i64
    %b1 = llvm.mlir.constant(262 : i64) : i64
    %ssb2 = llvm.mlir.constant(263 : i64) : i64
    %ssb3 = llvm.mlir.constant(264 : i64) : i64
    %ssb4 = llvm.mlir.constant(265 : i64) : i64
    %ssv1 = arith.select %isP, %b1, %c0 : i64
    %ssv2 = arith.select %isQ, %ssb2, %ssv1 : i64
    %ssv3 = arith.select %isR, %ssb3, %ssv2 : i64
    %ssv4 = arith.select %isS, %ssb4, %ssv3 : i64
    %ssyes = arith.cmpi ne, %ssv4, %c0 : i64
    cf.cond_br %ssyes, ^returnkey(%ssv4 : i64), ^ss3push(%fc : i64)
  ^ss3push(%pc: i64):
    llvm.call @term_unread(%c79, %pc) : (i64,i64) -> ()
    cf.br ^justesc

  ^oscscan:
    // Only a pending query consumes OSC payload. Discard unsolicited replies
    // without copying them or interpreting their body as editor keystrokes.
    %ob = llvm.call @read_byte() : () -> i64
    %ended = arith.cmpi slt, %ob, %c0 : i64
    cf.cond_br %ended, ^osc_wait, ^osc_final
  ^osc_wait:
    llvm.call @term_input_check_stop(%ob) : (i64) -> ()
    cf.br ^oscscan
  ^osc_final:
    %bel = arith.cmpi eq, %ob, %c7 : i64
    cf.cond_br %bel, ^fresh, ^osc_escape
  ^osc_escape:
    %has_esc = arith.cmpi eq, %ob, %c27 : i64
    cf.cond_br %has_esc, ^osc_st, ^oscscan
  ^osc_st:
    %ob_next = llvm.call @read_byte() : () -> i64
    %st_wait = arith.cmpi slt, %ob_next, %c0 : i64
    cf.cond_br %st_wait, ^osc_wait_st, ^osc_check_st
  ^osc_wait_st:
    llvm.call @term_input_check_stop(%ob_next) : (i64) -> ()
    cf.br ^osc_st
  ^osc_check_st:
    %st = arith.cmpi eq, %ob_next, %c92 : i64
    cf.cond_br %st, ^fresh, ^esc2(%ob_next : i64)

  ^justesc:
    llvm.return %c27 : i64
  }

// The column cache records the display column of the cursor for one exact
// (cursor, line) pair.  Typing a printable ASCII byte updates it in O(1);
// every other document change invalidates it.  A cold column_at_cursor scan
// refills it, so a burst of inserts only pays for the first scan.
  llvm.func @col_cache_invalidate() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %p = llvm.mlir.addressof @g_col_cache_valid : !llvm.ptr
    llvm.store %c0, %p : i64, !llvm.ptr
    llvm.return %c0 : i64
  }

  llvm.func @col_cache_store(%cursor: i64, %line: i64, %col: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %cp = llvm.mlir.addressof @g_col_cache_cursor : !llvm.ptr
    %lp = llvm.mlir.addressof @g_col_cache_line : !llvm.ptr
    %colp = llvm.mlir.addressof @g_col_cache_col : !llvm.ptr
    %vp = llvm.mlir.addressof @g_col_cache_valid : !llvm.ptr
    llvm.store %cursor, %cp : i64, !llvm.ptr
    llvm.store %line, %lp : i64, !llvm.ptr
    llvm.store %col, %colp : i64, !llvm.ptr
    llvm.store %c1, %vp : i64, !llvm.ptr
    llvm.return %c0 : i64
  }

  // Count printable single-cell ASCII in [pos, end), at most 4096 bytes.
  llvm.func @doc_ascii_run(%pos: i64, %end: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %space = llvm.mlir.constant(32 : i64) : i64
    %printable_count = llvm.mlir.constant(95 : i64) : i64
    %cap = llvm.mlir.constant(4096 : i64) : i64
    %dlp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %doclen = llvm.load %dlp : !llvm.ptr -> i64
    %lim = arith.minui %end, %doclen : i64
    %nonempty = arith.cmpi ult, %pos, %lim : i64
    cf.cond_br %nonempty, ^span, ^out(%zero : i64)
  ^span:
    %base = llvm.call @pt_borrow_text() : () -> i64
    %ptr = arith.addi %base, %pos : i64
    %left = arith.subi %lim, %pos : i64
    %scanlim = arith.minui %left, %cap : i64
    cf.br ^scan(%zero : i64)
  ^scan(%i: i64):
    %done = arith.cmpi uge, %i, %scanlim : i64
    cf.cond_br %done, ^out(%i : i64), ^load
  ^load:
    %byte = llvm.call @load_byte(%ptr, %i) : (i64, i64) -> i64
    %range = arith.subi %byte, %space : i64
    %printable = arith.cmpi ult, %range, %printable_count : i64
    cf.cond_br %printable, ^next, ^out(%i : i64)
  ^next:
    %n = arith.addi %i, %one : i64
    cf.br ^scan(%n : i64)
  ^out(%length: i64):
    llvm.return %length : i64
  }

