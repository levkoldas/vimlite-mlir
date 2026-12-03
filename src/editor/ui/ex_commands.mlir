// ---------------------------------------------------------------------------
// Comprehensive Vim Ex (:) command helpers and dispatcher
// ---------------------------------------------------------------------------
  llvm.mlir.global internal constant @s_opt_nu("nu\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_opt_nonu("nonu\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @s_opt_rnu("rnu\00") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @s_opt_nornu("nornu\00") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @s_opt_ic("ic\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_opt_noic("noic\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @s_opt_is("is\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_opt_nois("nois\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @s_opt_hls("hls\00") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @s_opt_nohls("nohls\00") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @s_opt_et("et\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_opt_noet("noet\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @s_opt_ts("ts\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_opt_sw("sw\00") : !llvm.array<3 x i8>

  llvm.mlir.global internal constant @xc_ls("ls\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @xc_buffers("buffers\00") : !llvm.array<8 x i8>
  llvm.mlir.global internal constant @xc_files("files\00") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @xc_b("b\00") : !llvm.array<2 x i8>
  llvm.mlir.global internal constant @xc_buffer("buffer\00") : !llvm.array<7 x i8>
  llvm.mlir.global internal constant @xc_bn("bn\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @xc_bnext("bnext\00") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @xc_bp("bp\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @xc_bprev("bprev\00") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @xc_bprevious("bprevious\00") : !llvm.array<10 x i8>
  llvm.mlir.global internal constant @xc_bf("bf\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @xc_bfirst("bfirst\00") : !llvm.array<7 x i8>
  llvm.mlir.global internal constant @xc_bl("bl\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @xc_blast("blast\00") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @xc_bd("bd\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @xc_bdelete("bdelete\00") : !llvm.array<8 x i8>
  llvm.mlir.global internal constant @xc_bw("bw\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @xc_bwipeout("bwipeout\00") : !llvm.array<9 x i8>
  llvm.mlir.global internal constant @xc_enew("enew\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @xc_sp("sp\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @xc_vs("vs\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @xc_vsp("vsp\00") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @xc_new("new\00") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @xc_vnew("vnew\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @xc_clo("clo\00") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @xc_on("on\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @xc_tabe("tabe\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @xc_tabedit("tabedit\00") : !llvm.array<8 x i8>
  llvm.mlir.global internal constant @xc_tabn("tabn\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @xc_tabp("tabp\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @xc_tabprevious("tabprevious\00") : !llvm.array<12 x i8>
  llvm.mlir.global internal constant @xc_tabfirst("tabfirst\00") : !llvm.array<9 x i8>
  llvm.mlir.global internal constant @xc_tabfir("tabfir\00") : !llvm.array<7 x i8>
  llvm.mlir.global internal constant @xc_tablast("tablast\00") : !llvm.array<8 x i8>
  llvm.mlir.global internal constant @xc_tabl("tabl\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @xc_tabc("tabc\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @xc_tabclose("tabclose\00") : !llvm.array<9 x i8>
  llvm.mlir.global internal constant @xc_tabo("tabo\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @xc_tabonly("tabonly\00") : !llvm.array<8 x i8>
  llvm.mlir.global internal constant @xc_write("write\00") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @xc_quit("quit\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @xc_wq("wq\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @xc_x("x\00") : !llvm.array<2 x i8>
  llvm.mlir.global internal constant @xc_xit("xit\00") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @xc_exit("exit\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @xc_qa("qa\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @xc_qall("qall\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @xc_wa("wa\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @xc_wall("wall\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @xc_wqa("wqa\00") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @xc_wqall("wqall\00") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @xc_xa("xa\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @xc_xall("xall\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @xc_noh("noh\00") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @xc_nohlsearch("nohlsearch\00") : !llvm.array<11 x i8>
  llvm.mlir.global internal constant @xc_pwd("pwd\00") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @xc_cd("cd\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @xc_f("f\00") : !llvm.array<2 x i8>
  llvm.mlir.global internal constant @xc_file("file\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @xc_r("r\00") : !llvm.array<2 x i8>
  llvm.mlir.global internal constant @xc_read("read\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @xc_sav("sav\00") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @xc_saveas("saveas\00") : !llvm.array<7 x i8>
  llvm.mlir.global internal constant @xc_u("u\00") : !llvm.array<2 x i8>
  llvm.mlir.global internal constant @xc_undo("undo\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @xc_red("red\00") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @xc_redo("redo\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @xc_norm("norm\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @xc_set("set\00") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @xc_se("se\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @xc_cle("cle\00") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @xc_clearjumps("clearjumps\00") : !llvm.array<11 x i8>
  llvm.mlir.global internal constant @xc_d("d\00") : !llvm.array<2 x i8>
  llvm.mlir.global internal constant @xc_delete("delete\00") : !llvm.array<7 x i8>
  llvm.mlir.global internal constant @xc_y("y\00") : !llvm.array<2 x i8>
  llvm.mlir.global internal constant @xc_yank("yank\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @xc_j("j\00") : !llvm.array<2 x i8>
  llvm.mlir.global internal constant @xc_join("join\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @xc_sort("sort\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @m_hl_cleared("highlight cleared") : !llvm.array<17 x i8>
  llvm.mlir.global internal constant @m_sorted("sorted") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @m_read_ok("file read") : !llvm.array<9 x i8>

  // Return 1 if %buf starts with %word and the next byte is 0, ' ', or '!'.
  llvm.func @cmd_word_eq(%buf: i64, %word: !llvm.ptr) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %sp = llvm.mlir.constant(32 : i64) : i64
    %bang = llvm.mlir.constant(33 : i64) : i64
    %wi = llvm.ptrtoint %word : !llvm.ptr to i64
    %wlen = llvm.call @strlen(%wi) : (i64) -> i64
    %eq = llvm.call @str_eq_n(%buf, %wi, %wlen) : (i64, i64, i64) -> i64
    %match = arith.cmpi ne, %eq, %z : i64
    cf.cond_br %match, ^delim, ^no
  ^delim:
    %next = llvm.call @load_byte(%buf, %wlen) : (i64, i64) -> i64
    %b0 = arith.cmpi eq, %next, %z : i64
    %b1 = arith.cmpi eq, %next, %sp : i64
    %b2 = arith.cmpi eq, %next, %bang : i64
    %o1 = arith.ori %b0, %b1 : i1
    %ok = arith.ori %o1, %b2 : i1
    %r = arith.select %ok, %one, %z : i64
    llvm.return %r : i64
  ^no:
    llvm.return %z : i64
  }

  // Return 1 if byte after %word is '!'.
  llvm.func @cmd_word_bang(%buf: i64, %word: !llvm.ptr) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %bang = llvm.mlir.constant(33 : i64) : i64
    %wi = llvm.ptrtoint %word : !llvm.ptr to i64
    %wlen = llvm.call @strlen(%wi) : (i64) -> i64
    %next = llvm.call @load_byte(%buf, %wlen) : (i64, i64) -> i64
    %isb = arith.cmpi eq, %next, %bang : i64
    %r = arith.select %isb, %one, %z : i64
    llvm.return %r : i64
  }

  // Return pointer to trimmed argument after %word (and optional '!').
  llvm.func @cmd_word_arg(%buf: i64, %word: !llvm.ptr) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %bang = llvm.mlir.constant(33 : i64) : i64
    %wi = llvm.ptrtoint %word : !llvm.ptr to i64
    %wlen = llvm.call @strlen(%wi) : (i64) -> i64
    %after = arith.addi %buf, %wlen : i64
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %ch = llvm.call @load_byte(%after, %c0) : (i64, i64) -> i64
    %isb = arith.cmpi eq, %ch, %bang : i64
    %after2 = arith.addi %after, %one : i64
    %start = arith.select %isb, %after2, %after : i64
    %trimmed = llvm.call @skip_spaces(%start) : (i64) -> i64
    llvm.return %trimmed : i64
  }

  // Match either argument-free spelling: 0 = no match, 1 = plain, 2 = bang.
  llvm.func internal @cmd_plain_kind(%buf: i64, %short: !llvm.ptr, %long: !llvm.ptr) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %short_match = llvm.call @cmd_word_eq(%buf, %short) : (i64,!llvm.ptr) -> i64
    %is_short = arith.cmpi ne, %short_match, %zero : i64
    cf.cond_br %is_short, ^end(%short : !llvm.ptr), ^try_long
  ^try_long:
    %long_match = llvm.call @cmd_word_eq(%buf, %long) : (i64,!llvm.ptr) -> i64
    %is_long = arith.cmpi ne, %long_match, %zero : i64
    cf.cond_br %is_long, ^end(%long : !llvm.ptr), ^no
  ^end(%word: !llvm.ptr):
    %bang = llvm.call @cmd_word_bang(%buf, %word) : (i64,!llvm.ptr) -> i64
    %rest = llvm.call @cmd_word_arg(%buf, %word) : (i64,!llvm.ptr) -> i64
    %ch = llvm.call @load_byte(%rest, %zero) : (i64,i64) -> i64
    %empty = arith.cmpi eq, %ch, %zero : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %kind = arith.addi %bang, %one : i64
    %result = arith.select %empty, %kind, %zero : i64
    llvm.return %result : i64
  ^no:
    llvm.return %zero : i64
  }

  llvm.func internal @cmd_simple_eq(%buf: i64, %short: !llvm.ptr, %long: !llvm.ptr) -> i1 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %kind = llvm.call @cmd_plain_kind(%buf, %short, %long) : (i64,!llvm.ptr,!llvm.ptr) -> i64
    %plain = arith.cmpi eq, %kind, %one : i64
    llvm.return %plain : i1
  }

  // Return the end and value of a decimal prefix; a zero end denotes overflow.
  llvm.func internal @ex_decimal(%arg: i64) -> !llvm.struct<(i64,i64)> {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %ten = llvm.mlir.constant(10 : i64) : i64
    %ascii_zero = llvm.mlir.constant(48 : i64) : i64
    %last_prefix = llvm.mlir.constant(922337203685477580 : i64) : i64
    cf.br ^digits(%arg, %zero : i64,i64)
  ^digits(%p: i64, %value: i64):
    %b = llvm.call @load_byte(%p, %zero) : (i64,i64) -> i64
    %digit = arith.subi %b, %ascii_zero : i64
    %numeric = arith.cmpi ult, %digit, %ten : i64
    cf.cond_br %numeric, ^accumulate, ^end
  ^accumulate:
    %too_large = arith.cmpi ugt, %value, %last_prefix : i64
    %scaled = arith.muli %value, %ten : i64
    %next = arith.addi %scaled, %digit : i64
    %overflow = arith.cmpi slt, %next, %zero : i64
    %invalid = arith.ori %too_large, %overflow : i1
    %after = arith.addi %p, %one : i64
    cf.cond_br %invalid, ^result(%zero, %zero : i64,i64), ^digits(%after, %next : i64,i64)
  ^end:
    cf.br ^result(%p, %value : i64,i64)
  ^result(%end: i64, %n: i64):
    %undef = llvm.mlir.undef : !llvm.struct<(i64,i64)>
    %p_field = llvm.insertvalue %end, %undef[0] : !llvm.struct<(i64,i64)>
    %pair = llvm.insertvalue %n, %p_field[1] : !llvm.struct<(i64,i64)>
    llvm.return %pair : !llvm.struct<(i64,i64)>
  }

  // A numeric Ex argument must be a complete positive decimal, not a prefix.
  llvm.func internal @cmd_positive_number(%arg: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %prefix = llvm.call @ex_decimal(%arg) : (i64) -> !llvm.struct<(i64,i64)>
    %p = llvm.extractvalue %prefix[0] : !llvm.struct<(i64,i64)>
    %value = llvm.extractvalue %prefix[1] : !llvm.struct<(i64,i64)>
    %present = arith.cmpi ne, %p, %arg : i64
    %fit = arith.cmpi ne, %p, %zero : i64
    %valid = arith.andi %fit, %present : i1
    cf.cond_br %valid, ^end, ^out(%zero : i64)
  ^end:
    %rest = llvm.call @skip_spaces(%p) : (i64) -> i64
    %tail = llvm.call @load_byte(%rest, %zero) : (i64,i64) -> i64
    %empty = arith.cmpi eq, %tail, %zero : i64
    %number = arith.select %empty, %value, %zero : i64
    cf.br ^out(%number : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  // Addresses are 1-based; zero denotes no explicit range. Bare joins
  // with one address include the following row. A count starts at the
  // last supplied address and only defaults to two without an address.
  llvm.func internal @ex_join_command(%cmd: i64, %first: i64, %last: i64, %multiple: i1) -> i64 {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %two = arith.constant 2 : i64
    %short = llvm.mlir.addressof @xc_j : !llvm.ptr
    %long = llvm.mlir.addressof @xc_join : !llvm.ptr
    %short_match = llvm.call @cmd_word_eq(%cmd, %short) : (i64,!llvm.ptr) -> i64
    %is_short = arith.cmpi ne, %short_match, %zero : i64
    cf.cond_br %is_short, ^arguments(%short : !llvm.ptr), ^check_long
  ^check_long:
    %long_match = llvm.call @cmd_word_eq(%cmd, %long) : (i64,!llvm.ptr) -> i64
    %is_long = arith.cmpi ne, %long_match, %zero : i64
    cf.cond_br %is_long, ^arguments(%long : !llvm.ptr), ^no_match
  ^arguments(%word: !llvm.ptr):
    %arg = llvm.call @cmd_word_arg(%cmd, %word) : (i64,!llvm.ptr) -> i64
    %byte = llvm.call @load_byte(%arg, %zero) : (i64,i64) -> i64
    %bare = arith.cmpi eq, %byte, %zero : i64
    %implicit = arith.cmpi eq, %first, %zero : i64
    cf.cond_br %bare, ^default_count, ^parse_count
  ^default_count:
    %range_start = arith.subi %first, %one : i64
    %range_size = arith.subi %last, %range_start : i64
    %rows_in_range = arith.select %multiple, %range_size, %two : i64
    cf.cond_br %implicit, ^at_cursor(%two : i64), ^join(%range_start, %rows_in_range : i64,i64)
  ^parse_count:
    %count = llvm.call @cmd_positive_number(%arg) : (i64) -> i64
    %valid = arith.cmpi ne, %count, %zero : i64
    cf.cond_br %valid, ^count_start, ^no_match
  ^count_start:
    %start = arith.subi %last, %one : i64
    %implicit_count = arith.maxui %count, %two : i64
    cf.cond_br %implicit, ^at_cursor(%implicit_count : i64), ^join(%start, %count : i64,i64)
  ^at_cursor(%rows: i64):
    %cp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cursor = llvm.load %cp : !llvm.ptr -> i64
    %row = llvm.call @current_line(%cursor) : (i64) -> i64
    cf.br ^join(%row, %rows : i64,i64)
  ^join(%line: i64, %length: i64):
    %bang = llvm.call @cmd_word_bang(%cmd, %word) : (i64,!llvm.ptr) -> i64
    %spaced = arith.subi %one, %bang : i64
    %result = llvm.call @join_line_range(%line, %length, %spaced) : (i64,i64,i64) -> i64
    %failed = arith.cmpi slt, %result, %zero : i64
    %status = arith.select %failed, %result, %one : i64
    llvm.return %status : i64
  ^no_match:
    llvm.return %zero : i64
  }

  // Jump to 1-based line number %n (clamped to [1, line_count]).
  llvm.func @ex_goto_line(%n: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %cnt = llvm.call @line_count_now() : () -> i64
    %last = arith.subi %cnt, %one : i64
    %low = arith.cmpi ule, %n, %one : i64
    %idx0 = arith.subi %n, %one : i64
    %idx1 = arith.select %low, %z, %idx0 : i64
    %hi = arith.cmpi ugt, %idx1, %last : i64
    %idx = arith.select %hi, %last, %idx1 : i64
    %reached = llvm.call @goto_line_jump(%idx) : (i64) -> i64
    %iv = llvm.call @col_cache_invalidate() : () -> i64
    llvm.return %z : i64
  }

  llvm.func internal @ex_read_command(%command: i64, %after_line: i64) -> i1 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %no = arith.constant false
    %yes = arith.constant true
    %short = llvm.mlir.addressof @xc_r : !llvm.ptr
    %long = llvm.mlir.addressof @xc_read : !llvm.ptr
    %short_match = llvm.call @cmd_word_eq(%command, %short) : (i64,!llvm.ptr) -> i64
    %is_short = arith.cmpi ne, %short_match, %zero : i64
    cf.cond_br %is_short, ^matched(%short : !llvm.ptr), ^full
  ^full:
    %long_match = llvm.call @cmd_word_eq(%command, %long) : (i64,!llvm.ptr) -> i64
    %is_long = arith.cmpi ne, %long_match, %zero : i64
    cf.cond_br %is_long, ^matched(%long : !llvm.ptr), ^out(%no : i1)
  ^matched(%word: !llvm.ptr):
    %bang = llvm.call @cmd_word_bang(%command, %word) : (i64,!llvm.ptr) -> i64
    %invalid = arith.cmpi ne, %bang, %zero : i64
    cf.cond_br %invalid, ^out(%no : i1), ^read
  ^read:
    %path = llvm.call @cmd_word_arg(%command, %word) : (i64,!llvm.ptr) -> i64
    llvm.call @ex_read_file(%path, %after_line) : (i64,i64) -> ()
    cf.br ^out(%yes : i1)
  ^out(%handled: i1):
    llvm.return %handled : i1
  }

  // Read first, then insert the entire block once. A missing, empty, or
  // unreadable file does not create an edit or move the cursor.
  llvm.func internal @ex_read_file(%path: i64, %after_line: i64) {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %newline = llvm.mlir.constant(10 : i64) : i64
    %oilp = llvm.mlir.addressof @g_oil_active : !llvm.ptr
    %oil = llvm.load %oilp : !llvm.ptr -> i64
    %is_oil = arith.cmpi ne, %oil, %zero : i64
    cf.cond_br %is_oil, ^unsupported, ^check_path
  ^unsupported:
    %msg = llvm.mlir.addressof @m_oil_read_unsupported : !llvm.ptr
    %msglen = llvm.mlir.constant(26 : i64) : i64
    %status_oil = llvm.call @set_status_global(%msg, %msglen) : (!llvm.ptr,i64) -> i64
    cf.br ^out
  ^check_path:
    %first_byte = llvm.call @load_byte(%path, %zero) : (i64,i64) -> i64
    %omitted = arith.cmpi eq, %first_byte, %zero : i64
    cf.cond_br %omitted, ^current_path, ^read(%path : i64)
  ^current_path:
    %namedp = llvm.mlir.addressof @g_path_nonempty : !llvm.ptr
    %named = llvm.load %namedp : !llvm.ptr -> i64
    %no_name = arith.cmpi eq, %named, %zero : i64
    %pathp = llvm.mlir.addressof @g_path : !llvm.ptr
    %current_name = llvm.load %pathp : !llvm.ptr -> i64
    cf.cond_br %no_name, ^missing, ^read(%current_name : i64)
  ^missing:
    %missing_msg = llvm.mlir.addressof @m_no_name : !llvm.ptr
    %missing_len = llvm.mlir.constant(29 : i64) : i64
    %status_missing = llvm.call @set_status_global(%missing_msg, %missing_len) : (!llvm.ptr,i64) -> i64
    cf.br ^out
  ^read(%source: i64):
    %required = arith.constant false
    %len = llvm.call @read_document_file(%source, %one, %required) : (i64,i64,i1) -> i64
    %has_text = arith.cmpi sgt, %len, %zero : i64
    cf.cond_br %has_text, ^locate, ^out
  ^locate:
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %default = arith.cmpi slt, %after_line, %zero : i64
    cf.cond_br %default, ^from_cursor, ^placement(%after_line : i64)
  ^from_cursor:
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %line = llvm.call @current_line(%cur) : (i64) -> i64
    %next_line = arith.addi %line, %one : i64
    cf.br ^placement(%next_line : i64)
  ^placement(%following_line: i64):
    %at = llvm.call @line_start(%following_line) : (i64) -> i64
    %lp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %doclen = llvm.load %lp : !llvm.ptr -> i64
    %io = llvm.mlir.addressof @g_pt_io : !llvm.ptr
    %scratch = llvm.load %io : !llvm.ptr -> i64
    %data = arith.addi %scratch, %one : i64
    %has_following = arith.cmpi ult, %at, %doclen : i64
    cf.cond_br %has_following, ^before_line, ^at_end
  ^before_line:
    %last_off = arith.subi %len, %one : i64
    %last = llvm.call @load_byte(%data, %last_off) : (i64,i64) -> i64
    %has_separator = arith.cmpi eq, %last, %newline : i64
    cf.cond_br %has_separator, ^insert(%at, %data, %len, %at : i64, i64, i64, i64), ^suffix
  ^suffix:
    %end_nl = llvm.call @store_byte(%data, %len, %newline) : (i64,i64,i64) -> i64
    %with_suffix = arith.addi %len, %one : i64
    cf.br ^insert(%at, %data, %with_suffix, %at : i64, i64, i64, i64)
  ^at_end:
    %empty_document = arith.cmpi eq, %doclen, %zero : i64
    cf.cond_br %empty_document, ^insert(%at, %data, %len, %at : i64,i64,i64,i64), ^check_last
  ^check_last:
    %last_pos = arith.subi %doclen, %one : i64
    %last_byte = llvm.call @doc_byte_at(%last_pos) : (i64) -> i64
    %already_separated = arith.cmpi eq, %last_byte, %newline : i64
    cf.cond_br %already_separated, ^insert(%at, %data, %len, %at : i64,i64,i64,i64), ^prefix
  ^prefix:
    %first_nl = llvm.call @store_byte(%scratch, %zero, %newline) : (i64,i64,i64) -> i64
    %with_prefix = arith.addi %len, %one : i64
    %after = arith.addi %doclen, %one : i64
    cf.br ^insert(%doclen, %scratch, %with_prefix, %after : i64, i64, i64, i64)
  ^insert(%offset: i64, %buffer: i64, %bytes: i64, %cursor: i64):
    %preserve_rows = arith.constant false
    %inserted = llvm.call @pt_replace_with_undo(%offset, %zero, %buffer, %bytes, %preserve_rows) : (i64,i64,i64,i64,i1) -> i64
    %no_space = arith.cmpi slt, %inserted, %zero : i64
    cf.cond_br %no_space, ^error, ^finish
  ^error:
    %status_error = llvm.call @edit_memory_error(%inserted) : (i64) -> i64
    cf.br ^out
  ^finish:
    %nonblank = llvm.call @indent_ws_end(%cursor) : (i64) -> i64
    %new_line = llvm.call @current_line(%cursor) : (i64) -> i64
    %eol = llvm.call @line_end_offset(%new_line) : (i64) -> i64
    %blank = arith.cmpi uge, %nonblank, %eol : i64
    %landing = arith.select %blank, %cursor, %nonblank : i64
    llvm.store %landing, %curp : i64, !llvm.ptr
    llvm.call @vertical_goal_reset() : () -> ()
    llvm.call @fold_reveal(%new_line) : (i64) -> ()
    %dp = llvm.mlir.addressof @g_dirty : !llvm.ptr
    llvm.store %one, %dp : i64, !llvm.ptr
    %invalidated = llvm.call @col_cache_invalidate() : () -> i64
    %message = llvm.mlir.addressof @m_read_ok : !llvm.ptr
    %msg_len = llvm.mlir.constant(9 : i64) : i64
    %status = llvm.call @set_status_global(%message, %msg_len) : (!llvm.ptr,i64) -> i64
    cf.br ^out
  ^out:
    llvm.return
  }

  llvm.mlir.global internal constant @m_oil_read_unsupported("Oil does not support :read") : !llvm.array<26 x i8>

  llvm.mlir.global internal constant @m_pwd_unavailable("Could not get working directory") : !llvm.array<31 x i8>
  llvm.mlir.global internal constant @m_cd_no_home("HOME is not set") : !llvm.array<15 x i8>

  // :pwd - display current working directory in status line.
  llvm.func @ex_pwd() -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %capacity = llvm.mlir.constant(4096 : i64) : i64
    %stp = llvm.mlir.addressof @g_status : !llvm.ptr
    %stbuf = llvm.load %stp : !llvm.ptr -> i64
    %r = llvm.call @sys_getcwd(%stbuf, %capacity) : (i64,i64) -> i64
    %ok = arith.cmpi sgt, %r, %z : i64
    cf.cond_br %ok, ^show, ^failed
  ^show:
    // Linux getcwd returns the byte count including the terminator.
    %len = arith.subi %r, %one : i64
    %published = llvm.call @set_status_len(%len) : (i64) -> i64
    cf.br ^done
  ^failed:
    %message = llvm.mlir.addressof @m_pwd_unavailable : !llvm.ptr
    %len_error = llvm.mlir.constant(31 : i64) : i64
    %status = llvm.call @set_status_global(%message, %len_error) : (!llvm.ptr,i64) -> i64
    cf.br ^done
  ^done:
    llvm.return %z : i64
  }

  // :cd [dir] - change the process working directory; omitted means $HOME.
  llvm.func @ex_cd(%dir: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %first = llvm.call @load_byte(%dir, %z) : (i64,i64) -> i64
    %empty = arith.cmpi eq, %first, %z : i64
    cf.cond_br %empty, ^home, ^change(%dir : i64)
  ^home:
    %env_name = llvm.mlir.addressof @s_env_home : !llvm.ptr
    %name = llvm.ptrtoint %env_name : !llvm.ptr to i64
    %name_len = llvm.mlir.constant(4 : i64) : i64
    %target = llvm.call @env_find(%name, %name_len) : (i64,i64) -> i64
    %missing = arith.cmpi eq, %target, %z : i64
    cf.cond_br %missing, ^no_home, ^check_home
  ^check_home:
    %home_first = llvm.call @load_byte(%target, %z) : (i64,i64) -> i64
    %unset = arith.cmpi eq, %home_first, %z : i64
    cf.cond_br %unset, ^no_home, ^change(%target : i64)
  ^no_home:
    %message = llvm.mlir.addressof @m_cd_no_home : !llvm.ptr
    %length = llvm.mlir.constant(15 : i64) : i64
    %status = llvm.call @set_status_global(%message, %length) : (!llvm.ptr,i64) -> i64
    llvm.return %z : i64
  ^change(%directory: i64):
    %r = llvm.call @sys_chdir(%directory) : (i64) -> i64
    %ok = arith.cmpi sge, %r, %z : i64
    cf.cond_br %ok, ^good, ^bad
  ^good:
    llvm.call @term_cwd_changed() : () -> ()
    %p = llvm.call @ex_pwd() : () -> i64
    llvm.return %z : i64
  ^bad:
    %mp = llvm.mlir.addressof @m_oil_cwd_failed : !llvm.ptr
    %c42 = llvm.mlir.constant(42 : i64) : i64
    %st = llvm.call @set_status_global(%mp, %c42) : (!llvm.ptr, i64) -> i64
    llvm.return %z : i64
  }

  // :f / Ctrl-G - show file name, modified status, line count, and cursor line.
  llvm.func @ex_file_info() -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %sp = llvm.mlir.constant(32 : i64) : i64
    %sl = llvm.mlir.constant(47 : i64) : i64
    %stp = llvm.mlir.addressof @g_status : !llvm.ptr
    %out = llvm.load %stp : !llvm.ptr -> i64
    %pnp = llvm.mlir.addressof @g_path_nonempty : !llvm.ptr
    %pn = llvm.load %pnp : !llvm.ptr -> i64
    %named = arith.cmpi ne, %pn, %z : i64
    cf.cond_br %named, ^fname, ^noname
  ^fname:
    %pp = llvm.mlir.addressof @g_path : !llvm.ptr
    %path = llvm.load %pp : !llvm.ptr -> i64
    %plen = llvm.call @strlen(%path) : (i64) -> i64
    %c512 = llvm.mlir.constant(512 : i64) : i64
    %fit = arith.cmpi ule, %plen, %c512 : i64
    %take = arith.select %fit, %plen, %c512 : i64
    %cp = llvm.call @copy_bytes(%out, %path, %take) : (i64, i64, i64) -> i64
    cf.br ^dirty(%take : i64)
  ^noname:
    %unp = llvm.mlir.addressof @s_unnamed : !llvm.ptr
    %uni = llvm.ptrtoint %unp : !llvm.ptr to i64
    %c9 = llvm.mlir.constant(9 : i64) : i64
    %cp2 = llvm.call @copy_bytes(%out, %uni, %c9) : (i64, i64, i64) -> i64
    cf.br ^dirty(%c9 : i64)
  ^dirty(%pos: i64):
    %dp = llvm.mlir.addressof @g_dirty : !llvm.ptr
    %d = llvm.load %dp : !llvm.ptr -> i64
    %isd = arith.cmpi ne, %d, %z : i64
    cf.cond_br %isd, ^addd(%pos : i64), ^nums(%pos : i64)
  ^addd(%p2: i64):
    %dmp = llvm.mlir.addressof @s_dirty_mark : !llvm.ptr
    %dmi = llvm.ptrtoint %dmp : !llvm.ptr to i64
    %c4 = llvm.mlir.constant(4 : i64) : i64
    %dst = arith.addi %out, %p2 : i64
    %cp3 = llvm.call @copy_bytes(%dst, %dmi, %c4) : (i64, i64, i64) -> i64
    %p3 = arith.addi %p2, %c4 : i64
    cf.br ^nums(%p3 : i64)
  ^nums(%p4: i64):
    %w0 = llvm.call @store_byte(%out, %p4, %sp) : (i64, i64, i64) -> i64
    %p5 = arith.addi %p4, %one : i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %ln = llvm.call @current_line(%cur) : (i64) -> i64
    %ln1 = arith.addi %ln, %one : i64
    %d1 = arith.addi %out, %p5 : i64
    %n1 = llvm.call @u64str(%ln1, %d1) : (i64, i64) -> i64
    %p6 = arith.addi %p5, %n1 : i64
    %w1 = llvm.call @store_byte(%out, %p6, %sl) : (i64, i64, i64) -> i64
    %p7 = arith.addi %p6, %one : i64
    %lc = llvm.call @line_count_now() : () -> i64
    %d2 = arith.addi %out, %p7 : i64
    %n2 = llvm.call @u64str(%lc, %d2) : (i64, i64) -> i64
    %p8 = arith.addi %p7, %n2 : i64
    %published = llvm.call @set_status_len(%p8) : (i64) -> i64
    llvm.return %published : i64
  }

  // Range delete/yank for a one-based inclusive Ex interval.
  llvm.func internal @ex_range_op(%first: i64, %last: i64, %kind: i64) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %row = arith.subi %first, %one : i64
    %count = arith.subi %last, %row : i64
    %r = llvm.call @apply_line_operator(%kind, %row, %count) : (i64,i64,i64) -> i64
    llvm.return %r : i64
  }

  // :[range]g/pattern/d and :[range]v/pattern/d
  llvm.func internal @ex_global(%cmd: i64, %end: i64, %first: i64, %last: i64, %invert: i1) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %failure = llvm.mlir.constant(-1 : i64) : i64
    %slash = llvm.mlir.constant(47 : i64) : i64
    %delimiter = llvm.call @load_byte(%cmd, %one) : (i64,i64) -> i64
    %valid_delim = arith.cmpi eq, %delimiter, %slash : i64
    cf.cond_br %valid_delim, ^pattern, ^usage
  ^pattern:
    %two = llvm.mlir.constant(2 : i64) : i64
    %patstart = arith.addi %cmd, %two : i64
    %patend = llvm.call @sub_find_byte(%patstart, %end, %slash) : (i64,i64,i64) -> i64
    %closed = arith.cmpi sge, %patend, %zero : i64
    cf.cond_br %closed, ^validate, ^usage
  ^validate:
    %action = arith.addi %patend, %one : i64
    %command = llvm.call @skip_spaces(%action) : (i64) -> i64
    %short = llvm.mlir.addressof @xc_d : !llvm.ptr
    %long = llvm.mlir.addressof @xc_delete : !llvm.ptr
    %is_delete = llvm.call @cmd_simple_eq(%command, %short, %long) : (i64,!llvm.ptr,!llvm.ptr) -> i1
    cf.cond_br %is_delete, ^compile, ^usage
  ^compile:
    %plen = arith.subi %patend, %patstart : i64
    %prog = llvm.call @ex_compile_pattern(%patstart, %plen) : (i64,i64) -> i64
    %bad = arith.cmpi eq, %prog, %failure : i64
    cf.cond_br %bad, ^badpattern, ^check_program
  ^check_program:
    %compiled = arith.cmpi sgt, %prog, %zero : i64
    cf.cond_br %compiled, ^scan_range, ^out(%prog : i64)
  ^badpattern:
    %invalid = llvm.call @search_report_bad_pattern() : () -> i64
    cf.br ^out(%failure : i64)
  ^scan_range:
    %prgp = llvm.mlir.addressof @g_rx_prog : !llvm.ptr
    %progaddr = llvm.load %prgp : !llvm.ptr -> i64
    %capsp = llvm.mlir.addressof @g_rx_caps : !llvm.ptr
    %caps = llvm.load %capsp : !llvm.ptr -> i64
    %cnt = llvm.call @line_count_now() : () -> i64
    %real = llvm.call @real_line_count() : () -> i64
    %range_end = arith.minui %last, %real : i64
    %range_start = arith.subi %first, %one : i64
    %empty = arith.cmpi uge, %range_start, %range_end : i64
    %dlp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %doclen = llvm.load %dlp : !llvm.ptr -> i64
    %blank = arith.cmpi eq, %doclen, %zero : i64
    %nothing = arith.ori %empty, %blank : i1
    cf.cond_br %nothing, ^not_found, ^reserve
  ^reserve:
    // Match unmodified rows before deleting. An error is not a non-match,
    // especially when the selection is inverted.
    %bufp = llvm.mlir.addressof @g_sub_out : !llvm.ptr
    %capp = llvm.mlir.addressof @g_sub_out_cap : !llvm.ptr
    %rows = arith.subi %range_end, %range_start : i64
    %alloc = llvm.call @ensure_mapping(%bufp, %capp, %rows) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %alloc_failed = arith.cmpi slt, %alloc, %zero : i64
    cf.cond_br %alloc_failed, ^memory, ^scan_init
  ^memory:
    %memory_error = llvm.call @edit_memory_error(%alloc) : (i64) -> i64
    cf.br ^out(%memory_error : i64)
  ^scan_init:
    %flags = llvm.load %bufp : !llvm.ptr -> i64
    %miss = llvm.mlir.constant(-1 : i64) : i64
    %start = llvm.call @line_start(%range_start) : (i64) -> i64
    cf.br ^scan(%range_start, %start, %zero : i64,i64,i64)
  ^scan(%row: i64, %ls: i64, %last_match: i64):
    %finished = arith.cmpi uge, %row, %range_end : i64
    cf.cond_br %finished, ^classified, ^match
  ^match:
    %nxt = arith.addi %row, %one : i64
    %ns = llvm.call @line_start(%nxt) : (i64) -> i64
    %terminated = arith.cmpi ult, %nxt, %cnt : i64
    %delim_bytes = arith.extui %terminated : i1 to i64
    %le = arith.subi %ns, %delim_bytes : i64
    %hit = llvm.call @rx_search(%progaddr, %ls, %le, %caps) : (i64,i64,i64,i64) -> i64
    %limited = arith.cmpi slt, %hit, %miss : i64
    cf.cond_br %limited, ^limit, ^flag
  ^limit:
    %reported = llvm.call @rx_report_limit() : () -> i64
    cf.br ^out(%reported : i64)
  ^flag:
    %matched = arith.cmpi sge, %hit, %zero : i64
    %delete = arith.xori %matched, %invert : i1
    %index = arith.subi %row, %range_start : i64
    %byte = arith.extui %delete : i1 to i64
    %stored = llvm.call @store_byte(%flags, %index, %byte) : (i64,i64,i64) -> i64
    %last_next = arith.select %delete, %nxt, %last_match : i64
    cf.br ^scan(%nxt, %ns, %last_next : i64,i64,i64)
  ^classified:
    %selected = arith.cmpi ne, %last_match, %zero : i64
    cf.cond_br %selected, ^reserve_history, ^not_found
  ^reserve_history:
    %reserved = llvm.call @history_reserve() : () -> i64
    %history_failed = arith.cmpi slt, %reserved, %zero : i64
    cf.cond_br %history_failed, ^history_error, ^save_register
  ^history_error:
    %history_status = llvm.call @edit_memory_error(%reserved) : (i64) -> i64
    cf.br ^out(%history_status : i64)
  ^save_register:
    // :global runs in document order. Keep just the last deletion in the
    // unnamed register, regardless of how the splices are applied.
    %last_row = arith.subi %last_match, %one : i64
    %reg_start = llvm.call @line_start(%last_row) : (i64) -> i64
    %reg_after = llvm.call @line_start(%last_match) : (i64) -> i64
    %reg_terminated = arith.cmpi ult, %last_match, %cnt : i64
    %reg_lf = arith.extui %reg_terminated : i1 to i64
    %reg_end = arith.subi %reg_after, %reg_lf : i64
    %reg_len = arith.subi %reg_end, %reg_start : i64
    %base = llvm.call @pt_borrow_text() : () -> i64
    %reg_data = arith.addi %base, %reg_start : i64
    %linewise = arith.constant true
    %yank = arith.constant false
    %registered = llvm.call @reg_save(%reg_data, %reg_len, %linewise, %yank) : (i64,i64,i1,i1) -> i64
    %reg_failed = arith.cmpi slt, %registered, %zero : i64
    cf.cond_br %reg_failed, ^out(%registered : i64), ^snapshot
  ^snapshot:
    llvm.call @history_capture_reserved() : () -> ()
    cf.br ^apply(%last_match, %zero : i64,i64)
  // Delete maximal runs from the bottom so original row positions above
  // each splice stay valid and no deleted bytes have to be shifted.
  ^apply(%row1: i64, %removed: i64):
    %outside = arith.cmpi eq, %row1, %range_start : i64
    cf.cond_br %outside, ^publish, ^read_flag
  ^read_flag:
    %row0 = arith.subi %row1, %one : i64
    %idx = arith.subi %row0, %range_start : i64
    %marked = llvm.call @load_byte(%flags, %idx) : (i64,i64) -> i64
    %selected_row = arith.cmpi ne, %marked, %zero : i64
    cf.cond_br %selected_row, ^run(%row0 : i64), ^apply(%row0, %removed : i64,i64)
  ^run(%first_row: i64):
    %at_start = arith.cmpi eq, %first_row, %range_start : i64
    cf.cond_br %at_start, ^delete_run, ^previous
  ^previous:
    %previous_row = arith.subi %first_row, %one : i64
    %previous_idx = arith.subi %previous_row, %range_start : i64
    %previous_flag = llvm.call @load_byte(%flags, %previous_idx) : (i64,i64) -> i64
    %continues = arith.cmpi ne, %previous_flag, %zero : i64
    cf.cond_br %continues, ^run(%previous_row : i64), ^delete_run
  ^delete_run:
    %run_start = llvm.call @line_start(%first_row) : (i64) -> i64
    %run_end = llvm.call @line_start(%row1) : (i64) -> i64
    %last_run = arith.cmpi eq, %row1, %real : i64
    %file_unterminated = arith.cmpi eq, %real, %cnt : i64
    %at_unterminated_end = arith.andi %last_run, %file_unterminated : i1
    %has_previous = arith.cmpi ne, %first_row, %zero : i64
    %take_previous_lf = arith.andi %at_unterminated_end, %has_previous : i1
    %previous_lf = arith.extui %take_previous_lf : i1 to i64
    %cut = arith.subi %run_start, %previous_lf : i64
    %bytes = arith.subi %run_end, %cut : i64
    %deleted = llvm.call @pt_delete(%cut, %bytes) : (i64,i64) -> i64
    %taken = arith.subi %row1, %first_row : i64
    %origins = llvm.call @oil_origin_delete(%first_row, %taken) : (i64,i64) -> i64
    %removed_next = arith.addi %removed, %taken : i64
    cf.br ^apply(%first_row, %removed_next : i64,i64)
  ^publish:
    %dp = llvm.mlir.addressof @g_dirty : !llvm.ptr
    llvm.store %one, %dp : i64, !llvm.ptr
    %last_live_count = llvm.call @real_line_count() : () -> i64
    %last_live = arith.subi %last_live_count, %one : i64
    %after_last_match = arith.subi %last_match, %removed : i64
    %cursor_row = arith.minui %after_last_match, %last_live : i64
    %cursor = llvm.call @line_start(%cursor_row) : (i64) -> i64
    %cp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    llvm.store %cursor, %cp : i64, !llvm.ptr
    %nonblank = llvm.call @first_nonblank_core() : () -> i64
    %invalidated = llvm.call @col_cache_invalidate() : () -> i64
    %deleted_msg = llvm.mlir.addressof @m_deleted : !llvm.ptr
    %deleted_len = llvm.mlir.constant(7 : i64) : i64
    %delete_status = llvm.call @set_status_global(%deleted_msg, %deleted_len) : (!llvm.ptr,i64) -> i64
    cf.br ^out(%zero : i64)
  ^not_found:
    %no_match = llvm.mlir.addressof @m_no_match : !llvm.ptr
    %match_len = llvm.mlir.constant(8 : i64) : i64
    %not_found_status = llvm.call @set_status_global(%no_match, %match_len) : (!llvm.ptr,i64) -> i64
    cf.br ^out(%zero : i64)
  ^usage:
    %usage_msg = llvm.mlir.addressof @m_global_usage : !llvm.ptr
    %usage_len = llvm.mlir.constant(32 : i64) : i64
    %usage_status = llvm.call @set_status_global(%usage_msg, %usage_len) : (!llvm.ptr,i64) -> i64
    cf.br ^out(%failure : i64)
  ^out(%status: i64):
    llvm.return %status : i64
  }

  llvm.mlir.global internal constant @m_global_usage("Use :g/pattern/d or :v/pattern/d") : !llvm.array<32 x i8>

  // Lexical keys use byte lengths. Numeric keys use signed significant
  // lengths, or the minimum signed value for a line with no number.
  // Equal keys prefer the left run, even in reverse order.
  llvm.func internal @sort_take_left(%a: i64, %alen: i64, %b: i64, %blen: i64, %reverse: i1, %fold_case: i1, %numeric: i1) -> i1 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    cf.cond_br %numeric, ^number, ^lexical
  ^number:
    %same_rank = arith.cmpi eq, %alen, %blen : i64
    cf.cond_br %same_rank, ^magnitude, ^order(%alen, %blen, %reverse : i64,i64,i1)
  ^magnitude:
    %missing_rank = llvm.mlir.constant(-9223372036854775808 : i64) : i64
    %missing = arith.cmpi eq, %alen, %missing_rank : i64
    %negative = arith.cmpi slt, %alen, %zero : i64
    %negated = arith.subi %zero, %alen : i64
    %absolute = arith.select %negative, %negated, %alen : i64
    %digits = arith.select %missing, %zero, %absolute : i64
    %digit_reverse = arith.xori %reverse, %negative : i1
    cf.br ^bytes(%digits, %digits, %digit_reverse : i64,i64,i1)
  ^lexical:
    cf.br ^bytes(%alen, %blen, %reverse : i64,i64,i1)
  ^bytes(%abytes: i64, %bbytes: i64, %backward: i1):
    %common = arith.minui %abytes, %bbytes : i64
    %empty = arith.cmpi eq, %common, %zero : i64
    cf.cond_br %empty, ^order(%abytes, %bbytes, %backward : i64,i64,i1), ^compare_kind
  ^compare_kind:
    cf.cond_br %fold_case, ^loop(%zero : i64), ^bulk
  ^bulk:
    %ap = llvm.inttoptr %a : i64 to !llvm.ptr
    %bp = llvm.inttoptr %b : i64 to !llvm.ptr
    %result = llvm.call @memcmp(%ap, %bp, %common) : (!llvm.ptr,!llvm.ptr,i64) -> i32
    %difference = arith.extsi %result : i32 to i64
    %identical = arith.cmpi eq, %difference, %zero : i64
    cf.cond_br %identical, ^order(%abytes, %bbytes, %backward : i64,i64,i1), ^order(%difference, %zero, %backward : i64,i64,i1)
  ^loop(%i: i64):
    %at_end = arith.cmpi eq, %i, %common : i64
    cf.cond_br %at_end, ^order(%abytes, %bbytes, %backward : i64,i64,i1), ^compare
  ^compare:
    %av = llvm.call @load_byte(%a, %i) : (i64,i64) -> i64
    %bv = llvm.call @load_byte(%b, %i) : (i64,i64) -> i64
    %equal = arith.cmpi eq, %av, %bv : i64
    %one = arith.constant 1 : i64
    %next = arith.addi %i, %one : i64
    cf.cond_br %equal, ^loop(%next : i64), ^fold
  ^fold:
    %af = llvm.call @fold_byte(%av) : (i64) -> i64
    %bf = llvm.call @fold_byte(%bv) : (i64) -> i64
    %same = arith.cmpi eq, %af, %bf : i64
    cf.cond_br %same, ^loop(%next : i64), ^order(%af, %bf, %backward : i64,i64,i1)
  ^order(%x: i64, %y: i64, %descending: i1):
    %asc = arith.cmpi sle, %x, %y : i64
    %desc = arith.cmpi sge, %x, %y : i64
    %left = arith.select %descending, %desc, %asc : i1
    llvm.return %left : i1
  }

  llvm.func internal @sort_digit(%byte: i64, %hex: i1) -> i64 {
    cf.cond_br %hex, ^hexadecimal, ^decimal
  ^hexadecimal:
    %value = llvm.call @hex_value(%byte) : (i64) -> i64
    llvm.return %value : i64
  ^decimal:
    %zero_byte = arith.constant 48 : i64
    %digit = arith.subi %byte, %zero_byte : i64
    llvm.return %digit : i64
  }

  // Compare significant digits, not a machine integer, to support long keys.
  llvm.func internal @sort_key(%addr: i64, %len: i64, %radix: i64) -> !llvm.struct<(i64,i64)> {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = arith.constant 2 : i64
    %sixteen = arith.constant 16 : i64
    %numeric = arith.cmpi ne, %radix, %zero : i64
    %hex = arith.cmpi eq, %radix, %sixteen : i64
    %minus = llvm.mlir.constant(45 : i64) : i64
    %missing = llvm.mlir.constant(-9223372036854775808 : i64) : i64
    %no = arith.constant false
    cf.cond_br %numeric, ^seek(%zero, %no : i64,i1), ^key(%addr, %len : i64,i64)
  ^seek(%i: i64, %negative: i1):
    %done = arith.cmpi eq, %i, %len : i64
    cf.cond_br %done, ^key(%addr, %missing : i64,i64), ^inspect
  ^inspect:
    %byte = llvm.call @load_byte(%addr, %i) : (i64,i64) -> i64
    %digit = llvm.call @sort_digit(%byte, %hex) : (i64,i1) -> i64
    %is_digit = arith.cmpi ult, %digit, %radix : i64
    %is_minus = arith.cmpi eq, %byte, %minus : i64
    %after = arith.addi %i, %one : i64
    cf.cond_br %is_digit, ^check_prefix, ^seek(%after, %is_minus : i64,i1)
  ^check_prefix:
    %first_zero = arith.cmpi eq, %digit, %zero : i64
    %hex_zero = arith.andi %hex, %first_zero : i1
    %after_prefix = arith.addi %i, %two : i64
    %room = arith.cmpi ult, %after_prefix, %len : i64
    %may_have_prefix = arith.andi %hex_zero, %room : i1
    cf.cond_br %may_have_prefix, ^prefix, ^digit(%i, %i, %digit : i64,i64,i64)
  ^prefix:
    %marker = llvm.call @load_byte(%addr, %after) : (i64,i64) -> i64
    %case_bit = arith.constant 32 : i64
    %lower = arith.ori %marker, %case_bit : i64
    %x = arith.constant 120 : i64
    %is_x = arith.cmpi eq, %lower, %x : i64
    cf.cond_br %is_x, ^prefixed_digit, ^digit(%i, %i, %digit : i64,i64,i64)
  ^prefixed_digit:
    %raw_first = llvm.call @load_byte(%addr, %after_prefix) : (i64,i64) -> i64
    %first_value = llvm.call @sort_digit(%raw_first, %hex) : (i64,i1) -> i64
    %valid = arith.cmpi ult, %first_value, %radix : i64
    cf.cond_br %valid, ^digit(%after_prefix, %after_prefix, %first_value : i64,i64,i64), ^digit(%i, %i, %digit : i64,i64,i64)
  ^digit(%pos: i64, %first: i64, %value: i64):
    %is_zero = arith.cmpi eq, %value, %zero : i64
    %at_first = arith.cmpi eq, %pos, %first : i64
    %leading_zero = arith.andi %is_zero, %at_first : i1
    %next = arith.addi %pos, %one : i64
    %significant = arith.select %leading_zero, %next, %first : i64
    %at_end = arith.cmpi eq, %next, %len : i64
    cf.cond_br %at_end, ^number, ^next_digit
  ^next_digit:
    %next_byte = llvm.call @load_byte(%addr, %next) : (i64,i64) -> i64
    %next_value = llvm.call @sort_digit(%next_byte, %hex) : (i64,i1) -> i64
    %has_digit = arith.cmpi ult, %next_value, %radix : i64
    cf.cond_br %has_digit, ^digit(%next, %significant, %next_value : i64,i64,i64), ^number
  ^number:
    %start = arith.addi %addr, %significant : i64
    %size = arith.subi %next, %significant : i64
    %negated = arith.subi %zero, %size : i64
    %rank = arith.select %negative, %negated, %size : i64
    cf.br ^key(%start, %rank : i64,i64)
  ^key(%start_addr: i64, %length: i64):
    %empty = llvm.mlir.undef : !llvm.struct<(i64,i64)>
    %start_field = llvm.insertvalue %start_addr, %empty[0] : !llvm.struct<(i64,i64)>
    %pair = llvm.insertvalue %length, %start_field[1] : !llvm.struct<(i64,i64)>
    llvm.return %pair : !llvm.struct<(i64,i64)>
  }

  llvm.func internal @sort_merge_key(%base: i64, %begin: i64, %row: i64, %lines: i64, %keys: i64) -> !llvm.struct<(i64,i64)> {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %cached = arith.cmpi ne, %keys, %zero : i64
    cf.cond_br %cached, ^load, ^text
  ^load:
    %table = llvm.inttoptr %keys : i64 to !llvm.ptr
    %slot = llvm.getelementptr %table[%row] : (!llvm.ptr,i64) -> !llvm.ptr, !llvm.struct<(i64,i64)>
    %key = llvm.load %slot : !llvm.ptr -> !llvm.struct<(i64,i64)>
    llvm.return %key : !llvm.struct<(i64,i64)>
  ^text:
    %line = arith.addi %begin, %row : i64
    %span = llvm.call @sort_line_span(%base, %line, %lines) : (i64,i64,i64) -> !llvm.struct<(i64,i64)>
    llvm.return %span : !llvm.struct<(i64,i64)>
  }

  // One-based inclusive line range. Bare :sort passes the entire document.
  llvm.func internal @ex_sort(%cmd: i64, %first: i64, %last: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %eight = llvm.mlir.constant(8 : i64) : i64
    %newline = llvm.mlir.constant(10 : i64) : i64
    %word = llvm.mlir.addressof @xc_sort : !llvm.ptr
    %arg = llvm.call @cmd_word_arg(%cmd, %word) : (i64,!llvm.ptr) -> i64
    %argbyte = llvm.call @load_byte(%arg, %zero) : (i64,i64) -> i64
    %ignore_case_flag = llvm.mlir.constant(105 : i64) : i64
    %ignore_case = arith.cmpi eq, %argbyte, %ignore_case_flag : i64
    %decimal_flag = llvm.mlir.constant(110 : i64) : i64
    %decimal = arith.cmpi eq, %argbyte, %decimal_flag : i64
    %hex_flag = arith.constant 120 : i64
    %hex = arith.cmpi eq, %argbyte, %hex_flag : i64
    %numeric = arith.ori %decimal, %hex : i1
    %fold_case = arith.ori %ignore_case, %hex : i1
    %ten = arith.constant 10 : i64
    %sixteen = arith.constant 16 : i64
    %decimal_radix = arith.select %decimal, %ten, %zero : i64
    %radix = arith.select %hex, %sixteen, %decimal_radix : i64
    %has_flag = arith.ori %ignore_case, %numeric : i1
    %failure = arith.constant -1 : i64
    cf.cond_br %has_flag, ^flag_tail, ^validate_flags(%argbyte : i64)
  ^flag_tail:
    %after_flag = arith.addi %arg, %one : i64
    %tail = llvm.call @skip_spaces(%after_flag) : (i64) -> i64
    %tailbyte = llvm.call @load_byte(%tail, %zero) : (i64,i64) -> i64
    cf.br ^validate_flags(%tailbyte : i64)
  ^validate_flags(%extra: i64):
    %unsupported = arith.cmpi ne, %extra, %zero : i64
    cf.cond_br %unsupported, ^usage, ^check_oil
  ^usage:
    %usage_note = llvm.mlir.addressof @m_sort_usage : !llvm.ptr
    %usage_len = llvm.mlir.constant(22 : i64) : i64
    %usage_status = llvm.call @set_status_global(%usage_note, %usage_len) : (!llvm.ptr,i64) -> i64
    llvm.return %failure : i64
  ^check_oil:
    %oilp = llvm.mlir.addressof @g_oil_active : !llvm.ptr
    %oil = llvm.load %oilp : !llvm.ptr -> i64
    %in_oil = arith.cmpi ne, %oil, %zero : i64
    cf.cond_br %in_oil, ^oil_error, ^check_text
  ^oil_error:
    %oil_note = llvm.mlir.addressof @m_sort_oil : !llvm.ptr
    %oil_len = llvm.mlir.constant(29 : i64) : i64
    %oil_status = llvm.call @set_status_global(%oil_note, %oil_len) : (!llvm.ptr,i64) -> i64
    llvm.return %failure : i64
  ^check_text:
    %lp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %doclen = llvm.load %lp : !llvm.ptr -> i64
    %empty = arith.cmpi eq, %doclen, %zero : i64
    cf.cond_br %empty, ^out, ^span
  ^span:
    %base = llvm.call @pt_borrow_text() : () -> i64
    %file_last = arith.subi %doclen, %one : i64
    %last_byte = llvm.call @load_byte(%base, %file_last) : (i64,i64) -> i64
    %ends_nl = arith.cmpi eq, %last_byte, %newline : i64
    %lines = llvm.call @line_count_now() : () -> i64
    %sentinel = arith.extui %ends_nl : i1 to i64
    %physical = arith.subi %lines, %sentinel : i64
    %end = arith.minui %last, %physical : i64
    %begin = arith.subi %first, %one : i64
    %multiple = arith.cmpi ugt, %end, %first : i64
    cf.cond_br %multiple, ^check_order, ^out
  ^check_order:
    %requested_order = llvm.call @cmd_word_bang(%cmd, %word) : (i64,!llvm.ptr) -> i64
    %reverse = arith.cmpi ne, %requested_order, %zero : i64
    // Avoid sorting indexes or allocating any workspace for an ordered range.
    %range_start = llvm.call @line_start(%begin) : (i64) -> i64
    %second_start = llvm.call @line_start(%first) : (i64) -> i64
    %first_span = arith.subi %second_start, %range_start : i64
    %first_payload = arith.subi %first_span, %one : i64
    %first_addr = arith.addi %base, %range_start : i64
    %first_key = llvm.call @sort_key(%first_addr, %first_payload, %radix) : (i64,i64,i64) -> !llvm.struct<(i64,i64)>
    cf.br ^adjacent(%first, %second_start, %first_key : i64,i64,!llvm.struct<(i64,i64)>)
  ^adjacent(%right_row: i64, %right_start: i64, %left_key: !llvm.struct<(i64,i64)>):
    %after_right = arith.addi %right_row, %one : i64
    %after_offset = llvm.call @line_start(%after_right) : (i64) -> i64
    %right_span = arith.subi %after_offset, %right_start : i64
    %has_lf = arith.cmpi ult, %after_right, %lines : i64
    %right_lf = arith.extui %has_lf : i1 to i64
    %right_payload = arith.subi %right_span, %right_lf : i64
    %right_addr = arith.addi %base, %right_start : i64
    %right_key = llvm.call @sort_key(%right_addr, %right_payload, %radix) : (i64,i64,i64) -> !llvm.struct<(i64,i64)>
    %la = llvm.extractvalue %left_key[0] : !llvm.struct<(i64,i64)>
    %ll = llvm.extractvalue %left_key[1] : !llvm.struct<(i64,i64)>
    %ra = llvm.extractvalue %right_key[0] : !llvm.struct<(i64,i64)>
    %rl = llvm.extractvalue %right_key[1] : !llvm.struct<(i64,i64)>
    %in_order = llvm.call @sort_take_left(%la, %ll, %ra, %rl, %reverse, %fold_case, %numeric) : (i64,i64,i64,i64,i1,i1,i1) -> i1
    cf.cond_br %in_order, ^advance, ^reserve
  ^advance:
    %last_pair = arith.cmpi eq, %after_right, %end : i64
    cf.cond_br %last_pair, ^reposition, ^adjacent(%after_right, %after_offset, %right_key : i64,i64,!llvm.struct<(i64,i64)>)
  ^reserve:
    %n = arith.subi %end, %begin : i64
    %row_slots = arith.muli %n, %eight : i64
    %tables = arith.addi %row_slots, %row_slots : i64
    // Plain sorting borrows the live newline index. Cache numeric keys
    // only when needed, so merge comparisons do not rescan line prefixes.
    %key_slots = arith.select %numeric, %tables, %zero : i64
    %total = arith.addi %tables, %key_slots : i64
    %sp = llvm.mlir.addressof @g_sub_out : !llvm.ptr
    %sc = llvm.mlir.addressof @g_sub_out_cap : !llvm.ptr
    %mapped = llvm.call @ensure_mapping(%sp, %sc, %total) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %map_failed = arith.cmpi slt, %mapped, %zero : i64
    cf.cond_br %map_failed, ^memory_error, ^tables_ready
  ^tables_ready:
    %order = llvm.load %sp : !llvm.ptr -> i64
    %after_tables = arith.addi %order, %tables : i64
    %keys = arith.select %numeric, %after_tables, %zero : i64
    %key_table = llvm.inttoptr %keys : i64 to !llvm.ptr
    %temp = arith.addi %order, %row_slots : i64
    cf.br ^init(%zero : i64)
  ^init(%row: i64):
    %slot = arith.muli %row, %eight : i64
    cf.cond_br %numeric, ^init_key, ^init_order
  ^init_key:
    %line = arith.addi %begin, %row : i64
    %span = llvm.call @sort_line_span(%base, %line, %lines) : (i64,i64,i64) -> !llvm.struct<(i64,i64)>
    %addr = llvm.extractvalue %span[0] : !llvm.struct<(i64,i64)>
    %len = llvm.extractvalue %span[1] : !llvm.struct<(i64,i64)>
    %key = llvm.call @sort_key(%addr, %len, %radix) : (i64,i64,i64) -> !llvm.struct<(i64,i64)>
    %key_slot = llvm.getelementptr %key_table[%row] : (!llvm.ptr,i64) -> !llvm.ptr, !llvm.struct<(i64,i64)>
    llvm.store %key, %key_slot : !llvm.struct<(i64,i64)>, !llvm.ptr
    cf.br ^init_order
  ^init_order:
    %indexp = arith.addi %order, %slot : i64
    %store_index = llvm.call @st64(%indexp, %row) : (i64,i64) -> i64
    %next_row = arith.addi %row, %one : i64
    %initialized = arith.cmpi eq, %next_row, %n : i64
    cf.cond_br %initialized, ^first_pass, ^init(%next_row : i64)
  ^first_pass:
    cf.br ^pass(%one, %order, %temp : i64,i64,i64)
  ^pass(%width: i64, %from: i64, %to: i64):
    %merged_all = arith.cmpi uge, %width, %n : i64
    cf.cond_br %merged_all, ^changed_begin(%zero : i64), ^run(%zero : i64)
  ^run(%start: i64):
    %finished_pass = arith.cmpi eq, %start, %n : i64
    cf.cond_br %finished_pass, ^next_pass, ^run_bounds
  ^next_pass:
    %doubled = arith.addi %width, %width : i64
    cf.br ^pass(%doubled, %to, %from : i64,i64,i64)
  ^run_bounds:
    %mid0 = arith.addi %start, %width : i64
    %mid = arith.minui %mid0, %n : i64
    %stop0 = arith.addi %mid, %width : i64
    %stop = arith.minui %stop0, %n : i64
    cf.br ^merge(%start, %mid, %start : i64,i64,i64)
  ^merge(%a: i64, %b: i64, %write: i64):
    %written_run = arith.cmpi eq, %write, %stop : i64
    cf.cond_br %written_run, ^run(%stop : i64), ^remain
  ^remain:
    %a_empty = arith.cmpi eq, %a, %mid : i64
    %b_empty = arith.cmpi eq, %b, %stop : i64
    %either_empty = arith.ori %a_empty, %b_empty : i1
    cf.cond_br %either_empty, ^remainder, ^compare
  ^remainder:
    // The rest of the nonempty run is already contiguous in the index.
    %source_slot = arith.select %a_empty, %b, %a : i64
    %src_off = arith.muli %source_slot, %eight : i64
    %dest_off = arith.muli %write, %eight : i64
    %src_rest = arith.addi %from, %src_off : i64
    %dst_rest = arith.addi %to, %dest_off : i64
    %n_rest = arith.subi %stop, %write : i64
    %bytes_rest = arith.muli %n_rest, %eight : i64
    %rest_copy = llvm.call @memcpy(%dst_rest, %src_rest, %bytes_rest) : (i64,i64,i64) -> i64
    cf.br ^run(%stop : i64)
  ^compare:
    %aslot = arith.muli %a, %eight : i64
    %bslot = arith.muli %b, %eight : i64
    %ap = arith.addi %from, %aslot : i64
    %bp = arith.addi %from, %bslot : i64
    %ai = llvm.call @ld64(%ap) : (i64) -> i64
    %bi = llvm.call @ld64(%bp) : (i64) -> i64
    %ar = llvm.call @sort_merge_key(%base, %begin, %ai, %lines, %keys) : (i64,i64,i64,i64,i64) -> !llvm.struct<(i64,i64)>
    %br = llvm.call @sort_merge_key(%base, %begin, %bi, %lines, %keys) : (i64,i64,i64,i64,i64) -> !llvm.struct<(i64,i64)>
    %ab = llvm.extractvalue %ar[0] : !llvm.struct<(i64,i64)>
    %al = llvm.extractvalue %ar[1] : !llvm.struct<(i64,i64)>
    %bb = llvm.extractvalue %br[0] : !llvm.struct<(i64,i64)>
    %bl = llvm.extractvalue %br[1] : !llvm.struct<(i64,i64)>
    %left = llvm.call @sort_take_left(%ab, %al, %bb, %bl, %reverse, %fold_case, %numeric) : (i64,i64,i64,i64,i1,i1,i1) -> i1
    %value = arith.select %left, %ai, %bi : i64
    %target_off = arith.muli %write, %eight : i64
    %target = arith.addi %to, %target_off : i64
    %write_index = llvm.call @st64(%target, %value) : (i64,i64) -> i64
    %da = arith.extui %left : i1 to i64
    %db = arith.subi %one, %da : i64
    %na = arith.addi %a, %da : i64
    %nb = arith.addi %b, %db : i64
    %nw = arith.addi %write, %one : i64
    cf.br ^merge(%na, %nb, %nw : i64,i64,i64)
  // The order check found an inversion, so there is at least one moved
  // row. Do not rewrite stationary edges or discard their fold anchors.
  ^changed_begin(%head: i64):
    %head_source = llvm.call @load_u64(%from, %head) : (i64,i64) -> i64
    %head_same = arith.cmpi eq, %head_source, %head : i64
    %next_head = arith.addi %head, %one : i64
    cf.cond_br %head_same, ^changed_begin(%next_head : i64), ^changed_end(%n : i64)
  ^changed_end(%tail_row: i64):
    %tail_last = arith.subi %tail_row, %one : i64
    %tail_source = llvm.call @load_u64(%from, %tail_last) : (i64,i64) -> i64
    %tail_same = arith.cmpi eq, %tail_source, %tail_last : i64
    cf.cond_br %tail_same, ^changed_end(%tail_last : i64), ^prepare_output
  ^prepare_output:
    %write_first = arith.addi %begin, %head : i64
    %write_stop = arith.addi %begin, %tail_row : i64
    %write_start = llvm.call @line_start(%write_first) : (i64) -> i64
    %write_end = llvm.call @line_start(%write_stop) : (i64) -> i64
    %length = arith.subi %write_end, %write_start : i64
    %write_terminated = arith.cmpi ult, %write_stop, %lines : i64
    %outp = llvm.mlir.addressof @g_pt_io : !llvm.ptr
    %outc = llvm.mlir.addressof @g_pt_io_cap : !llvm.ptr
    %allocated = llvm.call @ensure_mapping(%outp, %outc, %length) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %no_space = arith.cmpi slt, %allocated, %zero : i64
    cf.cond_br %no_space, ^memory_error, ^copy_start
  ^copy_start:
    %buffer = llvm.load %outp : !llvm.ptr -> i64
    cf.br ^copy(%head, %zero : i64, i64)
  ^copy(%i: i64, %written: i64):
    %copy_done = arith.cmpi eq, %i, %tail_row : i64
    cf.cond_br %copy_done, ^snapshot, ^copy_line
  ^copy_line:
    %index_off = arith.muli %i, %eight : i64
    %source_index = arith.addi %from, %index_off : i64
    %source_row = llvm.call @ld64(%source_index) : (i64) -> i64
    %source_line = arith.addi %begin, %source_row : i64
    %slice = llvm.call @sort_line_span(%base, %source_line, %lines) : (i64,i64,i64) -> !llvm.struct<(i64,i64)>
    %src = llvm.extractvalue %slice[0] : !llvm.struct<(i64,i64)>
    %bytes = llvm.extractvalue %slice[1] : !llvm.struct<(i64,i64)>
    %dest = arith.addi %buffer, %written : i64
    %copy_bytes = llvm.call @memcpy(%dest, %src, %bytes) : (i64,i64,i64) -> i64
    %end_byte = arith.addi %written, %bytes : i64
    %next_i = arith.addi %i, %one : i64
    %more = arith.cmpi ult, %next_i, %tail_row : i64
    %add_sep = arith.ori %more, %write_terminated : i1
    cf.cond_br %add_sep, ^separator, ^copy(%next_i, %end_byte : i64, i64)
  ^separator:
    %write_sep = llvm.call @store_byte(%buffer, %end_byte, %newline) : (i64,i64,i64) -> i64
    %after_sep = arith.addi %end_byte, %one : i64
    cf.br ^copy(%next_i, %after_sep : i64, i64)
  ^snapshot:
    %reserved_history = llvm.call @history_reserve() : () -> i64
    %save_failed = arith.cmpi slt, %reserved_history, %zero : i64
    cf.cond_br %save_failed, ^memory_error, ^publish
  ^publish:
    llvm.call @history_capture_reserved() : () -> ()
    llvm.call @pt_publish_sorted_lines(%write_first, %write_start, %buffer, %length) : (i64,i64,i64,i64) -> ()
    %dirty = llvm.mlir.addressof @g_dirty : !llvm.ptr
    llvm.store %one, %dirty : i64, !llvm.ptr
    cf.br ^reposition
  ^reposition:
    %cursorp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    llvm.store %range_start, %cursorp : i64, !llvm.ptr
    %visible = llvm.call @fold_snap_cursor() : () -> i64
    %nonblank = llvm.call @first_nonblank_core() : () -> i64
    %invalidate = llvm.call @col_cache_invalidate() : () -> i64
    %message = llvm.mlir.addressof @m_sorted : !llvm.ptr
    %msg_len = llvm.mlir.constant(6 : i64) : i64
    %status = llvm.call @set_status_global(%message, %msg_len) : (!llvm.ptr,i64) -> i64
    cf.br ^out
  ^memory_error:
    %memory_note = llvm.mlir.addressof @m_sort_memory : !llvm.ptr
    %memory_len = llvm.mlir.constant(26 : i64) : i64
    %memory_status = llvm.call @set_status_global(%memory_note, %memory_len) : (!llvm.ptr,i64) -> i64
    llvm.return %failure : i64
  ^out:
    llvm.return %zero : i64
  }

  llvm.func internal @sort_line_span(%base: i64, %row: i64, %lines: i64) -> !llvm.struct<(i64,i64)> {
    %one = llvm.mlir.constant(1 : i64) : i64
    %start = llvm.call @line_start(%row) : (i64) -> i64
    %addr = arith.addi %base, %start : i64
    %next = arith.addi %row, %one : i64
    %end = llvm.call @line_start(%next) : (i64) -> i64
    %has_sep = arith.cmpi ult, %next, %lines : i64
    %separator = arith.extui %has_sep : i1 to i64
    %span = arith.subi %end, %start : i64
    %payload = arith.subi %span, %separator : i64
    %empty = llvm.mlir.undef : !llvm.struct<(i64,i64)>
    %start_field = llvm.insertvalue %addr, %empty[0] : !llvm.struct<(i64,i64)>
    %pair = llvm.insertvalue %payload, %start_field[1] : !llvm.struct<(i64,i64)>
    llvm.return %pair : !llvm.struct<(i64,i64)>
  }

  llvm.mlir.global internal constant @m_sort_oil("Use Oil's directory sort menu") : !llvm.array<29 x i8>
  llvm.mlir.global internal constant @m_sort_usage("Usage: sort[!] [i|n|x]") : !llvm.array<22 x i8>
  llvm.mlir.global internal constant @m_sort_memory("Not enough memory for sort") : !llvm.array<26 x i8>

  // An Oil write can defer completion to its confirmation prompt. Replay
  // must reach the recorded answer in that case, but stop on a failed save.
  llvm.func internal @ex_write_status(%saved: i64) -> i64 {
    %zero = arith.constant 0 : i64
    %failure = arith.constant -1 : i64
    %pendingp = llvm.mlir.addressof @g_oil_confirm_pending : !llvm.ptr
    %pending = llvm.load %pendingp : !llvm.ptr -> i64
    %completion = arith.ori %saved, %pending : i64
    %ok = arith.cmpi ne, %completion, %zero : i64
    %status = arith.select %ok, %zero, %failure : i64
    llvm.return %status : i64
  }

  // :wq always writes; :x and ZZ write only a modified buffer.
  llvm.func @ex_write_quit(%always: i1, %force: i1) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %dp = llvm.mlir.addressof @g_dirty : !llvm.ptr
    %dirty = llvm.load %dp : !llvm.ptr -> i64
    %changed = arith.cmpi ne, %dirty, %z : i64
    %must_write = arith.ori %always, %changed : i1
    cf.cond_br %must_write, ^write, ^quit
  ^write:
    %res = llvm.call @save_file(%force) : (i1) -> i64
    %ok = arith.cmpi ne, %res, %z : i64
    cf.cond_br %ok, ^quit, ^failed
  ^quit:
    %qr = llvm.call @ex_quit(%z) : (i64) -> i64
    llvm.return %qr : i64
  ^failed:
    %status = llvm.call @ex_write_status(%res) : (i64) -> i64
    llvm.return %status : i64
  }

  // Handle quit (:q / :q! / :quit / :quit!) with real window/tab/buffer semantics.
  llvm.func @ex_quit(%force: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    // If Oil is active on the ONLY window of the ONLY tab, oil_close handles return-to-file or quit
    %ctp = llvm.mlir.addressof @g_cur_tab : !llvm.ptr
    %ct = llvm.load %ctp : !llvm.ptr -> i64
    %c24 = llvm.mlir.constant(24 : i64) : i64
    %wc = llvm.call @tab_get(%ct, %c24) : (i64, i64) -> i64
    %tcp = llvm.mlir.addressof @g_tab_count : !llvm.ptr
    %tc = llvm.load %tcp : !llvm.ptr -> i64
    %multiw = arith.cmpi ugt, %wc, %one : i64
    %multit = arith.cmpi ugt, %tc, %one : i64
    %more = arith.ori %multiw, %multit : i1
    cf.cond_br %more, ^closewin, ^lastwin
  ^closewin:
    %cw = llvm.call @win_quit(%force) : (i64) -> i64
    llvm.return %z : i64
  ^lastwin:
    %isf = arith.cmpi ne, %force, %z : i64
    cf.cond_br %isf, ^doquit, ^chkdirty
  ^chkdirty:
    %anyd = llvm.call @buf_any_dirty() : () -> i64
    %isd = arith.cmpi ne, %anyd, %z : i64
    cf.cond_br %isd, ^dirtyerr, ^doquit
  ^dirtyerr:
    %dp = llvm.mlir.addressof @m_dirty : !llvm.ptr
    %c47 = llvm.mlir.constant(47 : i64) : i64
    %st = llvm.call @set_status_global(%dp, %c47) : (!llvm.ptr, i64) -> i64
    llvm.return %z : i64
  ^doquit:
    %oap = llvm.mlir.addressof @g_oil_active : !llvm.ptr
    %oa = llvm.load %oap : !llvm.ptr -> i64
    %inoil = arith.cmpi ne, %oa, %z : i64
    cf.cond_br %inoil, ^oilq, ^hardq
  ^oilq:
    %oc = llvm.call @oil_close() : () -> i64
    llvm.return %z : i64
  ^hardq:
    %qp = llvm.mlir.addressof @g_quit : !llvm.ptr
    llvm.store %one, %qp : i64, !llvm.ptr
    llvm.return %z : i64
  }

  // Handle :qa / :qa! / :qall / :qall!
  llvm.func @ex_qall(%force: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %isf = arith.cmpi ne, %force, %z : i64
    cf.cond_br %isf, ^quit, ^chk
  ^chk:
    %anyd = llvm.call @buf_any_dirty() : () -> i64
    %isd = arith.cmpi ne, %anyd, %z : i64
    cf.cond_br %isd, ^dirty, ^quit
  ^dirty:
    %dp = llvm.mlir.addressof @m_dirty : !llvm.ptr
    %c47 = llvm.mlir.constant(47 : i64) : i64
    %st = llvm.call @set_status_global(%dp, %c47) : (!llvm.ptr, i64) -> i64
    llvm.return %z : i64
  ^quit:
    %qp = llvm.mlir.addressof @g_quit : !llvm.ptr
    llvm.store %one, %qp : i64, !llvm.ptr
    llvm.return %z : i64
  }
