// ---------------------------------------------------------------------------
// Command line
// ---------------------------------------------------------------------------
  // Non-navigation names in cycle order. Indices 5–24 take literal path
  // arguments; cd and Oil (5 and 6) only take directories. Ranges allow
  // substitution/sort (2–4), read (11–12), and delete/yank/join (26–31).
  // Tab ordinals allow tabnext, tabprev[ious], tabclose and tabonly (55–59);
  // tabprev[ious] also accepts counts beyond the number of tabs (56–57).
  llvm.mlir.global internal constant @cmd_completion_words() : !llvm.array<72 x !llvm.ptr> {
    %empty = llvm.mlir.undef : !llvm.array<72 x !llvm.ptr>
    %q = llvm.mlir.addressof @cmd_q : !llvm.ptr
    %c0 = llvm.insertvalue %q, %empty[0] : !llvm.array<72 x !llvm.ptr>
    %qq = llvm.mlir.addressof @cmd_qq : !llvm.ptr
    %c1 = llvm.insertvalue %qq, %c0[1] : !llvm.array<72 x !llvm.ptr>
    %s = llvm.mlir.addressof @cmd_s : !llvm.ptr
    %c2 = llvm.insertvalue %s, %c1[2] : !llvm.array<72 x !llvm.ptr>
    %sub = llvm.mlir.addressof @cmd_sub : !llvm.ptr
    %c3 = llvm.insertvalue %sub, %c2[3] : !llvm.array<72 x !llvm.ptr>
    %sort = llvm.mlir.addressof @xc_sort : !llvm.ptr
    %c4 = llvm.insertvalue %sort, %c3[4] : !llvm.array<72 x !llvm.ptr>
    %cd = llvm.mlir.addressof @xc_cd : !llvm.ptr
    %c5 = llvm.insertvalue %cd, %c4[5] : !llvm.array<72 x !llvm.ptr>
    %oil = llvm.mlir.addressof @cmd_oil : !llvm.ptr
    %c6 = llvm.insertvalue %oil, %c5[6] : !llvm.array<72 x !llvm.ptr>
    %e = llvm.mlir.addressof @cmd_e : !llvm.ptr
    %c7 = llvm.insertvalue %e, %c6[7] : !llvm.array<72 x !llvm.ptr>
    %edit = llvm.mlir.addressof @cmd_edit : !llvm.ptr
    %c8 = llvm.insertvalue %edit, %c7[8] : !llvm.array<72 x !llvm.ptr>
    %w = llvm.mlir.addressof @cmd_w : !llvm.ptr
    %c9 = llvm.insertvalue %w, %c8[9] : !llvm.array<72 x !llvm.ptr>
    %write = llvm.mlir.addressof @xc_write : !llvm.ptr
    %c10 = llvm.insertvalue %write, %c9[10] : !llvm.array<72 x !llvm.ptr>
    %r = llvm.mlir.addressof @xc_r : !llvm.ptr
    %c11 = llvm.insertvalue %r, %c10[11] : !llvm.array<72 x !llvm.ptr>
    %read = llvm.mlir.addressof @xc_read : !llvm.ptr
    %c12 = llvm.insertvalue %read, %c11[12] : !llvm.array<72 x !llvm.ptr>
    %sav = llvm.mlir.addressof @xc_sav : !llvm.ptr
    %c13 = llvm.insertvalue %sav, %c12[13] : !llvm.array<72 x !llvm.ptr>
    %saveas = llvm.mlir.addressof @xc_saveas : !llvm.ptr
    %c14 = llvm.insertvalue %saveas, %c13[14] : !llvm.array<72 x !llvm.ptr>
    %sp = llvm.mlir.addressof @xc_sp : !llvm.ptr
    %c15 = llvm.insertvalue %sp, %c14[15] : !llvm.array<72 x !llvm.ptr>
    %split = llvm.mlir.addressof @cmd_split : !llvm.ptr
    %c16 = llvm.insertvalue %split, %c15[16] : !llvm.array<72 x !llvm.ptr>
    %vs = llvm.mlir.addressof @xc_vs : !llvm.ptr
    %c17 = llvm.insertvalue %vs, %c16[17] : !llvm.array<72 x !llvm.ptr>
    %vsp = llvm.mlir.addressof @xc_vsp : !llvm.ptr
    %c18 = llvm.insertvalue %vsp, %c17[18] : !llvm.array<72 x !llvm.ptr>
    %vsplit = llvm.mlir.addressof @cmd_vsplit : !llvm.ptr
    %c19 = llvm.insertvalue %vsplit, %c18[19] : !llvm.array<72 x !llvm.ptr>
    %new = llvm.mlir.addressof @xc_new : !llvm.ptr
    %c20 = llvm.insertvalue %new, %c19[20] : !llvm.array<72 x !llvm.ptr>
    %vnew = llvm.mlir.addressof @xc_vnew : !llvm.ptr
    %c21 = llvm.insertvalue %vnew, %c20[21] : !llvm.array<72 x !llvm.ptr>
    %tabnew = llvm.mlir.addressof @cmd_tabnew : !llvm.ptr
    %c22 = llvm.insertvalue %tabnew, %c21[22] : !llvm.array<72 x !llvm.ptr>
    %tabe = llvm.mlir.addressof @xc_tabe : !llvm.ptr
    %c23 = llvm.insertvalue %tabe, %c22[23] : !llvm.array<72 x !llvm.ptr>
    %tabedit = llvm.mlir.addressof @xc_tabedit : !llvm.ptr
    %c24 = llvm.insertvalue %tabedit, %c23[24] : !llvm.array<72 x !llvm.ptr>
    %set = llvm.mlir.addressof @xc_set : !llvm.ptr
    %c25 = llvm.insertvalue %set, %c24[25] : !llvm.array<72 x !llvm.ptr>
    %d = llvm.mlir.addressof @xc_d : !llvm.ptr
    %c26 = llvm.insertvalue %d, %c25[26] : !llvm.array<72 x !llvm.ptr>
    %delete = llvm.mlir.addressof @xc_delete : !llvm.ptr
    %c27 = llvm.insertvalue %delete, %c26[27] : !llvm.array<72 x !llvm.ptr>
    %y = llvm.mlir.addressof @xc_y : !llvm.ptr
    %c28 = llvm.insertvalue %y, %c27[28] : !llvm.array<72 x !llvm.ptr>
    %yank = llvm.mlir.addressof @xc_yank : !llvm.ptr
    %c29 = llvm.insertvalue %yank, %c28[29] : !llvm.array<72 x !llvm.ptr>
    %j = llvm.mlir.addressof @xc_j : !llvm.ptr
    %c30 = llvm.insertvalue %j, %c29[30] : !llvm.array<72 x !llvm.ptr>
    %join = llvm.mlir.addressof @xc_join : !llvm.ptr
    %c31 = llvm.insertvalue %join, %c30[31] : !llvm.array<72 x !llvm.ptr>
    %quit = llvm.mlir.addressof @xc_quit : !llvm.ptr
    %c32 = llvm.insertvalue %quit, %c31[32] : !llvm.array<72 x !llvm.ptr>
    %qall = llvm.mlir.addressof @xc_qall : !llvm.ptr
    %c33 = llvm.insertvalue %qall, %c32[33] : !llvm.array<72 x !llvm.ptr>
    %wall = llvm.mlir.addressof @xc_wall : !llvm.ptr
    %c34 = llvm.insertvalue %wall, %c33[34] : !llvm.array<72 x !llvm.ptr>
    %wq = llvm.mlir.addressof @xc_wq : !llvm.ptr
    %c35 = llvm.insertvalue %wq, %c34[35] : !llvm.array<72 x !llvm.ptr>
    %wqall = llvm.mlir.addressof @xc_wqall : !llvm.ptr
    %c36 = llvm.insertvalue %wqall, %c35[36] : !llvm.array<72 x !llvm.ptr>
    %xit = llvm.mlir.addressof @xc_xit : !llvm.ptr
    %c37 = llvm.insertvalue %xit, %c36[37] : !llvm.array<72 x !llvm.ptr>
    %exit = llvm.mlir.addressof @xc_exit : !llvm.ptr
    %c38 = llvm.insertvalue %exit, %c37[38] : !llvm.array<72 x !llvm.ptr>
    %xall = llvm.mlir.addressof @xc_xall : !llvm.ptr
    %c39 = llvm.insertvalue %xall, %c38[39] : !llvm.array<72 x !llvm.ptr>
    %enew = llvm.mlir.addressof @xc_enew : !llvm.ptr
    %c40 = llvm.insertvalue %enew, %c39[40] : !llvm.array<72 x !llvm.ptr>
    %ls = llvm.mlir.addressof @xc_ls : !llvm.ptr
    %c41 = llvm.insertvalue %ls, %c40[41] : !llvm.array<72 x !llvm.ptr>
    %buffers = llvm.mlir.addressof @xc_buffers : !llvm.ptr
    %c42 = llvm.insertvalue %buffers, %c41[42] : !llvm.array<72 x !llvm.ptr>
    %file = llvm.mlir.addressof @xc_file : !llvm.ptr
    %c43 = llvm.insertvalue %file, %c42[43] : !llvm.array<72 x !llvm.ptr>
    %files = llvm.mlir.addressof @xc_files : !llvm.ptr
    %c44 = llvm.insertvalue %files, %c43[44] : !llvm.array<72 x !llvm.ptr>
    %buffer = llvm.mlir.addressof @xc_buffer : !llvm.ptr
    %c45 = llvm.insertvalue %buffer, %c44[45] : !llvm.array<72 x !llvm.ptr>
    %bnext = llvm.mlir.addressof @xc_bnext : !llvm.ptr
    %c46 = llvm.insertvalue %bnext, %c45[46] : !llvm.array<72 x !llvm.ptr>
    %bprev = llvm.mlir.addressof @xc_bprev : !llvm.ptr
    %c47 = llvm.insertvalue %bprev, %c46[47] : !llvm.array<72 x !llvm.ptr>
    %bprevious = llvm.mlir.addressof @xc_bprevious : !llvm.ptr
    %c48 = llvm.insertvalue %bprevious, %c47[48] : !llvm.array<72 x !llvm.ptr>
    %bfirst = llvm.mlir.addressof @xc_bfirst : !llvm.ptr
    %c49 = llvm.insertvalue %bfirst, %c48[49] : !llvm.array<72 x !llvm.ptr>
    %blast = llvm.mlir.addressof @xc_blast : !llvm.ptr
    %c50 = llvm.insertvalue %blast, %c49[50] : !llvm.array<72 x !llvm.ptr>
    %bdelete = llvm.mlir.addressof @xc_bdelete : !llvm.ptr
    %c51 = llvm.insertvalue %bdelete, %c50[51] : !llvm.array<72 x !llvm.ptr>
    %bwipeout = llvm.mlir.addressof @xc_bwipeout : !llvm.ptr
    %c52 = llvm.insertvalue %bwipeout, %c51[52] : !llvm.array<72 x !llvm.ptr>
    %close = llvm.mlir.addressof @cmd_close : !llvm.ptr
    %c53 = llvm.insertvalue %close, %c52[53] : !llvm.array<72 x !llvm.ptr>
    %only = llvm.mlir.addressof @cmd_only : !llvm.ptr
    %c54 = llvm.insertvalue %only, %c53[54] : !llvm.array<72 x !llvm.ptr>
    %tabnext = llvm.mlir.addressof @cmd_tabnext : !llvm.ptr
    %c55 = llvm.insertvalue %tabnext, %c54[55] : !llvm.array<72 x !llvm.ptr>
    %tabprev = llvm.mlir.addressof @cmd_tabprev : !llvm.ptr
    %c56 = llvm.insertvalue %tabprev, %c55[56] : !llvm.array<72 x !llvm.ptr>
    %tabprevious = llvm.mlir.addressof @xc_tabprevious : !llvm.ptr
    %c57 = llvm.insertvalue %tabprevious, %c56[57] : !llvm.array<72 x !llvm.ptr>
    %tabclose = llvm.mlir.addressof @xc_tabclose : !llvm.ptr
    %c58 = llvm.insertvalue %tabclose, %c57[58] : !llvm.array<72 x !llvm.ptr>
    %tabonly = llvm.mlir.addressof @xc_tabonly : !llvm.ptr
    %c59 = llvm.insertvalue %tabonly, %c58[59] : !llvm.array<72 x !llvm.ptr>
    %tabfirst = llvm.mlir.addressof @xc_tabfirst : !llvm.ptr
    %c60 = llvm.insertvalue %tabfirst, %c59[60] : !llvm.array<72 x !llvm.ptr>
    %tablast = llvm.mlir.addressof @xc_tablast : !llvm.ptr
    %c61 = llvm.insertvalue %tablast, %c60[61] : !llvm.array<72 x !llvm.ptr>
    %nohlsearch = llvm.mlir.addressof @xc_nohlsearch : !llvm.ptr
    %c62 = llvm.insertvalue %nohlsearch, %c61[62] : !llvm.array<72 x !llvm.ptr>
    %pwd = llvm.mlir.addressof @xc_pwd : !llvm.ptr
    %c63 = llvm.insertvalue %pwd, %c62[63] : !llvm.array<72 x !llvm.ptr>
    %undo = llvm.mlir.addressof @xc_undo : !llvm.ptr
    %c64 = llvm.insertvalue %undo, %c63[64] : !llvm.array<72 x !llvm.ptr>
    %redo = llvm.mlir.addressof @xc_redo : !llvm.ptr
    %c65 = llvm.insertvalue %redo, %c64[65] : !llvm.array<72 x !llvm.ptr>
    %normal = llvm.mlir.addressof @cmd_normal : !llvm.ptr
    %c66 = llvm.insertvalue %normal, %c65[66] : !llvm.array<72 x !llvm.ptr>
    %clearjumps = llvm.mlir.addressof @xc_clearjumps : !llvm.ptr
    %c67 = llvm.insertvalue %clearjumps, %c66[67] : !llvm.array<72 x !llvm.ptr>
    %copen = llvm.mlir.addressof @cmd_copen : !llvm.ptr
    %c68 = llvm.insertvalue %copen, %c67[68] : !llvm.array<72 x !llvm.ptr>
    %cclose = llvm.mlir.addressof @cmd_cclose : !llvm.ptr
    %c69 = llvm.insertvalue %cclose, %c68[69] : !llvm.array<72 x !llvm.ptr>
    %grep = llvm.mlir.addressof @cmd_grep : !llvm.ptr
    %c70 = llvm.insertvalue %grep, %c69[70] : !llvm.array<72 x !llvm.ptr>
    %make = llvm.mlir.addressof @cmd_make : !llvm.ptr
    %c71 = llvm.insertvalue %make, %c70[71] : !llvm.array<72 x !llvm.ptr>
    llvm.return %c71 : !llvm.array<72 x !llvm.ptr>
  }

  llvm.func internal @cmd_candidate(%i: i64) -> !llvm.ptr {
    %table = llvm.mlir.addressof @cmd_completion_words : !llvm.ptr
    %slot = llvm.getelementptr %table[%i] : (!llvm.ptr,i64) -> !llvm.ptr,!llvm.ptr
    %word = llvm.load %slot : !llvm.ptr -> !llvm.ptr
    llvm.return %word : !llvm.ptr
  }
  llvm.func @path_last_slash(%s: i64, %len: i64) -> i64 {
    %start = arith.constant 0 : i64
    %slash = arith.constant 47 : i8
    %position = llvm.call @scan_byte_reverse(%s, %start, %len, %slash) : (i64,i64,i64,i8) -> i64
    llvm.return %position : i64
  }

  // Tab ordinals and step counts are independent of the document's lines.
  // A zero command pointer means the prefix is not a tab address.
  llvm.func internal @ex_tab_prefix(%raw: i64) -> !llvm.struct<(i64,i64)> {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %decimal = llvm.call @ex_decimal(%raw) : (i64) -> !llvm.struct<(i64,i64)>
    %end = llvm.extractvalue %decimal[0] : !llvm.struct<(i64,i64)>
    %number = llvm.extractvalue %decimal[1] : !llvm.struct<(i64,i64)>
    %overflow = arith.cmpi eq, %end, %zero : i64
    cf.cond_br %overflow, ^invalid, ^address_kind
  ^address_kind:
    %omitted = arith.cmpi eq, %end, %raw : i64
    cf.cond_br %omitted, ^symbolic, ^trim(%end, %number : i64,i64)
  ^symbolic:
    %first = llvm.call @load_byte(%raw, %zero) : (i64,i64) -> i64
    cf.switch %first : i64, [
      default: ^invalid,
      36: ^relative,
      43: ^relative,
      45: ^relative,
      46: ^relative
    ]
  ^relative:
    %posp = llvm.mlir.addressof @g_tab_cur_pos : !llvm.ptr
    %pos = llvm.load %posp : !llvm.ptr -> i64
    %current = arith.addi %pos, %one : i64
    %countp = llvm.mlir.addressof @g_tab_count : !llvm.ptr
    %count = llvm.load %countp : !llvm.ptr -> i64
    %parsed = llvm.call @parse_ex_address(%raw, %current, %count) : (i64,i64,i64) -> !llvm.struct<(i64,i64)>
    %tail = llvm.extractvalue %parsed[0] : !llvm.struct<(i64,i64)>
    %ordinal = llvm.extractvalue %parsed[1] : !llvm.struct<(i64,i64)>
    %valid = arith.cmpi ne, %tail, %zero : i64
    cf.cond_br %valid, ^trim(%tail, %ordinal : i64,i64), ^invalid
  ^trim(%rest: i64, %address: i64):
    %command = llvm.call @skip_spaces(%rest) : (i64) -> i64
    cf.br ^result(%command, %address : i64,i64)
  ^invalid:
    cf.br ^result(%zero, %zero : i64,i64)
  ^result(%cmd: i64, %value: i64):
    %undef = llvm.mlir.undef : !llvm.struct<(i64,i64)>
    %first_field = llvm.insertvalue %cmd, %undef[0] : !llvm.struct<(i64,i64)>
    %pair = llvm.insertvalue %value, %first_field[1] : !llvm.struct<(i64,i64)>
    llvm.return %pair : !llvm.struct<(i64,i64)>
  }

  // Return the path or Oil option span and its completion restrictions.
  // Ex filenames consume the literal remainder, unlike process arguments.
  llvm.func internal @cmd_path_arg(%cmd: i64, %addressed: i1) -> !llvm.struct<(i64,i1,i1,i1,i1)> {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %first_path = llvm.mlir.constant(5 : i64) : i64
    %oil_index = llvm.mlir.constant(6 : i64) : i64
    %past_path = llvm.mlir.constant(25 : i64) : i64
    %first_read = llvm.mlir.constant(11 : i64) : i64
    %past_read = llvm.mlir.constant(13 : i64) : i64
    %start_id = arith.select %addressed, %first_read, %first_path : i64
    %end_id = arith.select %addressed, %past_read, %past_path : i64
    %space = llvm.mlir.constant(32 : i64) : i64
    %bang = llvm.mlir.constant(33 : i64) : i64
    %dash = llvm.mlir.constant(45 : i64) : i64
    %no = arith.constant false
    cf.br ^loop(%start_id : i64)
  ^loop(%i: i64):
    %done = arith.cmpi eq, %i, %end_id : i64
    cf.cond_br %done, ^none, ^match
  ^match:
    %word = llvm.call @cmd_candidate(%i) : (i64) -> !llvm.ptr
    %eq = llvm.call @cmd_word_eq(%cmd, %word) : (i64,!llvm.ptr) -> i64
    %matches = arith.cmpi ne, %eq, %zero : i64
    cf.cond_br %matches, ^delimiter, ^next
  ^next:
    %next_id = arith.addi %i, %one : i64
    cf.br ^loop(%next_id : i64)
  ^delimiter:
    %wordi = llvm.ptrtoint %word : !llvm.ptr to i64
    %wlen = llvm.call @strlen(%wordi) : (i64) -> i64
    %delim = llvm.call @load_byte(%cmd, %wlen) : (i64,i64) -> i64
    %spaced = arith.cmpi eq, %delim, %space : i64
    %forced = arith.cmpi eq, %delim, %bang : i64
    %oil = arith.cmpi eq, %i, %oil_index : i64
    %cd = arith.cmpi eq, %i, %first_path : i64
    %directory = arith.cmpi ule, %i, %oil_index : i64
    %read_start = arith.cmpi uge, %i, %first_read : i64
    %read_end = arith.cmpi ult, %i, %past_read : i64
    %read = arith.andi %read_start, %read_end : i1
    %no_force = arith.ori %read, %oil : i1
    %allow_force = arith.cmpi eq, %no_force, %no : i1
    %valid_bang = arith.andi %forced, %allow_force : i1
    %has_arg = arith.ori %spaced, %valid_bang : i1
    cf.cond_br %has_arg, ^path, ^none
  ^path:
    %arg = llvm.call @cmd_word_arg(%cmd, %word) : (i64,!llvm.ptr) -> i64
    cf.cond_br %oil, ^oil_path, ^path_start(%arg, %no : i64,i1)
  ^oil_path:
    %first = llvm.call @load_byte(%arg, %zero) : (i64,i64) -> i64
    %option = arith.cmpi eq, %first, %dash : i64
    cf.cond_br %option, ^float_option, ^path_start(%arg, %oil : i64,i1)
  ^float_option:
    %float = llvm.mlir.addressof @s_opt_float : !llvm.ptr
    %float_len = llvm.mlir.constant(7 : i64) : i64
    %path = llvm.call @oil_option_arg(%arg, %float, %float_len) : (i64,!llvm.ptr,i64) -> i64
    %option_end = arith.addi %arg, %float_len : i64
    %exists = arith.cmpi ugt, %path, %option_end : i64
    cf.cond_br %exists, ^path_start(%path, %no : i64,i1), ^result(%arg, %no, %no, %option, %no : i64,i1,i1,i1,i1)
  ^path_start(%filename: i64, %escape_dash: i1):
    // :cd and :read use raw local paths. Other commands also accept remote
    // URLs; don't mistake those for identically spelled local directories.
    %local_only = arith.ori %cd, %read : i1
    cf.cond_br %local_only, ^result(%filename, %directory, %escape_dash, %no, %no : i64,i1,i1,i1,i1), ^remote_check
  ^remote_check:
    %scheme = llvm.call @remote_is(%filename) : (i64) -> i64
    %remote = arith.cmpi ne, %scheme, %zero : i64
    %anchored = arith.constant true
    cf.cond_br %remote, ^none, ^result(%filename, %directory, %escape_dash, %no, %anchored : i64,i1,i1,i1,i1)
  ^none:
    cf.br ^result(%zero, %no, %no, %no, %no : i64,i1,i1,i1,i1)
  ^result(%start: i64, %dirs_only: i1, %protect_dash: i1, %option_word: i1, %anchor_path: i1):
    %undef = llvm.mlir.undef : !llvm.struct<(i64,i1,i1,i1,i1)>
    %a = llvm.insertvalue %start, %undef[0] : !llvm.struct<(i64,i1,i1,i1,i1)>
    %b = llvm.insertvalue %dirs_only, %a[1] : !llvm.struct<(i64,i1,i1,i1,i1)>
    %c = llvm.insertvalue %protect_dash, %b[2] : !llvm.struct<(i64,i1,i1,i1,i1)>
    %d = llvm.insertvalue %option_word, %c[3] : !llvm.struct<(i64,i1,i1,i1,i1)>
    %out = llvm.insertvalue %anchor_path, %d[4] : !llvm.struct<(i64,i1,i1,i1,i1)>
    llvm.return %out : !llvm.struct<(i64,i1,i1,i1,i1)>
  }

  // One snapshot per completion cycle, in directory enumeration order.
  // Each record is [u16 length][NUL-terminated name][u16 length]. The two
  // lengths let both directions advance without rescanning the name.
  llvm.func internal @path_completion_scan(%dir: i64, %pref: i64, %plen: i64,
                                          %keep: i64, %path_keep: i64, %bare: i1,
                                          %dirs_only: i1, %protect_dash: i1) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %dot = llvm.mlir.constant(46 : i64) : i64
    %slash = llvm.mlir.constant(47 : i64) : i64
    %space = llvm.mlir.constant(32 : i64) : i64
    %dash = llvm.mlir.constant(45 : i64) : i64
    %cap = llvm.mlir.constant(4096 : i64) : i64
    %cwd = llvm.mlir.constant(-100 : i64) : i64
    %flags = llvm.mlir.constant(589824 : i64) : i64  // O_DIRECTORY | O_CLOEXEC
    %eintr = llvm.mlir.constant(-4 : i64) : i64
    // For a non-bare path, %pref points inside %dir. Terminate the directory
    // just for openat and restore the first basename byte before any scan.
    %initial = llvm.call @load_byte(%pref, %zero) : (i64,i64) -> i64
    %has_tail = arith.cmpi ne, %initial, %zero : i64
    %no = arith.constant false
    %split = arith.cmpi eq, %bare, %no : i1
    %terminate = arith.andi %has_tail, %split : i1
    cf.cond_br %terminate, ^truncate, ^open
  ^truncate:
    %term = llvm.call @store_byte(%pref, %zero, %zero) : (i64,i64,i64) -> i64
    cf.br ^open
  ^open:
    %fd = llvm.call @sys_openat(%cwd, %dir, %flags, %zero) : (i64,i64,i64,i64) -> i64
    %open_interrupted = arith.cmpi eq, %fd, %eintr : i64
    cf.cond_br %open_interrupted, ^open, ^opened
  ^opened:
    cf.cond_br %terminate, ^restore, ^open_status
  ^restore:
    %restored = llvm.call @store_byte(%pref, %zero, %initial) : (i64,i64,i64) -> i64
    cf.br ^open_status
  ^open_status:
    %bad = arith.cmpi slt, %fd, %zero : i64
    cf.cond_br %bad, ^out(%fd : i64), ^prepare
  ^prepare:
    %reclen_at = llvm.mlir.constant(16 : i64) : i64
    %name_at = llvm.mlir.constant(19 : i64) : i64
    %batch_size = llvm.mlir.constant(16384 : i64) : i64
    %dbp = llvm.mlir.addressof @g_oil_dirbuf : !llvm.ptr
    %dbuf = llvm.load %dbp : !llvm.ptr -> i64
    %namesp = llvm.mlir.addressof @g_cmd_comp_names : !llvm.ptr
    %namesc = llvm.mlir.addressof @g_cmd_comp_names_cap : !llvm.ptr
    %explicit_dot = arith.cmpi eq, %initial, %dot : i64
    %longer_prefix = arith.maxui %keep, %path_keep : i64
    cf.br ^read(%zero : i64)
  ^read(%size: i64):
    %rr = llvm.call @sys_getdents64(%fd, %dbuf, %batch_size) : (i64,i64,i64) -> i64
    %interrupted = arith.cmpi eq, %rr, %eintr : i64
    cf.cond_br %interrupted, ^read(%size : i64), ^read_status
  ^read_status:
    %more = arith.cmpi sgt, %rr, %zero : i64
    cf.cond_br %more, ^batch(%zero, %size : i64,i64), ^read_end
  ^read_end:
    %failed = arith.cmpi slt, %rr, %zero : i64
    %scan_result = arith.select %failed, %rr, %size : i64
    cf.br ^close(%scan_result : i64)
  ^batch(%at: i64, %used: i64):
    %past = arith.cmpi uge, %at, %rr : i64
    cf.cond_br %past, ^read(%used : i64), ^entry
  ^entry:
    %record = arith.addi %dbuf, %at : i64
    %reclenp = arith.addi %record, %reclen_at : i64
    %reclen = llvm.call @ld16(%reclenp) : (i64) -> i64
    %next = arith.addi %at, %reclen : i64
    %name = arith.addi %record, %name_at : i64
    %first = llvm.call @load_byte(%name, %zero) : (i64,i64) -> i64
    %starts_dot = arith.cmpi eq, %first, %dot : i64
    cf.cond_br %starts_dot, ^hidden, ^compare
  ^hidden:
    cf.cond_br %explicit_dot, ^dot_entries, ^batch(%next, %used : i64,i64)
  ^dot_entries:
    %second = llvm.call @load_byte(%name, %one) : (i64,i64) -> i64
    %is_dot = arith.cmpi eq, %second, %zero : i64
    cf.cond_br %is_dot, ^batch(%next, %used : i64,i64), ^dot_dot
  ^dot_dot:
    %third = llvm.call @load_byte(%name, %two) : (i64,i64) -> i64
    %second_dot = arith.cmpi eq, %second, %dot : i64
    %ends = arith.cmpi eq, %third, %zero : i64
    %is_parent = arith.andi %second_dot, %ends : i1
    cf.cond_br %is_parent, ^batch(%next, %used : i64,i64), ^compare
  ^compare:
    %eq = llvm.call @str_eq_n(%pref, %name, %plen) : (i64,i64,i64) -> i64
    %same = arith.cmpi ne, %eq, %zero : i64
    cf.cond_br %same, ^bounds, ^batch(%next, %used : i64,i64)
  ^bounds:
    %suffix_start = arith.addi %name, %plen : i64
    %suffix_len = llvm.call @strlen(%suffix_start) : (i64) -> i64
    %namelen = arith.addi %plen, %suffix_len : i64
    // Preserve literal filenames that the parser would trim or treat as options.
    %space_name = arith.cmpi eq, %first, %space : i64
    %dash_name = arith.cmpi eq, %first, %dash : i64
    %option_name = arith.andi %dash_name, %protect_dash : i1
    %special = arith.ori %space_name, %option_name : i1
    %needs_dot = arith.andi %special, %bare : i1
    %extra = arith.select %needs_dot, %two, %zero : i64
    %len = arith.addi %namelen, %extra : i64
    %total = arith.addi %longer_prefix, %len : i64
    %fits = arith.cmpi ult, %total, %cap : i64
    cf.cond_br %fits, ^kind, ^batch(%next, %used : i64,i64)
  ^kind:
    %directory_mode = llvm.call @oil_dirent_is_dir(%fd, %record, %name) : (i64,i64,i64) -> i1
    %not_dir = arith.cmpi eq, %directory_mode, %no : i1
    %allows_file = arith.cmpi eq, %dirs_only, %no : i1
    %include_file = arith.andi %not_dir, %allows_file : i1
    // Opening a directory as an Oil listing requires a trailing slash in
    // its stored path, even when the prompt has no room for that slash.
    %marked_len = arith.addi %len, %one : i64
    %stored_path = arith.addi %path_keep, %marked_len : i64
    %fits_path = arith.cmpi ult, %stored_path, %cap : i64
    %include_dir = arith.andi %directory_mode, %fits_path : i1
    %include = arith.ori %include_file, %include_dir : i1
    cf.cond_br %include, ^store, ^batch(%next, %used : i64,i64)
  ^store:
    %record_overhead = llvm.mlir.constant(5 : i64) : i64
    // Add a separator when it fits; the directory is still usable without it
    // when the name alone fills the prompt.
    %with_slash = arith.addi %keep, %marked_len : i64
    %room = arith.cmpi ult, %with_slash, %cap : i64
    %append_slash = arith.andi %directory_mode, %room : i1
    %suffix = arith.select %append_slash, %one, %zero : i64
    %stored_len = arith.addi %len, %suffix : i64
    %bytes = arith.addi %namelen, %one : i64
    %with_name = arith.addi %used, %stored_len : i64
    %need = arith.addi %with_name, %record_overhead : i64
    %mapped = llvm.call @ensure_mapping(%namesp, %namesc, %need) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %nomem = arith.cmpi slt, %mapped, %zero : i64
    cf.cond_br %nomem, ^close(%mapped : i64), ^write
  ^write:
    %names = llvm.load %namesp : !llvm.ptr -> i64
    %header = arith.addi %names, %used : i64
    %leading = llvm.inttoptr %header : i64 to !llvm.ptr
    %name_len = arith.trunci %stored_len : i64 to i16
    llvm.store %name_len, %leading {alignment = 1 : i64} : i16, !llvm.ptr
    %dst = arith.addi %header, %two : i64
    %end_field = arith.subi %need, %two : i64
    %footer = arith.addi %names, %end_field : i64
    %trailing = llvm.inttoptr %footer : i64 to !llvm.ptr
    llvm.store %name_len, %trailing {alignment = 1 : i64} : i16, !llvm.ptr
    cf.cond_br %needs_dot, ^add_dot, ^copy_name
  ^add_dot:
    %written_dot = llvm.call @store_byte(%dst, %zero, %dot) : (i64,i64,i64) -> i64
    %written_slash = llvm.call @store_byte(%dst, %one, %slash) : (i64,i64,i64) -> i64
    cf.br ^copy_name
  ^copy_name:
    %tail = arith.addi %dst, %extra : i64
    %copied = llvm.call @memcpy(%tail, %name, %bytes) : (i64,i64,i64) -> i64
    cf.cond_br %append_slash, ^add_slash, ^batch(%next, %need : i64,i64)
  ^add_slash:
    %slash_end = llvm.call @store_byte(%tail, %namelen, %slash) : (i64,i64,i64) -> i64
    %terminated = llvm.call @store_byte(%tail, %bytes, %zero) : (i64,i64,i64) -> i64
    cf.br ^batch(%next, %need : i64,i64)
  ^close(%result: i64):
    // Linux releases this descriptor even when close reports EINTR.
    %closed = llvm.call @sys_close(%fd) : (i64) -> i64
    %failed_scan = arith.cmpi slt, %result, %zero : i64
    %failed_close = arith.cmpi slt, %closed, %zero : i64
    %check_close = arith.select %failed_close, %closed, %result : i64
    %outcome = arith.select %failed_scan, %result, %check_close : i64
    cf.br ^out(%outcome : i64)
  ^out(%result_code: i64):
    llvm.return %result_code : i64
  }

  llvm.func internal @path_completion_begin(%base: i64, %end: i64, %pref: i64,
                                            %cwd_bytes: i64, %dirs_only: i1, %protect_dash: i1) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %plen = arith.subi %end, %pref : i64
    %last = llvm.call @path_last_slash(%pref, %plen) : (i64,i64) -> i64
    %dlen = arith.addi %last, %one : i64
    %bare = arith.cmpi eq, %dlen, %zero : i64
    %cwdp = llvm.mlir.addressof @arg_dot : !llvm.ptr
    %cwd_path = llvm.ptrtoint %cwdp : !llvm.ptr to i64
    %dir_path = arith.select %bare, %cwd_path, %pref : i64
    %tail = arith.addi %pref, %dlen : i64
    %len = arith.subi %plen, %dlen : i64
    %keep = arith.subi %tail, %base : i64
    %path_keep = arith.addi %dlen, %cwd_bytes : i64
    %size = llvm.call @path_completion_scan(%dir_path, %tail, %len, %keep, %path_keep, %bare, %dirs_only, %protect_dash) : (i64,i64,i64,i64,i64,i1,i1,i1) -> i64
    %matches = arith.cmpi sgt, %size, %zero : i64
    cf.cond_br %matches, ^publish, ^out
  ^publish:
    %lenp = llvm.mlir.addressof @g_cmd_comp_names_len : !llvm.ptr
    %keepp = llvm.mlir.addressof @g_cmd_comp_offset : !llvm.ptr
    llvm.store %size, %lenp : i64, !llvm.ptr
    llvm.store %keep, %keepp : i64, !llvm.ptr
    cf.br ^out
  ^out:
    llvm.return %size : i64
  }

  // The untouched prefix remains live in the prompt. Keep only the candidates
  // and the replacement offset for a cycle, not a duplicate of the prompt.
  llvm.func internal @cmd_completion_replace(%buf: i64, %text: i64, %len: i64) {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %kp = llvm.mlir.addressof @g_cmd_comp_offset : !llvm.ptr
    %keep = llvm.load %kp : !llvm.ptr -> i64
    %dest = arith.addi %buf, %keep : i64
    %cmd_len = arith.addi %keep, %len : i64
    %lp = llvm.mlir.addressof @g_cmd_len : !llvm.ptr
    %old_len = llvm.load %lp : !llvm.ptr -> i64
    %same_len = arith.cmpi eq, %old_len, %cmd_len : i64
    cf.cond_br %same_len, ^compare, ^replace
  ^compare:
    %equal = llvm.call @str_eq_n(%dest, %text, %len) : (i64,i64,i64) -> i64
    %same = arith.cmpi ne, %equal, %zero : i64
    cf.cond_br %same, ^out, ^replace
  ^replace:
    %bytes = arith.addi %len, %one : i64
    %copied = llvm.call @memcpy(%dest, %text, %bytes) : (i64,i64,i64) -> i64
    llvm.store %cmd_len, %lp : i64, !llvm.ptr
    llvm.call @hist_reset_navigation() : () -> ()
    cf.br ^out
  ^out:
    llvm.return
  }

  llvm.func internal @path_completion_step(%buf: i64, %total: i64, %back: i1) {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %overhead = llvm.mlir.constant(5 : i64) : i64
    %ip = llvm.mlir.addressof @g_cmd_comp_index : !llvm.ptr
    %np = llvm.mlir.addressof @g_cmd_comp_names : !llvm.ptr
    %current = llvm.load %ip : !llvm.ptr -> i64
    %names = llvm.load %np : !llvm.ptr -> i64
    cf.cond_br %back, ^previous, ^check_current
  ^previous:
    %has_previous = arith.cmpi sgt, %current, %zero : i64
    %boundary = arith.select %has_previous, %current, %total : i64
    %field = arith.subi %boundary, %two : i64
    %footer = arith.addi %names, %field : i64
    %previous_len = llvm.call @ld16(%footer) : (i64) -> i64
    %previous_size = arith.addi %previous_len, %overhead : i64
    %previous_index = arith.subi %boundary, %previous_size : i64
    cf.br ^choose(%previous_index : i64)
  ^check_current:
    %started = arith.cmpi sge, %current, %zero : i64
    cf.cond_br %started, ^following, ^choose(%zero : i64)
  ^following:
    %current_header = arith.addi %names, %current : i64
    %current_len = llvm.call @ld16(%current_header) : (i64) -> i64
    %current_size = arith.addi %current_len, %overhead : i64
    %next = arith.addi %current, %current_size : i64
    %wrap = arith.cmpi eq, %next, %total : i64
    %forward = arith.select %wrap, %zero, %next : i64
    cf.br ^choose(%forward : i64)
  ^choose(%idx: i64):
    %same = arith.cmpi eq, %idx, %current : i64
    cf.cond_br %same, ^out, ^replace
  ^replace:
    llvm.store %idx, %ip : i64, !llvm.ptr
    %header = arith.addi %names, %idx : i64
    %len = llvm.call @ld16(%header) : (i64) -> i64
    %name = arith.addi %header, %two : i64
    llvm.call @cmd_completion_replace(%buf, %name, %len) : (i64,i64,i64) -> ()
    cf.br ^out
  ^out:
    llvm.return
  }

  // Enough slots for all Ex command spellings above and the ten list commands.
  llvm.mlir.global internal @g_cmd_comp_choices() : !llvm.array<82 x !llvm.ptr>
  llvm.mlir.global internal @g_cmd_comp_count(0 : i64) : i64
  llvm.mlir.global internal @g_cmd_comp_index(-1 : i64) : i64
  llvm.mlir.global internal @g_cmd_comp_names(0 : i64) : i64
  llvm.mlir.global internal @g_cmd_comp_names_cap(0 : i64) : i64
  llvm.mlir.global internal @g_cmd_comp_names_len(0 : i64) : i64
  llvm.mlir.global internal @g_cmd_comp_offset(0 : i64) : i64
  llvm.mlir.global internal @g_cmd_comp_notice(0 : i64) : i64
  llvm.mlir.global internal @g_cmd_comp_notice_len(0 : i64) : i64
  llvm.mlir.global internal constant @m_completion_directory("Could not list directory") : !llvm.array<24 x i8>

  llvm.func internal @cmd_completion_reset() {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %unselected = llvm.mlir.constant(-1 : i64) : i64
    %ip = llvm.mlir.addressof @g_cmd_comp_index : !llvm.ptr
    %lp = llvm.mlir.addressof @g_cmd_comp_count : !llvm.ptr
    %np = llvm.mlir.addressof @g_cmd_comp_names_len : !llvm.ptr
    llvm.store %zero, %np : i64, !llvm.ptr
    llvm.store %unselected, %ip : i64, !llvm.ptr
    llvm.store %zero, %lp : i64, !llvm.ptr
    %notice = llvm.mlir.addressof @g_cmd_comp_notice_len : !llvm.ptr
    llvm.store %zero, %notice : i64, !llvm.ptr
    llvm.return
  }

  llvm.func internal @cmd_word_completion_add(%word: !llvm.ptr, %clen: i64, %cmd: i64,
                                              %len: i64, %room: i64, %count: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %enough = arith.cmpi uge, %clen, %len : i64
    %fits = arith.cmpi ult, %clen, %room : i64
    %eligible = arith.andi %enough, %fits : i1
    cf.cond_br %eligible, ^compare, ^out(%count : i64)
  ^compare:
    %text = llvm.ptrtoint %word : !llvm.ptr to i64
    %equal = llvm.call @str_eq_n(%cmd, %text, %len) : (i64,i64,i64) -> i64
    %matches = arith.cmpi ne, %equal, %zero : i64
    cf.cond_br %matches, ^save, ^out(%count : i64)
  ^save:
    %choices = llvm.mlir.addressof @g_cmd_comp_choices : !llvm.ptr
    %slot = llvm.getelementptr %choices[%count] : (!llvm.ptr,i64) -> !llvm.ptr,!llvm.ptr
    llvm.store %word, %slot : !llvm.ptr, !llvm.ptr
    %added = arith.addi %count, %one : i64
    cf.br ^out(%added : i64)
  ^out(%total: i64):
    llvm.return %total : i64
  }

  llvm.func internal @cmd_word_completion_begin(%cmd: i64, %end: i64, %buf: i64,
                                                %addressed: i1, %counted: i1,
                                                %tab_address: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %n = llvm.mlir.constant(72 : i64) : i64
    %cap = llvm.mlir.constant(4096 : i64) : i64
    %len = arith.subi %end, %cmd : i64
    %keep = arith.subi %cmd, %buf : i64
    %room = arith.subi %cap, %keep : i64
    %addressed_tab = arith.cmpi ne, %tab_address, %zero : i64
    cf.cond_br %addressed_tab, ^tab_bounds, ^line_address
  ^tab_bounds:
    %countp = llvm.mlir.addressof @g_tab_count : !llvm.ptr
    %tabs = llvm.load %countp : !llvm.ptr -> i64
    %valid_ordinal = arith.cmpi ule, %tab_address, %tabs : i64
    %first_tab = arith.constant 55 : i64
    %past_tab = arith.constant 60 : i64
    %first_prev = arith.constant 56 : i64
    %past_prev = arith.constant 58 : i64
    %first = arith.select %valid_ordinal, %first_tab, %first_prev : i64
    %past = arith.select %valid_ordinal, %past_tab, %past_prev : i64
    cf.br ^loop(%first, %zero, %past : i64,i64,i64)
  ^line_address:
    cf.cond_br %addressed, ^loop(%zero, %zero, %n : i64,i64,i64), ^check_nav
  ^check_nav:
    %nav = llvm.call @qf_command_prefix(%cmd) : (i64) -> i1
    cf.cond_br %nav, ^nav_start, ^loop(%zero, %zero, %n : i64,i64,i64)
  ^nav_start:
    %words = llvm.mlir.addressof @qf_words : !llvm.ptr
    %start = llvm.ptrtoint %words : !llvm.ptr to i64
    cf.br ^nav_loop(%start, %zero, %zero : i64,i64,i64)
  ^nav_loop(%nav_text: i64, %nav_index: i64, %nav_count: i64):
    %nav_len = llvm.call @strlen(%nav_text) : (i64) -> i64
    %nav_done = arith.cmpi eq, %nav_len, %zero : i64
    cf.cond_br %nav_done, ^nav_end, ^nav_mode
  ^nav_mode:
    cf.cond_br %counted, ^nav_check_count, ^nav_add
  ^nav_check_count:
    %supported = llvm.call @qf_word_accepts_count(%nav_index) : (i64) -> i1
    cf.cond_br %supported, ^nav_add, ^nav_next(%nav_count : i64)
  ^nav_add:
    %nav_word = llvm.inttoptr %nav_text : i64 to !llvm.ptr
    %nav_added = llvm.call @cmd_word_completion_add(%nav_word, %nav_len, %cmd, %len, %room, %nav_count) : (!llvm.ptr,i64,i64,i64,i64,i64) -> i64
    cf.br ^nav_next(%nav_added : i64)
  ^nav_next(%next_count: i64):
    %nav_end_word = arith.addi %nav_text, %nav_len : i64
    %nav_next_word = arith.addi %nav_end_word, %one : i64
    %next_index = arith.addi %nav_index, %one : i64
    cf.br ^nav_loop(%nav_next_word, %next_index, %next_count : i64,i64,i64)
  ^nav_end:
    cf.cond_br %counted, ^publish(%nav_count : i64), ^loop(%zero, %nav_count, %n : i64,i64,i64)
  ^loop(%i: i64, %count: i64, %stop: i64):
    %done = arith.cmpi eq, %i, %stop : i64
    cf.cond_br %done, ^publish(%count : i64), ^check_range
  ^check_range:
    cf.cond_br %addressed, ^ranged, ^candidate
  ^ranged:
    %first_s = llvm.mlir.constant(2 : i64) : i64
    %past_s = llvm.mlir.constant(5 : i64) : i64
    %first_r = llvm.mlir.constant(11 : i64) : i64
    %past_r = llvm.mlir.constant(13 : i64) : i64
    %first_line_op = llvm.mlir.constant(26 : i64) : i64
    %line_op_count = llvm.mlir.constant(6 : i64) : i64
    %s = arith.subi %i, %first_s : i64
    %s_span = arith.subi %past_s, %first_s : i64
    %is_s = arith.cmpi ult, %s, %s_span : i64
    %r = arith.subi %i, %first_r : i64
    %r_span = arith.subi %past_r, %first_r : i64
    %is_r = arith.cmpi ult, %r, %r_span : i64
    %line_op = arith.subi %i, %first_line_op : i64
    %is_line_op = arith.cmpi ult, %line_op, %line_op_count : i64
    %is_sr = arith.ori %is_s, %is_r : i1
    %allowed = arith.ori %is_sr, %is_line_op : i1
    cf.cond_br %allowed, ^candidate, ^next(%count : i64)
  ^candidate:
    %word = llvm.call @cmd_candidate(%i) : (i64) -> !llvm.ptr
    %text = llvm.ptrtoint %word : !llvm.ptr to i64
    %clen = llvm.call @strlen(%text) : (i64) -> i64
    %added = llvm.call @cmd_word_completion_add(%word, %clen, %cmd, %len, %room, %count) : (!llvm.ptr,i64,i64,i64,i64,i64) -> i64
    cf.br ^next(%added : i64)
  ^next(%count_next: i64):
    %following = arith.addi %i, %one : i64
    cf.br ^loop(%following, %count_next, %stop : i64,i64,i64)
  ^publish(%total: i64):
    %published = llvm.call @cmd_word_completion_publish(%keep, %total) : (i64,i64) -> i64
    llvm.return %published : i64
  }

  llvm.func internal @cmd_word_completion_publish(%keep: i64, %total: i64) -> i64 {
    %kp = llvm.mlir.addressof @g_cmd_comp_offset : !llvm.ptr
    %cp = llvm.mlir.addressof @g_cmd_comp_count : !llvm.ptr
    llvm.store %keep, %kp : i64, !llvm.ptr
    llvm.store %total, %cp : i64, !llvm.ptr
    llvm.return %total : i64
  }

  llvm.func internal @cmd_oil_option_completion(%arg: i64, %end: i64, %buf: i64) -> i64 {
    %zero = arith.constant 0 : i64
    %short = arith.constant 7 : i64
    %long = arith.constant 14 : i64
    %cap = arith.constant 4096 : i64
    %len = arith.subi %end, %arg : i64
    %keep = arith.subi %arg, %buf : i64
    %room = arith.subi %cap, %keep : i64
    %float = llvm.mlir.addressof @s_opt_float : !llvm.ptr
    %trash = llvm.mlir.addressof @s_opt_trash : !llvm.ptr
    %toggle = llvm.mlir.addressof @s_opt_toggle : !llvm.ptr
    %first = llvm.call @cmd_word_completion_add(%float, %short, %arg, %len, %room, %zero) : (!llvm.ptr,i64,i64,i64,i64,i64) -> i64
    %second = llvm.call @cmd_word_completion_add(%toggle, %long, %arg, %len, %room, %first) : (!llvm.ptr,i64,i64,i64,i64,i64) -> i64
    %third = llvm.call @cmd_word_completion_add(%trash, %short, %arg, %len, %room, %second) : (!llvm.ptr,i64,i64,i64,i64,i64) -> i64
    %count = llvm.call @cmd_word_completion_publish(%keep, %third) : (i64,i64) -> i64
    llvm.return %count : i64
  }

  llvm.func internal @cmd_word_completion_step(%buf: i64, %count: i64, %back: i1) {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %ip = llvm.mlir.addressof @g_cmd_comp_index : !llvm.ptr
    %current = llvm.load %ip : !llvm.ptr -> i64
    %following = arith.addi %current, %one : i64
    %wrap = arith.cmpi eq, %following, %count : i64
    %forward = arith.select %wrap, %zero, %following : i64
    %has_previous = arith.cmpi sgt, %current, %zero : i64
    %last = arith.subi %count, %one : i64
    %previous = arith.subi %current, %one : i64
    %backward = arith.select %has_previous, %previous, %last : i64
    %idx = arith.select %back, %backward, %forward : i64
    %same = arith.cmpi eq, %idx, %current : i64
    cf.cond_br %same, ^out, ^replace
  ^replace:
    llvm.store %idx, %ip : i64, !llvm.ptr
    %choices = llvm.mlir.addressof @g_cmd_comp_choices : !llvm.ptr
    %slot = llvm.getelementptr %choices[%idx] : (!llvm.ptr,i64) -> !llvm.ptr,!llvm.ptr
    %word = llvm.load %slot : !llvm.ptr -> !llvm.ptr
    %text = llvm.ptrtoint %word : !llvm.ptr to i64
    %len = llvm.call @strlen(%text) : (i64) -> i64
    llvm.call @cmd_completion_replace(%buf, %text, %len) : (i64,i64,i64) -> ()
    cf.br ^out
  ^out:
    llvm.return
  }

  llvm.func internal @cmd_complete(%back: i1) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %notice_len = llvm.mlir.addressof @g_cmd_comp_notice_len : !llvm.ptr
    llvm.store %z, %notice_len : i64, !llvm.ptr
    %bp = llvm.mlir.addressof @g_cmd : !llvm.ptr
    %buf = llvm.load %bp : !llvm.ptr -> i64
    %namesp = llvm.mlir.addressof @g_cmd_comp_names_len : !llvm.ptr
    %names = llvm.load %namesp : !llvm.ptr -> i64
    %cached_path = arith.cmpi ne, %names, %z : i64
    cf.cond_br %cached_path, ^path_next(%names : i64), ^check_words
  ^check_words:
    %countp = llvm.mlir.addressof @g_cmd_comp_count : !llvm.ptr
    %count = llvm.load %countp : !llvm.ptr -> i64
    %cached_words = arith.cmpi ne, %count, %z : i64
    cf.cond_br %cached_words, ^word_next(%count : i64), ^parse
  ^parse:
    %lp = llvm.mlir.addressof @g_cmd_len : !llvm.ptr
    %current_len = llvm.load %lp : !llvm.ptr -> i64
    %nul = llvm.call @scan_byte_to(%buf, %z, %current_len, %z) : (i64,i64,i64,i64) -> i64
    %whole = arith.cmpi eq, %nul, %current_len : i64
    cf.cond_br %whole, ^parse_command, ^invalid_nul
  ^invalid_nul:
    %nul_msg = llvm.mlir.addressof @m_ex_nul : !llvm.ptr
    %nul_len = arith.constant 22 : i64
    cf.br ^notice(%nul_msg, %nul_len : !llvm.ptr,i64)
  ^parse_command:
    %end = arith.addi %buf, %current_len : i64
    %cmd = llvm.call @skip_spaces(%buf) : (i64) -> i64
    %blank = arith.cmpi eq, %cmd, %end : i64
    cf.cond_br %blank, ^nomatch, ^argument
  ^argument:
    %addressed = llvm.call @ex_has_range(%cmd) : (i64) -> i1
    cf.cond_br %addressed, ^count_prefix, ^path_argument(%cmd : i64)
  ^count_prefix:
    // Quickfix/location counts are not constrained by the document's lines.
    %prefix = llvm.call @qf_count_prefix(%cmd) : (i64) -> !llvm.struct<(i64,i64)>
    %nav_cmd = llvm.extractvalue %prefix[0] : !llvm.struct<(i64,i64)>
    %has_count = arith.cmpi ne, %nav_cmd, %z : i64
    cf.cond_br %has_count, ^counted_words, ^tab_prefix
  ^counted_words:
    %counted = arith.constant true
    %not_addressed = arith.constant false
    cf.br ^word_search(%nav_cmd, %not_addressed, %counted, %z : i64,i1,i1,i64)
  ^tab_prefix:
    %tab = llvm.call @ex_tab_prefix(%cmd) : (i64) -> !llvm.struct<(i64,i64)>
    %tab_cmd = llvm.extractvalue %tab[0] : !llvm.struct<(i64,i64)>
    %tab_ordinal = llvm.extractvalue %tab[1] : !llvm.struct<(i64,i64)>
    %has_ordinal = arith.cmpi ne, %tab_ordinal, %z : i64
    cf.cond_br %has_ordinal, ^tab_command, ^range_argument
  ^tab_command:
    %tab_first = llvm.call @load_byte(%tab_cmd, %z) : (i64,i64) -> i64
    %t = arith.constant 116 : i64
    %looks_like_tab = arith.cmpi eq, %tab_first, %t : i64
    %plain_tab = arith.constant false
    cf.cond_br %looks_like_tab, ^word_search(%tab_cmd, %plain_tab, %plain_tab, %tab_ordinal : i64,i1,i1,i64), ^range_argument
  ^range_argument:
    %range = llvm.call @parse_range(%cmd) : (i64) -> !llvm.struct<(i64,i64,i64,i1)>
    %range_cmd = llvm.extractvalue %range[0] : !llvm.struct<(i64,i64,i64,i1)>
    %valid = arith.cmpi ne, %range_cmd, %z : i64
    cf.cond_br %valid, ^path_argument(%range_cmd : i64), ^invalid_range
  ^invalid_range:
    %range_msg = llvm.mlir.addressof @m_invalid_ex_range : !llvm.ptr
    %range_len = llvm.mlir.constant(18 : i64) : i64
    cf.br ^notice(%range_msg, %range_len : !llvm.ptr,i64)
  ^path_argument(%command: i64):
    %span = llvm.call @cmd_path_arg(%command, %addressed) : (i64,i1) -> !llvm.struct<(i64,i1,i1,i1,i1)>
    %arg = llvm.extractvalue %span[0] : !llvm.struct<(i64,i1,i1,i1,i1)>
    %option = llvm.extractvalue %span[3] : !llvm.struct<(i64,i1,i1,i1,i1)>
    cf.cond_br %option, ^oil_options, ^check_path_arg
  ^oil_options:
    %choices = llvm.call @cmd_oil_option_completion(%arg, %end, %buf) : (i64,i64,i64) -> i64
    cf.br ^word_result(%choices : i64)
  ^check_path_arg:
    %is_path = arith.cmpi ne, %arg, %z : i64
    cf.cond_br %is_path, ^path, ^words
  ^path:
    %anchored = llvm.extractvalue %span[4] : !llvm.struct<(i64,i1,i1,i1,i1)>
    %first = llvm.call @load_byte(%arg, %z) : (i64,i64) -> i64
    %slash = arith.constant 47 : i64
    %relative = arith.cmpi ne, %first, %slash : i64
    %needs_cwd = arith.andi %anchored, %relative : i1
    cf.cond_br %needs_cwd, ^path_cwd, ^scan_path(%z : i64)
  ^path_cwd:
    // The Ex command prepends cwd when it stores a relative document path.
    // The directory scan hasn't started yet, so its scratch buffer is free.
    %dbp = llvm.mlir.addressof @g_oil_dirbuf : !llvm.ptr
    %scratch = llvm.load %dbp : !llvm.ptr -> i64
    %cap = arith.constant 4096 : i64
    %cwd = llvm.call @sys_getcwd(%scratch, %cap) : (i64,i64) -> i64
    %resolved = arith.cmpi sgt, %cwd, %z : i64
    cf.cond_br %resolved, ^path_prefix, ^path_resolution_error
  ^path_prefix:
    %one = arith.constant 1 : i64
    %cwd_len = arith.subi %cwd, %one : i64
    %root = arith.cmpi eq, %cwd_len, %one : i64
    %prefix_bytes = arith.select %root, %cwd_len, %cwd : i64
    cf.br ^scan_path(%prefix_bytes : i64)
  ^path_resolution_error:
    %unresolved = llvm.mlir.addressof @m_path_unavailable : !llvm.ptr
    %unresolved_len = arith.constant 27 : i64
    cf.br ^notice(%unresolved, %unresolved_len : !llvm.ptr,i64)
  ^scan_path(%cwd_bytes: i64):
    %dirs_only = llvm.extractvalue %span[1] : !llvm.struct<(i64,i1,i1,i1,i1)>
    %protect_dash = llvm.extractvalue %span[2] : !llvm.struct<(i64,i1,i1,i1,i1)>
    %scan_size = llvm.call @path_completion_begin(%buf, %end, %arg, %cwd_bytes, %dirs_only, %protect_dash) : (i64,i64,i64,i64,i1,i1) -> i64
    %have_matches = arith.cmpi sgt, %scan_size, %z : i64
    cf.cond_br %have_matches, ^path_next(%scan_size : i64), ^scan_check
  ^scan_check:
    %failed = arith.cmpi slt, %scan_size, %z : i64
    cf.cond_br %failed, ^path_error, ^nomatch
  ^path_error:
    %enomem = llvm.mlir.constant(-12 : i64) : i64
    %oom = arith.cmpi eq, %scan_size, %enomem : i64
    cf.cond_br %oom, ^path_memory, ^path_unavailable
  ^path_memory:
    %memory_msg = llvm.mlir.addressof @m_edit_memory : !llvm.ptr
    %memory_len = llvm.mlir.constant(17 : i64) : i64
    cf.br ^notice(%memory_msg, %memory_len : !llvm.ptr,i64)
  ^path_unavailable:
    %message = llvm.mlir.addressof @m_completion_directory : !llvm.ptr
    %mlen = llvm.mlir.constant(24 : i64) : i64
    cf.br ^notice(%message, %mlen : !llvm.ptr,i64)
  ^path_next(%path_size: i64):
    llvm.call @path_completion_step(%buf, %path_size, %back) : (i64,i64,i1) -> ()
    cf.br ^out
  ^words:
    %not_counted = arith.constant false
    cf.br ^word_search(%command, %addressed, %not_counted, %z : i64,i1,i1,i64)
  ^word_search(%word_cmd: i64, %word_addressed: i1, %word_counted: i1, %tab_target: i64):
    %matched = llvm.call @cmd_word_completion_begin(%word_cmd, %end, %buf, %word_addressed, %word_counted, %tab_target) : (i64,i64,i64,i1,i1,i64) -> i64
    cf.br ^word_result(%matched : i64)
  ^word_result(%available: i64):
    %have_words = arith.cmpi ne, %available, %z : i64
    cf.cond_br %have_words, ^word_next(%available : i64), ^nomatch
  ^word_next(%word_count: i64):
    llvm.call @cmd_word_completion_step(%buf, %word_count, %back) : (i64,i64,i1) -> ()
    cf.br ^out
  ^nomatch:
    %np = llvm.mlir.addressof @m_no_match : !llvm.ptr
    %n8 = llvm.mlir.constant(8 : i64) : i64
    cf.br ^notice(%np, %n8 : !llvm.ptr,i64)
  ^notice(%text: !llvm.ptr, %len: i64):
    // Completion feedback belongs to the prompt, not the editor status.
    %notice = llvm.mlir.addressof @g_cmd_comp_notice : !llvm.ptr
    %address = llvm.ptrtoint %text : !llvm.ptr to i64
    llvm.store %address, %notice : i64, !llvm.ptr
    llvm.store %len, %notice_len : i64, !llvm.ptr
    cf.br ^out
  ^out:
    llvm.return %z : i64
  }

  llvm.func @cmd_hist_push() -> i64 {
    %bp = llvm.mlir.addressof @g_cmd : !llvm.ptr
    %lp = llvm.mlir.addressof @g_cmd_len : !llvm.ptr
    %hp = llvm.mlir.addressof @g_cmd_hist : !llvm.ptr
    %hc = llvm.mlir.addressof @g_cmd_hist_cap : !llvm.ptr
    %cp = llvm.mlir.addressof @g_cmd_hist_count : !llvm.ptr
    %np = llvm.mlir.addressof @g_cmd_hist_next : !llvm.ptr
    %r = llvm.call @hist_push(%bp, %lp, %hp, %hc, %cp, %np) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i64
    llvm.return %r : i64
  }

  llvm.func @cmd_hist_recall(%dir: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %bp = llvm.mlir.addressof @g_cmd : !llvm.ptr
    %lp = llvm.mlir.addressof @g_cmd_len : !llvm.ptr
    %hp = llvm.mlir.addressof @g_cmd_hist : !llvm.ptr
    %cp = llvm.mlir.addressof @g_cmd_hist_count : !llvm.ptr
    %np = llvm.mlir.addressof @g_cmd_hist_next : !llvm.ptr
    %copied = llvm.call @hist_recall(%dir, %bp, %lp, %hp, %cp, %np) : (i64,!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i64
    %warn = llvm.call @hist_report_error(%copied) : (i64) -> i64
    %changed = arith.cmpi sgt, %copied, %z : i64
    cf.cond_br %changed, ^reset, ^out
  ^reset:
    llvm.call @cmd_completion_reset() : () -> ()
    cf.br ^out
  ^out:
    llvm.return %z : i64
  }

  llvm.func @enter_command() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c2 = llvm.mlir.constant(2 : i64) : i64
    %mp = llvm.mlir.addressof @g_mode : !llvm.ptr
    %old = llvm.load %mp : !llvm.ptr -> i64
    %rp = llvm.mlir.addressof @g_cmd_return : !llvm.ptr
    llvm.store %old, %rp : i64, !llvm.ptr
    llvm.store %c2, %mp : i64, !llvm.ptr
    %lp = llvm.mlir.addressof @g_cmd_len : !llvm.ptr
    llvm.store %c0, %lp : i64, !llvm.ptr
    llvm.call @cmd_completion_reset() : () -> ()
    %hap = llvm.mlir.addressof @g_hist_age : !llvm.ptr
    llvm.store %c0, %hap : i64, !llvm.ptr
    %bp = llvm.mlir.addressof @g_cmd : !llvm.ptr
    %buf = llvm.load %bp : !llvm.ptr -> i64
    %st = llvm.call @store_byte(%buf, %c0, %c0) : (i64,i64,i64) -> i64
    llvm.return %c0 : i64
  }

  llvm.func @command_key(%k: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c10 = llvm.mlir.constant(10 : i64) : i64
    %c13 = llvm.mlir.constant(13 : i64) : i64
    %ctrl_u = llvm.mlir.constant(21 : i64) : i64
    %ctrl_w = llvm.mlir.constant(23 : i64) : i64
    %c27 = llvm.mlir.constant(27 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %c127 = llvm.mlir.constant(127 : i64) : i64
    %c9tab = llvm.mlir.constant(9 : i64) : i64
    %cmax = llvm.mlir.constant(4095 : i64) : i64
    %first_special = llvm.mlir.constant(246 : i64) : i64
    %esc = arith.cmpi eq, %k, %c27 : i64
    cf.cond_br %esc, ^cancel, ^histcheck
  ^histcheck:
    %direction = llvm.call @hist_key_direction(%k) : (i64) -> i64
    %is_history = arith.cmpi ne, %direction, %c0 : i64
    cf.cond_br %is_history, ^check_ex_history, ^n1
  ^n1:
    %ent = arith.cmpi eq, %k, %c13 : i64
    %ent2 = arith.cmpi eq, %k, %c10 : i64
    %entany = arith.ori %ent, %ent2 : i1
    cf.cond_br %entany, ^run, ^n2
  ^n2:
    %bs = arith.cmpi eq, %k, %c8 : i64
    %bs2 = arith.cmpi eq, %k, %c127 : i64
    %bsany = arith.ori %bs, %bs2 : i1
    cf.cond_br %bsany, ^back, ^ntab
  ^ntab:
    %tab = arith.cmpi eq, %k, %c9tab : i64
    %backtab = llvm.mlir.constant(245 : i64) : i64
    %reverse_tab = arith.cmpi eq, %k, %backtab : i64
    %completion_key = arith.ori %tab, %reverse_tab : i1
    cf.cond_br %completion_key, ^complete, ^check_clear
  ^check_clear:
    %clear_line = arith.cmpi eq, %k, %ctrl_u : i64
    cf.cond_br %clear_line, ^clear, ^check_word
  ^check_word:
    %delete_word = arith.cmpi eq, %k, %ctrl_w : i64
    cf.cond_br %delete_word, ^word, ^n3
  ^n3:
    %pr = arith.cmpi uge, %k, %c32 : i64
    %ordinary = arith.cmpi ult, %k, %first_special : i64
    %printable = arith.andi %pr, %ordinary : i1
    cf.cond_br %printable, ^append, ^done
  ^check_ex_history:
    %blockp_hist = llvm.mlir.addressof @g_block_insert : !llvm.ptr
    %block_hist = llvm.load %blockp_hist : !llvm.ptr -> i64
    %is_block = arith.cmpi ne, %block_hist, %c0 : i64
    cf.cond_br %is_block, ^done, ^history
  ^history:
    %recall = llvm.call @cmd_hist_recall(%direction) : (i64) -> i64
    cf.br ^done
  ^complete:
    // Visual block I/A uses this prompt for literal text, not an Ex command.
    %blockp = llvm.mlir.addressof @g_block_insert : !llvm.ptr
    %block = llvm.load %blockp : !llvm.ptr -> i64
    %literal = arith.cmpi ne, %block, %c0 : i64
    cf.cond_br %literal, ^block_tab, ^ex_complete
  ^block_tab:
    cf.cond_br %tab, ^append, ^done
  ^ex_complete:
    %cc = llvm.call @cmd_complete(%reverse_tab) : (i1) -> i64
    cf.br ^done
  ^cancel:
    %rp = llvm.mlir.addressof @g_cmd_return : !llvm.ptr
    %old = llvm.load %rp : !llvm.ptr -> i64
    %mp = llvm.mlir.addressof @g_mode : !llvm.ptr
    llvm.store %old, %mp : i64, !llvm.ptr
    %lp = llvm.mlir.addressof @g_cmd_len : !llvm.ptr
    llvm.store %c0, %lp : i64, !llvm.ptr
    %bcq = llvm.mlir.addressof @g_block_insert : !llvm.ptr
    %bcv = llvm.load %bcq : !llvm.ptr -> i64
    %bcon = arith.cmpi ne, %bcv, %c0 : i64
    cf.cond_br %bcon, ^blockcancel, ^canceldone
  ^blockcancel:
    llvm.store %c0, %bcq : i64, !llvm.ptr
    %blv = llvm.call @leave_visual() : () -> i64
    cf.br ^done
  ^canceldone:
    cf.br ^done
  ^clear:
    %clear_bufp = llvm.mlir.addressof @g_cmd : !llvm.ptr
    %clear_lenp = llvm.mlir.addressof @g_cmd_len : !llvm.ptr
    llvm.call @prompt_truncate(%clear_bufp, %clear_lenp, %c0) : (!llvm.ptr,!llvm.ptr,i64) -> ()
    cf.br ^edited
  ^back:
    %bp = llvm.mlir.addressof @g_cmd : !llvm.ptr
    %lp2 = llvm.mlir.addressof @g_cmd_len : !llvm.ptr
    %removed = llvm.call @prompt_backspace(%bp, %lp2) : (!llvm.ptr,!llvm.ptr) -> i1
    cf.cond_br %removed, ^edited, ^empty_back
  ^empty_back:
    %back_block_slot = llvm.mlir.addressof @g_block_insert : !llvm.ptr
    %back_block = llvm.load %back_block_slot : !llvm.ptr -> i64
    %literal_back = arith.cmpi ne, %back_block, %c0 : i64
    cf.cond_br %literal_back, ^done, ^cancel
  ^word:
    %word_bufp = llvm.mlir.addressof @g_cmd : !llvm.ptr
    %word_lenp = llvm.mlir.addressof @g_cmd_len : !llvm.ptr
    llvm.call @prompt_delete_word(%word_bufp, %word_lenp) : (!llvm.ptr,!llvm.ptr) -> ()
    cf.br ^edited
  ^append:
    %bp2 = llvm.mlir.addressof @g_cmd : !llvm.ptr
    %lp3 = llvm.mlir.addressof @g_cmd_len : !llvm.ptr
    %inserted = llvm.call @prompt_append_bounded(%bp2, %lp3, %k, %cmax) : (!llvm.ptr,!llvm.ptr,i64,i64) -> i1
    cf.cond_br %inserted, ^edited, ^done
  ^edited:
    llvm.call @cmd_completion_reset() : () -> ()
    cf.br ^done
  ^run:
    %bip = llvm.mlir.addressof @g_block_insert : !llvm.ptr
    %biv = llvm.load %bip : !llvm.ptr -> i64
    %isbi = arith.cmpi ne, %biv, %c0 : i64
    cf.cond_br %isbi, ^blockinsert, ^cmdrun
  ^blockinsert:
    %bir = llvm.call @block_insert_apply() : () -> i64
    cf.br ^done
  ^cmdrun:
    %hist = llvm.call @cmd_hist_push() : () -> i64
    %r = llvm.call @run_command() : () -> i64
    %warn = llvm.call @hist_report_error(%hist) : (i64) -> i64
    llvm.return %r : i64
  ^done:
    llvm.return %c0 : i64
  }

  llvm.func @set_path_from(%src: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %pp = llvm.mlir.addressof @g_path : !llvm.ptr
    %path = llvm.load %pp : !llvm.ptr -> i64
    %cp = llvm.call @copy_cstr(%src, %path) : (i64,i64) -> i64
    %np = llvm.mlir.addressof @g_path_nonempty : !llvm.ptr
    llvm.store %c1, %np : i64, !llvm.ptr
    llvm.return %c0 : i64
  }

  llvm.func @oil_open_default() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c47 = llvm.mlir.constant(47 : i64) : i64
    %c4095 = llvm.mlir.constant(4095 : i64) : i64
    %oap = llvm.mlir.addressof @g_oil_active : !llvm.ptr
    %oa = llvm.load %oap : !llvm.ptr -> i64
    %on = arith.cmpi ne, %oa, %c0 : i64
    cf.cond_br %on, ^fromoil, ^fromfile
  ^fromoil:
    %agp = llvm.mlir.addressof @g_trash_aggregate : !llvm.ptr
    %aggregate = llvm.load %agp : !llvm.ptr -> i64
    %synthetic = arith.cmpi ne, %aggregate, %c0 : i64
    cf.cond_br %synthetic, ^refresh_trash, ^reopen
  ^refresh_trash:
    %refresh = llvm.call @oil_refresh() : () -> i64
    llvm.return %refresh : i64
  ^reopen:
    %ocp = llvm.mlir.addressof @g_oil_cwd : !llvm.ptr
    %cwd = llvm.load %ocp : !llvm.ptr -> i64
    %ld = llvm.call @oil_open_listing(%cwd, %c1) : (i64,i64) -> i64
    llvm.return %c0 : i64
  ^fromfile:
    %pnp = llvm.mlir.addressof @g_path_nonempty : !llvm.ptr
    %pn = llvm.load %pnp : !llvm.ptr -> i64
    %hasfile = arith.cmpi ne, %pn, %c0 : i64
    cf.cond_br %hasfile, ^dirname, ^getcwd
  ^dirname:
    %pp = llvm.mlir.addressof @g_path : !llvm.ptr
    %path = llvm.load %pp : !llvm.ptr -> i64
    %ocp2 = llvm.mlir.addressof @g_oil_fullpath : !llvm.ptr
    %cwd2 = llvm.load %ocp2 : !llvm.ptr -> i64
    %cp = llvm.call @copy_cstr(%path, %cwd2) : (i64,i64) -> i64
    %len = llvm.call @strlen(%cwd2) : (i64) -> i64
    cf.br ^trim(%len : i64)
  ^trim(%i: i64):
    %z = arith.cmpi ule, %i, %c0 : i64
    cf.cond_br %z, ^getcwd, ^peek(%i : i64)
  ^peek(%i2: i64):
    %idx = arith.subi %i2, %c1 : i64
    %addr = arith.addi %cwd2, %idx : i64
    %b = llvm.call @load_byte(%addr, %c0) : (i64,i64) -> i64
    %is = arith.cmpi eq, %b, %c47 : i64
    cf.cond_br %is, ^cut(%i2 : i64), ^trim2(%idx : i64)
  ^trim2(%i3: i64):
    cf.br ^trim(%i3 : i64)
  ^cut(%keep: i64):
    %a = arith.addi %cwd2, %keep : i64
    %st = llvm.call @store_byte(%a, %c0, %c0) : (i64,i64,i64) -> i64
    %ld2 = llvm.call @oil_open_listing(%cwd2, %c1) : (i64,i64) -> i64
    llvm.return %c0 : i64
  ^getcwd:
    %ocp3 = llvm.mlir.addressof @g_oil_fullpath : !llvm.ptr
    %cwd3 = llvm.load %ocp3 : !llvm.ptr -> i64
    %r = llvm.call @sys_getcwd(%cwd3, %c4095) : (i64,i64) -> i64
    %bad = arith.cmpi sle, %r, %c0 : i64
    cf.cond_br %bad, ^done, ^open
  ^open:
    %ld3 = llvm.call @oil_open_listing(%cwd3, %c1) : (i64,i64) -> i64
    cf.br ^done
  ^done:
    llvm.return %c0 : i64
  }

  llvm.mlir.global internal constant @s_opt_ws("ws\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_opt_nows("nows\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @s_opt_hid("hid\00") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @s_opt_nohid("nohid\00") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @m_invalid_option("Invalid option") : !llvm.array<14 x i8>

  llvm.func internal @set_option_name_eq(%arg: i64, %len: i64, %word: !llvm.ptr) -> i1 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %name = llvm.ptrtoint %word : !llvm.ptr to i64
    %size = llvm.call @strlen(%name) : (i64) -> i64
    %same_size = arith.cmpi eq, %len, %size : i64
    cf.cond_br %same_size, ^check, ^no
  ^check:
    %eq = llvm.call @str_eq_n(%arg, %name, %len) : (i64,i64,i64) -> i64
    %same = arith.cmpi ne, %eq, %zero : i64
    llvm.return %same : i1
  ^no:
    %false = arith.constant false
    llvm.return %false : i1
  }

  llvm.func internal @set_option_alias_eq(%arg: i64, %len: i64, %word: !llvm.ptr, %alias: !llvm.ptr) -> i1 {
    %full = llvm.call @set_option_name_eq(%arg, %len, %word) : (i64,i64,!llvm.ptr) -> i1
    cf.cond_br %full, ^matched, ^short
  ^matched:
    llvm.return %full : i1
  ^short:
    %short_name = llvm.call @set_option_name_eq(%arg, %len, %alias) : (i64,i64,!llvm.ptr) -> i1
    llvm.return %short_name : i1
  }

  // Return 1 for an affirmative spelling, 0 for a negative spelling,
  // and -1 if neither spelling matches the entire name.
  llvm.func internal @set_bool_option_value(%arg: i64, %len: i64, %yes: !llvm.ptr, %short: !llvm.ptr, %no: !llvm.ptr, %short_no: !llvm.ptr) -> i64 {
    %enable = llvm.call @set_option_alias_eq(%arg, %len, %yes, %short) : (i64,i64,!llvm.ptr,!llvm.ptr) -> i1
    cf.cond_br %enable, ^on, ^negative
  ^on:
    %one = llvm.mlir.constant(1 : i64) : i64
    llvm.return %one : i64
  ^negative:
    %zero = llvm.mlir.constant(0 : i64) : i64
    %miss = llvm.mlir.constant(-1 : i64) : i64
    %disable = llvm.call @set_option_alias_eq(%arg, %len, %no, %short_no) : (i64,i64,!llvm.ptr,!llvm.ptr) -> i1
    %value = arith.select %disable, %zero, %miss : i64
    llvm.return %value : i64
  }

  llvm.func internal @set_bool_option(%arg: i64, %end: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %bang = llvm.mlir.constant(33 : i64) : i64
    %question = arith.constant 63 : i64
    %last = arith.subi %end, %one : i64
    %tail = llvm.call @load_byte(%last, %zero) : (i64,i64) -> i64
    %toggle = arith.cmpi eq, %tail, %bang : i64
    %query = arith.cmpi eq, %tail, %question : i64
    %has_suffix = arith.ori %toggle, %query : i1
    %name_end = arith.select %has_suffix, %last, %end : i64
    %len = arith.subi %name_end, %arg : i64

    %number = llvm.mlir.addressof @s_number : !llvm.ptr
    %nu = llvm.mlir.addressof @s_opt_nu : !llvm.ptr
    %nonumber = llvm.mlir.addressof @s_nonumber : !llvm.ptr
    %nonu = llvm.mlir.addressof @s_opt_nonu : !llvm.ptr
    %num = llvm.call @set_bool_option_value(%arg, %len, %number, %nu, %nonumber, %nonu) : (i64,i64,!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i64
    %is_num = arith.cmpi sge, %num, %zero : i64
    cf.cond_br %is_num, ^apply_num, ^relative
  ^apply_num:
    %num_slot = llvm.mlir.addressof @g_number : !llvm.ptr
    %num_on = llvm.mlir.addressof @m_number_on : !llvm.ptr
    %num_off = llvm.mlir.addressof @m_number_off : !llvm.ptr
    %num_size = llvm.mlir.constant(9 : i64) : i64
    cf.br ^apply(%num, %num_slot, %num_on, %num_off, %num_size : i64,!llvm.ptr,!llvm.ptr,!llvm.ptr,i64)
  ^relative:
    %relativenumber = llvm.mlir.addressof @s_relativenumber : !llvm.ptr
    %rnu = llvm.mlir.addressof @s_opt_rnu : !llvm.ptr
    %norelativenumber = llvm.mlir.addressof @s_norelativenumber : !llvm.ptr
    %nornu = llvm.mlir.addressof @s_opt_nornu : !llvm.ptr
    %rel = llvm.call @set_bool_option_value(%arg, %len, %relativenumber, %rnu, %norelativenumber, %nornu) : (i64,i64,!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i64
    %is_rel = arith.cmpi sge, %rel, %zero : i64
    cf.cond_br %is_rel, ^apply_rel, ^ignorecase
  ^apply_rel:
    %rel_slot = llvm.mlir.addressof @g_relativenum : !llvm.ptr
    %rel_on = llvm.mlir.addressof @m_relnum_on : !llvm.ptr
    %rel_off = llvm.mlir.addressof @m_relnum_off : !llvm.ptr
    %rel_size = llvm.mlir.constant(17 : i64) : i64
    cf.br ^apply(%rel, %rel_slot, %rel_on, %rel_off, %rel_size : i64,!llvm.ptr,!llvm.ptr,!llvm.ptr,i64)
  ^ignorecase:
    %ignore = llvm.mlir.addressof @s_ignorecase : !llvm.ptr
    %ic = llvm.mlir.addressof @s_opt_ic : !llvm.ptr
    %noignore = llvm.mlir.addressof @s_noignorecase : !llvm.ptr
    %noic = llvm.mlir.addressof @s_opt_noic : !llvm.ptr
    %ignore_case = llvm.call @set_bool_option_value(%arg, %len, %ignore, %ic, %noignore, %noic) : (i64,i64,!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i64
    %is_ignore = arith.cmpi sge, %ignore_case, %zero : i64
    cf.cond_br %is_ignore, ^apply_ignore, ^incsearch
  ^apply_ignore:
    %ic_slot = llvm.mlir.addressof @g_ignorecase : !llvm.ptr
    %ic_on = llvm.mlir.addressof @m_ic_on : !llvm.ptr
    %ic_off = llvm.mlir.addressof @m_ic_off : !llvm.ptr
    %ic_size = llvm.mlir.constant(13 : i64) : i64
    cf.br ^apply(%ignore_case, %ic_slot, %ic_on, %ic_off, %ic_size : i64,!llvm.ptr,!llvm.ptr,!llvm.ptr,i64)
  ^incsearch:
    %incsearch = llvm.mlir.addressof @s_incsearch : !llvm.ptr
    %is = llvm.mlir.addressof @s_opt_is : !llvm.ptr
    %noincsearch = llvm.mlir.addressof @s_noincsearch : !llvm.ptr
    %nois = llvm.mlir.addressof @s_opt_nois : !llvm.ptr
    %inc = llvm.call @set_bool_option_value(%arg, %len, %incsearch, %is, %noincsearch, %nois) : (i64,i64,!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i64
    %is_inc = arith.cmpi sge, %inc, %zero : i64
    cf.cond_br %is_inc, ^apply_inc, ^wrapscan
  ^apply_inc:
    %inc_slot = llvm.mlir.addressof @g_incsearch : !llvm.ptr
    %inc_on = llvm.mlir.addressof @m_incsearch_on : !llvm.ptr
    %inc_off = llvm.mlir.addressof @m_incsearch_off : !llvm.ptr
    %inc_size = llvm.mlir.constant(12 : i64) : i64
    cf.br ^apply(%inc, %inc_slot, %inc_on, %inc_off, %inc_size : i64,!llvm.ptr,!llvm.ptr,!llvm.ptr,i64)
  ^wrapscan:
    %wrapscan = llvm.mlir.addressof @s_wrapscan : !llvm.ptr
    %ws = llvm.mlir.addressof @s_opt_ws : !llvm.ptr
    %nowrapscan = llvm.mlir.addressof @s_nowrapscan : !llvm.ptr
    %nows = llvm.mlir.addressof @s_opt_nows : !llvm.ptr
    %wrap = llvm.call @set_bool_option_value(%arg, %len, %wrapscan, %ws, %nowrapscan, %nows) : (i64,i64,!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i64
    %is_wrap = arith.cmpi sge, %wrap, %zero : i64
    cf.cond_br %is_wrap, ^apply_wrap, ^hlsearch
  ^apply_wrap:
    %ws_slot = llvm.mlir.addressof @g_wrapscan : !llvm.ptr
    %ws_on = llvm.mlir.addressof @m_wrapscan_on : !llvm.ptr
    %ws_off = llvm.mlir.addressof @m_wrapscan_off : !llvm.ptr
    %ws_size = llvm.mlir.constant(11 : i64) : i64
    cf.br ^apply(%wrap, %ws_slot, %ws_on, %ws_off, %ws_size : i64,!llvm.ptr,!llvm.ptr,!llvm.ptr,i64)
  ^hlsearch:
    %hlsearch = llvm.mlir.addressof @s_hlsearch : !llvm.ptr
    %hls = llvm.mlir.addressof @s_opt_hls : !llvm.ptr
    %nohlsearch = llvm.mlir.addressof @s_nohlsearch : !llvm.ptr
    %nohls = llvm.mlir.addressof @s_opt_nohls : !llvm.ptr
    %highlight = llvm.call @set_bool_option_value(%arg, %len, %hlsearch, %hls, %nohlsearch, %nohls) : (i64,i64,!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i64
    %is_hl = arith.cmpi sge, %highlight, %zero : i64
    cf.cond_br %is_hl, ^apply_hl, ^expandtab
  ^apply_hl:
    %hl_slot = llvm.mlir.addressof @g_hlsearch : !llvm.ptr
    %hl_on = llvm.mlir.addressof @m_hlsearch_on : !llvm.ptr
    %hl_off = llvm.mlir.addressof @m_hlsearch_off : !llvm.ptr
    %hl_size = llvm.mlir.constant(11 : i64) : i64
    cf.br ^apply(%highlight, %hl_slot, %hl_on, %hl_off, %hl_size : i64,!llvm.ptr,!llvm.ptr,!llvm.ptr,i64)
  ^expandtab:
    %expandtab = llvm.mlir.addressof @s_expandtab : !llvm.ptr
    %et = llvm.mlir.addressof @s_opt_et : !llvm.ptr
    %noexpandtab = llvm.mlir.addressof @s_noexpandtab : !llvm.ptr
    %noet = llvm.mlir.addressof @s_opt_noet : !llvm.ptr
    %expand = llvm.call @set_bool_option_value(%arg, %len, %expandtab, %et, %noexpandtab, %noet) : (i64,i64,!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i64
    %is_expand = arith.cmpi sge, %expand, %zero : i64
    cf.cond_br %is_expand, ^apply_expand, ^hidden
  ^apply_expand:
    %et_slot = llvm.mlir.addressof @g_expandtab : !llvm.ptr
    %et_on = llvm.mlir.addressof @m_expandtab_on : !llvm.ptr
    %et_off = llvm.mlir.addressof @m_expandtab_off : !llvm.ptr
    %et_size = llvm.mlir.constant(12 : i64) : i64
    cf.br ^apply(%expand, %et_slot, %et_on, %et_off, %et_size : i64,!llvm.ptr,!llvm.ptr,!llvm.ptr,i64)
  ^hidden:
    %hidden = llvm.mlir.addressof @s_hidden : !llvm.ptr
    %hid = llvm.mlir.addressof @s_opt_hid : !llvm.ptr
    %nohidden = llvm.mlir.addressof @s_nohidden : !llvm.ptr
    %nohid = llvm.mlir.addressof @s_opt_nohid : !llvm.ptr
    %hide = llvm.call @set_bool_option_value(%arg, %len, %hidden, %hid, %nohidden, %nohid) : (i64,i64,!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i64
    %is_hidden = arith.cmpi sge, %hide, %zero : i64
    cf.cond_br %is_hidden, ^apply_hidden, ^invalid
  ^apply_hidden:
    %hid_slot = llvm.mlir.addressof @g_hidden : !llvm.ptr
    %hid_on = llvm.mlir.addressof @m_hidden_on : !llvm.ptr
    %hid_off = llvm.mlir.addressof @m_hidden_off : !llvm.ptr
    %hid_size = llvm.mlir.constant(9 : i64) : i64
    cf.br ^apply(%hide, %hid_slot, %hid_on, %hid_off, %hid_size : i64,!llvm.ptr,!llvm.ptr,!llvm.ptr,i64)

  ^apply(%value: i64, %slot: !llvm.ptr, %on_msg: !llvm.ptr, %off_msg: !llvm.ptr, %on_size: i64):
    cf.cond_br %query, ^read, ^modify
  ^read:
    %current = llvm.load %slot : !llvm.ptr -> i64
    cf.br ^status(%current : i64)
  ^modify:
    cf.cond_br %toggle, ^invert, ^store(%value : i64)
  ^invert:
    %affirmative = arith.cmpi ne, %value, %zero : i64
    cf.cond_br %affirmative, ^flip, ^invalid
  ^flip:
    %old = llvm.load %slot : !llvm.ptr -> i64
    %flipped = arith.xori %old, %one : i64
    cf.br ^store(%flipped : i64)
  ^store(%setting: i64):
    llvm.store %setting, %slot : i64, !llvm.ptr
    %highlight_slot = llvm.mlir.addressof @g_hlsearch : !llvm.ptr
    %slot_addr = llvm.ptrtoint %slot : !llvm.ptr to i64
    %highlight_addr = llvm.ptrtoint %highlight_slot : !llvm.ptr to i64
    %highlighting = arith.cmpi eq, %slot_addr, %highlight_addr : i64
    %enabling = arith.cmpi ne, %setting, %zero : i64
    %unsuppress = arith.andi %enabling, %highlighting : i1
    cf.cond_br %unsuppress, ^clear_suppression, ^status(%setting : i64)
  ^clear_suppression:
    %suppressed = llvm.mlir.addressof @g_hl_search_suppressed : !llvm.ptr
    llvm.store %zero, %suppressed : i64, !llvm.ptr
    cf.br ^status(%setting : i64)
  ^status(%value_out: i64):
    %enabled = arith.cmpi ne, %value_out, %zero : i64
    %message = arith.select %enabled, %on_msg, %off_msg : !llvm.ptr
    %off_size = arith.addi %on_size, %one : i64
    %size = arith.select %enabled, %on_size, %off_size : i64
    %reported = llvm.call @set_status_global(%message, %size) : (!llvm.ptr,i64) -> i64
    llvm.return %end : i64
  ^invalid:
    llvm.return %zero : i64
  }

  // Option commands accept horizontal whitespace without changing how
  // filename arguments are parsed by other Ex commands.
  llvm.func internal @set_option_blank(%byte: i64) -> i1 {
    %space = arith.constant 32 : i64
    %tab = arith.constant 9 : i64
    %spaced = arith.cmpi eq, %byte, %space : i64
    %tabbed = arith.cmpi eq, %byte, %tab : i64
    %blank = arith.ori %spaced, %tabbed : i1
    llvm.return %blank : i1
  }

  llvm.func internal @set_command_args(%buf: i64, %word: !llvm.ptr) -> i64 {
    %zero = arith.constant 0 : i64
    %name = llvm.ptrtoint %word : !llvm.ptr to i64
    %len = llvm.call @strlen(%name) : (i64) -> i64
    %cmp = llvm.call @str_eq_n(%buf, %name, %len) : (i64,i64,i64) -> i64
    %match = arith.cmpi ne, %cmp, %zero : i64
    cf.cond_br %match, ^delimiter, ^out(%zero : i64)
  ^delimiter:
    %byte = llvm.call @load_byte(%buf, %len) : (i64,i64) -> i64
    %blank = llvm.call @set_option_blank(%byte) : (i64) -> i1
    %eol = arith.cmpi eq, %byte, %zero : i64
    %valid = arith.ori %blank, %eol : i1
    %arg = arith.addi %buf, %len : i64
    %result = arith.select %valid, %arg, %zero : i64
    cf.br ^out(%result : i64)
  ^out(%start: i64):
    llvm.return %start : i64
  }

  llvm.func internal @set_numeric_option(%arg: i64, %suffix: i64, %query: i1) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %len = arith.subi %suffix, %arg : i64
    %shiftwidth = llvm.mlir.addressof @s_shiftwidth : !llvm.ptr
    %tabstop = llvm.mlir.addressof @s_tabstop : !llvm.ptr
    %ts = llvm.mlir.addressof @s_opt_ts : !llvm.ptr
    %is_ts = llvm.call @set_option_alias_eq(%arg, %len, %tabstop, %ts) : (i64,i64,!llvm.ptr,!llvm.ptr) -> i1
    cf.cond_br %is_ts, ^known, ^shiftwidth
  ^shiftwidth:
    %sw = llvm.mlir.addressof @s_opt_sw : !llvm.ptr
    %is_sw = llvm.call @set_option_alias_eq(%arg, %len, %shiftwidth, %sw) : (i64,i64,!llvm.ptr,!llvm.ptr) -> i1
    cf.cond_br %is_sw, ^known, ^invalid
  ^known:
    %ts_slot = llvm.mlir.addressof @g_tabstop : !llvm.ptr
    %sw_slot = llvm.mlir.addressof @g_shiftwidth : !llvm.ptr
    %slot = arith.select %is_ts, %ts_slot, %sw_slot : !llvm.ptr
    %start = arith.addi %suffix, %one : i64
    cf.cond_br %query, ^show, ^parse
  ^show:
    %word = arith.select %is_ts, %tabstop, %shiftwidth : !llvm.ptr
    %addr = llvm.ptrtoint %word : !llvm.ptr to i64
    %name_len = llvm.call @strlen(%addr) : (i64) -> i64
    %stp = llvm.mlir.addressof @g_status : !llvm.ptr
    %dst = llvm.load %stp : !llvm.ptr -> i64
    %copy = llvm.call @memcpy(%dst, %addr, %name_len) : (i64,i64,i64) -> i64
    %equal = arith.constant 61 : i64
    %separator = llvm.call @store_byte(%dst, %name_len, %equal) : (i64,i64,i64) -> i64
    %prefix = arith.addi %name_len, %one : i64
    %number = arith.addi %dst, %prefix : i64
    %current = llvm.load %slot : !llvm.ptr -> i64
    %digits = llvm.call @u64str(%current, %number) : (i64,i64) -> i64
    %query_size = arith.addi %prefix, %digits : i64
    %published = llvm.call @set_status_len(%query_size) : (i64) -> i64
    llvm.return %start : i64
  ^parse:
    %parsed = llvm.call @ex_decimal(%start) : (i64) -> !llvm.struct<(i64,i64)>
    %end = llvm.extractvalue %parsed[0] : !llvm.struct<(i64,i64)>
    %value = llvm.extractvalue %parsed[1] : !llvm.struct<(i64,i64)>
    // A zero end is overflow; an unchanged end means no digits.
    %has_value = arith.cmpi ugt, %end, %start : i64
    cf.cond_br %has_value, ^delimiter, ^invalid
  ^delimiter:
    %tail = llvm.call @load_byte(%end, %zero) : (i64,i64) -> i64
    %eol = arith.cmpi eq, %tail, %zero : i64
    %blank = llvm.call @set_option_blank(%tail) : (i64) -> i1
    %complete = arith.ori %eol, %blank : i1
    cf.cond_br %complete, ^clamp, ^invalid
  ^clamp:
    %limit = llvm.mlir.constant(16 : i64) : i64
    %low = arith.maxui %value, %one : i64
    %clamped = arith.minui %low, %limit : i64
    llvm.store %clamped, %slot : i64, !llvm.ptr
    cf.cond_br %is_ts, ^store_ts, ^store_sw
  ^store_ts:
    %invalidate = llvm.call @col_cache_invalidate() : () -> i64
    %ts_message = llvm.mlir.addressof @m_tabstop_set : !llvm.ptr
    %ts_size = llvm.mlir.constant(11 : i64) : i64
    cf.br ^status(%ts_message, %ts_size : !llvm.ptr,i64)
  ^store_sw:
    %sw_message = llvm.mlir.addressof @m_shiftwidth_set : !llvm.ptr
    %sw_size = llvm.mlir.constant(14 : i64) : i64
    cf.br ^status(%sw_message, %sw_size : !llvm.ptr,i64)
  ^status(%message: !llvm.ptr, %size: i64):
    %reported = llvm.call @set_status_global(%message, %size) : (!llvm.ptr,i64) -> i64
    llvm.return %end : i64
  ^invalid:
    llvm.return %zero : i64
  }

  // Apply operands left to right, stopping at the first invalid one.
  llvm.func internal @cmd_set(%start: i64) {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %question = arith.constant 63 : i64
    %yes = arith.constant true
    %no = arith.constant false
    %equal = llvm.mlir.constant(61 : i64) : i64
    cf.br ^operand(%start : i64)
  ^operand(%after: i64):
    %first = llvm.call @load_byte(%after, %zero) : (i64,i64) -> i64
    %sep = llvm.call @set_option_blank(%first) : (i64) -> i1
    cf.cond_br %sep, ^skip, ^start_operand
  ^skip:
    %next_operand = arith.addi %after, %one : i64
    cf.br ^operand(%next_operand : i64)
  ^start_operand:
    %empty = arith.cmpi eq, %first, %zero : i64
    cf.cond_br %empty, ^done, ^scan(%after, %after, %first : i64,i64,i64)
  ^scan(%arg: i64, %p: i64, %byte: i64):
    %assignment = arith.cmpi eq, %byte, %equal : i64
    cf.cond_br %assignment, ^number, ^boundary
  ^number:
    %number_end = llvm.call @set_numeric_option(%arg, %p, %no) : (i64,i64,i1) -> i64
    cf.br ^checked(%number_end : i64)
  ^boundary:
    %blank = llvm.call @set_option_blank(%byte) : (i64) -> i1
    %eol = arith.cmpi eq, %byte, %zero : i64
    %at_end = arith.ori %blank, %eol : i1
    cf.cond_br %at_end, ^suffix, ^advance
  ^suffix:
    %last = arith.subi %p, %one : i64
    %tail = llvm.call @load_byte(%last, %zero) : (i64,i64) -> i64
    %query = arith.cmpi eq, %tail, %question : i64
    cf.cond_br %query, ^numeric_query, ^boolean
  ^numeric_query:
    %observed = llvm.call @set_numeric_option(%arg, %last, %yes) : (i64,i64,i1) -> i64
    %is_numeric = arith.cmpi ne, %observed, %zero : i64
    cf.cond_br %is_numeric, ^checked(%observed : i64), ^boolean
  ^boolean:
    %bool_end = llvm.call @set_bool_option(%arg, %p) : (i64,i64) -> i64
    cf.br ^checked(%bool_end : i64)
  ^advance:
    %next = arith.addi %p, %one : i64
    %next_byte = llvm.call @load_byte(%next, %zero) : (i64,i64) -> i64
    cf.br ^scan(%arg, %next, %next_byte : i64,i64,i64)
  ^checked(%end: i64):
    %invalid = arith.cmpi eq, %end, %zero : i64
    cf.cond_br %invalid, ^bad, ^operand(%end : i64)
  ^bad:
    %message = llvm.mlir.addressof @m_invalid_option : !llvm.ptr
    %size = llvm.mlir.constant(14 : i64) : i64
    %reported = llvm.call @set_status_global(%message, %size) : (!llvm.ptr,i64) -> i64
    cf.br ^done
  ^done:
    llvm.return
  }

  llvm.func @run_normal_command(%buf: i64, %len: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %sp = llvm.mlir.addressof @g_macro_suppress : !llvm.ptr
    %old = llvm.load %sp : !llvm.ptr -> i64
    llvm.store %one, %sp : i64, !llvm.ptr
    %space = llvm.mlir.constant(32 : i64) : i64
    %tab = llvm.mlir.constant(9 : i64) : i64
    cf.br ^word(%z : i64)
  ^word(%i: i64):
    %more = arith.cmpi ult, %i, %len : i64
    cf.cond_br %more, ^scan, ^out(%z : i64)
  ^scan:
    %key = llvm.call @load_byte(%buf, %i) : (i64,i64) -> i64
    %spc = arith.cmpi eq, %key, %space : i64
    %ht = arith.cmpi eq, %key, %tab : i64
    %separator = arith.ori %spc, %ht : i1
    %next = arith.addi %i, %one : i64
    cf.cond_br %separator, ^operands, ^word(%next : i64)
  ^operands:
    %at = arith.addi %buf, %i : i64
    %first = llvm.call @skip_spaces(%at) : (i64) -> i64
    %offset = arith.subi %first, %buf : i64
    %inside = arith.cmpi ult, %offset, %len : i64
    cf.cond_br %inside, ^apply, ^out(%z : i64)
  ^apply:
    %remaining = arith.subi %len, %offset : i64
    // Commands in this stream can enter Ex mode and overwrite g_cmd.
    %storage = llvm.alloca %remaining x i8 : (i64) -> !llvm.ptr
    %snapshot = llvm.ptrtoint %storage : !llvm.ptr to i64
    %copied = llvm.call @memcpy(%snapshot, %first, %remaining) : (i64,i64,i64) -> i64
    %stream = llvm.call @dispatch_key_stream(%snapshot, %remaining, %z) : (i64,i64,i64) -> i64
    cf.br ^out(%stream : i64)
  ^out(%result: i64):
    llvm.store %old, %sp : i64, !llvm.ptr
    llvm.return %result : i64
  }

  llvm.mlir.global internal constant @m_ex_nul("NUL byte in Ex command") : !llvm.array<22 x i8>

  llvm.func @run_command() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c2 = llvm.mlir.constant(2 : i64) : i64
    %c47 = llvm.mlir.constant(47 : i64) : i64
    %c38 = llvm.mlir.constant(38 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    %m2 = llvm.mlir.constant(-2 : i64) : i64

    %mp = llvm.mlir.addressof @g_mode : !llvm.ptr
    llvm.store %c0, %mp : i64, !llvm.ptr
    %bp = llvm.mlir.addressof @g_cmd : !llvm.ptr
    %buf0 = llvm.load %bp : !llvm.ptr -> i64
    // Ex parsers consume C strings, but a bracketed paste is length-delimited.
    // Do not execute the prefix of a command containing an embedded NUL.
    %cmd_lenp = llvm.mlir.addressof @g_cmd_len : !llvm.ptr
    %cmd_bytes = llvm.load %cmd_lenp : !llvm.ptr -> i64
    %first_nul = llvm.call @scan_byte_to(%buf0, %c0, %cmd_bytes, %c0) : (i64,i64,i64,i64) -> i64
    %whole_command = arith.cmpi eq, %first_nul, %cmd_bytes : i64
    cf.cond_br %whole_command, ^trim_ex_command, ^reject_ex_nul
  ^reject_ex_nul:
    %nul_message = llvm.mlir.addressof @m_ex_nul : !llvm.ptr
    %nul_message_len = arith.constant 22 : i64
    %nul_status = llvm.call @set_status_global(%nul_message, %nul_message_len) : (!llvm.ptr,i64) -> i64
    llvm.return %c0 : i64
  ^trim_ex_command:
    %buf = llvm.call @skip_spaces(%buf0) : (i64) -> i64
    %ex_prefix = arith.subi %buf, %buf0 : i64
    %clen = arith.subi %cmd_bytes, %ex_prefix : i64
    %empty = arith.cmpi eq, %clen, %c0 : i64
    cf.cond_br %empty, ^retok, ^chk_range_prefix

  ^chk_range_prefix:
    %has_range = llvm.call @ex_has_range(%buf) : (i64) -> i1
    cf.cond_br %has_range, ^counted_qf, ^chk_sub_bare
  ^counted_qf:
    %with_count = arith.constant true
    %qf_counted = llvm.call @qf_command(%buf, %with_count) : (i64,i1) -> i1
    cf.cond_br %qf_counted, ^retok, ^tab_addressed
  ^tab_addressed:
    %tab_prefix_info = llvm.call @ex_tab_prefix(%buf) : (i64) -> !llvm.struct<(i64,i64)>
    %tab_prefix_cmd = llvm.extractvalue %tab_prefix_info[0] : !llvm.struct<(i64,i64)>
    %tab_prefix_num = llvm.extractvalue %tab_prefix_info[1] : !llvm.struct<(i64,i64)>
    %tab_prefix_valid = arith.cmpi ne, %tab_prefix_cmd, %c0 : i64
    cf.cond_br %tab_prefix_valid, ^chk_tabnext(%tab_prefix_cmd, %tab_prefix_num : i64,i64), ^range_dispatch
  ^range_dispatch:
    %range = llvm.call @parse_range(%buf) : (i64) -> !llvm.struct<(i64,i64,i64,i1)>
    %range_cmd = llvm.extractvalue %range[0] : !llvm.struct<(i64,i64,i64,i1)>
    %range_first = llvm.extractvalue %range[1] : !llvm.struct<(i64,i64,i64,i1)>
    %address = llvm.extractvalue %range[2] : !llvm.struct<(i64,i64,i64,i1)>
    %range_multi = llvm.extractvalue %range[3] : !llvm.struct<(i64,i64,i64,i1)>
    %range_last = arith.maxui %address, %c1 : i64
    %invalid_range = arith.cmpi eq, %range_cmd, %c0 : i64
    cf.cond_br %invalid_range, ^range_invalid, ^range_action
  ^range_invalid:
    %range_msg = llvm.mlir.addressof @m_invalid_ex_range : !llvm.ptr
    %range_len = llvm.mlir.constant(18 : i64) : i64
    %range_status = llvm.call @set_status_global(%range_msg, %range_len) : (!llvm.ptr,i64) -> i64
    llvm.return %m1 : i64
  ^range_action:
    %range_byte = llvm.call @load_byte(%range_cmd, %c0) : (i64,i64) -> i64
    %read_key = llvm.mlir.constant(114 : i64) : i64
    %maybe_read = arith.cmpi eq, %range_byte, %read_key : i64
    cf.cond_br %maybe_read, ^addressed_read, ^raction(%range_cmd, %range_byte : i64,i64)
  ^addressed_read:
    %read_ranged = llvm.call @ex_read_command(%range_cmd, %address) : (i64,i64) -> i1
    cf.cond_br %read_ranged, ^retok, ^bad
  ^raction(%cmdp: i64, %ch: i64):
    %chz = arith.cmpi eq, %ch, %c0 : i64
    cf.cond_br %chz, ^r_goto, ^r_chk_s
  ^r_goto:
    %gl1 = llvm.call @ex_goto_line(%range_last) : (i64) -> i64
    llvm.return %c0 : i64
  ^r_chk_s:
    %c115 = llvm.mlir.constant(115 : i64) : i64
    %iss = arith.cmpi eq, %ch, %c115 : i64
    cf.cond_br %iss, ^r_sub_or_sort(%cmdp : i64), ^r_chk_amp
  ^r_sub_or_sort(%cp_s: i64):
    %s_sort = llvm.mlir.addressof @xc_sort : !llvm.ptr
    %is_sort = llvm.call @cmd_word_eq(%cp_s, %s_sort) : (i64, !llvm.ptr) -> i64
    %bsort = arith.cmpi ne, %is_sort, %c0 : i64
    cf.cond_br %bsort, ^r_sort, ^sub_dispatch(%cp_s, %range_first, %range_last : i64,i64,i64)
  ^r_sort:
    %sorted_range = llvm.call @ex_sort(%cp_s, %range_first, %range_last) : (i64,i64,i64) -> i64
    llvm.return %sorted_range : i64
  ^r_chk_amp:
    %r_amp = arith.cmpi eq, %ch, %c38 : i64
    cf.cond_br %r_amp, ^sub_dispatch(%cmdp, %range_first, %range_last : i64,i64,i64), ^r_chk_dyj(%cmdp, %ch : i64,i64)
  ^r_chk_dyj(%cp_d: i64, %ch2: i64):
    %c103 = llvm.mlir.constant(103 : i64) : i64
    %c118 = llvm.mlir.constant(118 : i64) : i64
    %del_short = llvm.mlir.addressof @xc_d : !llvm.ptr
    %del_long = llvm.mlir.addressof @xc_delete : !llvm.ptr
    %isd = llvm.call @cmd_simple_eq(%cp_d, %del_short, %del_long) : (i64,!llvm.ptr,!llvm.ptr) -> i1
    cf.cond_br %isd, ^r_del(%range_first, %range_last : i64,i64), ^r_chky(%cp_d, %ch2, %range_first, %range_last : i64,i64,i64,i64)
  ^r_del(%df: i64, %dl: i64):
    %rd = llvm.call @ex_range_op(%df, %dl, %c1) : (i64, i64, i64) -> i64
    llvm.return %c0 : i64
  ^r_chky(%cp_y: i64, %ch3: i64, %yf: i64, %yl: i64):
    %yank_short = llvm.mlir.addressof @xc_y : !llvm.ptr
    %yank_long = llvm.mlir.addressof @xc_yank : !llvm.ptr
    %isy = llvm.call @cmd_simple_eq(%cp_y, %yank_short, %yank_long) : (i64,!llvm.ptr,!llvm.ptr) -> i1
    cf.cond_br %isy, ^r_yank(%yf, %yl : i64, i64), ^r_chkj(%cp_y, %ch3, %yf, %yl : i64, i64, i64, i64)
  ^r_yank(%yf2: i64, %yl2: i64):
    %ry = llvm.call @ex_range_op(%yf2, %yl2, %c2) : (i64, i64, i64) -> i64
    llvm.return %c0 : i64
  ^r_chkj(%cp_j: i64, %ch4: i64, %jf: i64, %jl: i64):
    %ranged_join = llvm.call @ex_join_command(%cp_j, %jf, %jl, %range_multi) : (i64,i64,i64,i1) -> i64
    %ranged_is_join = arith.cmpi ne, %ranged_join, %c0 : i64
    cf.cond_br %ranged_is_join, ^join_done(%ranged_join : i64), ^r_chkgv(%cp_j, %ch4 : i64, i64)
  ^r_chkgv(%cp_g: i64, %ch5: i64):
    %isg = arith.cmpi eq, %ch5, %c103 : i64
    %isv = arith.cmpi eq, %ch5, %c118 : i64
    %isgv = arith.ori %isg, %isv : i1
    cf.cond_br %isgv, ^r_global(%isv : i1), ^bad
  ^r_global(%range_inv: i1):
    %range_limit = arith.addi %buf, %clen : i64
    %rg = llvm.call @ex_global(%cp_g, %range_limit, %range_first, %range_last, %range_inv) : (i64,i64,i64,i64,i1) -> i64
    llvm.return %rg : i64

  ^chk_sub_bare:
    %b0 = llvm.call @load_byte(%buf, %c0) : (i64,i64) -> i64
    %c115b = llvm.mlir.constant(115 : i64) : i64
    %bare_s = arith.cmpi eq, %b0, %c115b : i64
    %bare_amp = arith.cmpi eq, %b0, %c38 : i64
    %bare_sub = arith.ori %bare_s, %bare_amp : i1
    cf.cond_br %bare_sub, ^sub_dispatch(%buf, %c0, %c0 : i64,i64,i64), ^chk_gv_bare
  ^chk_gv_bare:
    %b1 = llvm.call @load_byte(%buf, %c1) : (i64,i64) -> i64
    %c103b = llvm.mlir.constant(103 : i64) : i64
    %s_slash = arith.cmpi eq, %b1, %c47 : i64
    %c118b = llvm.mlir.constant(118 : i64) : i64
    %b0_g = arith.cmpi eq, %b0, %c103b : i64
    %b0_v = arith.cmpi eq, %b0, %c118b : i64
    %gv1 = arith.ori %b0_g, %b0_v : i1
    %baregv = arith.andi %gv1, %s_slash : i1
    cf.cond_br %baregv, ^doglobal(%b0_v : i1), ^chk_words

  ^sub_dispatch(%s_cmd: i64, %sub_first: i64, %sub_last: i64):
    %is_bare = arith.cmpi eq, %sub_first, %c0 : i64
    %sub_key = llvm.call @load_byte(%s_cmd, %c0) : (i64,i64) -> i64
    %amp = arith.cmpi eq, %sub_key, %c38 : i64
    %short_arg = arith.addi %s_cmd, %c1 : i64
    cf.cond_br %amp, ^sub_range(%short_arg : i64), ^sub_name
  ^sub_name:
    %short_byte = llvm.call @load_byte(%short_arg, %c0) : (i64,i64) -> i64
    %u = arith.constant 117 : i64
    %long_prefix = arith.cmpi eq, %short_byte, %u : i64
    cf.cond_br %long_prefix, ^sub_long, ^sub_boundary(%short_arg, %short_byte : i64,i64)
  ^sub_long:
    %long_word = llvm.mlir.addressof @cmd_sub : !llvm.ptr
    %long_name = llvm.ptrtoint %long_word : !llvm.ptr to i64
    %long_len = llvm.call @strlen(%long_name) : (i64) -> i64
    %long_eq = llvm.call @str_eq_n(%s_cmd, %long_name, %long_len) : (i64,i64,i64) -> i64
    %long_sub = arith.cmpi ne, %long_eq, %c0 : i64
    cf.cond_br %long_sub, ^sub_long_delim, ^sub_unknown
  ^sub_long_delim:
    %long_arg = arith.addi %s_cmd, %long_len : i64
    %long_byte = llvm.call @load_byte(%long_arg, %c0) : (i64,i64) -> i64
    cf.br ^sub_boundary(%long_arg, %long_byte : i64,i64)
  ^sub_boundary(%candidate_arg: i64, %candidate_byte: i64):
    %sub_delimiter = llvm.call @sub_is_delimiter(%candidate_byte) : (i64) -> i1
    %sub_end_byte = arith.cmpi eq, %candidate_byte, %c0 : i64
    %sub_space = arith.cmpi eq, %candidate_byte, %c32 : i64
    %digit_zero = arith.constant 48 : i64
    %digit_count = arith.constant 10 : i64
    %digit_value = arith.subi %candidate_byte, %digit_zero : i64
    %sub_count = arith.cmpi ult, %digit_value, %digit_count : i64
    %sub_suffix = arith.ori %sub_delimiter, %sub_count : i1
    %sub_separated = arith.ori %sub_end_byte, %sub_space : i1
    %sub_form = arith.ori %sub_separated, %sub_suffix : i1
    cf.cond_br %sub_form, ^sub_range(%candidate_arg : i64), ^sub_unknown
  ^sub_unknown:
    cf.cond_br %is_bare, ^chk_words, ^bad
  ^sub_range(%sub_arg: i64):
    cf.cond_br %is_bare, ^sub_current, ^dosub(%sub_first, %sub_last : i64,i64)
  ^sub_current:
    %sub_cursorp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %sub_cursor = llvm.load %sub_cursorp : !llvm.ptr -> i64
    %sub_row = llvm.call @current_line(%sub_cursor) : (i64) -> i64
    %sub_base = arith.addi %sub_row, %c1 : i64
    %sub_lines = llvm.call @real_line_count() : () -> i64
    %sub_line = arith.minui %sub_base, %sub_lines : i64
    cf.br ^dosub(%sub_line, %sub_line : i64,i64)
  ^dosub(%sub_from: i64, %sub_to: i64):
    %sub_end = arith.addi %buf, %clen : i64
    %sr2 = llvm.call @substitute(%sub_arg, %sub_end, %sub_from, %sub_to, %amp) : (i64,i64,i64,i64,i1) -> i64
    llvm.return %sr2 : i64
  ^dosort:
    %sort_count = llvm.call @line_count_now() : () -> i64
    %srt = llvm.call @ex_sort(%buf, %c1, %sort_count) : (i64,i64,i64) -> i64
    llvm.return %srt : i64
  ^doglobal(%inv: i1):
    %global_end = arith.addi %buf, %clen : i64
    %global_lines = llvm.call @line_count_now() : () -> i64
    %gr = llvm.call @ex_global(%buf, %global_end, %c1, %global_lines, %inv) : (i64,i64,i64,i64,i1) -> i64
    llvm.return %gr : i64

  // --- Named Ex commands (exact word matching!) ---
  ^chk_words:
    // :q / :quit / :q! / :quit!
    %wq1 = llvm.mlir.addressof @cmd_q : !llvm.ptr
    %wq2 = llvm.mlir.addressof @xc_quit : !llvm.ptr
    %qkind = llvm.call @cmd_plain_kind(%buf, %wq1, %wq2) : (i64,!llvm.ptr,!llvm.ptr) -> i64
    %bq = arith.cmpi ne, %qkind, %c0 : i64
    cf.cond_br %bq, ^do_quit, ^chk_qa
  ^do_quit:
    %qb = arith.subi %qkind, %c1 : i64
    %qr = llvm.call @ex_quit(%qb) : (i64) -> i64
    llvm.return %c0 : i64

  ^chk_qa:
    %wqa1 = llvm.mlir.addressof @xc_qa : !llvm.ptr
    %wqa2 = llvm.mlir.addressof @xc_qall : !llvm.ptr
    %qakind = llvm.call @cmd_plain_kind(%buf, %wqa1, %wqa2) : (i64,!llvm.ptr,!llvm.ptr) -> i64
    %bqa = arith.cmpi ne, %qakind, %c0 : i64
    cf.cond_br %bqa, ^do_qa, ^chk_wqa
  ^do_qa:
    %qab = arith.subi %qakind, %c1 : i64
    %qar = llvm.call @ex_qall(%qab) : (i64) -> i64
    llvm.return %c0 : i64

  ^chk_wqa:
    %wwqa1 = llvm.mlir.addressof @xc_wqa : !llvm.ptr
    %wwqa2 = llvm.mlir.addressof @xc_wqall : !llvm.ptr
    %wwqa3 = llvm.mlir.addressof @xc_xa : !llvm.ptr
    %wwqa4 = llvm.mlir.addressof @xc_xall : !llvm.ptr
    %mwqa1 = llvm.call @cmd_plain_kind(%buf, %wwqa1, %wwqa2) : (i64, !llvm.ptr, !llvm.ptr) -> i64
    %mwqa2 = llvm.call @cmd_plain_kind(%buf, %wwqa3, %wwqa4) : (i64, !llvm.ptr, !llvm.ptr) -> i64
    %twqa3 = arith.ori %mwqa1, %mwqa2 : i64
    %bwqa = arith.cmpi ne, %twqa3, %c0 : i64
    cf.cond_br %bwqa, ^do_wqa, ^chk_wa
  ^do_wqa:
    %force_all_quit = arith.cmpi eq, %twqa3, %c2 : i64
    %wa1 = llvm.call @buf_write_all(%force_all_quit) : (i1) -> i64
    %saved_all = arith.cmpi ne, %wa1, %c0 : i64
    cf.cond_br %saved_all, ^quit_all_written, ^write_all_failed
  ^quit_all_written:
    %qa1 = llvm.call @ex_qall(%c0) : (i64) -> i64
    llvm.return %qa1 : i64
  ^write_all_failed:
    llvm.return %m1 : i64

  ^chk_wa:
    %wwa1 = llvm.mlir.addressof @xc_wa : !llvm.ptr
    %wwa2 = llvm.mlir.addressof @xc_wall : !llvm.ptr
    %mwa = llvm.call @cmd_plain_kind(%buf, %wwa1, %wwa2) : (i64, !llvm.ptr, !llvm.ptr) -> i64
    %bwa = arith.cmpi ne, %mwa, %c0 : i64
    cf.cond_br %bwa, ^do_wa, ^chk_wq
  ^do_wa:
    %force_all_write = arith.cmpi eq, %mwa, %c2 : i64
    %war = llvm.call @buf_write_all(%force_all_write) : (i1) -> i64
    %wall_saved = arith.cmpi ne, %war, %c0 : i64
    %wall_status = arith.select %wall_saved, %c0, %m1 : i64
    llvm.return %wall_status : i64

  ^chk_wq:
    %wwq1 = llvm.mlir.addressof @xc_wq : !llvm.ptr
    %wwq2 = llvm.mlir.addressof @xc_x : !llvm.ptr
    %wwq3 = llvm.mlir.addressof @xc_xit : !llvm.ptr
    %wwq4 = llvm.mlir.addressof @xc_exit : !llvm.ptr
    %mwq_a = llvm.call @cmd_plain_kind(%buf, %wwq1, %wwq2) : (i64, !llvm.ptr, !llvm.ptr) -> i64
    %mwq_b = llvm.call @cmd_plain_kind(%buf, %wwq3, %wwq4) : (i64, !llvm.ptr, !llvm.ptr) -> i64
    %twq3 = arith.ori %mwq_a, %mwq_b : i64
    %bwq = arith.cmpi ne, %twq3, %c0 : i64
    cf.cond_br %bwq, ^do_wq, ^chk_w
  ^do_wq:
    %mwq1 = llvm.call @cmd_word_eq(%buf, %wwq1) : (i64, !llvm.ptr) -> i64
    %always_write = arith.cmpi ne, %mwq1, %c0 : i64
    %force_write_quit = arith.cmpi eq, %twq3, %c2 : i64
    %wsr = llvm.call @ex_write_quit(%always_write, %force_write_quit) : (i1,i1) -> i64
    llvm.return %wsr : i64

  ^chk_w:
    %ww1 = llvm.mlir.addressof @cmd_w : !llvm.ptr
    %ww2 = llvm.mlir.addressof @xc_write : !llvm.ptr
    %ww3 = llvm.mlir.addressof @xc_sav : !llvm.ptr
    %ww4 = llvm.mlir.addressof @xc_saveas : !llvm.ptr
    %mw1 = llvm.call @cmd_word_eq(%buf, %ww1) : (i64, !llvm.ptr) -> i64
    %mw2 = llvm.call @cmd_word_eq(%buf, %ww2) : (i64, !llvm.ptr) -> i64
    %mw3 = llvm.call @cmd_word_eq(%buf, %ww3) : (i64, !llvm.ptr) -> i64
    %mw4 = llvm.call @cmd_word_eq(%buf, %ww4) : (i64, !llvm.ptr) -> i64
    %bw1 = arith.cmpi ne, %mw1, %c0 : i64
    %bw2 = arith.cmpi ne, %mw2, %c0 : i64
    %bw3 = arith.cmpi ne, %mw3, %c0 : i64
    %bw4 = arith.cmpi ne, %mw4, %c0 : i64
    %bwa1 = arith.ori %bw1, %bw2 : i1
    %bwa2 = arith.ori %bw3, %bw4 : i1
    %bw = arith.ori %bwa1, %bwa2 : i1
    cf.cond_br %bw, ^do_w(%bw1, %bw2, %bw3, %bwa2 : i1, i1, i1, i1), ^chk_e
  ^do_w(%sw1: i1, %sw2: i1, %sw3: i1, %rename: i1):
    %wp1 = arith.select %sw1, %ww1, %ww4 : !llvm.ptr
    %wp2 = arith.select %sw2, %ww2, %wp1 : !llvm.ptr
    %wp3 = arith.select %sw3, %ww3, %wp2 : !llvm.ptr
    %warg = llvm.call @cmd_word_arg(%buf, %wp3) : (i64, !llvm.ptr) -> i64
    %wa0 = llvm.call @load_byte(%warg, %c0) : (i64, i64) -> i64
    %whas = arith.cmpi ne, %wa0, %c0 : i64
    %wbang = llvm.call @cmd_word_bang(%buf, %wp3) : (i64, !llvm.ptr) -> i64
    %wforce = arith.cmpi ne, %wbang, %c0 : i64
    cf.cond_br %whas, ^wexplicit, ^wcheckname
  ^wexplicit:
    %out_file = llvm.call @save_file_as(%warg, %rename, %wforce) : (i64, i1, i1) -> i64
    cf.br ^wsaved(%out_file : i64)
  ^wcheckname:
    cf.cond_br %rename, ^wmissing, ^wsave
  ^wmissing:
    %mname = llvm.mlir.addressof @m_no_name : !llvm.ptr
    %mlen = llvm.mlir.constant(29 : i64) : i64
    %nstatus = llvm.call @set_status_global(%mname, %mlen) : (!llvm.ptr, i64) -> i64
    llvm.return %m1 : i64
  ^wsave:
    %sv = llvm.call @save_file(%wforce) : (i1) -> i64
    cf.br ^wsaved(%sv : i64)
  ^wsaved(%result: i64):
    %write_status = llvm.call @ex_write_status(%result) : (i64) -> i64
    %bsv = llvm.call @buf_save_active() : () -> i64
    llvm.return %write_status : i64

  ^chk_e:
    %we1 = llvm.mlir.addressof @cmd_e : !llvm.ptr
    %we2 = llvm.mlir.addressof @cmd_edit : !llvm.ptr
    %me1 = llvm.call @cmd_word_eq(%buf, %we1) : (i64, !llvm.ptr) -> i64
    %me2 = llvm.call @cmd_word_eq(%buf, %we2) : (i64, !llvm.ptr) -> i64
    %be1 = arith.cmpi ne, %me1, %c0 : i64
    %be2 = arith.cmpi ne, %me2, %c0 : i64
    %be = arith.ori %be1, %be2 : i1
    cf.cond_br %be, ^do_e(%be1 : i1), ^chk_enew
  ^do_e(%shorte: i1):
    %ew = arith.select %shorte, %we1, %we2 : !llvm.ptr
    %ebang = llvm.call @cmd_word_bang(%buf, %ew) : (i64, !llvm.ptr) -> i64
    %earg = llvm.call @cmd_word_arg(%buf, %ew) : (i64, !llvm.ptr) -> i64
    %ea0 = llvm.call @load_byte(%earg, %c0) : (i64, i64) -> i64
    %eempty = arith.cmpi eq, %ea0, %c0 : i64
    cf.cond_br %eempty, ^ereload(%ebang : i64), ^eopen(%earg, %ebang : i64, i64)
  ^ereload(%eb0: i64):
    %lf0 = llvm.call @reload_document(%eb0) : (i64) -> i64
    llvm.return %lf0 : i64
  ^eopen(%epath: i64, %eb1: i64):
    %cane = llvm.call @buf_can_abandon(%eb1) : (i64) -> i64
    %oke = arith.cmpi ne, %cane, %c0 : i64
    cf.cond_br %oke, ^doopen, ^dirtyerror
  ^doopen:
    %active_p = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %active = llvm.load %active_p : !llvm.ptr -> i64
    %unrestricted = arith.constant false
    %bo = llvm.call @buf_open_path(%epath, %unrestricted, %unrestricted) : (i64,i1,i1) -> i64
    %same_file = arith.cmpi eq, %bo, %active : i64
    cf.cond_br %same_file, ^ereload(%eb1 : i64), ^open_done
  ^open_done:
    %open_status = arith.minsi %bo, %c0 : i64
    llvm.return %open_status : i64

  ^chk_enew:
    %wen = llvm.mlir.addressof @xc_enew : !llvm.ptr
    %men = llvm.call @cmd_plain_kind(%buf, %wen, %wen) : (i64,!llvm.ptr,!llvm.ptr) -> i64
    %ben = arith.cmpi ne, %men, %c0 : i64
    cf.cond_br %ben, ^do_enew, ^chk_ls
  ^do_enew:
    %enb = arith.subi %men, %c1 : i64
    %enr = llvm.call @buf_enew(%enb) : (i64) -> i64
    llvm.return %c0 : i64

  // --- Buffer commands: :ls, :b, :bn, :bp, :bf, :bl, :bd ---
  ^chk_ls:
    %wls1 = llvm.mlir.addressof @xc_ls : !llvm.ptr
    %wls2 = llvm.mlir.addressof @xc_buffers : !llvm.ptr
    %wls3 = llvm.mlir.addressof @xc_files : !llvm.ptr
    %mls1 = llvm.call @cmd_word_eq(%buf, %wls1) : (i64, !llvm.ptr) -> i64
    %mls2 = llvm.call @cmd_word_eq(%buf, %wls2) : (i64, !llvm.ptr) -> i64
    %mls3 = llvm.call @cmd_word_eq(%buf, %wls3) : (i64, !llvm.ptr) -> i64
    %tls1 = arith.ori %mls1, %mls2 : i64
    %tls2 = arith.ori %tls1, %mls3 : i64
    %bls = arith.cmpi ne, %tls2, %c0 : i64
    cf.cond_br %bls, ^do_ls, ^chk_bn
  ^do_ls:
    %lsr = llvm.call @buf_list_show() : () -> i64
    llvm.return %c0 : i64

  ^chk_bn:
    %wbn1 = llvm.mlir.addressof @xc_bn : !llvm.ptr
    %wbn2 = llvm.mlir.addressof @xc_bnext : !llvm.ptr
    %mbn1 = llvm.call @cmd_word_eq(%buf, %wbn1) : (i64, !llvm.ptr) -> i64
    %mbn2 = llvm.call @cmd_word_eq(%buf, %wbn2) : (i64, !llvm.ptr) -> i64
    %bbn1 = arith.cmpi ne, %mbn1, %c0 : i64
    %bbn2 = arith.cmpi ne, %mbn2, %c0 : i64
    %bbn = arith.ori %bbn1, %bbn2 : i1
    cf.cond_br %bbn, ^do_bn(%bbn1 : i1), ^chk_bp
  ^do_bn(%sbn: i1):
    %bnw = arith.select %sbn, %wbn1, %wbn2 : !llvm.ptr
    %bnb = llvm.call @cmd_word_bang(%buf, %bnw) : (i64, !llvm.ptr) -> i64
    %bnr = llvm.call @buf_cycle(%c1, %bnb) : (i64, i64) -> i64
    llvm.return %c0 : i64

  ^chk_bp:
    %wbp1 = llvm.mlir.addressof @xc_bp : !llvm.ptr
    %wbp2 = llvm.mlir.addressof @xc_bprev : !llvm.ptr
    %wbp3 = llvm.mlir.addressof @xc_bprevious : !llvm.ptr
    %mbp1 = llvm.call @cmd_word_eq(%buf, %wbp1) : (i64, !llvm.ptr) -> i64
    %mbp2 = llvm.call @cmd_word_eq(%buf, %wbp2) : (i64, !llvm.ptr) -> i64
    %mbp3 = llvm.call @cmd_word_eq(%buf, %wbp3) : (i64, !llvm.ptr) -> i64
    %bbp1 = arith.cmpi ne, %mbp1, %c0 : i64
    %bbp2 = arith.cmpi ne, %mbp2, %c0 : i64
    %bbp3 = arith.cmpi ne, %mbp3, %c0 : i64
    %bbpa = arith.ori %bbp1, %bbp2 : i1
    %bbp = arith.ori %bbpa, %bbp3 : i1
    cf.cond_br %bbp, ^do_bp(%bbp1, %bbp2 : i1, i1), ^chk_bf
  ^do_bp(%sbp1: i1, %sbp2: i1):
    %bpw1 = arith.select %sbp1, %wbp1, %wbp3 : !llvm.ptr
    %bpw = arith.select %sbp2, %wbp2, %bpw1 : !llvm.ptr
    %bpb = llvm.call @cmd_word_bang(%buf, %bpw) : (i64, !llvm.ptr) -> i64
    %bpr = llvm.call @buf_cycle(%m1, %bpb) : (i64, i64) -> i64
    llvm.return %c0 : i64

  ^chk_bf:
    %wbf1 = llvm.mlir.addressof @xc_bf : !llvm.ptr
    %wbf2 = llvm.mlir.addressof @xc_bfirst : !llvm.ptr
    %first_kind = llvm.call @cmd_plain_kind(%buf, %wbf1, %wbf2) : (i64,!llvm.ptr,!llvm.ptr) -> i64
    %first_match = arith.cmpi ne, %first_kind, %c0 : i64
    cf.cond_br %first_match, ^do_buf_end(%c2, %first_kind : i64,i64), ^chk_bl

  ^chk_bl:
    %wbl1 = llvm.mlir.addressof @xc_bl : !llvm.ptr
    %wbl2 = llvm.mlir.addressof @xc_blast : !llvm.ptr
    %last_kind = llvm.call @cmd_plain_kind(%buf, %wbl1, %wbl2) : (i64,!llvm.ptr,!llvm.ptr) -> i64
    %last_match = arith.cmpi ne, %last_kind, %c0 : i64
    cf.cond_br %last_match, ^do_buf_end(%m2, %last_kind : i64,i64), ^chk_bd
  ^do_buf_end(%end_dir: i64, %end_kind: i64):
    %end_force = arith.subi %end_kind, %c1 : i64
    %end_buf = llvm.call @buf_cycle(%end_dir, %end_force) : (i64,i64) -> i64
    llvm.return %c0 : i64

  ^chk_bd:
    %wbd1 = llvm.mlir.addressof @xc_bd : !llvm.ptr
    %wbd2 = llvm.mlir.addressof @xc_bdelete : !llvm.ptr
    %wbd3 = llvm.mlir.addressof @xc_bw : !llvm.ptr
    %wbd4 = llvm.mlir.addressof @xc_bwipeout : !llvm.ptr
    %mbd1 = llvm.call @cmd_word_eq(%buf, %wbd1) : (i64, !llvm.ptr) -> i64
    %mbd2 = llvm.call @cmd_word_eq(%buf, %wbd2) : (i64, !llvm.ptr) -> i64
    %mbd3 = llvm.call @cmd_word_eq(%buf, %wbd3) : (i64, !llvm.ptr) -> i64
    %mbd4 = llvm.call @cmd_word_eq(%buf, %wbd4) : (i64, !llvm.ptr) -> i64
    %bbd1 = arith.cmpi ne, %mbd1, %c0 : i64
    %bbd2 = arith.cmpi ne, %mbd2, %c0 : i64
    %bbd3 = arith.cmpi ne, %mbd3, %c0 : i64
    %bbd4 = arith.cmpi ne, %mbd4, %c0 : i64
    %bbda = arith.ori %bbd1, %bbd2 : i1
    %bbdb = arith.ori %bbd3, %bbd4 : i1
    %bbd = arith.ori %bbda, %bbdb : i1
    cf.cond_br %bbd, ^do_bd(%bbd1, %bbd2, %bbd3 : i1, i1, i1), ^chk_b
  ^do_bd(%sbd1: i1, %sbd2: i1, %sbd3: i1):
    %bdw1 = arith.select %sbd1, %wbd1, %wbd4 : !llvm.ptr
    %bdw2 = arith.select %sbd2, %wbd2, %bdw1 : !llvm.ptr
    %bdw = arith.select %sbd3, %wbd3, %bdw2 : !llvm.ptr
    %bdb = llvm.call @cmd_word_bang(%buf, %bdw) : (i64, !llvm.ptr) -> i64
    %bdarg = llvm.call @cmd_word_arg(%buf, %bdw) : (i64, !llvm.ptr) -> i64
    %bda0 = llvm.call @load_byte(%bdarg, %c0) : (i64, i64) -> i64
    %bdempty = arith.cmpi eq, %bda0, %c0 : i64
    cf.cond_br %bdempty, ^bdcur(%bdb : i64), ^bdnr(%bdarg, %bdb : i64, i64)
  ^bdcur(%bf0: i64):
    %bdr0 = llvm.call @buf_delete(%m1, %bf0) : (i64, i64) -> i64
    llvm.return %c0 : i64
  ^bdnr(%ba: i64, %bf1: i64):
    %nr = llvm.call @cmd_positive_number(%ba) : (i64) -> i64
    %valid_bd = arith.cmpi ne, %nr, %c0 : i64
    cf.cond_br %valid_bd, ^bd_find, ^bad
  ^bd_find:
    %sl = llvm.call @buf_find_by_nr(%nr) : (i64) -> i64
    %bd_found = arith.cmpi sge, %sl, %c0 : i64
    cf.cond_br %bd_found, ^bd_target, ^bd_missing
  ^bd_target:
    %bdr1 = llvm.call @buf_delete(%sl, %bf1) : (i64, i64) -> i64
    llvm.return %c0 : i64
  ^bd_missing:
    %bd_msg = llvm.mlir.addressof @m_buf_not_found : !llvm.ptr
    %bd_msglen = llvm.mlir.constant(16 : i64) : i64
    %bd_status = llvm.call @set_status_global(%bd_msg, %bd_msglen) : (!llvm.ptr,i64) -> i64
    llvm.return %c0 : i64

  ^chk_b:
    %wb1 = llvm.mlir.addressof @xc_b : !llvm.ptr
    %wb2 = llvm.mlir.addressof @xc_buffer : !llvm.ptr
    %mb1 = llvm.call @cmd_word_eq(%buf, %wb1) : (i64, !llvm.ptr) -> i64
    %mb2 = llvm.call @cmd_word_eq(%buf, %wb2) : (i64, !llvm.ptr) -> i64
    %bb1 = arith.cmpi ne, %mb1, %c0 : i64
    %bb2 = arith.cmpi ne, %mb2, %c0 : i64
    %bb = arith.ori %bb1, %bb2 : i1
    cf.cond_br %bb, ^do_b(%bb1 : i1), ^chk_splits
  ^do_b(%sb: i1):
    %bword = arith.select %sb, %wb1, %wb2 : !llvm.ptr
    %bbang = llvm.call @cmd_word_bang(%buf, %bword) : (i64, !llvm.ptr) -> i64
    %barg = llvm.call @cmd_word_arg(%buf, %bword) : (i64, !llvm.ptr) -> i64
    %br = llvm.call @buf_cmd_switch(%barg, %bbang) : (i64, i64) -> i64
    llvm.return %c0 : i64

  // --- Splits & windows ---
  ^chk_splits:
    %wsp1 = llvm.mlir.addressof @cmd_split : !llvm.ptr
    %wsp2 = llvm.mlir.addressof @xc_sp : !llvm.ptr
    %msp1 = llvm.call @cmd_word_eq(%buf, %wsp1) : (i64, !llvm.ptr) -> i64
    %msp2 = llvm.call @cmd_word_eq(%buf, %wsp2) : (i64, !llvm.ptr) -> i64
    %bsp1 = arith.cmpi ne, %msp1, %c0 : i64
    %bsp2 = arith.cmpi ne, %msp2, %c0 : i64
    %bsp = arith.ori %bsp1, %bsp2 : i1
    cf.cond_br %bsp, ^do_hsplit(%bsp1 : i1), ^chk_vsplit
  ^do_hsplit(%fullsp: i1):
    %spw = arith.select %fullsp, %wsp1, %wsp2 : !llvm.ptr
    %sparg = llvm.call @cmd_word_arg(%buf, %spw) : (i64, !llvm.ptr) -> i64
    %spa0 = llvm.call @load_byte(%sparg, %c0) : (i64, i64) -> i64
    %spptr = arith.select %fullsp, %sparg, %sparg : i64
    %has_spa = arith.cmpi ne, %spa0, %c0 : i64
    %path_h = arith.select %has_spa, %sparg, %c0 : i64
    %rh = llvm.call @win_split(%c2, %path_h, %c0) : (i64, i64, i64) -> i64
    llvm.return %c0 : i64

  ^chk_vsplit:
    %wvs1 = llvm.mlir.addressof @cmd_vsplit : !llvm.ptr
    %wvs2 = llvm.mlir.addressof @xc_vs : !llvm.ptr
    %wvs3 = llvm.mlir.addressof @xc_vsp : !llvm.ptr
    %mvs1 = llvm.call @cmd_word_eq(%buf, %wvs1) : (i64, !llvm.ptr) -> i64
    %mvs2 = llvm.call @cmd_word_eq(%buf, %wvs2) : (i64, !llvm.ptr) -> i64
    %mvs3 = llvm.call @cmd_word_eq(%buf, %wvs3) : (i64, !llvm.ptr) -> i64
    %bvs1 = arith.cmpi ne, %mvs1, %c0 : i64
    %bvs2 = arith.cmpi ne, %mvs2, %c0 : i64
    %bvs3 = arith.cmpi ne, %mvs3, %c0 : i64
    %bvsa = arith.ori %bvs1, %bvs2 : i1
    %bvs = arith.ori %bvsa, %bvs3 : i1
    cf.cond_br %bvs, ^do_vsplit(%bvs1, %bvs2 : i1, i1), ^chk_new
  ^do_vsplit(%fv1: i1, %fv2: i1):
    %vsw1 = arith.select %fv1, %wvs1, %wvs3 : !llvm.ptr
    %vsw = arith.select %fv2, %wvs2, %vsw1 : !llvm.ptr
    %vsarg = llvm.call @cmd_word_arg(%buf, %vsw) : (i64, !llvm.ptr) -> i64
    %vsa0 = llvm.call @load_byte(%vsarg, %c0) : (i64, i64) -> i64
    %has_vsa = arith.cmpi ne, %vsa0, %c0 : i64
    %path_v = arith.select %has_vsa, %vsarg, %c0 : i64
    %rv = llvm.call @win_split(%c1, %path_v, %c0) : (i64, i64, i64) -> i64
    llvm.return %c0 : i64

  ^chk_new:
    %wn1 = llvm.mlir.addressof @xc_new : !llvm.ptr
    %wn2 = llvm.mlir.addressof @xc_vnew : !llvm.ptr
    %mn1 = llvm.call @cmd_word_eq(%buf, %wn1) : (i64, !llvm.ptr) -> i64
    %mn2 = llvm.call @cmd_word_eq(%buf, %wn2) : (i64, !llvm.ptr) -> i64
    %bn1 = arith.cmpi ne, %mn1, %c0 : i64
    %bn2 = arith.cmpi ne, %mn2, %c0 : i64
    %bn = arith.ori %bn1, %bn2 : i1
    cf.cond_br %bn, ^do_new(%bn1 : i1), ^chk_close
  ^do_new(%ish: i1):
    %nw = arith.select %ish, %wn1, %wn2 : !llvm.ptr
    %ndir = arith.select %ish, %c2, %c1 : i64
    %narg = llvm.call @cmd_word_arg(%buf, %nw) : (i64, !llvm.ptr) -> i64
    %na0 = llvm.call @load_byte(%narg, %c0) : (i64, i64) -> i64
    %hasn = arith.cmpi ne, %na0, %c0 : i64
    %npath = arith.select %hasn, %narg, %c0 : i64
    %nemp = arith.select %hasn, %c0, %c1 : i64
    %rn = llvm.call @win_split(%ndir, %npath, %nemp) : (i64, i64, i64) -> i64
    llvm.return %c0 : i64

  ^chk_close:
    %wcl1 = llvm.mlir.addressof @cmd_close : !llvm.ptr
    %wcl2 = llvm.mlir.addressof @xc_clo : !llvm.ptr
    %clkind = llvm.call @cmd_plain_kind(%buf, %wcl1, %wcl2) : (i64,!llvm.ptr,!llvm.ptr) -> i64
    %bcl = arith.cmpi ne, %clkind, %c0 : i64
    cf.cond_br %bcl, ^do_close, ^chk_only
  ^do_close:
    %clb = arith.subi %clkind, %c1 : i64
    %clr = llvm.call @win_close(%clb) : (i64) -> i64
    llvm.return %c0 : i64

  ^chk_only:
    %won1 = llvm.mlir.addressof @cmd_only : !llvm.ptr
    %won2 = llvm.mlir.addressof @xc_on : !llvm.ptr
    %onkind = llvm.call @cmd_plain_kind(%buf, %won1, %won2) : (i64,!llvm.ptr,!llvm.ptr) -> i64
    %bon = arith.cmpi ne, %onkind, %c0 : i64
    cf.cond_br %bon, ^do_only, ^chk_tabs
  ^do_only:
    %onbang = arith.subi %onkind, %c1 : i64
    %onr = llvm.call @win_only(%onbang) : (i64) -> i64
    llvm.return %c0 : i64

  // --- Tabs ---
  ^chk_tabs:
    %wtn1 = llvm.mlir.addressof @cmd_tabnew : !llvm.ptr
    %wtn2 = llvm.mlir.addressof @xc_tabe : !llvm.ptr
    %wtn3 = llvm.mlir.addressof @xc_tabedit : !llvm.ptr
    %mtn1 = llvm.call @cmd_word_eq(%buf, %wtn1) : (i64, !llvm.ptr) -> i64
    %mtn2 = llvm.call @cmd_word_eq(%buf, %wtn2) : (i64, !llvm.ptr) -> i64
    %mtn3 = llvm.call @cmd_word_eq(%buf, %wtn3) : (i64, !llvm.ptr) -> i64
    %btn1 = arith.cmpi ne, %mtn1, %c0 : i64
    %btn2 = arith.cmpi ne, %mtn2, %c0 : i64
    %btn3 = arith.cmpi ne, %mtn3, %c0 : i64
    %btna = arith.ori %btn1, %btn2 : i1
    %btn = arith.ori %btna, %btn3 : i1
    cf.cond_br %btn, ^do_tabnew(%btn1, %btn2 : i1, i1), ^chk_tabnext(%buf, %m1 : i64, i64)
  ^do_tabnew(%ft1: i1, %ft2: i1):
    %tnw1 = arith.select %ft1, %wtn1, %wtn3 : !llvm.ptr
    %tnw = arith.select %ft2, %wtn2, %tnw1 : !llvm.ptr
    %tnarg = llvm.call @cmd_word_arg(%buf, %tnw) : (i64, !llvm.ptr) -> i64
    %tna0 = llvm.call @load_byte(%tnarg, %c0) : (i64, i64) -> i64
    %hastn = arith.cmpi ne, %tna0, %c0 : i64
    %tnpath = arith.select %hastn, %tnarg, %c0 : i64
    %rtn = llvm.call @tab_new_path(%tnpath) : (i64) -> i64
    llvm.return %c0 : i64

  ^chk_tabnext(%tab_cmd: i64, %tab_prefix: i64):
    %wtx1 = llvm.mlir.addressof @cmd_tabnext : !llvm.ptr
    %wtx2 = llvm.mlir.addressof @xc_tabn : !llvm.ptr
    %mtx1 = llvm.call @cmd_word_eq(%tab_cmd, %wtx1) : (i64, !llvm.ptr) -> i64
    %mtx2 = llvm.call @cmd_word_eq(%tab_cmd, %wtx2) : (i64, !llvm.ptr) -> i64
    %btx1 = arith.cmpi ne, %mtx1, %c0 : i64
    %btx2 = arith.cmpi ne, %mtx2, %c0 : i64
    %btx = arith.ori %btx1, %btx2 : i1
    %txw = arith.select %btx1, %wtx1, %wtx2 : !llvm.ptr
    cf.cond_br %btx, ^tab_action(%txw, %c0 : !llvm.ptr, i64), ^chk_tabprev

  ^chk_tabprev:
    %wtp1 = llvm.mlir.addressof @cmd_tabprev : !llvm.ptr
    %wtp2 = llvm.mlir.addressof @xc_tabp : !llvm.ptr
    %wtp3 = llvm.mlir.addressof @xc_tabprevious : !llvm.ptr
    %mtp1 = llvm.call @cmd_word_eq(%tab_cmd, %wtp1) : (i64, !llvm.ptr) -> i64
    %mtp2 = llvm.call @cmd_word_eq(%tab_cmd, %wtp2) : (i64, !llvm.ptr) -> i64
    %mtp3 = llvm.call @cmd_word_eq(%tab_cmd, %wtp3) : (i64, !llvm.ptr) -> i64
    %btp1 = arith.cmpi ne, %mtp1, %c0 : i64
    %btp2 = arith.cmpi ne, %mtp2, %c0 : i64
    %btp3 = arith.cmpi ne, %mtp3, %c0 : i64
    %tp12 = arith.ori %btp1, %btp2 : i1
    %btp = arith.ori %tp12, %btp3 : i1
    %tpw23 = arith.select %btp2, %wtp2, %wtp3 : !llvm.ptr
    %tpw = arith.select %btp1, %wtp1, %tpw23 : !llvm.ptr
    cf.cond_br %btp, ^tab_action(%tpw, %c1 : !llvm.ptr, i64), ^chk_tabfirst

  ^chk_tabfirst:
    %wtf1 = llvm.mlir.addressof @xc_tabfirst : !llvm.ptr
    %wtf2 = llvm.mlir.addressof @xc_tabfir : !llvm.ptr
    %mtf1 = llvm.call @cmd_word_eq(%tab_cmd, %wtf1) : (i64, !llvm.ptr) -> i64
    %mtf2 = llvm.call @cmd_word_eq(%tab_cmd, %wtf2) : (i64, !llvm.ptr) -> i64
    %btf1 = arith.cmpi ne, %mtf1, %c0 : i64
    %ttf = arith.ori %mtf1, %mtf2 : i64
    %btf = arith.cmpi ne, %ttf, %c0 : i64
    %tfw = arith.select %btf1, %wtf1, %wtf2 : !llvm.ptr
    cf.cond_br %btf, ^tab_action(%tfw, %c2 : !llvm.ptr, i64), ^chk_tablast

  ^chk_tablast:
    %wtl1 = llvm.mlir.addressof @xc_tablast : !llvm.ptr
    %wtl2 = llvm.mlir.addressof @xc_tabl : !llvm.ptr
    %mtl1 = llvm.call @cmd_word_eq(%tab_cmd, %wtl1) : (i64, !llvm.ptr) -> i64
    %mtl2 = llvm.call @cmd_word_eq(%tab_cmd, %wtl2) : (i64, !llvm.ptr) -> i64
    %btl1 = arith.cmpi ne, %mtl1, %c0 : i64
    %ttl = arith.ori %mtl1, %mtl2 : i64
    %btl = arith.cmpi ne, %ttl, %c0 : i64
    %tlw = arith.select %btl1, %wtl1, %wtl2 : !llvm.ptr
    %op_last = llvm.mlir.constant(3 : i64) : i64
    cf.cond_br %btl, ^tab_action(%tlw, %op_last : !llvm.ptr, i64), ^chk_tabclose

  ^chk_tabclose:
    %wtc1 = llvm.mlir.addressof @xc_tabclose : !llvm.ptr
    %wtc2 = llvm.mlir.addressof @xc_tabc : !llvm.ptr
    %mtc1 = llvm.call @cmd_word_eq(%tab_cmd, %wtc1) : (i64, !llvm.ptr) -> i64
    %mtc2 = llvm.call @cmd_word_eq(%tab_cmd, %wtc2) : (i64, !llvm.ptr) -> i64
    %btc1 = arith.cmpi ne, %mtc1, %c0 : i64
    %ttc = arith.ori %mtc1, %mtc2 : i64
    %btc = arith.cmpi ne, %ttc, %c0 : i64
    %tcw = arith.select %btc1, %wtc1, %wtc2 : !llvm.ptr
    %op_close = llvm.mlir.constant(4 : i64) : i64
    cf.cond_br %btc, ^tab_action(%tcw, %op_close : !llvm.ptr, i64), ^chk_tabonly

  ^chk_tabonly:
    %wto1 = llvm.mlir.addressof @xc_tabonly : !llvm.ptr
    %wto2 = llvm.mlir.addressof @xc_tabo : !llvm.ptr
    %mto1 = llvm.call @cmd_word_eq(%tab_cmd, %wto1) : (i64, !llvm.ptr) -> i64
    %mto2 = llvm.call @cmd_word_eq(%tab_cmd, %wto2) : (i64, !llvm.ptr) -> i64
    %bto1 = arith.cmpi ne, %mto1, %c0 : i64
    %tto = arith.ori %mto1, %mto2 : i64
    %bto = arith.cmpi ne, %tto, %c0 : i64
    %tow = arith.select %bto1, %wto1, %wto2 : !llvm.ptr
    %op_only = llvm.mlir.constant(5 : i64) : i64
    cf.cond_br %bto, ^tab_action(%tow, %op_only : !llvm.ptr, i64), ^tab_unmatched
  ^tab_unmatched:
    %tab_unaddressed = arith.cmpi eq, %tab_prefix, %m1 : i64
    cf.cond_br %tab_unaddressed, ^chk_misc, ^range_dispatch
  ^tab_action(%tab_word: !llvm.ptr, %tab_op: i64):
    %tab_force = llvm.call @cmd_word_bang(%tab_cmd, %tab_word) : (i64,!llvm.ptr) -> i64
    %tab_arg = llvm.call @cmd_word_arg(%tab_cmd, %tab_word) : (i64,!llvm.ptr) -> i64
    %tab_byte = llvm.call @load_byte(%tab_arg, %c0) : (i64,i64) -> i64
    %tab_has_arg = arith.cmpi ne, %tab_byte, %c0 : i64
    %tab_has_prefix = arith.cmpi ne, %tab_prefix, %m1 : i64
    %dup_tab_arg = arith.andi %tab_has_arg, %tab_has_prefix : i1
    %tab_four = llvm.mlir.constant(4 : i64) : i64
    %tab_can_force = arith.cmpi uge, %tab_op, %tab_four : i64
    %tab_no_force = arith.cmpi eq, %tab_force, %c0 : i64
    %tab_force_ok = arith.ori %tab_can_force, %tab_no_force : i1
    %tab_true = arith.constant true
    %tab_unique = arith.xori %dup_tab_arg, %tab_true : i1
    %tab_setup_ok = arith.andi %tab_force_ok, %tab_unique : i1
    cf.cond_br %tab_setup_ok, ^tab_args, ^bad
  ^tab_args:
    %tab_endpoint = arith.cmpi uge, %tab_op, %c2 : i64
    %tab_endpoint_only = arith.cmpi ult, %tab_op, %tab_four : i64
    %tab_plain = arith.andi %tab_endpoint, %tab_endpoint_only : i1
    %tab_explicit = arith.ori %tab_has_arg, %tab_has_prefix : i1
    %tab_extra = arith.andi %tab_plain, %tab_explicit : i1
    cf.cond_br %tab_extra, ^bad, ^tab_prepare
  ^tab_prepare:
    %tcp = llvm.mlir.addressof @g_tab_count : !llvm.ptr
    %tc = llvm.load %tcp : !llvm.ptr -> i64
    %tpp = llvm.mlir.addressof @g_tab_cur_pos : !llvm.ptr
    %tab_cur = llvm.load %tpp : !llvm.ptr -> i64
    %tab_cur_num = arith.addi %tab_cur, %c1 : i64
    %tab_prev = arith.cmpi eq, %tab_op, %c1 : i64
    cf.cond_br %tab_has_arg, ^tab_suffix, ^tab_default
  ^tab_default:
    %tab_number = arith.select %tab_has_prefix, %tab_prefix, %c0 : i64
    cf.br ^tab_apply(%tab_number : i64)
  ^tab_suffix:
    cf.cond_br %tab_prev, ^tab_steps, ^tab_resolve
  ^tab_steps:
    %steps = llvm.call @cmd_positive_number(%tab_arg) : (i64) -> i64
    cf.br ^tab_apply(%steps : i64)
  ^tab_resolve:
    %quote = llvm.mlir.constant(39 : i64) : i64
    %mark = arith.cmpi eq, %tab_byte, %quote : i64
    cf.cond_br %mark, ^bad, ^tab_parse
  ^tab_parse:
    %parsed_tab = llvm.call @parse_ex_address(%tab_arg, %tab_cur_num, %tc) : (i64,i64,i64) -> !llvm.struct<(i64,i64)>
    %tab_tail = llvm.extractvalue %parsed_tab[0] : !llvm.struct<(i64,i64)>
    %tab_value = llvm.extractvalue %parsed_tab[1] : !llvm.struct<(i64,i64)>
    %tab_parsed = arith.cmpi ne, %tab_tail, %c0 : i64
    cf.cond_br %tab_parsed, ^tab_tail_check, ^bad
  ^tab_tail_check:
    %tab_tail_byte = llvm.call @load_byte(%tab_tail, %c0) : (i64,i64) -> i64
    %tab_complete = arith.cmpi eq, %tab_tail_byte, %c0 : i64
    cf.cond_br %tab_complete, ^tab_apply(%tab_value : i64), ^bad
  ^tab_apply(%tab_n: i64):
    %tab_pos = arith.subi %tab_n, %c1 : i64
    %tab_positive = arith.cmpi ne, %tab_n, %c0 : i64
    %tab_in_bounds = arith.cmpi ult, %tab_pos, %tc : i64
    %tab_valid = arith.ori %tab_in_bounds, %tab_prev : i1
    %tab_positive_valid = arith.andi %tab_valid, %tab_positive : i1
    %tab_default_valid = arith.select %tab_explicit, %tab_positive_valid, %tab_true : i1
    cf.cond_br %tab_default_valid, ^tab_execute, ^bad
  ^tab_execute:
    cf.switch %tab_op : i64, [
      default: ^tab_keep_only,
      0: ^tab_next,
      1: ^tab_previous,
      2: ^tab_first,
      3: ^tab_last,
      4: ^tab_close_one
    ]
  ^tab_next:
    cf.cond_br %tab_explicit, ^tab_jump, ^tab_forward
  ^tab_jump:
    %tab_gone = llvm.call @tab_activate_pos(%tab_pos) : (i64) -> i64
    cf.br ^retok
  ^tab_forward:
    %tab_advanced = llvm.call @tab_cycle(%c1) : (i64) -> i64
    cf.br ^retok
  ^tab_previous:
    %tab_steps_back = arith.maxui %tab_n, %c1 : i64
    %tab_back_step = arith.subi %c0, %tab_steps_back : i64
    %tab_back = llvm.call @tab_cycle(%tab_back_step) : (i64) -> i64
    cf.br ^retok
  ^tab_first:
    %tab_first_pos = llvm.call @tab_activate_pos(%c0) : (i64) -> i64
    cf.br ^retok
  ^tab_last:
    %tab_last_idx = arith.subi %tc, %c1 : i64
    %tab_last_pos = llvm.call @tab_activate_pos(%tab_last_idx) : (i64) -> i64
    cf.br ^retok
  ^tab_close_one:
    %tab_close_pos = arith.select %tab_explicit, %tab_pos, %tab_cur : i64
    %tab_closed = llvm.call @tab_close_at(%tab_close_pos, %tab_force) : (i64,i64) -> i64
    cf.br ^retok
  ^tab_keep_only:
    %tab_keep_pos = arith.select %tab_explicit, %tab_pos, %tab_cur : i64
    %tab_kept = llvm.call @tab_only_at(%tab_keep_pos, %tab_force) : (i64,i64) -> i64
    cf.br ^retok

  // --- Misc Ex commands: :noh, :pwd, :cd, :f, :r, :sort, :d, :y, :j, :u, :redo, :normal, :set ---
  ^chk_misc:
    %wnoh1 = llvm.mlir.addressof @xc_noh : !llvm.ptr
    %wnoh2 = llvm.mlir.addressof @xc_nohlsearch : !llvm.ptr
    %mnoh1 = llvm.call @cmd_word_eq(%buf, %wnoh1) : (i64, !llvm.ptr) -> i64
    %mnoh2 = llvm.call @cmd_word_eq(%buf, %wnoh2) : (i64, !llvm.ptr) -> i64
    %tnoh = arith.ori %mnoh1, %mnoh2 : i64
    %bnoh = arith.cmpi ne, %tnoh, %c0 : i64
    cf.cond_br %bnoh, ^do_noh, ^chk_pwd
  ^do_noh:
    %nohl = llvm.mlir.addressof @g_hl_search_suppressed : !llvm.ptr
    llvm.store %c1, %nohl : i64, !llvm.ptr
    %nhm = llvm.mlir.addressof @m_hl_cleared : !llvm.ptr
    %c17 = llvm.mlir.constant(17 : i64) : i64
    %stnh = llvm.call @set_status_global(%nhm, %c17) : (!llvm.ptr, i64) -> i64
    llvm.return %c0 : i64

  ^chk_pwd:
    %wpwd = llvm.mlir.addressof @xc_pwd : !llvm.ptr
    %mpwd = llvm.call @cmd_word_eq(%buf, %wpwd) : (i64, !llvm.ptr) -> i64
    %bpwd = arith.cmpi ne, %mpwd, %c0 : i64
    cf.cond_br %bpwd, ^do_pwd, ^chk_cd
  ^do_pwd:
    %pr2 = llvm.call @ex_pwd() : () -> i64
    llvm.return %c0 : i64

  ^chk_cd:
    %wcd = llvm.mlir.addressof @xc_cd : !llvm.ptr
    %mcd = llvm.call @cmd_word_eq(%buf, %wcd) : (i64, !llvm.ptr) -> i64
    %bcd = arith.cmpi ne, %mcd, %c0 : i64
    cf.cond_br %bcd, ^do_cd, ^chk_file
  ^do_cd:
    %cdarg = llvm.call @cmd_word_arg(%buf, %wcd) : (i64, !llvm.ptr) -> i64
    %cdr = llvm.call @ex_cd(%cdarg) : (i64) -> i64
    llvm.return %c0 : i64

  ^chk_file:
    %wf1 = llvm.mlir.addressof @xc_f : !llvm.ptr
    %wf2 = llvm.mlir.addressof @xc_file : !llvm.ptr
    %mf1 = llvm.call @cmd_word_eq(%buf, %wf1) : (i64, !llvm.ptr) -> i64
    %mf2 = llvm.call @cmd_word_eq(%buf, %wf2) : (i64, !llvm.ptr) -> i64
    %tf2 = arith.ori %mf1, %mf2 : i64
    %bf2 = arith.cmpi ne, %tf2, %c0 : i64
    cf.cond_br %bf2, ^do_file, ^chk_read
  ^do_file:
    %fir = llvm.call @ex_file_info() : () -> i64
    llvm.return %c0 : i64

  ^chk_read:
    %read_current = llvm.call @ex_read_command(%buf, %m1) : (i64,i64) -> i1
    cf.cond_br %read_current, ^retok, ^chk_sort

  ^chk_sort:
    %wsrt = llvm.mlir.addressof @xc_sort : !llvm.ptr
    %msrt = llvm.call @cmd_word_eq(%buf, %wsrt) : (i64, !llvm.ptr) -> i64
    %bsrt = arith.cmpi ne, %msrt, %c0 : i64
    cf.cond_br %bsrt, ^dosort, ^chk_dyj

  ^chk_dyj:
    %wd1 = llvm.mlir.addressof @xc_d : !llvm.ptr
    %wd2 = llvm.mlir.addressof @xc_delete : !llvm.ptr
    %wy1 = llvm.mlir.addressof @xc_y : !llvm.ptr
    %wy2 = llvm.mlir.addressof @xc_yank : !llvm.ptr
    %bd = llvm.call @cmd_simple_eq(%buf, %wd1, %wd2) : (i64,!llvm.ptr,!llvm.ptr) -> i1
    %by = llvm.call @cmd_simple_eq(%buf, %wy1, %wy2) : (i64,!llvm.ptr,!llvm.ptr) -> i1
    %bdy = arith.ori %bd, %by : i1
    cf.cond_br %bdy, ^do_cur_dy(%bd : i1), ^chk_join
  ^chk_join:
    %implicit_join = arith.constant false
    %cur_join = llvm.call @ex_join_command(%buf, %c0, %c0, %implicit_join) : (i64,i64,i64,i1) -> i64
    %bj = arith.cmpi ne, %cur_join, %c0 : i64
    cf.cond_br %bj, ^join_done(%cur_join : i64), ^chk_undo
  ^join_done(%join_status: i64):
    %join_error = arith.minsi %join_status, %c0 : i64
    llvm.return %join_error : i64
  ^do_cur_dy(%cd: i1):
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %ln0 = llvm.call @current_line(%cur) : (i64) -> i64
    %k2 = arith.select %cd, %c1, %c2 : i64
    %ro = llvm.call @apply_line_operator(%k2, %ln0, %c1) : (i64,i64,i64) -> i64
    llvm.return %c0 : i64

  ^chk_undo:
    %wu1 = llvm.mlir.addressof @xc_u : !llvm.ptr
    %wu2 = llvm.mlir.addressof @xc_undo : !llvm.ptr
    %bu = llvm.call @cmd_simple_eq(%buf, %wu1, %wu2) : (i64,!llvm.ptr,!llvm.ptr) -> i1
    cf.cond_br %bu, ^undocmd, ^chk_redo
  ^undocmd:
    %ur = llvm.call @undo_edit() : () -> i64
    llvm.return %ur : i64

  ^chk_redo:
    %wrd1 = llvm.mlir.addressof @xc_red : !llvm.ptr
    %wrd2 = llvm.mlir.addressof @xc_redo : !llvm.ptr
    %brd = llvm.call @cmd_simple_eq(%buf, %wrd1, %wrd2) : (i64,!llvm.ptr,!llvm.ptr) -> i1
    cf.cond_br %brd, ^redocmd, ^chk_normal
  ^redocmd:
    %rr2 = llvm.call @redo_edit() : () -> i64
    llvm.return %rr2 : i64

  ^chk_normal:
    %wnm1 = llvm.mlir.addressof @cmd_normal : !llvm.ptr
    %wnm2 = llvm.mlir.addressof @xc_norm : !llvm.ptr
    %mnm1 = llvm.call @cmd_word_eq(%buf, %wnm1) : (i64, !llvm.ptr) -> i64
    %mnm2 = llvm.call @cmd_word_eq(%buf, %wnm2) : (i64, !llvm.ptr) -> i64
    %tnm = arith.ori %mnm1, %mnm2 : i64
    %bnm = arith.cmpi ne, %tnm, %c0 : i64
    cf.cond_br %bnm, ^docnormal, ^chk_set
  ^docnormal:
    %rnorm = llvm.call @run_normal_command(%buf, %clen) : (i64, i64) -> i64
    llvm.return %rnorm : i64

  ^chk_set:
    %wset1 = llvm.mlir.addressof @xc_set : !llvm.ptr
    %set_long_arg = llvm.call @set_command_args(%buf, %wset1) : (i64,!llvm.ptr) -> i64
    %set_long = arith.cmpi ne, %set_long_arg, %c0 : i64
    cf.cond_br %set_long, ^setcmd(%set_long_arg : i64), ^set_short
  ^set_short:
    %wset2 = llvm.mlir.addressof @xc_se : !llvm.ptr
    %set_short_arg = llvm.call @set_command_args(%buf, %wset2) : (i64,!llvm.ptr) -> i64
    %has_short = arith.cmpi ne, %set_short_arg, %c0 : i64
    cf.cond_br %has_short, ^setcmd(%set_short_arg : i64), ^chk_clear_jumps
  ^setcmd(%set_arg: i64):
    llvm.call @cmd_set(%set_arg) : (i64) -> ()
    llvm.return %c0 : i64

  ^chk_clear_jumps:
    %wjump_clear = llvm.mlir.addressof @xc_clearjumps : !llvm.ptr
    %wjump_short = llvm.mlir.addressof @xc_cle : !llvm.ptr
    %clear_jumps = llvm.call @cmd_simple_eq(%buf, %wjump_short, %wjump_clear) : (i64,!llvm.ptr,!llvm.ptr) -> i1
    cf.cond_br %clear_jumps, ^do_clear_jumps, ^chk_qf
  ^do_clear_jumps:
    llvm.call @jump_clear_current() : () -> ()
    llvm.return %c0 : i64

  ^chk_qf:
    %cop = llvm.mlir.addressof @cmd_copen : !llvm.ptr
    %onco = llvm.call @cmd_simple_eq(%buf, %cop, %cop) : (i64,!llvm.ptr,!llvm.ptr) -> i1
    cf.cond_br %onco, ^docopen, ^qfclosecheck
  ^qfclosecheck:
    %ccp = llvm.mlir.addressof @cmd_cclose : !llvm.ptr
    %oncc = llvm.call @cmd_simple_eq(%buf, %ccp, %ccp) : (i64,!llvm.ptr,!llvm.ptr) -> i1
    cf.cond_br %oncc, ^doccclose, ^grepcheck
  ^docopen:
    %qf_on = arith.constant true
    llvm.call @qf_set_open(%qf_on) : (i1) -> ()
    llvm.return %c0 : i64
  ^doccclose:
    %qf_off = arith.constant false
    llvm.call @qf_set_open(%qf_off) : (i1) -> ()
    llvm.return %c0 : i64
  ^grepcheck:
    %gp = llvm.mlir.addressof @cmd_grep : !llvm.ptr
    %mg = llvm.call @cmd_word_eq(%buf, %gp) : (i64, !llvm.ptr) -> i64
    %ong = arith.cmpi ne, %mg, %c0 : i64
    cf.cond_br %ong, ^docgrep, ^makecheck
  ^makecheck:
    %mp2 = llvm.mlir.addressof @cmd_make : !llvm.ptr
    %mmk = llvm.call @cmd_word_eq(%buf, %mp2) : (i64, !llvm.ptr) -> i64
    %onm = arith.cmpi ne, %mmk, %c0 : i64
    cf.cond_br %onm, ^docmake, ^ocheck
  ^docgrep:
    %grep_mode = llvm.mlir.constant(true) : i1
    cf.br ^external_command(%gp, %grep_mode : !llvm.ptr, i1)
  ^docmake:
    %make_mode = llvm.mlir.constant(false) : i1
    cf.br ^external_command(%mp2, %make_mode : !llvm.ptr, i1)
  ^external_command(%external_word: !llvm.ptr, %is_grep: i1):
    %external_arg = llvm.call @cmd_word_arg(%buf, %external_word) : (i64,!llvm.ptr) -> i64
    %external_result = llvm.call @cmd_run_filter(%external_arg, %is_grep) : (i64,i1) -> i64
    llvm.return %c0 : i64

  ^ocheck:
    %oil_word = llvm.mlir.addressof @cmd_oil : !llvm.ptr
    %oil_match = llvm.call @cmd_word_eq(%buf, %oil_word) : (i64,!llvm.ptr) -> i64
    %is_oil_cmd = arith.cmpi ne, %oil_match, %c0 : i64
    cf.cond_br %is_oil_cmd, ^oilcmd, ^navcheck
  ^navcheck:
    %no_count = arith.constant false
    %qf = llvm.call @qf_command(%buf, %no_count) : (i64,i1) -> i1
    cf.cond_br %qf, ^retok, ^bad

  ^oilcmd:
    %oil_bang = llvm.call @cmd_word_bang(%buf, %oil_word) : (i64,!llvm.ptr) -> i64
    %oil_has_bang = arith.cmpi ne, %oil_bang, %c0 : i64
    cf.cond_br %oil_has_bang, ^bad, ^oilarg
  ^oilarg:
    %trim = llvm.call @cmd_word_arg(%buf, %oil_word) : (i64,!llvm.ptr) -> i64
    %f0 = llvm.call @load_byte(%trim, %c0) : (i64,i64) -> i64
    %oilempty = arith.cmpi eq, %f0, %c0 : i64
    cf.cond_br %oilempty, ^oildef, ^oilargdash
  ^oilargdash:
    %c45 = llvm.mlir.constant(45 : i64) : i64
    %isdash = arith.cmpi eq, %f0, %c45 : i64
    cf.cond_br %isdash, ^oilopts(%trim : i64), ^oilopen(%trim : i64)
  ^oilopts(%optr: i64):
    %tgp = llvm.mlir.addressof @s_opt_toggle : !llvm.ptr
    %c14o = llvm.mlir.constant(14 : i64) : i64
    %toggle_arg = llvm.call @oil_option_arg(%optr, %tgp, %c14o) : (i64,!llvm.ptr,i64) -> i64
    %otg = arith.cmpi ne, %toggle_arg, %c0 : i64
    cf.cond_br %otg, ^toggle_arg_check, ^chktrash(%optr : i64)
  ^toggle_arg_check:
    %toggle_extra = llvm.call @load_byte(%toggle_arg, %c0) : (i64,i64) -> i64
    %toggle_empty = arith.cmpi eq, %toggle_extra, %c0 : i64
    cf.cond_br %toggle_empty, ^togfloat, ^bad
  ^chktrash(%optr3: i64):
    %trp = llvm.mlir.addressof @s_opt_trash : !llvm.ptr
    %c7t = llvm.mlir.constant(7 : i64) : i64
    %trash_arg = llvm.call @oil_option_arg(%optr3, %trp, %c7t) : (i64,!llvm.ptr,i64) -> i64
    %ist = arith.cmpi ne, %trash_arg, %c0 : i64
    cf.cond_br %ist, ^trash_arg_check, ^chkfloat(%optr3 : i64)
  ^trash_arg_check:
    %trash_extra = llvm.call @load_byte(%trash_arg, %c0) : (i64,i64) -> i64
    %trash_empty = arith.cmpi eq, %trash_extra, %c0 : i64
    cf.cond_br %trash_empty, ^trashcmd, ^bad
  ^trashcmd:
    %trash_guard = llvm.call @oil_nav_guard() : () -> i64
    %trash_blocked = arith.cmpi ne, %trash_guard, %c0 : i64
    cf.cond_br %trash_blocked, ^retok, ^load_trash
  ^load_trash:
    %tal = llvm.call @oil_trash_aggregate_load() : () -> i64
    llvm.return %c0 : i64
  ^chkfloat(%optr2: i64):
    %flp = llvm.mlir.addressof @s_opt_float : !llvm.ptr
    %c7o = llvm.mlir.constant(7 : i64) : i64
    %float_arg = llvm.call @oil_option_arg(%optr2, %flp, %c7o) : (i64,!llvm.ptr,i64) -> i64
    %fl = arith.cmpi ne, %float_arg, %c0 : i64
    cf.cond_br %fl, ^floatarg(%float_arg : i64), ^bad
  ^togfloat:
    %fap = llvm.mlir.addressof @g_oil_float_active : !llvm.ptr
    %fav = llvm.load %fap : !llvm.ptr -> i64
    %faon = arith.cmpi ne, %fav, %c0 : i64
    cf.cond_br %faon, ^toggled, ^oildef
  ^toggled:
    %ffp = llvm.mlir.addressof @g_oil_float_fullscreen : !llvm.ptr
    %ffv = llvm.load %ffp : !llvm.ptr -> i64
    %nv = arith.xori %ffv, %c1 : i64
    llvm.store %nv, %ffp : i64, !llvm.ptr
    llvm.return %c0 : i64
  ^floatarg(%ftrim: i64):
    %ff0 = llvm.call @load_byte(%ftrim, %c0) : (i64,i64) -> i64
    %fempty = arith.cmpi eq, %ff0, %c0 : i64
    cf.cond_br %fempty, ^oildef, ^floatopen(%ftrim : i64)
  ^floatopen(%farg: i64):
    %fld = llvm.call @oil_open_listing(%farg, %c1) : (i64,i64) -> i64
    %float_failed = arith.cmpi slt, %fld, %c0 : i64
    cf.cond_br %float_failed, ^retok, ^show_float
  ^show_float:
    %fap2 = llvm.mlir.addressof @g_oil_float_active : !llvm.ptr
    llvm.store %c1, %fap2 : i64, !llvm.ptr
    %ffp2 = llvm.mlir.addressof @g_oil_float_fullscreen : !llvm.ptr
    llvm.store %c0, %ffp2 : i64, !llvm.ptr
    llvm.return %c0 : i64
  ^oilopen(%arg: i64):
    %ld = llvm.call @oil_open_listing(%arg, %c1) : (i64,i64) -> i64
    llvm.return %c0 : i64
  ^oildef:
    %dflt = llvm.call @oil_open_default() : () -> i64
    llvm.return %c0 : i64

  ^dirtyerror:
    %dp = llvm.mlir.addressof @m_dirty : !llvm.ptr
    %c47d = llvm.mlir.constant(47 : i64) : i64
    %st = llvm.call @set_status_global(%dp, %c47d) : (!llvm.ptr,i64) -> i64
    llvm.return %m1 : i64

  ^bad:
    %badp = llvm.mlir.addressof @m_bad_command : !llvm.ptr
    %c42 = llvm.mlir.constant(42 : i64) : i64
    %st2 = llvm.call @set_status_global(%badp, %c42) : (!llvm.ptr,i64) -> i64
    llvm.return %m1 : i64
  ^retok:
    llvm.return %c0 : i64
  }

  // Oil option names are fixed-width literals, followed by a space or NUL.
  llvm.func internal @oil_option_arg(%arg: i64, %word: !llvm.ptr, %len: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %space = llvm.mlir.constant(32 : i64) : i64
    %name = llvm.ptrtoint %word : !llvm.ptr to i64
    %eq = llvm.call @str_eq_n(%arg, %name, %len) : (i64,i64,i64) -> i64
    %matches = arith.cmpi ne, %eq, %zero : i64
    cf.cond_br %matches, ^delimiter, ^no
  ^delimiter:
    %after = arith.addi %arg, %len : i64
    %byte = llvm.call @load_byte(%after, %zero) : (i64,i64) -> i64
    %empty = arith.cmpi eq, %byte, %zero : i64
    %blank = arith.cmpi eq, %byte, %space : i64
    %valid = arith.ori %empty, %blank : i1
    cf.cond_br %valid, ^yes, ^no
  ^yes:
    %trimmed = llvm.call @skip_spaces(%after) : (i64) -> i64
    llvm.return %trimmed : i64
  ^no:
    llvm.return %zero : i64
  }

  llvm.func @skip_spaces(%p: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    cf.br ^loop(%p : i64)
  ^loop(%q: i64):
    %b = llvm.call @load_byte(%q, %c0) : (i64,i64) -> i64
    %sp = arith.cmpi eq, %b, %c32 : i64
    cf.cond_br %sp, ^skip(%q : i64), ^done(%q : i64)
  ^skip(%q2: i64):
    %one = llvm.mlir.constant(1 : i64) : i64
    %n = arith.addi %q2, %one : i64
    cf.br ^loop(%n : i64)
  ^done(%q3: i64):
    llvm.return %q3 : i64
  }

  // ASCII punctuation except the Ex separators, escapes, repeat marker,
  // and hyphen (which would turn misspelled command names into patterns).
  llvm.func internal @sub_is_delimiter(%byte: i64) -> i1 {
    %first = arith.constant 33 : i64
    %last = arith.constant 126 : i64
    %digit = arith.constant 48 : i64
    %digits = arith.constant 10 : i64
    %upper = arith.constant 65 : i64
    %lower = arith.constant 97 : i64
    %letters = arith.constant 26 : i64
    %low = arith.cmpi uge, %byte, %first : i64
    %high = arith.cmpi ule, %byte, %last : i64
    %graphic = arith.andi %low, %high : i1
    cf.cond_br %graphic, ^classify, ^no
  ^classify:
    cf.switch %byte : i64, [
      default: ^alphanumeric,
      34: ^no,
      38: ^no,
      45: ^no,
      92: ^no,
      124: ^no
    ]
  ^alphanumeric:
    %digit_offset = arith.subi %byte, %digit : i64
    %upper_offset = arith.subi %byte, %upper : i64
    %lower_offset = arith.subi %byte, %lower : i64
    %not_digit = arith.cmpi uge, %digit_offset, %digits : i64
    %not_upper = arith.cmpi uge, %upper_offset, %letters : i64
    %not_lower = arith.cmpi uge, %lower_offset, %letters : i64
    %not_letter = arith.andi %not_upper, %not_lower : i1
    %punctuation = arith.andi %not_digit, %not_letter : i1
    llvm.return %punctuation : i1
  ^no:
    %false = arith.constant false
    llvm.return %false : i1
  }

  // A delimiter inside either field must be escaped.
  llvm.func @sub_find_byte(%p: i64, %limit: i64, %ch: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %escape = llvm.mlir.constant(92 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    cf.br ^loop(%p : i64)
  ^loop(%q: i64):
    %done = arith.cmpi uge, %q, %limit : i64
    cf.cond_br %done, ^miss, ^test(%q : i64)
  ^test(%r: i64):
    %b = llvm.call @load_byte(%r, %z) : (i64, i64) -> i64
    %hit = arith.cmpi eq, %b, %ch : i64
    cf.cond_br %hit, ^found(%r : i64), ^next(%r : i64)
  ^next(%r2: i64):
    %backslash = arith.cmpi eq, %b, %escape : i64
    %step = arith.select %backslash, %two, %one : i64
    %nq = arith.addi %r2, %step : i64
    cf.br ^loop(%nq : i64)
  ^found(%r3: i64):
    llvm.return %r3 : i64
  ^miss:
    llvm.return %m1 : i64
  }

  llvm.func @sub_out_byte(%b: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %op = llvm.mlir.addressof @g_sub_out : !llvm.ptr
    %cp = llvm.mlir.addressof @g_sub_out_cap : !llvm.ptr
    %lp = llvm.mlir.addressof @g_sub_out_len : !llvm.ptr
    %n = llvm.load %lp : !llvm.ptr -> i64
    %need = arith.addi %n, %one : i64
    %er = llvm.call @ensure_mapping(%op, %cp, %need) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %bad = arith.cmpi slt, %er, %z : i64
    cf.cond_br %bad, ^fail, ^write
  ^write:
    %buf = llvm.load %op : !llvm.ptr -> i64
    %sw = llvm.call @store_byte(%buf, %n, %b) : (i64, i64, i64) -> i64
    llvm.store %need, %lp : i64, !llvm.ptr
    llvm.return %z : i64
  ^fail:
    llvm.return %er : i64
  }

  llvm.func internal @sub_append(%src: i64, %count: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %has_bytes = arith.cmpi ne, %count, %z : i64
    cf.cond_br %has_bytes, ^reserve, ^done
  ^reserve:
    %op = llvm.mlir.addressof @g_sub_out : !llvm.ptr
    %cp = llvm.mlir.addressof @g_sub_out_cap : !llvm.ptr
    %lp = llvm.mlir.addressof @g_sub_out_len : !llvm.ptr
    %n = llvm.load %lp : !llvm.ptr -> i64
    %need = arith.addi %n, %count : i64
    %er = llvm.call @ensure_mapping(%op, %cp, %need) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %bad = arith.cmpi slt, %er, %z : i64
    cf.cond_br %bad, ^fail, ^copy
  ^copy:
    %buf = llvm.load %op : !llvm.ptr -> i64
    %dst = arith.addi %buf, %n : i64
    %copy = llvm.call @memcpy(%dst, %src, %count) : (i64,i64,i64) -> i64
    llvm.store %need, %lp : i64, !llvm.ptr
    cf.br ^done
  ^done:
    llvm.return %z : i64
  ^fail:
    llvm.return %er : i64
  }

  llvm.func internal @sub_copy_doc(%from: i64, %to: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %has_bytes = arith.cmpi ult, %from, %to : i64
    cf.cond_br %has_bytes, ^copy, ^out(%z : i64)
  ^copy:
    %base = llvm.call @pt_borrow_text() : () -> i64
    %src = arith.addi %base, %from : i64
    %count = arith.subi %to, %from : i64
    %copied = llvm.call @sub_append(%src, %count) : (i64,i64) -> i64
    cf.br ^out(%copied : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  // Return the first unconsumed byte and a zero-or-one-based line address.
  // A zero pointer denotes an invalid address, not an omitted one.
  llvm.func internal @parse_ex_address(%arg: i64, %current: i64, %last: i64) -> !llvm.struct<(i64,i64)> {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %dot = llvm.mlir.constant(46 : i64) : i64
    %dollar = llvm.mlir.constant(36 : i64) : i64
    %quote = llvm.mlir.constant(39 : i64) : i64
    %plus = llvm.mlir.constant(43 : i64) : i64
    %minus = llvm.mlir.constant(45 : i64) : i64
    %first = llvm.call @load_byte(%arg, %zero) : (i64,i64) -> i64
    %is_current = arith.cmpi eq, %first, %dot : i64
    %is_last = arith.cmpi eq, %first, %dollar : i64
    %special = arith.ori %is_current, %is_last : i1
    %selected = arith.select %is_last, %last, %current : i64
    %after = arith.addi %arg, %one : i64
    cf.cond_br %special, ^base(%after, %selected : i64,i64), ^check_mark
  ^check_mark:
    %marked = arith.cmpi eq, %first, %quote : i64
    cf.cond_br %marked, ^lookup, ^decimal
  ^lookup:
    %ch = llvm.call @load_byte(%after, %zero) : (i64,i64) -> i64
    %mark = llvm.call @mark_lookup(%ch) : (i64) -> !llvm.struct<(i64,i64)>
    %mark_pos = llvm.extractvalue %mark[0] : !llvm.struct<(i64,i64)>
    %mark_buf = llvm.extractvalue %mark[1] : !llvm.struct<(i64,i64)>
    %buf = llvm.call @jump_buffer_number() : () -> i64
    %same_buffer = arith.cmpi eq, %mark_buf, %buf : i64
    %set = arith.cmpi ne, %mark_buf, %zero : i64
    %local = arith.andi %set, %same_buffer : i1
    cf.cond_br %local, ^mark_line, ^invalid
  ^mark_line:
    %docp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %doclen = llvm.load %docp : !llvm.ptr -> i64
    %pos = arith.minui %mark_pos, %doclen : i64
    %row = llvm.call @current_line(%pos) : (i64) -> i64
    %number = arith.addi %row, %one : i64
    %line = arith.minui %number, %last : i64
    %past_mark = arith.addi %after, %one : i64
    cf.br ^base(%past_mark, %line : i64,i64)
  ^decimal:
    %dec = llvm.call @ex_decimal(%arg) : (i64) -> !llvm.struct<(i64,i64)>
    %end = llvm.extractvalue %dec[0] : !llvm.struct<(i64,i64)>
    %value = llvm.extractvalue %dec[1] : !llvm.struct<(i64,i64)>
    %ok = arith.cmpi ne, %end, %zero : i64
    %omitted = arith.cmpi eq, %end, %arg : i64
    %start = arith.select %omitted, %current, %value : i64
    cf.cond_br %ok, ^base(%end, %start : i64,i64), ^invalid
  ^base(%tail: i64, %n: i64):
    // The entire command is bounded to 4095 bytes. A widened sum therefore
    // cannot overflow even with many signed 64-bit offsets.
    %wide = arith.extui %n : i64 to i128
    cf.br ^offset(%tail, %wide : i64,i128)
  ^offset(%p: i64, %line_sum: i128):
    %rest = llvm.call @skip_spaces(%p) : (i64) -> i64
    %sign = llvm.call @load_byte(%rest, %zero) : (i64,i64) -> i64
    %positive = arith.cmpi eq, %sign, %plus : i64
    %negative = arith.cmpi eq, %sign, %minus : i64
    %has_offset = arith.ori %positive, %negative : i1
    cf.cond_br %has_offset, ^magnitude, ^validate
  ^magnitude:
    %after_sign = arith.addi %rest, %one : i64
    %digit_start = llvm.call @skip_spaces(%after_sign) : (i64) -> i64
    %amount = llvm.call @ex_decimal(%digit_start) : (i64) -> !llvm.struct<(i64,i64)>
    %next = llvm.extractvalue %amount[0] : !llvm.struct<(i64,i64)>
    %magnitude = llvm.extractvalue %amount[1] : !llvm.struct<(i64,i64)>
    %fits = arith.cmpi ne, %next, %zero : i64
    cf.cond_br %fits, ^apply, ^invalid
  ^apply:
    %implicit = arith.cmpi eq, %next, %digit_start : i64
    %step = arith.select %implicit, %one, %magnitude : i64
    %delta = arith.extui %step : i64 to i128
    %added = arith.addi %line_sum, %delta : i128
    %subtracted = arith.subi %line_sum, %delta : i128
    %sum = arith.select %positive, %added, %subtracted : i128
    cf.br ^offset(%next, %sum : i64,i128)
  ^validate:
    %limit = arith.extui %last : i64 to i128
    %valid = arith.cmpi ule, %line_sum, %limit : i128
    %resolved = arith.trunci %line_sum : i128 to i64
    cf.cond_br %valid, ^result(%rest, %resolved : i64,i64), ^invalid
  ^invalid:
    cf.br ^result(%zero, %zero : i64,i64)
  ^result(%cmd: i64, %number_out: i64):
    %undef = llvm.mlir.undef : !llvm.struct<(i64,i64)>
    %p_field = llvm.insertvalue %cmd, %undef[0] : !llvm.struct<(i64,i64)>
    %pair = llvm.insertvalue %number_out, %p_field[1] : !llvm.struct<(i64,i64)>
    llvm.return %pair : !llvm.struct<(i64,i64)>
  }

  llvm.func internal @ex_has_range(%buf: i64) -> i1 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %dollar = llvm.mlir.constant(36 : i64) : i64
    %percent = llvm.mlir.constant(37 : i64) : i64
    %quote = llvm.mlir.constant(39 : i64) : i64
    %plus = llvm.mlir.constant(43 : i64) : i64
    %period = llvm.mlir.constant(46 : i64) : i64
    %d0 = llvm.mlir.constant(48 : i64) : i64
    %d9 = llvm.mlir.constant(57 : i64) : i64
    %semicolon = llvm.mlir.constant(59 : i64) : i64
    %b = llvm.call @load_byte(%buf, %zero) : (i64,i64) -> i64
    %above_dollar = arith.cmpi uge, %b, %dollar : i64
    %below_percent = arith.cmpi ule, %b, %percent : i64
    %whole_or_last = arith.andi %above_dollar, %below_percent : i1
    %is_mark = arith.cmpi eq, %b, %quote : i64
    %offset_lo = arith.cmpi uge, %b, %plus : i64
    %offset_hi = arith.cmpi ule, %b, %period : i64
    %relative = arith.andi %offset_lo, %offset_hi : i1
    %semi_prefix = arith.cmpi eq, %b, %semicolon : i64
    %ge0 = arith.cmpi uge, %b, %d0 : i64
    %le9 = arith.cmpi ule, %b, %d9 : i64
    %digit = arith.andi %ge0, %le9 : i1
    %left = arith.ori %whole_or_last, %is_mark : i1
    %middle = arith.ori %relative, %semi_prefix : i1
    %non_digit = arith.ori %left, %middle : i1
    %addressed = arith.ori %non_digit, %digit : i1
    llvm.return %addressed : i1
  }

  llvm.func internal @parse_range(%buf: i64) -> !llvm.struct<(i64,i64,i64,i1)> {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %pct = llvm.mlir.constant(37 : i64) : i64
    %comma = llvm.mlir.constant(44 : i64) : i64
    %semi = llvm.mlir.constant(59 : i64) : i64
    %count = llvm.call @real_line_count() : () -> i64
    %b0 = llvm.call @load_byte(%buf, %zero) : (i64,i64) -> i64
    %whole = arith.cmpi eq, %b0, %pct : i64
    cf.cond_br %whole, ^all, ^start
  ^all:
    %after_pct = arith.addi %buf, %one : i64
    %cmd = llvm.call @skip_spaces(%after_pct) : (i64) -> i64
    %multiple = arith.constant true
    cf.br ^result(%cmd, %one, %count, %multiple : i64,i64,i64,i1)
  ^start:
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %curidx = llvm.call @current_line(%cur) : (i64) -> i64
    %curline = arith.addi %curidx, %one : i64
    %current = arith.minui %curline, %count : i64
    cf.br ^read(%buf, %current, %zero : i64,i64,i64)
  ^read(%arg: i64, %base: i64, %previous: i64):
    %addr = llvm.call @parse_ex_address(%arg, %base, %count) : (i64,i64,i64) -> !llvm.struct<(i64,i64)>
    %tail = llvm.extractvalue %addr[0] : !llvm.struct<(i64,i64)>
    %line = llvm.extractvalue %addr[1] : !llvm.struct<(i64,i64)>
    %invalid = arith.cmpi eq, %tail, %zero : i64
    cf.cond_br %invalid, ^bad_range, ^separator
  ^separator:
    %ch = llvm.call @load_byte(%tail, %zero) : (i64,i64) -> i64
    %is_comma = arith.cmpi eq, %ch, %comma : i64
    %is_semi = arith.cmpi eq, %ch, %semi : i64
    %another = arith.ori %is_comma, %is_semi : i1
    // previous packs a seen address plus one, leaving zero for a single line.
    %seen = arith.addi %line, %one : i64
    %start_row = arith.maxui %line, %one : i64
    %context = arith.select %is_semi, %start_row, %base : i64
    cf.cond_br %another, ^advance, ^bounds
  ^advance:
    %next = arith.addi %tail, %one : i64
    %next_arg = llvm.call @skip_spaces(%next) : (i64) -> i64
    cf.br ^read(%next_arg, %context, %seen : i64,i64,i64)
  ^bounds:
    %earlier = arith.cmpi ne, %previous, %zero : i64
    %decoded = arith.subi %previous, %one : i64
    %first = arith.select %earlier, %decoded, %line : i64
    %backwards = arith.cmpi ugt, %first, %line : i64
    %from = arith.maxui %first, %one : i64
    cf.cond_br %backwards, ^bad_range, ^result(%tail, %from, %line, %earlier : i64,i64,i64,i1)
  ^bad_range:
    %single = arith.constant false
    cf.br ^result(%zero, %zero, %zero, %single : i64,i64,i64,i1)
  ^result(%command: i64, %first_line: i64, %last_line: i64, %multiple_addresses: i1):
    %undef = llvm.mlir.undef : !llvm.struct<(i64,i64,i64,i1)>
    %r0 = llvm.insertvalue %command, %undef[0] : !llvm.struct<(i64,i64,i64,i1)>
    %r1 = llvm.insertvalue %first_line, %r0[1] : !llvm.struct<(i64,i64,i64,i1)>
    %r2 = llvm.insertvalue %last_line, %r1[2] : !llvm.struct<(i64,i64,i64,i1)>
    %r3 = llvm.insertvalue %multiple_addresses, %r2[3] : !llvm.struct<(i64,i64,i64,i1)>
    llvm.return %r3 : !llvm.struct<(i64,i64,i64,i1)>
  }

  llvm.mlir.global internal constant @m_invalid_ex_range("Invalid line range") : !llvm.array<18 x i8>

  // Classify once per command, not on every hit. Pasted LF still needs
  // expansion so the splice accounts for its new row.
  llvm.func internal @sub_plain_replacement(%repl: i64, %len: i64) -> i1 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %yes = arith.constant true
    %no = arith.constant false
    cf.br ^loop(%z : i64)
  ^loop(%i: i64):
    %done = arith.cmpi eq, %i, %len : i64
    cf.cond_br %done, ^out(%yes : i1), ^byte
  ^byte:
    %b = llvm.call @load_byte(%repl, %i) : (i64,i64) -> i64
    %next = arith.addi %i, %one : i64
    cf.switch %b : i64, [
      default: ^loop(%next : i64),
      10: ^out(%no : i1),
      38: ^out(%no : i1),
      92: ^out(%no : i1)
    ]
  ^out(%plain: i1):
    llvm.return %plain : i1
  }

  // An identical expansion does not move the cursor or extend a splice.
  llvm.func internal @sub_stage_match(%ms: i64, %me: i64, %caps: i64, %repl: i64, %rlen: i64, %plain: i1,
                                       %first: !llvm.ptr, %last: !llvm.ptr,
                                       %cursor: i64, %mapped: !llvm.ptr) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %miss = llvm.mlir.constant(-1 : i64) : i64
    %true = arith.constant true
    %olp = llvm.mlir.addressof @g_sub_out_len : !llvm.ptr
    %obp = llvm.mlir.addressof @g_sub_out : !llvm.ptr
    %ocp = llvm.mlir.addressof @g_sub_out_cap : !llvm.ptr
    %oldlen = llvm.load %olp : !llvm.ptr -> i64
    %prior = llvm.load %first : !llvm.ptr -> i64
    %initial = arith.cmpi eq, %prior, %miss : i64
    cf.cond_br %initial, ^start(%ms : i64), ^with_gap
  ^with_gap:
    %tail = llvm.load %last : !llvm.ptr -> i64
    cf.br ^start(%tail : i64)
  ^start(%gap_start: i64):
    %gap_len = arith.subi %ms, %gap_start : i64
    %replace_start = arith.addi %oldlen, %gap_len : i64
    %removed = arith.subi %me, %ms : i64
    %literal_same_size = arith.cmpi eq, %rlen, %removed : i64
    %check_literal = arith.andi %plain, %literal_same_size : i1
    cf.cond_br %check_literal, ^compare_literal, ^expand
  ^compare_literal:
    %text = llvm.call @pt_borrow_text() : () -> i64
    %match_text = arith.addi %text, %ms : i64
    %literal_same = llvm.call @bytes_equal(%match_text, %repl, %removed) : (i64,i64,i64) -> i1
    cf.cond_br %literal_same, ^out(%z : i64), ^expand
  ^expand:
    cf.cond_br %plain, ^render(%replace_start : i64), ^check_gap_capacity
  ^check_gap_capacity:
    // Use the final offset when an identical expansion fits there already.
    // Otherwise postpone growing for the gap until the expansion differs.
    %identity_end = arith.addi %replace_start, %removed : i64
    %capacity = llvm.load %ocp : !llvm.ptr -> i64
    %fits = arith.cmpi ule, %identity_end, %capacity : i64
    %render_at = arith.select %fits, %replace_start, %oldlen : i64
    cf.br ^render(%render_at : i64)
  ^render(%write_at: i64):
    llvm.store %write_at, %olp : i64, !llvm.ptr
    cf.cond_br %plain, ^append_literal, ^expand_caps
  ^append_literal:
    %appended = llvm.call @sub_append(%repl, %rlen) : (i64,i64) -> i64
    cf.br ^expanded(%appended : i64)
  ^expand_caps:
    %breaks = llvm.call @sub_expand_caps(%ms, %me, %repl, %rlen, %caps) : (i64,i64,i64,i64,i64) -> i64
    cf.br ^expanded(%breaks : i64)
  ^expanded(%expanded: i64):
    %failed = arith.cmpi slt, %expanded, %z : i64
    cf.cond_br %failed, ^out(%expanded : i64), ^compare_size
  ^compare_size:
    %written_end = llvm.load %olp : !llvm.ptr -> i64
    %inserted = arith.subi %written_end, %write_at : i64
    %same_size = arith.cmpi eq, %inserted, %removed : i64
    %dynamic = arith.xori %plain, %true : i1
    %check_expansion = arith.andi %dynamic, %same_size : i1
    cf.cond_br %check_expansion, ^compare, ^position
  ^compare:
    %base = llvm.call @pt_borrow_text() : () -> i64
    %src = arith.addi %base, %ms : i64
    %out = llvm.load %obp : !llvm.ptr -> i64
    %replacement = arith.addi %out, %write_at : i64
    %same = llvm.call @bytes_equal(%src, %replacement, %removed) : (i64,i64,i64) -> i1
    cf.cond_br %same, ^unchanged, ^position
  ^unchanged:
    llvm.store %oldlen, %olp : i64, !llvm.ptr
    cf.br ^out(%z : i64)
  ^position:
    %replace_end = arith.addi %replace_start, %inserted : i64
    %wrong_offset = arith.cmpi ne, %write_at, %replace_start : i64
    %has_expansion = arith.cmpi ne, %inserted, %z : i64
    %needs_move = arith.andi %wrong_offset, %has_expansion : i1
    cf.cond_br %needs_move, ^reserve_gap, ^gap
  ^reserve_gap:
    %space = llvm.call @ensure_mapping(%obp, %ocp, %replace_end) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %space_error = arith.cmpi slt, %space, %z : i64
    cf.cond_br %space_error, ^out(%space : i64), ^move_expansion
  ^move_expansion:
    %storage = llvm.load %obp : !llvm.ptr -> i64
    %src_expansion = arith.addi %storage, %write_at : i64
    %dst_expansion = arith.addi %storage, %replace_start : i64
    %moved = llvm.call @memmove(%dst_expansion, %src_expansion, %inserted) : (i64,i64,i64) -> i64
    cf.br ^copy_gap
  ^gap:
    %has_gap = arith.cmpi ne, %gap_len, %z : i64
    cf.cond_br %has_gap, ^copy_gap, ^record
  ^copy_gap:
    llvm.store %oldlen, %olp : i64, !llvm.ptr
    %gap_copy = llvm.call @sub_copy_doc(%gap_start, %ms) : (i64,i64) -> i64
    %gap_error = arith.cmpi slt, %gap_copy, %z : i64
    cf.cond_br %gap_error, ^out(%gap_copy : i64), ^record
  ^record:
    llvm.store %replace_end, %olp : i64, !llvm.ptr
    %splice_start = arith.select %initial, %ms, %prior : i64
    llvm.store %splice_start, %first : i64, !llvm.ptr
    llvm.store %me, %last : i64, !llvm.ptr
    %at_or_before = arith.cmpi ule, %ms, %cursor : i64
    cf.cond_br %at_or_before, ^map_cursor, ^out(%expanded : i64)
  ^map_cursor:
    %gap_offset = arith.subi %cursor, %me : i64
    %after_replacement = arith.addi %replace_end, %gap_offset : i64
    %inside = arith.cmpi ult, %cursor, %me : i64
    %relative = arith.select %inside, %replace_start, %after_replacement : i64
    %new_cursor = arith.addi %splice_start, %relative : i64
    llvm.store %new_cursor, %mapped : i64, !llvm.ptr
    cf.br ^out(%expanded : i64)
  ^out(%status: i64):
    llvm.return %status : i64
  }

  // Return the number of matches (or an error) and added line breaks.
  llvm.func internal @sub_regex_line(%ls: i64, %le: i64, %prog: i64, %caps: i64,
                                      %repl: i64, %rlen: i64, %global: i1, %no_output: i1, %plain: i1,
                                      %first: !llvm.ptr, %last: !llvm.ptr,
                                      %cursor: i64, %mapped: !llvm.ptr) -> !llvm.struct<(i64,i64)> {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %miss = llvm.mlir.constant(-1 : i64) : i64
    %no = arith.constant false
    %yes = arith.constant true
    cf.br ^find(%ls, %z, %z, %no : i64,i64,i64,i1)
  ^find(%pos: i64, %hits: i64, %breaks: i64, %after_nonempty: i1):
    %r = llvm.call @rx_search(%prog, %pos, %le, %caps) : (i64,i64,i64,i64) -> i64
    %hit = arith.cmpi sge, %r, %z : i64
    cf.cond_br %hit, ^match, ^no_match
  ^no_match:
    %limited = arith.cmpi slt, %r, %miss : i64
    cf.cond_br %limited, ^limit, ^done(%hits, %breaks : i64,i64)
  ^limit:
    %reported = llvm.call @rx_report_limit() : () -> i64
    cf.br ^done(%reported, %breaks : i64,i64)
  ^match:
    %ep = llvm.mlir.addressof @g_rx_match_end : !llvm.ptr
    %me = llvm.load %ep : !llvm.ptr -> i64
    %zero_width = arith.cmpi eq, %r, %me : i64
    // A null match immediately after a consuming one is not another hit.
    %at_pos = arith.cmpi eq, %r, %pos : i64
    %after_match = arith.andi %after_nonempty, %at_pos : i1
    %same_end = arith.andi %zero_width, %after_match : i1
    cf.cond_br %same_end, ^next_scalar(%hits, %breaks : i64,i64), ^accept
  ^accept:
    cf.cond_br %no_output, ^matched(%breaks : i64), ^stage
  ^stage:
    %staged = llvm.call @sub_stage_match(%r, %me, %caps, %repl, %rlen, %plain, %first, %last, %cursor, %mapped) : (i64,i64,i64,i64,i64,i1,!llvm.ptr,!llvm.ptr,i64,!llvm.ptr) -> i64
    %stage_error = arith.cmpi slt, %staged, %z : i64
    cf.cond_br %stage_error, ^memory, ^merge
  ^merge:
    %total_breaks = arith.addi %breaks, %staged : i64
    cf.br ^matched(%total_breaks : i64)
  ^memory:
    %memory_error = llvm.call @edit_memory_error(%staged) : (i64) -> i64
    cf.br ^done(%memory_error, %breaks : i64,i64)
  ^matched(%line_breaks: i64):
    %total = arith.addi %hits, %one : i64
    %can_advance = arith.cmpi ult, %me, %le : i64
    %again = arith.andi %global, %can_advance : i1
    cf.cond_br %again, ^advance, ^done(%total, %line_breaks : i64,i64)
  ^advance:
    cf.cond_br %zero_width, ^next_scalar(%total, %line_breaks : i64,i64), ^find(%me, %total, %line_breaks, %yes : i64,i64,i64,i1)
  ^next_scalar(%seen: i64, %seen_breaks: i64):
    %bytes = llvm.call @utf8_len_at(%me) : (i64) -> i64
    %next = arith.addi %me, %bytes : i64
    // Landing on the terminator by forced advancement is not a new search.
    %still_on_line = arith.cmpi ult, %next, %le : i64
    cf.cond_br %still_on_line, ^find(%next, %seen, %seen_breaks, %no : i64,i64,i64,i1), ^done(%seen, %seen_breaks : i64,i64)
  ^done(%result: i64, %added: i64):
    %empty = llvm.mlir.undef : !llvm.struct<(i64,i64)>
    %with_count = llvm.insertvalue %result, %empty[0] : !llvm.struct<(i64,i64)>
    %out = llvm.insertvalue %added, %with_count[1] : !llvm.struct<(i64,i64)>
    llvm.return %out : !llvm.struct<(i64,i64)>
  }

  llvm.func internal @sub_expand_caps(%ms: i64, %me: i64, %repl: i64, %rlen: i64, %caps: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %bs = llvm.mlir.constant(92 : i64) : i64
    %amp = llvm.mlir.constant(38 : i64) : i64
    %d0 = llvm.mlir.constant(48 : i64) : i64
    %d9 = llvm.mlir.constant(57 : i64) : i64
    %rn = llvm.mlir.constant(114 : i64) : i64
    %nl = llvm.mlir.constant(10 : i64) : i64
    cf.br ^loop(%z, %z : i64,i64)
  ^loop(%i: i64, %breaks: i64):
    %done = arith.cmpi uge, %i, %rlen : i64
    cf.cond_br %done, ^out, ^body
  ^body:
    %b = llvm.call @load_byte(%repl, %i) : (i64, i64) -> i64
    %isamp = arith.cmpi eq, %b, %amp : i64
    cf.cond_br %isamp, ^whole, ^bschk
  ^whole:
    %cw = llvm.call @sub_copy_doc(%ms, %me) : (i64, i64) -> i64
    %nj = arith.addi %i, %one : i64
    cf.br ^written(%nj, %cw, %breaks : i64,i64,i64)
  ^bschk:
    %isbs = arith.cmpi eq, %b, %bs : i64
    cf.cond_br %isbs, ^esc, ^lit(%i, %b : i64,i64)
  ^esc:
    %nx = arith.addi %i, %one : i64
    %has = arith.cmpi ult, %nx, %rlen : i64
    cf.cond_br %has, ^escbody(%nx : i64), ^lit(%i, %bs : i64,i64)
  ^escbody(%nx2: i64):
    %c = llvm.call @load_byte(%repl, %nx2) : (i64, i64) -> i64
    %ge = arith.cmpi uge, %c, %d0 : i64
    %le = arith.cmpi ule, %c, %d9 : i64
    %iscap = arith.andi %ge, %le : i1
    cf.cond_br %iscap, ^capture(%nx2, %c : i64, i64), ^singlesc(%nx2, %c : i64, i64)
  ^capture(%nx3: i64, %cv: i64):
    %slot = arith.subi %cv, %d0 : i64
    %st = llvm.call @rx_capture(%caps, %slot) : (i64, i64) -> i64
    %eaddr = llvm.mlir.addressof @g_rx_match_end : !llvm.ptr
    %en = llvm.load %eaddr : !llvm.ptr -> i64
    %cc = llvm.call @sub_copy_doc(%st, %en) : (i64, i64) -> i64
    %nn = arith.addi %nx3, %one : i64
    cf.br ^written(%nn, %cc, %breaks : i64,i64,i64)
  ^singlesc(%nx4: i64, %c2: i64):
    %isr = arith.cmpi eq, %c2, %rn : i64
    %v = arith.select %isr, %nl, %c2 : i64
    cf.br ^lit(%nx4, %v : i64,i64)
  ^lit(%at: i64, %literal: i64):
    %wl = llvm.call @sub_out_byte(%literal) : (i64) -> i64
    %nn3 = arith.addi %at, %one : i64
    %line_break = arith.cmpi eq, %literal, %nl : i64
    %added = arith.extui %line_break : i1 to i64
    %total = arith.addi %breaks, %added : i64
    cf.br ^written(%nn3, %wl, %total : i64,i64,i64)
  ^written(%next: i64, %err: i64, %total_breaks: i64):
    %bad = arith.cmpi slt, %err, %z : i64
    cf.cond_br %bad, ^fail(%err : i64), ^loop(%next, %total_breaks : i64,i64)
  ^fail(%error: i64):
    llvm.return %error : i64
  ^out:
    llvm.return %breaks : i64
  }

  // Return the compiled program and its source, without changing Ex history.
  // A program is positive, -1 for invalid regex, or -2 if already diagnosed.
  llvm.func internal @ex_compile_prior_pattern() -> !llvm.struct<(i64,i64,i64)> {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %bad = llvm.mlir.constant(-1 : i64) : i64
    %reported = llvm.mlir.constant(-2 : i64) : i64
    %exlenp = llvm.mlir.addressof @g_ex_pattern_len : !llvm.ptr
    %exlen = llvm.load %exlenp : !llvm.ptr -> i64
    %known = arith.cmpi ne, %exlen, %zero : i64
    cf.cond_br %known, ^prepare_ex, ^reuse_search
  ^prepare_ex:
    %exp = llvm.mlir.addressof @g_ex_pattern : !llvm.ptr
    %ex = llvm.load %exp : !llvm.ptr -> i64
    %prior = llvm.call @rx_compile(%ex, %exlen) : (i64,i64) -> i64
    cf.br ^result(%prior, %ex, %exlen : i64,i64,i64)
  ^reuse_search:
    %lp = llvm.mlir.addressof @g_last_len : !llvm.ptr
    %last_len = llvm.load %lp : !llvm.ptr -> i64
    %missing = arith.cmpi eq, %last_len, %zero : i64
    cf.cond_br %missing, ^no_pattern, ^prepare
  ^no_pattern:
    %message = llvm.mlir.addressof @m_no_ex_pattern : !llvm.ptr
    %length = llvm.mlir.constant(26 : i64) : i64
    %status = llvm.call @set_status_global(%message, %length) : (!llvm.ptr,i64) -> i64
    cf.br ^result(%reported, %zero, %zero : i64,i64,i64)
  ^prepare:
    %ok = llvm.call @search_prepare_program() : () -> i1
    cf.cond_br %ok, ^cached, ^result(%bad, %zero, %zero : i64,i64,i64)
  ^cached:
    %pp = llvm.mlir.addressof @g_rx_prog_len : !llvm.ptr
    %program = llvm.load %pp : !llvm.ptr -> i64
    %sp = llvm.mlir.addressof @g_last : !llvm.ptr
    %search = llvm.load %sp : !llvm.ptr -> i64
    cf.br ^result(%program, %search, %last_len : i64,i64,i64)
  ^result(%value: i64, %source: i64, %length_out: i64):
    %undef = llvm.mlir.undef : !llvm.struct<(i64,i64,i64)>
    %r0 = llvm.insertvalue %value, %undef[0] : !llvm.struct<(i64,i64,i64)>
    %r1 = llvm.insertvalue %source, %r0[1] : !llvm.struct<(i64,i64,i64)>
    %r2 = llvm.insertvalue %length_out, %r1[2] : !llvm.struct<(i64,i64,i64)>
    llvm.return %r2 : !llvm.struct<(i64,i64,i64)>
  }

  llvm.func internal @ex_reserve_pattern(%len: i64) -> i64 {
    %savedp = llvm.mlir.addressof @g_ex_pattern : !llvm.ptr
    %savedcap = llvm.mlir.addressof @g_ex_pattern_cap : !llvm.ptr
    %storage = llvm.call @ensure_mapping(%savedp, %savedcap, %len) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    llvm.return %storage : i64
  }

  llvm.func internal @ex_save_pattern(%pattern: i64, %len: i64) {
    %savedp = llvm.mlir.addressof @g_ex_pattern : !llvm.ptr
    %saved = llvm.load %savedp : !llvm.ptr -> i64
    %copied = llvm.call @memcpy(%saved, %pattern, %len) : (i64,i64,i64) -> i64
    %lenp = llvm.mlir.addressof @g_ex_pattern_len : !llvm.ptr
    llvm.store %len, %lenp : i64, !llvm.ptr
    llvm.return
  }

  // :global publishes a nonempty pattern as soon as it compiles.
  llvm.func internal @ex_compile_pattern(%pattern: i64, %len: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %reported = llvm.mlir.constant(-2 : i64) : i64
    %empty = arith.cmpi eq, %len, %zero : i64
    cf.cond_br %empty, ^reuse, ^compile
  ^reuse:
    %prior = llvm.call @ex_compile_prior_pattern() : () -> !llvm.struct<(i64,i64,i64)>
    %reused = llvm.extractvalue %prior[0] : !llvm.struct<(i64,i64,i64)>
    cf.br ^result(%reused : i64)
  ^compile:
    %compiled = llvm.call @rx_compile(%pattern, %len) : (i64,i64) -> i64
    %invalid = arith.cmpi slt, %compiled, %zero : i64
    cf.cond_br %invalid, ^result(%compiled : i64), ^reserve
  ^reserve:
    %storage = llvm.call @ex_reserve_pattern(%len) : (i64) -> i64
    %failed = arith.cmpi slt, %storage, %zero : i64
    cf.cond_br %failed, ^memory, ^remember
  ^memory:
    %error = llvm.call @search_report_memory_error() : () -> i64
    cf.br ^result(%reported : i64)
  ^remember:
    llvm.call @ex_save_pattern(%pattern, %len) : (i64,i64) -> ()
    cf.br ^result(%compiled : i64)
  ^result(%value: i64):
    llvm.return %value : i64
  }

  llvm.mlir.global internal @g_ex_pattern(0 : i64) : i64
  llvm.mlir.global internal @g_ex_pattern_cap(0 : i64) : i64
  llvm.mlir.global internal @g_ex_pattern_len(0 : i64) : i64
  llvm.mlir.global internal constant @m_no_ex_pattern("No previous search pattern") : !llvm.array<26 x i8>

  llvm.mlir.global internal @g_sub_history(0 : i64) : i64
  llvm.mlir.global internal @g_sub_history_cap(0 : i64) : i64
  llvm.mlir.global internal @g_sub_pattern_len(0 : i64) : i64
  llvm.mlir.global internal @g_sub_replacement_len(0 : i64) : i64
  llvm.mlir.global internal @g_sub_flags(0 : i64) : i64
  llvm.mlir.global internal @g_sub_case(-1 : i64) : i64
  llvm.mlir.global internal constant @m_no_substitute("No previous substitute") : !llvm.array<22 x i8>
  llvm.mlir.global internal constant @m_sub_matches(" matches on ") : !llvm.array<12 x i8>
  llvm.mlir.global internal constant @m_sub_lines(" lines") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @m_sub_count_invalid("Invalid substitution count") : !llvm.array<26 x i8>

  llvm.func internal @sub_count_status(%matches: i64, %lines: i64) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %four = llvm.mlir.constant(4 : i64) : i64
    %five = llvm.mlir.constant(5 : i64) : i64
    %six = llvm.mlir.constant(6 : i64) : i64
    %eight = llvm.mlir.constant(8 : i64) : i64
    %sp = llvm.mlir.addressof @g_status : !llvm.ptr
    %dst = llvm.load %sp : !llvm.ptr -> i64
    %m = llvm.call @u64str(%matches, %dst) : (i64,i64) -> i64
    %one_match = arith.cmpi eq, %matches, %one : i64
    %word_size = arith.select %one_match, %six, %eight : i64
    %word = llvm.mlir.addressof @m_sub_matches : !llvm.ptr
    %word_src = llvm.ptrtoint %word : !llvm.ptr to i64
    %word_dst = arith.addi %dst, %m : i64
    %copied = llvm.call @memcpy(%word_dst, %word_src, %word_size) : (i64,i64,i64) -> i64
    %on_src = arith.addi %word_src, %eight : i64
    %on_dst = arith.addi %word_dst, %word_size : i64
    %on_copy = llvm.call @memcpy(%on_dst, %on_src, %four) : (i64,i64,i64) -> i64
    %line_dst = arith.addi %on_dst, %four : i64
    %n = llvm.call @u64str(%lines, %line_dst) : (i64,i64) -> i64
    %one_line = arith.cmpi eq, %lines, %one : i64
    %tail_size = arith.select %one_line, %five, %six : i64
    %tail = llvm.mlir.addressof @m_sub_lines : !llvm.ptr
    %tail_src = llvm.ptrtoint %tail : !llvm.ptr to i64
    %tail_dst = arith.addi %line_dst, %n : i64
    %tail_copy = llvm.call @memcpy(%tail_dst, %tail_src, %tail_size) : (i64,i64,i64) -> i64
    %end = arith.addi %tail_dst, %tail_size : i64
    %len = arith.subi %end, %dst : i64
    %status = llvm.call @set_status_len(%len) : (i64) -> i64
    llvm.return %status : i64
  }

  llvm.func internal @substitute(%arg: i64, %bufend: i64, %first: i64, %last: i64, %amp_command: i1) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %four = llvm.mlir.constant(4 : i64) : i64
    %none = llvm.mlir.constant(-1 : i64) : i64
    %on = arith.constant true
    %gflag = llvm.mlir.constant(103 : i64) : i64
    %eflag = llvm.mlir.constant(101 : i64) : i64
    %nflag = llvm.mlir.constant(110 : i64) : i64
    %iflag = llvm.mlir.constant(105 : i64) : i64
    %Iflag = llvm.mlir.constant(73 : i64) : i64
    %amp = llvm.mlir.constant(38 : i64) : i64
    %space = llvm.mlir.constant(32 : i64) : i64
    %flags_slot = llvm.mlir.addressof @g_sub_flags : !llvm.ptr
    %case_slot = llvm.mlir.addressof @g_sub_case : !llvm.ptr
    %args = llvm.call @skip_spaces(%arg) : (i64) -> i64
    %delim = llvm.call @load_byte(%args, %z) : (i64,i64) -> i64
    %has_delimiter = llvm.call @sub_is_delimiter(%delim) : (i64) -> i1
    %visit_pattern = arith.xori %amp_command, %on : i1
    %explicit = arith.andi %has_delimiter, %visit_pattern : i1
    cf.cond_br %explicit, ^pattern, ^reuse
  ^pattern:
    %p1 = arith.addi %args, %one : i64
    %patend = llvm.call @sub_find_byte(%p1, %bufend, %delim) : (i64,i64,i64) -> i64
    %okpat = arith.cmpi sge, %patend, %z : i64
    cf.cond_br %okpat, ^repl, ^delete_pattern
  ^delete_pattern:
    %whole_pattern = arith.subi %bufend, %p1 : i64
    cf.br ^parse_flags(%p1, %whole_pattern, %bufend, %z, %bufend : i64,i64,i64,i64,i64)
  ^repl:
    %repstart = arith.addi %patend, %one : i64
    %repend = llvm.call @sub_find_byte(%repstart, %bufend, %delim) : (i64,i64,i64) -> i64
    %okrep = arith.cmpi sge, %repend, %z : i64
    %rep_limit = arith.select %okrep, %repend, %bufend : i64
    %plen = arith.subi %patend, %p1 : i64
    %rlen = arith.subi %rep_limit, %repstart : i64
    %after = arith.addi %repend, %one : i64
    %flagstart = arith.select %okrep, %after, %bufend : i64
    cf.br ^parse_flags(%p1, %plen, %repstart, %rlen, %flagstart : i64,i64,i64,i64,i64)
  ^reuse:
    %plp = llvm.mlir.addressof @g_sub_pattern_len : !llvm.ptr
    %saved_plen = llvm.load %plp : !llvm.ptr -> i64
    %missing = arith.cmpi eq, %saved_plen, %z : i64
    cf.cond_br %missing, ^no_sub, ^history
  ^history:
    %hp = llvm.mlir.addressof @g_sub_history : !llvm.ptr
    %saved_pattern = llvm.load %hp : !llvm.ptr -> i64
    %saved_replacement = arith.addi %saved_pattern, %saved_plen : i64
    %rlp = llvm.mlir.addressof @g_sub_replacement_len : !llvm.ptr
    %saved_rlen = llvm.load %rlp : !llvm.ptr -> i64
    cf.br ^parse_flags(%saved_pattern, %saved_plen, %saved_replacement, %saved_rlen, %args : i64,i64,i64,i64,i64)
  ^no_sub:
    %msg = llvm.mlir.addressof @m_no_substitute : !llvm.ptr
    %len = llvm.mlir.constant(22 : i64) : i64
    %missing_status = llvm.call @set_status_global(%msg, %len) : (!llvm.ptr,i64) -> i64
    llvm.return %none : i64
  ^parse_flags(%pat: i64, %patlen: i64, %replacement: i64, %replacement_len: i64, %flags_start: i64):
    %marker = llvm.call @load_byte(%flags_start, %z) : (i64,i64) -> i64
    %reuse_flags = arith.cmpi eq, %marker, %amp : i64
    cf.cond_br %reuse_flags, ^previous_flags, ^flags(%flags_start, %z, %none : i64,i64,i64)
  ^previous_flags:
    %prior_flags = llvm.load %flags_slot : !llvm.ptr -> i64
    %prior_case = llvm.load %case_slot : !llvm.ptr -> i64
    %next_flag = arith.addi %flags_start, %one : i64
    cf.br ^flags(%next_flag, %prior_flags, %prior_case : i64,i64,i64)
  ^flags(%fp: i64, %bits: i64, %case: i64):
    %done_flags = arith.cmpi eq, %fp, %bufend : i64
    cf.cond_br %done_flags, ^compile(%first, %last : i64,i64), ^flag
  ^flag:
    %fb = llvm.call @load_byte(%fp, %z) : (i64,i64) -> i64
    %spaced = arith.cmpi eq, %fb, %space : i64
    cf.cond_br %spaced, ^trailing, ^flag_value
  ^trailing:
    %tail = llvm.call @skip_spaces(%fp) : (i64) -> i64
    %at_end = arith.cmpi eq, %tail, %bufend : i64
    cf.cond_br %at_end, ^compile(%first, %last : i64,i64), ^parse_count(%tail : i64)
  ^flag_value:
    %isg = arith.cmpi eq, %fb, %gflag : i64
    %ise = arith.cmpi eq, %fb, %eflag : i64
    %isn = arith.cmpi eq, %fb, %nflag : i64
    %isi = arith.cmpi eq, %fb, %iflag : i64
    %isI = arith.cmpi eq, %fb, %Iflag : i64
    %is_case = arith.ori %isi, %isI : i1
    %is_en = arith.ori %ise, %isn : i1
    %other_flag = arith.ori %is_en, %isg : i1
    %valid = arith.ori %other_flag, %is_case : i1
    %gmask = arith.extui %isg : i1 to i64
    %toggled = arith.xori %bits, %gmask : i64
    %emask = arith.select %ise, %two, %z : i64
    %nmask = arith.select %isn, %four, %z : i64
    %enable = arith.ori %emask, %nmask : i64
    %new_bits = arith.ori %toggled, %enable : i64
    %case_value = arith.extui %isi : i1 to i64
    %new_case = arith.select %is_case, %case_value, %case : i64
    %fp_next = arith.addi %fp, %one : i64
    cf.cond_br %valid, ^flags(%fp_next, %new_bits, %new_case : i64,i64,i64), ^parse_count(%fp : i64)
  ^parse_count(%digits: i64):
    %decimal = llvm.call @ex_decimal(%digits) : (i64) -> !llvm.struct<(i64,i64)>
    %count_end = llvm.extractvalue %decimal[0] : !llvm.struct<(i64,i64)>
    %number = llvm.extractvalue %decimal[1] : !llvm.struct<(i64,i64)>
    %limit = arith.constant 2147483647 : i64
    %overflow = arith.cmpi eq, %count_end, %z : i64
    %too_large = arith.cmpi ugt, %number, %limit : i64
    %bad_count = arith.ori %overflow, %too_large : i1
    cf.cond_br %bad_count, ^invalid_count, ^count_tail
  ^count_tail:
    %has_digits = arith.cmpi ne, %count_end, %digits : i64
    %count_rest = llvm.call @skip_spaces(%count_end) : (i64) -> i64
    %only_count = arith.cmpi eq, %count_rest, %bufend : i64
    %complete = arith.andi %has_digits, %only_count : i1
    cf.cond_br %complete, ^count_value, ^bad
  ^count_value:
    %positive = arith.cmpi ne, %number, %z : i64
    cf.cond_br %positive, ^extend_range, ^zero_count
  ^zero_count:
    %quiet_bit = arith.andi %bits, %two : i64
    %quiet = arith.cmpi ne, %quiet_bit, %z : i64
    cf.cond_br %quiet, ^out, ^invalid_count
  ^extend_range:
    // A count starts on the last addressed row and stops at real EOF.
    %remaining = arith.subi %number, %one : i64
    %real = llvm.call @real_line_count() : () -> i64
    %available = arith.subi %real, %last : i64
    %extra = arith.minui %remaining, %available : i64
    %count_last = arith.addi %last, %extra : i64
    cf.br ^compile(%last, %count_last : i64,i64)
  ^compile(%range_first: i64, %stop: i64):
    %has_pattern = arith.cmpi ne, %patlen, %z : i64
    %updates_ex = arith.andi %explicit, %has_pattern : i1
    cf.cond_br %has_pattern, ^compile_source, ^compile_prior
  ^compile_source:
    %prog = llvm.call @rx_compile(%pat, %patlen) : (i64,i64) -> i64
    cf.br ^compiled(%prog, %pat, %patlen : i64,i64,i64)
  ^compile_prior:
    %prior = llvm.call @ex_compile_prior_pattern() : () -> !llvm.struct<(i64,i64,i64)>
    %reused = llvm.extractvalue %prior[0] : !llvm.struct<(i64,i64,i64)>
    %source = llvm.extractvalue %prior[1] : !llvm.struct<(i64,i64,i64)>
    %source_len = llvm.extractvalue %prior[2] : !llvm.struct<(i64,i64,i64)>
    cf.br ^compiled(%reused, %source, %source_len : i64,i64,i64)
  ^compiled(%program: i64, %resolved_pattern: i64, %resolved_len: i64):
    %badprog = arith.cmpi eq, %program, %none : i64
    cf.cond_br %badprog, ^badpattern, ^already_reported
  ^already_reported:
    %reported = arith.cmpi slt, %program, %z : i64
    cf.cond_br %reported, ^compile_error, ^begin
  ^compile_error:
    llvm.return %program : i64
  ^begin:
    %global_bit = arith.andi %bits, %one : i64
    %error_bit = arith.andi %bits, %two : i64
    %count_bit = arith.andi %bits, %four : i64
    %glob = arith.cmpi ne, %global_bit, %z : i64
    %suppress = arith.cmpi ne, %error_bit, %z : i64
    %count_only = arith.cmpi ne, %count_bit, %z : i64
    %icoldp = llvm.mlir.addressof @g_ignorecase : !llvm.ptr
    %icold = llvm.load %icoldp : !llvm.ptr -> i64
    %default_case = arith.cmpi eq, %case, %none : i64
    %ignore_case = arith.select %default_case, %icold, %case : i64
    llvm.store %ignore_case, %icoldp : i64, !llvm.ptr
    %prgp = llvm.mlir.addressof @g_rx_prog : !llvm.ptr
    %progaddr = llvm.load %prgp : !llvm.ptr -> i64
    %capsp = llvm.mlir.addressof @g_rx_caps : !llvm.ptr
    %caps = llvm.load %capsp : !llvm.ptr -> i64
    %firstp = llvm.alloca %one x i64 : (i64) -> !llvm.ptr
    %lastp = llvm.alloca %one x i64 : (i64) -> !llvm.ptr
    %mapped = llvm.alloca %one x i64 : (i64) -> !llvm.ptr
    %cp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cursor = llvm.load %cp : !llvm.ptr -> i64
    llvm.store %cursor, %mapped : i64, !llvm.ptr
    llvm.store %none, %firstp : i64, !llvm.ptr
    %olp = llvm.mlir.addressof @g_sub_out_len : !llvm.ptr
    llvm.store %z, %olp : i64, !llvm.ptr
    %off = arith.constant false
    cf.cond_br %count_only, ^start_scan(%on, %off : i1,i1), ^check_short
  ^check_short:
    %single = arith.cmpi eq, %replacement_len, %one : i64
    %pair = arith.cmpi eq, %replacement_len, %two : i64
    %short = arith.ori %single, %pair : i1
    cf.cond_br %short, ^check_identity, ^classify
  ^check_identity:
    %first_byte = llvm.call @load_byte(%replacement, %z) : (i64,i64) -> i64
    %is_amp = arith.cmpi eq, %first_byte, %amp : i64
    %amp_only = arith.andi %single, %is_amp : i1
    %bs = llvm.mlir.constant(92 : i64) : i64
    %escaped = arith.cmpi eq, %first_byte, %bs : i64
    %capture = arith.andi %pair, %escaped : i1
    cf.cond_br %capture, ^check_capture, ^identity(%amp_only : i1)
  ^check_capture:
    %digit = llvm.call @load_byte(%replacement, %one) : (i64,i64) -> i64
    %c0 = llvm.mlir.constant(48 : i64) : i64
    %whole_match = arith.cmpi eq, %digit, %c0 : i64
    cf.br ^identity(%whole_match : i1)
  ^identity(%same: i1):
    cf.cond_br %same, ^start_scan(%on, %off : i1,i1), ^classify
  ^classify:
    %plain_replacement = llvm.call @sub_plain_replacement(%replacement, %replacement_len) : (i64,i64) -> i1
    cf.br ^start_scan(%off, %plain_replacement : i1,i1)
  ^start_scan(%no_output: i1, %plain: i1):
    %display = llvm.call @line_count_now() : () -> i64
    %row = arith.subi %range_first, %one : i64
    %start = llvm.call @line_start(%row) : (i64) -> i64
    %fold_count = llvm.mlir.addressof @g_fold_count : !llvm.ptr
    %nfolds = llvm.load %fold_count : !llvm.ptr -> i64
    %track_folds = arith.cmpi ne, %nfolds, %z : i64
    %expansions = llvm.mlir.addressof @g_pt_io : !llvm.ptr
    %expansion_cap = llvm.mlir.addressof @g_pt_io_cap : !llvm.ptr
    %pair_size = llvm.mlir.constant(16 : i64) : i64
    cf.br ^line(%row, %start, %z, %z, %z, %z : i64,i64,i64,i64,i64,i64)
  ^line(%ln: i64, %ls: i64, %breaks: i64, %matches: i64, %lines: i64, %nsplits: i64):
    %finished = arith.cmpi uge, %ln, %stop : i64
    cf.cond_br %finished, ^scan_result, ^scan
  ^scan:
    %next = arith.addi %ln, %one : i64
    %ns = llvm.call @line_start(%next) : (i64) -> i64
    %terminated = arith.cmpi ult, %next, %display : i64
    %delimiter_bytes = arith.extui %terminated : i1 to i64
    %le = arith.subi %ns, %delimiter_bytes : i64
    %staged_line = llvm.call @sub_regex_line(%ls, %le, %progaddr, %caps, %replacement, %replacement_len, %glob, %no_output, %plain, %firstp, %lastp, %cursor, %mapped) : (i64,i64,i64,i64,i64,i64,i1,i1,i1,!llvm.ptr,!llvm.ptr,i64,!llvm.ptr) -> !llvm.struct<(i64,i64)>
    %line_matches = llvm.extractvalue %staged_line[0] : !llvm.struct<(i64,i64)>
    %line_breaks = llvm.extractvalue %staged_line[1] : !llvm.struct<(i64,i64)>
    %scan_error = arith.cmpi slt, %line_matches, %z : i64
    cf.cond_br %scan_error, ^finish(%line_matches : i64), ^tally
  ^tally:
    %more_breaks = arith.addi %breaks, %line_breaks : i64
    %matched_line = arith.cmpi sgt, %line_matches, %z : i64
    %line_delta = arith.extui %matched_line : i1 to i64
    %more_matches = arith.addi %matches, %line_matches : i64
    %more_lines = arith.addi %lines, %line_delta : i64
    %line_split = arith.cmpi ne, %line_breaks, %z : i64
    %record_split = arith.andi %track_folds, %line_split : i1
    cf.cond_br %record_split, ^reserve_split, ^line(%next, %ns, %more_breaks, %more_matches, %more_lines, %nsplits : i64,i64,i64,i64,i64,i64)
  ^reserve_split:
    %more_splits = arith.addi %nsplits, %one : i64
    %split_bytes = arith.muli %more_splits, %pair_size : i64
    %split_space = llvm.call @ensure_mapping(%expansions, %expansion_cap, %split_bytes) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %split_failed = arith.cmpi slt, %split_space, %z : i64
    cf.cond_br %split_failed, ^memory(%split_space : i64), ^record_split
  ^record_split:
    // Only split rows need records. Each holds the running number of extra
    // rows through this original row, including all its global matches.
    %expansion_base = llvm.load %expansions : !llvm.ptr -> i64
    %split_offset = arith.muli %nsplits, %pair_size : i64
    %split_at = arith.addi %expansion_base, %split_offset : i64
    %stored_row = llvm.call @store_u64(%split_at, %z, %ln) : (i64,i64,i64) -> i64
    %stored_breaks = llvm.call @store_u64(%split_at, %one, %more_breaks) : (i64,i64,i64) -> i64
    cf.br ^line(%next, %ns, %more_breaks, %more_matches, %more_lines, %more_splits : i64,i64,i64,i64,i64,i64)
  ^scan_result:
    %none_found = arith.cmpi eq, %matches, %z : i64
    %errors = arith.xori %suppress, %on : i1
    %not_found = arith.andi %none_found, %errors : i1
    cf.cond_br %not_found, ^nomatch, ^check_count
  ^check_count:
    cf.cond_br %count_only, ^counted, ^staged
  ^counted:
    %count_status = llvm.call @sub_count_status(%matches, %lines) : (i64,i64) -> i64
    cf.br ^remember_only
  ^staged:
    %from = llvm.load %firstp : !llvm.ptr -> i64
    %nothing_changed = arith.cmpi eq, %from, %none : i64
    cf.cond_br %nothing_changed, ^remember_only, ^staged_replacement
  ^staged_replacement:
    %to = llvm.load %lastp : !llvm.ptr -> i64
    %removed = arith.subi %to, %from : i64
    %inserted = llvm.load %olp : !llvm.ptr -> i64
    %obp = llvm.mlir.addressof @g_sub_out : !llvm.ptr
    %out = llvm.load %obp : !llvm.ptr -> i64
    %base = llvm.call @pt_borrow_text() : () -> i64
    %src = arith.addi %base, %from : i64
    %same_size = arith.cmpi eq, %removed, %inserted : i64
    cf.cond_br %same_size, ^compare, ^geometry
  ^compare:
    %unchanged = llvm.call @bytes_equal(%src, %out, %removed) : (i64,i64,i64) -> i1
    cf.cond_br %unchanged, ^remember_only, ^geometry
  ^geometry:
    %split = arith.cmpi ne, %breaks, %z : i64
    cf.cond_br %split, ^check_oil, ^commit(%from, %removed, %out, %inserted, %z : i64,i64,i64,i64,i64)
  ^check_oil:
    %oilp = llvm.mlir.addressof @g_oil_active : !llvm.ptr
    %oil = llvm.load %oilp : !llvm.ptr -> i64
    %is_oil = arith.cmpi ne, %oil, %z : i64
    cf.cond_br %is_oil, ^oil_newline, ^commit(%from, %removed, %out, %inserted, %z : i64,i64,i64,i64,i64)
  ^oil_newline:
    %oilmsg = llvm.mlir.addressof @m_sub_oil_newline : !llvm.ptr
    %oillen = llvm.mlir.constant(30 : i64) : i64
    %oilstatus = llvm.call @set_status_global(%oilmsg, %oillen) : (!llvm.ptr,i64) -> i64
    cf.br ^finish(%none : i64)
  ^remember_only:
    cf.br ^commit(%z, %z, %z, %z, %z : i64,i64,i64,i64,i64)
  ^commit(%edit_start: i64, %edit_cut: i64, %edit_text: i64, %edit_len: i64, %status: i64):
    cf.cond_br %explicit, ^reserve_explicit, ^apply_or_remember
  ^reserve_explicit:
    // An aborted command leaves both histories intact. Reserve their storage
    // before editing, and publish the new patterns only after the edit.
    cf.cond_br %updates_ex, ^reserve_ex, ^reserve_history
  ^reserve_ex:
    %ex_reserved = llvm.call @ex_reserve_pattern(%resolved_len) : (i64) -> i64
    %ex_reserve_failed = arith.cmpi slt, %ex_reserved, %z : i64
    cf.cond_br %ex_reserve_failed, ^history_error(%ex_reserved : i64), ^reserve_history
  ^reserve_history:
    %history_slot = llvm.mlir.addressof @g_sub_history : !llvm.ptr
    %history_cap = llvm.mlir.addressof @g_sub_history_cap : !llvm.ptr
    %history_size = arith.addi %resolved_len, %replacement_len : i64
    %reserved = llvm.call @ensure_mapping(%history_slot, %history_cap, %history_size) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %reserve_failed = arith.cmpi slt, %reserved, %z : i64
    cf.cond_br %reserve_failed, ^history_error(%reserved : i64), ^apply_or_remember
  ^history_error(%history_failure: i64):
    %memory_status = llvm.call @search_report_memory_error() : () -> i64
    cf.br ^finish(%history_failure : i64)
  ^apply_or_remember:
    %edit_bytes = arith.ori %edit_cut, %edit_len : i64
    %has_edit = arith.cmpi ne, %edit_bytes, %z : i64
    cf.cond_br %has_edit, ^apply, ^remember
  ^apply:
    %result = llvm.call @pt_replace_with_undo(%edit_start, %edit_cut, %edit_text, %edit_len, %on) : (i64,i64,i64,i64,i1) -> i64
    %failed = arith.cmpi slt, %result, %z : i64
    cf.cond_br %failed, ^memory(%result : i64), ^changed
  ^memory(%error: i64):
    %diagnosed = llvm.call @edit_memory_error(%error) : (i64) -> i64
    cf.br ^finish(%diagnosed : i64)
  ^changed:
    %has_expansions = arith.cmpi ne, %nsplits, %z : i64
    cf.cond_br %has_expansions, ^remap, ^publish
  ^remap:
    %row_expansions = llvm.load %expansions : !llvm.ptr -> i64
    llvm.call @fold_expand_rows(%row_expansions, %nsplits) : (i64,i64) -> ()
    cf.br ^publish
  ^publish:
    %iv = llvm.call @col_cache_invalidate() : () -> i64
    %dp = llvm.mlir.addressof @g_dirty : !llvm.ptr
    llvm.store %one, %dp : i64, !llvm.ptr
    %final = llvm.load %mapped : !llvm.ptr -> i64
    llvm.store %final, %cp : i64, !llvm.ptr
    cf.br ^remember
  ^nomatch:
    %nm = llvm.mlir.addressof @m_not_found : !llvm.ptr
    %nml = llvm.mlir.constant(17 : i64) : i64
    %nms = llvm.call @set_status_global(%nm, %nml) : (!llvm.ptr,i64) -> i64
    cf.br ^commit(%z, %z, %z, %z, %none : i64,i64,i64,i64,i64)
  ^remember:
    llvm.store %bits, %flags_slot : i64, !llvm.ptr
    llvm.store %case, %case_slot : i64, !llvm.ptr
    cf.cond_br %explicit, ^save_history, ^finish(%status : i64)
  ^save_history:
    %saved_slot = llvm.mlir.addressof @g_sub_history : !llvm.ptr
    %storage = llvm.load %saved_slot : !llvm.ptr -> i64
    %saved_rep = arith.addi %storage, %resolved_len : i64
    %pat_copy = llvm.call @memcpy(%storage, %resolved_pattern, %resolved_len) : (i64,i64,i64) -> i64
    %rep_copy = llvm.call @memcpy(%saved_rep, %replacement, %replacement_len) : (i64,i64,i64) -> i64
    %pattern_len_slot = llvm.mlir.addressof @g_sub_pattern_len : !llvm.ptr
    %replacement_len_slot = llvm.mlir.addressof @g_sub_replacement_len : !llvm.ptr
    llvm.store %resolved_len, %pattern_len_slot : i64, !llvm.ptr
    llvm.store %replacement_len, %replacement_len_slot : i64, !llvm.ptr
    cf.cond_br %updates_ex, ^save_ex, ^finish(%status : i64)
  ^save_ex:
    llvm.call @ex_save_pattern(%resolved_pattern, %resolved_len) : (i64,i64) -> ()
    cf.br ^finish(%status : i64)
  ^finish(%answer: i64):
    llvm.store %icold, %icoldp : i64, !llvm.ptr
    llvm.return %answer : i64
  ^badpattern:
    %bad_pattern = llvm.call @search_report_bad_pattern() : () -> i64
    llvm.return %none : i64
  ^invalid_count:
    %bad_count_message = llvm.mlir.addressof @m_sub_count_invalid : !llvm.ptr
    %bad_count_len = arith.constant 26 : i64
    %bad_count_status = llvm.call @set_status_global(%bad_count_message, %bad_count_len) : (!llvm.ptr,i64) -> i64
    llvm.return %none : i64
  ^bad:
    %badp = llvm.mlir.addressof @m_bad_command : !llvm.ptr
    %c42 = llvm.mlir.constant(42 : i64) : i64
    %st = llvm.call @set_status_global(%badp, %c42) : (!llvm.ptr,i64) -> i64
    llvm.return %none : i64
  ^out:
    llvm.return %z : i64
  }

  llvm.mlir.global internal constant @m_sub_oil_newline("Oil replacements cannot add LF") : !llvm.array<30 x i8>


