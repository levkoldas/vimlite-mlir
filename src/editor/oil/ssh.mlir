// SSH and SFTP transport. Only these two executables run locally; the command
// operand is a single shell program on the remote host.
  llvm.func @strsep(!llvm.ptr, !llvm.ptr) -> !llvm.ptr
  llvm.func @sscanf(!llvm.ptr, !llvm.ptr, ...) -> i32
  llvm.func @getentropy(!llvm.ptr, i64) -> i32
  llvm.mlir.global internal constant @s_ssh_exe("ssh\00") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @s_sftp_exe("sftp\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @s_ssh_quiet("-q\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_ssh_opt("-o\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_ssh_batch("BatchMode=yes\00") : !llvm.array<14 x i8>
  llvm.mlir.global internal constant @s_ssh_timeout("ConnectTimeout=5\00") : !llvm.array<17 x i8>
  llvm.mlir.global internal constant @s_ssh_notty("-T\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_ssh_tty("-tt\00") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @s_ssh_port("-p\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_sftp_port("-P\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_sftp_batch("-b\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_ot_dash("-\00") : !llvm.array<2 x i8>
  llvm.mlir.global internal constant @s_ot_endopt("--\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_ssh_options("OIL_SSH_OPTIONS\00") : !llvm.array<16 x i8>
  llvm.mlir.global internal constant @s_ssh_spaces(" \09\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_ssh_ipv6("%.*s%.*s\00") : !llvm.array<9 x i8>

  // Endpoint = SSH address with bracketless IPv6, SFTP address, port, path.
  // The path borrows the URL; the other fields are owned after a successful parse.
  llvm.func internal @oil_ssh_split(%url: i64, %ep: !llvm.ptr) -> i1 {
    %z = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %ten = arith.constant 10 : i64
    %maxport = arith.constant 65535 : i64
    %slash = arith.constant 47 : i32
    %at = arith.constant 64 : i32
    %colon = arith.constant 58 : i32
    %lbracket = arith.constant 91 : i8
    %rbracket = arith.constant 93 : i32
    %bs = arith.constant 58 : i8
    %empty = llvm.mlir.addressof @s_ot_empty : !llvm.ptr
    %null = llvm.mlir.zero : !llvm.ptr
    %false = arith.constant false
    %tmp = llvm.alloca %one x !llvm.ptr : (i64) -> !llvm.ptr
    %arg = arith.addi %url, %ten : i64
    %a = llvm.inttoptr %arg : i64 to !llvm.ptr
    %e = llvm.call @strchr(%a, %slash) : (!llvm.ptr,i32) -> !llvm.ptr
    %path_i = llvm.ptrtoint %e : !llvm.ptr to i64
    %missing = llvm.icmp "eq" %e, %null : !llvm.ptr
    %blank = llvm.icmp "eq" %e, %a : !llvm.ptr
    %bad = arith.ori %missing, %blank : i1
    cf.cond_br %bad, ^fail, ^login
  ^login:
    %sep = llvm.call @strchr(%a, %at) : (!llvm.ptr,i32) -> !llvm.ptr
    %sep_i = llvm.ptrtoint %sep : !llvm.ptr to i64
    %inurl = arith.cmpi ugt, %sep_i, %arg : i64
    %insuffix = arith.cmpi ult, %sep_i, %path_i : i64
    %login = arith.andi %inurl, %insuffix : i1
    %badlogin = llvm.icmp "eq" %sep, %a : !llvm.ptr
    %after = arith.addi %sep_i, %one : i64
    %host = arith.select %login, %after, %arg : i64
    %nohost = arith.cmpi eq, %host, %path_i : i64
    %invalid_authority = arith.ori %badlogin, %nohost : i1
    cf.cond_br %invalid_authority, ^fail, ^host
  ^host:
    %hp = llvm.inttoptr %host : i64 to !llvm.ptr
    %c = llvm.load %hp : !llvm.ptr -> i8
    %bracketed = arith.cmpi eq, %c, %lbracket : i8
    cf.cond_br %bracketed, ^ipv6, ^plain
  ^ipv6:
    %close = llvm.call @strchr(%hp, %rbracket) : (!llvm.ptr,i32) -> !llvm.ptr
    %ci = llvm.ptrtoint %close : !llvm.ptr to i64
    %hi = arith.addi %host, %one : i64
    %nonempty = arith.cmpi ugt, %ci, %hi : i64
    %inside = arith.cmpi ult, %ci, %path_i : i64
    %valid = arith.andi %nonempty, %inside : i1
    cf.cond_br %valid, ^ipv6_end, ^fail
  ^ipv6_end:
    %ce = arith.addi %ci, %one : i64
    %afterhost = arith.cmpi eq, %ce, %path_i : i64
    cf.cond_br %afterhost, ^port(%ce, %ce : i64,i64), ^ipv6_port
  ^ipv6_port:
    %cp = llvm.inttoptr %ce : i64 to !llvm.ptr
    %cb = llvm.load %cp : !llvm.ptr -> i8
    %iscolon = arith.cmpi eq, %cb, %bs : i8
    %ps = arith.addi %ce, %one : i64
    %desc = arith.cmpi ult, %ps, %path_i : i64
    %allow = arith.andi %iscolon, %desc : i1
    cf.cond_br %allow, ^port(%ce, %ps : i64,i64), ^fail
  ^plain:
    %pc = llvm.call @strchr(%hp, %colon) : (!llvm.ptr,i32) -> !llvm.ptr
    %pci = llvm.ptrtoint %pc : !llvm.ptr to i64
    %has = arith.cmpi uge, %pci, %host : i64
    %before = arith.cmpi ult, %pci, %path_i : i64
    %port_here = arith.andi %has, %before : i1
    %plain_end = arith.select %port_here, %pci, %path_i : i64
    %port_start = arith.addi %plain_end, %one : i64
    %plain_port = arith.select %port_here, %port_start, %path_i : i64
    %empt = arith.cmpi eq, %plain_end, %host : i64
    %port_empty = arith.andi %port_here, %before : i1
    %no_value = arith.cmpi eq, %port_start, %path_i : i64
    %no_port = arith.andi %port_empty, %no_value : i1
    %invalid = arith.ori %empt, %no_port : i1
    cf.cond_br %invalid, ^fail, ^port(%plain_end, %plain_port : i64,i64)
  ^port(%addr_end: i64, %port_start2: i64):
    %port_len = arith.subi %path_i, %port_start2 : i64
    %default_port = arith.cmpi eq, %port_len, %z : i64
    cf.cond_br %default_port, ^alloc_port(%empty, %z : !llvm.ptr,i64), ^validate
  ^validate:
    %offset = arith.subi %port_start2, %url : i64
    %limit = arith.subi %path_i, %url : i64
    %pv = llvm.call @oil_record_uint(%url, %offset, %limit, %false) : (i64,i64,i64,i1) -> i64
    %pvzero = arith.cmpi eq, %pv, %z : i64
    %pvover = arith.cmpi ugt, %pv, %maxport : i64
    %pbad = arith.ori %pvzero, %pvover : i1
    cf.cond_br %pbad, ^fail, ^trim_port(%port_start2 : i64)
  ^trim_port(%start: i64):
    // SSH treats explicit ports as decimal numbers, not strings. Retain the
    // empty default separately: SSH config can give it a nonstandard port.
    %zero_digit = arith.constant 48 : i64
    %digit = llvm.call @load_byte(%start, %z) : (i64,i64) -> i64
    %leading_zero = arith.cmpi eq, %digit, %zero_digit : i64
    %next = arith.addi %start, %one : i64
    cf.cond_br %leading_zero, ^trim_port(%next : i64), ^port_span
  ^port_span:
    %port_src = llvm.inttoptr %start : i64 to !llvm.ptr
    %port_bytes = arith.subi %path_i, %start : i64
    cf.br ^alloc_port(%port_src, %port_bytes : !llvm.ptr,i64)
  ^alloc_port(%psrc: !llvm.ptr, %length: i64):
    %portp = llvm.call @strndup(%psrc, %length) : (!llvm.ptr,i64) -> !llvm.ptr
    %pnull = llvm.icmp "eq" %portp, %null : !llvm.ptr
    cf.cond_br %pnull, ^fail, ^alloc_addr
  ^alloc_addr:
    %adlen = arith.subi %addr_end, %arg : i64
    %sftp = llvm.call @strndup(%a, %adlen) : (!llvm.ptr,i64) -> !llvm.ptr
    %snull = llvm.icmp "eq" %sftp, %null : !llvm.ptr
    cf.cond_br %snull, ^free_port, ^address
  ^address:
    cf.cond_br %bracketed, ^strip, ^save(%sftp : !llvm.ptr)
  ^strip:
    %nuser = arith.subi %host, %arg : i64
    %bare = arith.addi %host, %one : i64
    %hostp = llvm.inttoptr %bare : i64 to !llvm.ptr
    %drop_right = arith.subi %addr_end, %one : i64
    %nhost = arith.subi %drop_right, %bare : i64
    %ul = arith.trunci %nuser : i64 to i32
    %hl = arith.trunci %nhost : i64 to i32
    %fmt = llvm.mlir.addressof @s_ssh_ipv6 : !llvm.ptr
    %n = llvm.call @asprintf(%tmp, %fmt, %ul, %a, %hl, %hostp) vararg(!llvm.func<i32 (!llvm.ptr, !llvm.ptr, ...)>) : (!llvm.ptr,!llvm.ptr,i32,!llvm.ptr,i32,!llvm.ptr) -> i32
    %zero = arith.constant 0 : i32
    %alloc_bad = arith.cmpi slt, %n, %zero : i32
    cf.cond_br %alloc_bad, ^free_sftp, ^stripped
  ^stripped:
    %value = llvm.load %tmp : !llvm.ptr -> !llvm.ptr
    cf.br ^save(%value : !llvm.ptr)
  ^save(%ssh: !llvm.ptr):
    %sfp = llvm.getelementptr %ep[1] : (!llvm.ptr) -> !llvm.ptr, !llvm.ptr
    %pp = llvm.getelementptr %ep[2] : (!llvm.ptr) -> !llvm.ptr, !llvm.ptr
    %pathp = llvm.getelementptr %ep[3] : (!llvm.ptr) -> !llvm.ptr, !llvm.ptr
    llvm.store %ssh, %ep : !llvm.ptr, !llvm.ptr
    llvm.store %sftp, %sfp : !llvm.ptr, !llvm.ptr
    llvm.store %portp, %pp : !llvm.ptr, !llvm.ptr
    llvm.store %e, %pathp : !llvm.ptr, !llvm.ptr
    %true = arith.constant true
    llvm.return %true : i1
  ^free_sftp:
    llvm.call @free(%sftp) : (!llvm.ptr) -> ()
    cf.br ^free_port
  ^free_port:
    llvm.call @free(%portp) : (!llvm.ptr) -> ()
    cf.br ^fail
  ^fail:
    llvm.return %false : i1
  }

  llvm.func internal @oil_ssh_free(%ep: !llvm.ptr) {
    %sftp_slot = llvm.getelementptr %ep[1] : (!llvm.ptr) -> !llvm.ptr, !llvm.ptr
    %port_slot = llvm.getelementptr %ep[2] : (!llvm.ptr) -> !llvm.ptr, !llvm.ptr
    %ssh = llvm.load %ep : !llvm.ptr -> !llvm.ptr
    %sftp = llvm.load %sftp_slot : !llvm.ptr -> !llvm.ptr
    %port = llvm.load %port_slot : !llvm.ptr -> !llvm.ptr
    %distinct = llvm.icmp "ne" %sftp, %ssh : !llvm.ptr
    cf.cond_br %distinct, ^free_sftp, ^shared
  ^free_sftp:
    llvm.call @free(%sftp) : (!llvm.ptr) -> ()
    cf.br ^shared
  ^shared:
    llvm.call @free(%port) : (!llvm.ptr) -> ()
    llvm.call @free(%ssh) : (!llvm.ptr) -> ()
    llvm.return
  }

  llvm.func internal @oil_ssh_eq(%a: !llvm.ptr, %b: !llvm.ptr) -> i1 {
    %z = arith.constant 0 : i32
    %ap = llvm.getelementptr %a[2] : (!llvm.ptr) -> !llvm.ptr, !llvm.ptr
    %bp = llvm.getelementptr %b[2] : (!llvm.ptr) -> !llvm.ptr, !llvm.ptr
    %pa = llvm.load %ap : !llvm.ptr -> !llvm.ptr
    %pb = llvm.load %bp : !llvm.ptr -> !llvm.ptr
    %aa = llvm.load %a : !llvm.ptr -> !llvm.ptr
    %bb = llvm.load %b : !llvm.ptr -> !llvm.ptr
    %he = llvm.call @strcmp(%aa, %bb) : (!llvm.ptr,!llvm.ptr) -> i32
    %pe = llvm.call @strcmp(%pa, %pb) : (!llvm.ptr,!llvm.ptr) -> i32
    %both = arith.ori %he, %pe : i32
    %same = arith.cmpi eq, %both, %z : i32
    llvm.return %same : i1
  }

  llvm.func @oil_ssh_same_endpoint(%a: i64, %b: i64) -> i1 {
    %n = arith.constant 4 : i64
    %false = arith.constant false
    %ap = llvm.alloca %n x !llvm.ptr : (i64) -> !llvm.ptr
    %bp = llvm.alloca %n x !llvm.ptr : (i64) -> !llvm.ptr
    %av = llvm.call @oil_ssh_split(%a, %ap) : (i64,!llvm.ptr) -> i1
    cf.cond_br %av, ^right, ^fail
  ^right:
    %bv = llvm.call @oil_ssh_split(%b, %bp) : (i64,!llvm.ptr) -> i1
    cf.cond_br %bv, ^compare, ^done(%false : i1)
  ^compare:
    %eq = llvm.call @oil_ssh_eq(%ap, %bp) : (!llvm.ptr,!llvm.ptr) -> i1
    llvm.call @oil_ssh_free(%bp) : (!llvm.ptr) -> ()
    cf.br ^done(%eq : i1)
  ^done(%res: i1):
    llvm.call @oil_ssh_free(%ap) : (!llvm.ptr) -> ()
    llvm.return %res : i1
  ^fail:
    llvm.return %false : i1
  }

  llvm.func internal @oil_arg(%at: !llvm.ptr, %value: !llvm.ptr) -> !llvm.ptr {
    llvm.store %value, %at : !llvm.ptr, !llvm.ptr
    %next = llvm.getelementptr %at[1] : (!llvm.ptr) -> !llvm.ptr, !llvm.ptr
    llvm.return %next : !llvm.ptr
  }

  // argv owns only the pointer array and the tokenized environment string.
  llvm.func internal @oil_ssh_argv(%ep: !llvm.ptr, %sftp: i1, %tty: i1, %command: !llvm.ptr, %opts: !llvm.ptr) -> !llvm.ptr {
    %z = arith.constant 0 : i64
    %extra = arith.constant 16 : i64
    %eight = arith.constant 8 : i64
    %emptyb = arith.constant 0 : i8
    %null = llvm.mlir.zero : !llvm.ptr
    %envname = llvm.mlir.addressof @s_ssh_options : !llvm.ptr
    %env = llvm.call @getenv(%envname) : (!llvm.ptr) -> !llvm.ptr
    %none = llvm.icmp "eq" %env, %null : !llvm.ptr
    llvm.store %null, %opts : !llvm.ptr, !llvm.ptr
    cf.cond_br %none, ^alloc(%z : i64), ^dup
  ^dup:
    %dup = llvm.call @strdup(%env) : (!llvm.ptr) -> !llvm.ptr
    %baddup = llvm.icmp "eq" %dup, %null : !llvm.ptr
    %ei = llvm.ptrtoint %env : !llvm.ptr to i64
    %n = llvm.call @strlen(%ei) : (i64) -> i64
    llvm.store %dup, %opts : !llvm.ptr, !llvm.ptr
    cf.cond_br %baddup, ^fail, ^alloc(%n : i64)
  ^alloc(%nopt: i64):
    %words = arith.addi %nopt, %extra : i64
    %bytes = arith.muli %words, %eight : i64
    %argv = llvm.call @malloc(%bytes) : (i64) -> !llvm.ptr
    %bad = llvm.icmp "eq" %argv, %null : !llvm.ptr
    cf.cond_br %bad, ^fail, ^exe
  ^exe:
    %ssh = llvm.mlir.addressof @s_ssh_exe : !llvm.ptr
    %sft = llvm.mlir.addressof @s_sftp_exe : !llvm.ptr
    %exec = arith.select %sftp, %sft, %ssh : !llvm.ptr
    %a0 = llvm.call @oil_arg(%argv, %exec) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    cf.cond_br %tty, ^tty, ^common
  ^tty:
    %tt = llvm.mlir.addressof @s_ssh_tty : !llvm.ptr
    %at = llvm.call @oil_arg(%a0, %tt) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    cf.br ^options(%at : !llvm.ptr)
  ^common:
    %quiet = llvm.mlir.addressof @s_ssh_quiet : !llvm.ptr
    %opt = llvm.mlir.addressof @s_ssh_opt : !llvm.ptr
    %batch = llvm.mlir.addressof @s_ssh_batch : !llvm.ptr
    %timeout = llvm.mlir.addressof @s_ssh_timeout : !llvm.ptr
    %a1 = llvm.call @oil_arg(%a0, %quiet) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %a2 = llvm.call @oil_arg(%a1, %opt) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %a3 = llvm.call @oil_arg(%a2, %batch) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %a4 = llvm.call @oil_arg(%a3, %opt) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %a5 = llvm.call @oil_arg(%a4, %timeout) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    cf.cond_br %sftp, ^batch, ^notty
  ^notty:
    %nt = llvm.mlir.addressof @s_ssh_notty : !llvm.ptr
    %a6 = llvm.call @oil_arg(%a5, %nt) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    cf.br ^options(%a6 : !llvm.ptr)
  ^batch:
    %bt = llvm.mlir.addressof @s_sftp_batch : !llvm.ptr
    %dash = llvm.mlir.addressof @s_ot_dash : !llvm.ptr
    %ab = llvm.call @oil_arg(%a5, %bt) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %a7 = llvm.call @oil_arg(%ab, %dash) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    cf.br ^options(%a7 : !llvm.ptr)
  ^options(%av: !llvm.ptr):
    %one = arith.constant 1 : i64
    %cursor = llvm.alloca %one x !llvm.ptr : (i64) -> !llvm.ptr
    %optionstr = llvm.load %opts : !llvm.ptr -> !llvm.ptr
    llvm.store %optionstr, %cursor : !llvm.ptr, !llvm.ptr
    %spaces = llvm.mlir.addressof @s_ssh_spaces : !llvm.ptr
    cf.br ^word(%av : !llvm.ptr)
  ^word(%w: !llvm.ptr):
    %word = llvm.call @strsep(%cursor, %spaces) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %done = llvm.icmp "eq" %word, %null : !llvm.ptr
    cf.cond_br %done, ^port, ^check_word
  ^check_word:
    %b = llvm.load %word : !llvm.ptr -> i8
    %blank = arith.cmpi eq, %b, %emptyb : i8
    cf.cond_br %blank, ^word(%w : !llvm.ptr), ^append
  ^append:
    %after = llvm.call @oil_arg(%w, %word) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    cf.br ^word(%after : !llvm.ptr)
  ^port:
    %pp = llvm.getelementptr %ep[2] : (!llvm.ptr) -> !llvm.ptr, !llvm.ptr
    %port = llvm.load %pp : !llvm.ptr -> !llvm.ptr
    %p0 = llvm.load %port : !llvm.ptr -> i8
    %pn = arith.cmpi eq, %p0, %emptyb : i8
    cf.cond_br %pn, ^address(%w : !llvm.ptr), ^set_port
  ^set_port:
    %psh = llvm.mlir.addressof @s_ssh_port : !llvm.ptr
    %psf = llvm.mlir.addressof @s_sftp_port : !llvm.ptr
    %flag = arith.select %sftp, %psf, %psh : !llvm.ptr
    %pf = llvm.call @oil_arg(%w, %flag) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %pa = llvm.call @oil_arg(%pf, %port) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    cf.br ^address(%pa : !llvm.ptr)
  ^address(%atp: !llvm.ptr):
    %sftp_slot = llvm.getelementptr %ep[1] : (!llvm.ptr) -> !llvm.ptr, !llvm.ptr
    %sl = arith.select %sftp, %sftp_slot, %ep : !llvm.ptr
    %addr = llvm.load %sl : !llvm.ptr -> !llvm.ptr
    %ends = llvm.mlir.addressof @s_ot_endopt : !llvm.ptr
    %ea = llvm.call @oil_arg(%atp, %ends) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %aa = llvm.call @oil_arg(%ea, %addr) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %nocmd = llvm.icmp "eq" %command, %null : !llvm.ptr
    cf.cond_br %nocmd, ^terminate(%aa : !llvm.ptr), ^command
  ^command:
    %ca = llvm.call @oil_arg(%aa, %command) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    cf.br ^terminate(%ca : !llvm.ptr)
  ^terminate(%last: !llvm.ptr):
    llvm.store %null, %last : !llvm.ptr, !llvm.ptr
    llvm.return %argv : !llvm.ptr
  ^fail:
    llvm.return %null : !llvm.ptr
  }

  llvm.mlir.global internal constant @s_ssh_find_fmt("find -- %s%s -mindepth 1 -maxdepth 1 -printf '%%y\\t%%s\\t%%T@\\t%%f\\0'\00") : !llvm.array<69 x i8>
  llvm.mlir.global internal constant @s_ssh_find_types("bcdfDlps\00") : !llvm.array<9 x i8>
  llvm.mlir.global internal constant @s_sftp_ls_fmt("@cd %s\0A@ls -lan\0A\00") : !llvm.array<17 x i8>
  llvm.mlir.global internal constant @s_sftp_escapes(" \09\0D\0B\0C\\\22'#?[*\00") : !llvm.array<13 x i8>
  llvm.mlir.global internal constant @s_sftp_parse(" %10[-dlbcpsrwxstST] %*s %*s %*s %19[0-9] %3[A-Za-z] %2[0-9] %5[0-9:]%n\00") : !llvm.array<72 x i8>
  llvm.mlir.global internal constant @s_sftp_month("%b\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_sftp_day("%d\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_sftp_clock("%H:%M\00") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @s_sftp_year("%Y\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_ssh_num("%ld\00") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @s_ssh_octals("01234567\00") : !llvm.array<9 x i8>
  llvm.mlir.global internal constant @s_ssh_term_fmt("cd -- %s && exec \22${SHELL:-/bin/sh}\22 -i\00") : !llvm.array<40 x i8>
  llvm.mlir.global internal constant @s_ssh_get_fmt("test -f %s && exec cat -- %s\00") : !llvm.array<29 x i8>
  llvm.mlir.global internal constant @s_ssh_mkdir_fmt("mkdir -p -- %s\00") : !llvm.array<15 x i8>
  llvm.mlir.global internal constant @s_ssh_rm_fmt("rm -rf -- %s\00") : !llvm.array<13 x i8>
  llvm.mlir.global internal constant @s_ssh_chmod_fmt("chmod %lo -- %s\00") : !llvm.array<16 x i8>
  llvm.mlir.global internal constant @s_sftp_chmod_fmt("chmod %lo %s\0A\00") : !llvm.array<14 x i8>
  llvm.mlir.global internal constant @s_ssh_move_fmt("src=%s; dst=%s; mv -nT -- \22$src\22 \22$dst\22 || exit 1; if [ -e \22$src\22 ] || [ -L \22$src\22 ]; then printf 'Destination already exists: %%s\\n' \22$dst\22 >&2; exit 1; fi\00") : !llvm.array<157 x i8>
  // A cross-parent directory rename needs write access on the payload.
  // Defer the original mode until publication and restore it by descriptor.
  llvm.mlir.global internal constant @s_ssh_copy_fmt("src=%s; dst=%s; test ! -e \22$dst\22 && test ! -L \22$dst\22 || exit 1; parent=$(realpath -e -- \22${dst%%/*}\22/ && printf .) || exit 1; parent=${parent%%??}; origin=$(realpath -s -- \22$src\22 && printf .) || exit 1; origin=${origin%%??}; if [ -d \22$src\22 ] && [ ! -L \22$src\22 ]; then case \22$parent/\22 in \22$origin/\22*) exit 1;; esac; fi; tmp=$(mktemp -d -- \22${dst%%/*}/.oil-copy.XXXXXXXXXX\22) || exit 1; mode=; trap 'rc=$?; if [ -n \22$mode\22 ] && [ ! -e \22$tmp/item\22 ]; then chmod -- \220$mode\22 /proc/self/fd/9 || rc=1; fi; if ! rm -rf -- \22$tmp\22; then chmod -R u+rwX -- \22$tmp\22 && rm -rf -- \22$tmp\22 || rc=1; fi; exit \22$rc\22' EXIT; trap 'exit 1' HUP INT TERM; cp -aT -- \22$src\22 \22$tmp/item\22 || exit 1; if [ ! -L \22$tmp/item\22 ] && [ -d \22$tmp/item\22 ] && [ ! -w \22$tmp/item\22 ]; then saved=$(stat -c %%a -- \22$tmp/item\22) && chmod u+rw -- \22$tmp/item\22 && exec 9<\22$tmp/item\22 || exit 1; mode=$saved; fi; mv -nT -- \22$tmp/item\22 \22$dst\22 && test ! -e \22$tmp/item\22 && test ! -L \22$tmp/item\22\00") : !llvm.array<940 x i8>
  llvm.mlir.global internal constant @s_ssh_put_fmt("path=%s; replace=%d; length=%ld; limit=%lu; mode=0%lo; if [ \22$replace\22 = 1 ] && [ -L \22$path\22 ]; then path=$(realpath -e -- \22$path\22 && printf .) || exit 1; path=${path%%??}; fi; if [ -e \22$path\22 ] || [ -L \22$path\22 ]; then if [ \22$replace\22 != 1 ] || [ ! -f \22$path\22 ] || [ ! -w \22$path\22 ]; then printf 'Cannot write remote file: %%s\\n' \22$path\22 >&2; exit 1; fi; else replace=0; fi; tmp=$(mktemp -- \22${path%%/*}/.oil-upload.XXXXXXXXXX\22) || exit 1; trap 'rc=$?; rm -f -- \22$tmp\22 || rc=1; exit \22$rc\22' EXIT; trap 'exit 1' HUP INT TERM; head -c \22$limit\22 > \22$tmp\22 || exit 1; if [ \22$(stat -c %%s -- \22$tmp\22)\22 != \22$length\22 ]; then printf 'Upload size changed: %%s\\n' \22$path\22 >&2; exit 1; fi; if [ \22$replace\22 = 1 ]; then chmod --reference=\22$path\22 -- \22$tmp\22 && chmod u-s,g-s -- \22$tmp\22 && mv -fT -- \22$tmp\22 \22$path\22; else mode=$(printf '%%o' \22$((mode & ~$(umask)))\22) && chmod -- \22$mode\22 \22$tmp\22 && ln -T -- \22$tmp\22 \22$path\22; fi\00") : !llvm.array<902 x i8>
  llvm.mlir.global internal constant @s_ssh_readlink_fmt("exec readlink -n -- %s\00") : !llvm.array<23 x i8>
  llvm.mlir.global internal constant @s_ssh_link_fmt("ln -sT -- %s %s\00") : !llvm.array<16 x i8>
  llvm.mlir.global internal constant @s_ssh_child_fmt("%s%s%s\00") : !llvm.array<7 x i8>
  llvm.mlir.global internal constant @s_ssh_newdir_fmt("mkdir -- %s\00") : !llvm.array<12 x i8>
  llvm.mlir.global internal constant @s_ssh_stage_path_fmt("%.*s.oil-copy.%016lx%016lx\00") : !llvm.array<27 x i8>
  llvm.mlir.global internal constant @s_ssh_stage_create_fmt("stage=%s; dst=%s; test ! -e \22$dst\22 && test ! -L \22$dst\22 && mkdir -m 700 -- \22$stage\22\00") : !llvm.array<83 x i8>
  llvm.mlir.global internal constant @s_ssh_stage_drop_fmt("stage=%s; rm -rf -- \22$stage\22 || { chmod -R u+rwX -- \22$stage\22 && rm -rf -- \22$stage\22; }\00") : !llvm.array<86 x i8>

  llvm.func internal @oil_ssh_format(%fmt: !llvm.ptr, %path: !llvm.ptr, %tail: !llvm.ptr) -> !llvm.ptr {
    %one = arith.constant 1 : i64
    %z = arith.constant 0 : i32
    %null = llvm.mlir.zero : !llvm.ptr
    %slot = llvm.alloca %one x !llvm.ptr : (i64) -> !llvm.ptr
    %q = llvm.call @oil_shell_quote(%path) : (!llvm.ptr) -> !llvm.ptr
    %bad = llvm.icmp "eq" %q, %null : !llvm.ptr
    cf.cond_br %bad, ^fail, ^fmt
  ^fmt:
    %same = llvm.icmp "eq" %tail, %null : !llvm.ptr
    %last = arith.select %same, %q, %tail : !llvm.ptr
    %n = llvm.call @asprintf(%slot, %fmt, %q, %last) vararg(!llvm.func<i32 (!llvm.ptr, !llvm.ptr, ...)>) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i32
    llvm.call @free(%q) : (!llvm.ptr) -> ()
    %err = arith.cmpi slt, %n, %z : i32
    cf.cond_br %err, ^fail, ^ok
  ^ok:
    %p = llvm.load %slot : !llvm.ptr -> !llvm.ptr
    llvm.return %p : !llvm.ptr
  ^fail:
    llvm.return %null : !llvm.ptr
  }

  llvm.func internal @oil_ssh_capture(%ep: !llvm.ptr, %command: !llvm.ptr, %in: i64, %n: i64, %out: i64, %cap: i64, %lenp: !llvm.ptr, %sftp: i1, %merge: i1) -> i64 {
    %one = arith.constant 1 : i64
    %m1 = arith.constant -1 : i64
    %false = arith.constant false
    %null = llvm.mlir.zero : !llvm.ptr
    %options = llvm.alloca %one x !llvm.ptr : (i64) -> !llvm.ptr
    %argv = llvm.call @oil_ssh_argv(%ep, %sftp, %false, %command, %options) : (!llvm.ptr,i1,i1,!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %opt = llvm.load %options : !llvm.ptr -> !llvm.ptr
    %bad = llvm.icmp "eq" %argv, %null : !llvm.ptr
    cf.cond_br %bad, ^done(%m1 : i64), ^run
  ^run:
    %rc = llvm.call @oil_capture(%argv, %in, %n, %out, %cap, %lenp, %merge, %false) : (!llvm.ptr,i64,i64,i64,i64,!llvm.ptr,i1,i1) -> i64
    llvm.call @free(%argv) : (!llvm.ptr) -> ()
    cf.br ^done(%rc : i64)
  ^done(%r: i64):
    llvm.call @free(%opt) : (!llvm.ptr) -> ()
    llvm.return %r : i64
  }

  llvm.func @oil_ssh_command(%url: i64, %command: i64, %in: i64, %n: i64, %out: i64, %cap: i64, %lenp: !llvm.ptr) -> i64 {
    %four = arith.constant 4 : i64
    %z = arith.constant 0 : i64
    %m1 = arith.constant -1 : i64
    %false = arith.constant false
    %ep = llvm.alloca %four x !llvm.ptr : (i64) -> !llvm.ptr
    llvm.store %z, %lenp : i64, !llvm.ptr
    %ok = llvm.call @oil_ssh_split(%url, %ep) : (i64,!llvm.ptr) -> i1
    cf.cond_br %ok, ^go, ^fail
  ^go:
    %cmd = llvm.inttoptr %command : i64 to !llvm.ptr
    %r = llvm.call @oil_ssh_capture(%ep, %cmd, %in, %n, %out, %cap, %lenp, %false, %false) : (!llvm.ptr,!llvm.ptr,i64,i64,i64,i64,!llvm.ptr,i1,i1) -> i64
    llvm.call @oil_ssh_free(%ep) : (!llvm.ptr) -> ()
    %child = arith.cmpi sgt, %r, %z : i64
    %rc = arith.select %child, %m1, %r : i64
    llvm.return %rc : i64
  ^fail:
    llvm.return %m1 : i64
  }

  llvm.func @oil_ssh_terminal(%url: i64) -> i64 {
    %one = arith.constant 1 : i64
    %four = arith.constant 4 : i64
    %m1 = arith.constant -1 : i64
    %null = llvm.mlir.zero : !llvm.ptr
    %false = arith.constant false
    %true = arith.constant true
    %ep = llvm.alloca %four x !llvm.ptr : (i64) -> !llvm.ptr
    %optp = llvm.alloca %one x !llvm.ptr : (i64) -> !llvm.ptr
    %ok = llvm.call @oil_ssh_split(%url, %ep) : (i64,!llvm.ptr) -> i1
    cf.cond_br %ok, ^cmd, ^fail
  ^cmd:
    %pp = llvm.getelementptr %ep[3] : (!llvm.ptr) -> !llvm.ptr, !llvm.ptr
    %path = llvm.load %pp : !llvm.ptr -> !llvm.ptr
    %fmt = llvm.mlir.addressof @s_ssh_term_fmt : !llvm.ptr
    %command = llvm.call @oil_ssh_format(%fmt, %path, %null) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %bad = llvm.icmp "eq" %command, %null : !llvm.ptr
    cf.cond_br %bad, ^free_ep, ^argv
  ^argv:
    %args = llvm.call @oil_ssh_argv(%ep, %false, %true, %command, %optp) : (!llvm.ptr,i1,i1,!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %opt = llvm.load %optp : !llvm.ptr -> !llvm.ptr
    %null_args = llvm.icmp "eq" %args, %null : !llvm.ptr
    cf.cond_br %null_args, ^free_cmd, ^exec
  ^exec:
    %exe = llvm.load %args : !llvm.ptr -> !llvm.ptr
    %ex = llvm.call @execvp(%exe, %args) : (!llvm.ptr,!llvm.ptr) -> i32
    llvm.call @free(%args) : (!llvm.ptr) -> ()
    cf.br ^free_cmd
  ^free_cmd:
    llvm.call @free(%opt) : (!llvm.ptr) -> ()
    llvm.call @free(%command) : (!llvm.ptr) -> ()
    cf.br ^free_ep
  ^free_ep:
    llvm.call @oil_ssh_free(%ep) : (!llvm.ptr) -> ()
    cf.br ^fail
  ^fail:
    llvm.return %m1 : i64
  }

  llvm.func internal @oil_sftp_quote(%path: !llvm.ptr) -> !llvm.ptr {
    %z = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %two = arith.constant 2 : i64
    %nl = arith.constant 10 : i32
    %bs = arith.constant 92 : i64
    %null = llvm.mlir.zero : !llvm.ptr
    %p = llvm.ptrtoint %path : !llvm.ptr to i64
    %len = llvm.call @strlen(%p) : (i64) -> i64
    %line = llvm.call @strchr(%path, %nl) : (!llvm.ptr,i32) -> !llvm.ptr
    %bad = llvm.icmp "ne" %line, %null : !llvm.ptr
    cf.cond_br %bad, ^fail, ^alloc
  ^alloc:
    %d = arith.muli %len, %two : i64
    %size = arith.addi %d, %one : i64
    %outp = llvm.call @malloc(%size) : (i64) -> !llvm.ptr
    %out = llvm.ptrtoint %outp : !llvm.ptr to i64
    %none = arith.cmpi eq, %out, %z : i64
    %meta = llvm.mlir.addressof @s_sftp_escapes : !llvm.ptr
    cf.cond_br %none, ^fail, ^loop(%z, %out : i64,i64)
  ^loop(%i: i64, %dst: i64):
    %done = arith.cmpi eq, %i, %len : i64
    cf.cond_br %done, ^finish, ^byte
  ^byte:
    %b = llvm.call @load_byte(%p, %i) : (i64,i64) -> i64
    %c = arith.trunci %b : i64 to i32
    %esc = llvm.call @strchr(%meta, %c) : (!llvm.ptr,i32) -> !llvm.ptr
    %needs = llvm.icmp "ne" %esc, %null : !llvm.ptr
    cf.cond_br %needs, ^escape, ^store(%dst : i64)
  ^escape:
    %a = llvm.call @store_byte(%dst, %z, %bs) : (i64,i64,i64) -> i64
    %at = arith.addi %dst, %one : i64
    cf.br ^store(%at : i64)
  ^store(%d2: i64):
    %w = llvm.call @store_byte(%d2, %z, %b) : (i64,i64,i64) -> i64
    %n = arith.addi %i, %one : i64
    %t = arith.addi %d2, %one : i64
    cf.br ^loop(%n, %t : i64,i64)
  ^finish:
    %end = llvm.call @store_byte(%dst, %z, %z) : (i64,i64,i64) -> i64
    llvm.return %outp : !llvm.ptr
  ^fail:
    llvm.return %null : !llvm.ptr
  }

  llvm.func internal @oil_ssh_new_batch(%batch: !llvm.ptr) -> i64 {
    %z = arith.constant 0 : i64
    %one = arith.constant 1 : i32
    %max = arith.constant 2047 : i64
    %nl = arith.constant 10 : i64
    %m1 = arith.constant -1 : i64
    %seek = arith.constant 8 : i64
    %p = llvm.ptrtoint %batch : !llvm.ptr to i64
    %n = llvm.call @strlen(%p) : (i64) -> i64
    %name = llvm.mlir.addressof @s_sftp_exe : !llvm.ptr
    %first = llvm.call @scan_byte_to(%p, %z, %n, %nl) : (i64,i64,i64,i64) -> i64
    %big = arith.cmpi uge, %first, %max : i64
    cf.cond_br %big, ^fail, ^open
  ^open:
    %fd32 = llvm.call @memfd_create(%name, %one) : (!llvm.ptr,i32) -> i32
    %fd = arith.extsi %fd32 : i32 to i64
    %bad = arith.cmpi slt, %fd, %z : i64
    cf.cond_br %bad, ^fail, ^write
  ^write:
    %written = llvm.call @sys_write(%fd, %p, %n) : (i64,i64,i64) -> i64
    %rewind = vl.syscall %seek(%fd, %z, %z) : i64
    %short = arith.cmpi ne, %written, %n : i64
    %seek_bad = arith.cmpi ne, %rewind, %z : i64
    %failed = arith.ori %short, %seek_bad : i1
    cf.cond_br %failed, ^close, ^ok
  ^ok:
    llvm.return %fd : i64
  ^close:
    %c = llvm.call @sys_close(%fd) : (i64) -> i64
    cf.br ^fail
  ^fail:
    llvm.return %m1 : i64
  }

  llvm.func internal @oil_ssh_find_row(%row: !llvm.ptr, %len: i64, %out: i64, %cap: i64, %used: i64) -> i64 {
    %z = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %two = arith.constant 2 : i64
    %nine = arith.constant 9 : i64
    %ascii0 = arith.constant 48 : i64
    %minus = arith.constant 45 : i64
    %dot = arith.constant 46 : i64
    %f = arith.constant 102 : i32
    %regular = arith.constant 45 : i32
    %m1 = arith.constant -1 : i64
    %false = arith.constant false
    %null = llvm.mlir.zero : !llvm.ptr
    %r = llvm.ptrtoint %row : !llvm.ptr to i64
    %head = llvm.call @find_tab(%r, %z, %len) : (i64,i64,i64) -> i64
    %header = arith.cmpi eq, %head, %one : i64
    cf.cond_br %header, ^type, ^fail
  ^type:
    %type64 = llvm.call @load_byte(%r, %z) : (i64,i64) -> i64
    %ty = arith.trunci %type64 : i64 to i32
    %types = llvm.mlir.addressof @s_ssh_find_types : !llvm.ptr
    %tp = llvm.call @strchr(%types, %ty) : (!llvm.ptr,i32) -> !llvm.ptr
    %bad_type = llvm.icmp "eq" %tp, %null : !llvm.ptr
    cf.cond_br %bad_type, ^fail, ^size
  ^size:
    %szend = llvm.call @find_tab(%r, %two, %len) : (i64,i64,i64) -> i64
    %value = llvm.call @oil_record_uint(%r, %two, %szend, %false) : (i64,i64,i64,i1) -> i64
    %invalid = arith.cmpi slt, %value, %z : i64
    %missing = arith.cmpi eq, %szend, %len : i64
    %bad = arith.ori %invalid, %missing : i1
    cf.cond_br %bad, ^fail, ^stamp
  ^stamp:
    %ts = arith.addi %szend, %one : i64
    %te = llvm.call @find_tab(%r, %ts, %len) : (i64,i64,i64) -> i64
    %absent = arith.cmpi uge, %ts, %te : i64
    %nameless = arith.cmpi eq, %te, %len : i64
    %bad_time = arith.ori %absent, %nameless : i1
    cf.cond_br %bad_time, ^fail, ^seconds
  ^seconds:
    %first = llvm.call @load_byte(%r, %ts) : (i64,i64) -> i64
    %neg = arith.cmpi eq, %first, %minus : i64
    %moved = arith.addi %ts, %one : i64
    %ss = arith.select %neg, %moved, %ts : i64
    %secend = llvm.call @scan_byte_to(%r, %ss, %te, %dot) : (i64,i64,i64,i64) -> i64
    %secs = llvm.call @oil_record_uint(%r, %ss, %secend, %neg) : (i64,i64,i64,i1) -> i64
    %bad_sec = arith.cmpi eq, %secs, %m1 : i64
    cf.cond_br %bad_sec, ^fail, ^fraction
  ^fraction:
    %whole = arith.cmpi eq, %secend, %te : i64
    %frac = arith.addi %secend, %one : i64
    %no_digits = arith.cmpi eq, %frac, %te : i64
    cf.cond_br %whole, ^name(%te : i64), ^check_frac
  ^check_frac:
    cf.cond_br %no_digits, ^fail, ^digits(%frac : i64)
  ^digits(%i: i64):
    %b = llvm.call @load_byte(%r, %i) : (i64,i64) -> i64
    %digit = arith.subi %b, %ascii0 : i64
    %bad_digit = arith.cmpi ugt, %digit, %nine : i64
    %next = arith.addi %i, %one : i64
    %end = arith.cmpi eq, %next, %te : i64
    cf.cond_br %bad_digit, ^fail, ^next_digit
  ^next_digit:
    %max_frac = arith.addi %frac, %nine : i64
    %short = arith.cmpi ult, %te, %max_frac : i64
    %trunc = arith.select %short, %te, %max_frac : i64
    cf.cond_br %end, ^name(%trunc : i64), ^digits(%next : i64)
  ^name(%stamp_end: i64):
    %ns = arith.addi %te, %one : i64
    %ni = arith.addi %r, %ns : i64
    %np = llvm.inttoptr %ni : i64 to !llvm.ptr
    %name_ok = llvm.call @oil_basename_valid(%np) : (!llvm.ptr) -> i1
    %nl = arith.subi %len, %ns : i64
    %max_name = arith.constant 255 : i64
    %short_name = arith.cmpi ule, %nl, %max_name : i64
    %valid_name = arith.andi %name_ok, %short_name : i1
    cf.cond_br %valid_name, ^emit, ^fail
  ^emit:
    %sp = llvm.getelementptr %row[2] : (!llvm.ptr) -> !llvm.ptr, i8
    %sn = arith.subi %szend, %two : i64
    %sz = arith.trunci %sn : i64 to i32
    %ti = arith.addi %r, %ts : i64
    %time = llvm.inttoptr %ti : i64 to !llvm.ptr
    %tn = arith.subi %stamp_end, %ts : i64
    %tl = arith.trunci %tn : i64 to i32
    %file = arith.cmpi eq, %ty, %f : i32
    %kind = arith.select %file, %regular, %ty : i32
    %next_row = llvm.call @oil_transport_record(%out, %cap, %used, %kind, %sp, %sz, %time, %tl, %np, %nl) : (i64,i64,i64,i32,!llvm.ptr,i32,!llvm.ptr,i32,!llvm.ptr,i64) -> i64
    llvm.return %next_row : i64
  ^fail:
    llvm.return %m1 : i64
  }

  llvm.func internal @oil_sftp_date(%month: !llvm.ptr, %day: !llvm.ptr, %clock: !llvm.ptr) -> i64 {
    %z = arith.constant 0 : i32
    %one = arith.constant 1 : i32
    %one64 = arith.constant 1 : i64
    %seven = arith.constant 7 : i64
    %colon = arith.constant 58 : i32
    %err = arith.constant -9223372036854775808 : i64
    %zb = arith.constant 0 : i8
    %null = llvm.mlir.zero : !llvm.ptr
    %tm = llvm.alloca %seven x i64 : (i64) -> !llvm.ptr
    %nowp = llvm.alloca %one64 x i64 : (i64) -> !llvm.ptr
    %now = llvm.call @time(%null) : (!llvm.ptr) -> i64
    llvm.store %now, %nowp : i64, !llvm.ptr
    %actual = llvm.call @gmtime_r(%nowp, %tm) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %invalid = llvm.icmp "eq" %actual, %null : !llvm.ptr
    cf.cond_br %invalid, ^fail, ^parse
  ^parse:
    %yearp = llvm.getelementptr %tm[5] : (!llvm.ptr) -> !llvm.ptr, i32
    %y = llvm.load %yearp : !llvm.ptr -> i32
    %stamp = llvm.ptrtoint %tm : !llvm.ptr to i64
    %zero64 = arith.constant 0 : i64
    %len = arith.constant 56 : i64
    %clear = llvm.call @memset(%stamp, %zero64, %len) : (i64,i64,i64) -> i64
    llvm.store %y, %yearp : i32, !llvm.ptr
    %mf = llvm.mlir.addressof @s_sftp_month : !llvm.ptr
    %df = llvm.mlir.addressof @s_sftp_day : !llvm.ptr
    %ms = llvm.call @strptime(%month, %mf, %tm) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %ds = llvm.call @strptime(%day, %df, %tm) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %sep = llvm.call @strchr(%clock, %colon) : (!llvm.ptr,i32) -> !llvm.ptr
    %recent = llvm.icmp "ne" %sep, %null : !llvm.ptr
    %cfmt = llvm.mlir.addressof @s_sftp_clock : !llvm.ptr
    %yfmt = llvm.mlir.addressof @s_sftp_year : !llvm.ptr
    %cf = arith.select %recent, %cfmt, %yfmt : !llvm.ptr
    %cs = llvm.call @strptime(%clock, %cf, %tm) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %bad1 = llvm.icmp "eq" %ms, %null : !llvm.ptr
    %bad2 = llvm.icmp "eq" %ds, %null : !llvm.ptr
    %bad3 = llvm.icmp "eq" %cs, %null : !llvm.ptr
    %bad12 = arith.ori %bad1, %bad2 : i1
    %bad = arith.ori %bad12, %bad3 : i1
    cf.cond_br %bad, ^fail, ^end
  ^end:
    %me = llvm.load %ms : !llvm.ptr -> i8
    %de = llvm.load %ds : !llvm.ptr -> i8
    %ce = llvm.load %cs : !llvm.ptr -> i8
    %md = arith.ori %me, %de : i8
    %all = arith.ori %md, %ce : i8
    %tail = arith.cmpi ne, %all, %zb : i8
    cf.cond_br %tail, ^fail, ^unix
  ^unix:
    %dp = llvm.getelementptr %tm[3] : (!llvm.ptr) -> !llvm.ptr, i32
    %monthp = llvm.getelementptr %tm[4] : (!llvm.ptr) -> !llvm.ptr, i32
    %wanted = llvm.load %dp : !llvm.ptr -> i32
    %wanted_month = llvm.load %monthp : !llvm.ptr -> i32
    %tick = llvm.call @timegm(%tm) : (!llvm.ptr) -> i64
    %future = arith.cmpi sgt, %tick, %now : i64
    %previous = arith.andi %recent, %future : i1
    cf.cond_br %previous, ^adjust, ^check(%tick : i64)
  ^adjust:
    %prev = arith.subi %y, %one : i32
    llvm.store %prev, %yearp : i32, !llvm.ptr
    llvm.store %wanted_month, %monthp : i32, !llvm.ptr
    llvm.store %wanted, %dp : i32, !llvm.ptr
    %old = llvm.call @timegm(%tm) : (!llvm.ptr) -> i64
    cf.br ^check(%old : i64)
  ^check(%sec: i64):
    %actualday = llvm.load %dp : !llvm.ptr -> i32
    %good = arith.cmpi eq, %actualday, %wanted : i32
    %res = arith.select %good, %sec, %err : i64
    llvm.return %res : i64
  ^fail:
    llvm.return %err : i64
  }

  llvm.func internal @oil_sftp_row(%row: !llvm.ptr, %length: i64, %out: i64, %cap: i64, %used: i64) -> i64 {
    %z = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %two = arith.constant 2 : i64
    %four = arith.constant 4 : i64
    %ten = arith.constant 10 : i64
    %eleven = arith.constant 11 : i64
    %twenty = arith.constant 20 : i64
    %m1 = arith.constant -1 : i64
    %five = arith.constant 5 : i32
    %z32 = arith.constant 0 : i32
    %bs = arith.constant 92 : i32
    %dir = arith.constant 100 : i32
    %space = arith.constant 32 : i64
    %tab = arith.constant 9 : i64
    %min = arith.constant -9223372036854775808 : i64
    %opts = llvm.mlir.addressof @s_sftp_parse : !llvm.ptr
    %m = llvm.alloca %eleven x i8 : (i64) -> !llvm.ptr
    %sz = llvm.alloca %twenty x i8 : (i64) -> !llvm.ptr
    %mo = llvm.alloca %four x i8 : (i64) -> !llvm.ptr
    %day = llvm.alloca %four x i8 : (i64) -> !llvm.ptr
    %clock = llvm.alloca %ten x i8 : (i64) -> !llvm.ptr
    %offp = llvm.alloca %one x i32 : (i64) -> !llvm.ptr
    %stamp = llvm.alloca %twenty x i8 : (i64) -> !llvm.ptr
    %n = llvm.call @sscanf(%row, %opts, %m, %sz, %mo, %day, %clock, %offp) vararg(!llvm.func<i32 (!llvm.ptr, !llvm.ptr, ...)>) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i32
    %fields = arith.cmpi eq, %n, %five : i32
    cf.cond_br %fields, ^mode, ^fail
  ^mode:
    %mi = llvm.ptrtoint %m : !llvm.ptr to i64
    %mlen = llvm.call @strlen(%mi) : (i64) -> i64
    %kind64 = llvm.call @load_byte(%mi, %z) : (i64,i64) -> i64
    %kind = arith.trunci %kind64 : i64 to i32
    %typs = llvm.mlir.addressof @s_ssh_find_types : !llvm.ptr
    %dash = arith.constant 45 : i32
    %null = llvm.mlir.zero : !llvm.ptr
    %hit = llvm.call @strchr(%typs, %kind) : (!llvm.ptr,i32) -> !llvm.ptr
    %known = llvm.icmp "ne" %hit, %null : !llvm.ptr
    %regular = arith.cmpi eq, %kind, %dash : i32
    %known_type = arith.ori %known, %regular : i1
    %width = arith.cmpi eq, %mlen, %ten : i64
    %valid = arith.andi %known_type, %width : i1
    cf.cond_br %valid, ^spacer, ^fail
  ^spacer:
    %rowi = llvm.ptrtoint %row : !llvm.ptr to i64
    %oi = llvm.load %offp : !llvm.ptr -> i32
    %off = arith.extui %oi : i32 to i64
    %start = arith.addi %off, %one : i64
    %b = llvm.call @load_byte(%rowi, %off) : (i64,i64) -> i64
    %sp = arith.cmpi eq, %b, %space : i64
    %tb = arith.cmpi eq, %b, %tab : i64
    %delim = arith.ori %sp, %tb : i1
    %some = arith.cmpi ult, %start, %length : i64
    %got_name = arith.andi %delim, %some : i1
    cf.cond_br %got_name, ^name, ^fail
  ^name:
    %name_i = arith.addi %rowi, %start : i64
    %nm = llvm.inttoptr %name_i : i64 to !llvm.ptr
    %dotp = llvm.mlir.addressof @s_ot_dot : !llvm.ptr
    %ddotp = llvm.mlir.addressof @s_ot_dotdot : !llvm.ptr
    %sd = llvm.call @strcmp(%nm, %dotp) : (!llvm.ptr,!llvm.ptr) -> i32
    %sdd = llvm.call @strcmp(%nm, %ddotp) : (!llvm.ptr,!llvm.ptr) -> i32
    %d1 = arith.cmpi eq, %sd, %z32 : i32
    %d2 = arith.cmpi eq, %sdd, %z32 : i32
    %dots = arith.ori %d1, %d2 : i1
    %isd = arith.cmpi eq, %kind, %dir : i32
    %skip = arith.andi %dots, %isd : i1
    cf.cond_br %skip, ^skip, ^valid_name
  ^valid_name:
    %ok_name = llvm.call @oil_basename_valid(%nm) : (!llvm.ptr) -> i1
    %nl = arith.subi %length, %start : i64
    %maxname = arith.constant 255 : i64
    %fits = arith.cmpi ule, %nl, %maxname : i64
    %ok = arith.andi %fits, %ok_name : i1
    %oct = llvm.mlir.addressof @s_ssh_octals : !llvm.ptr
    cf.cond_br %ok, ^slash(%nm : !llvm.ptr), ^fail
  ^slash(%p: !llvm.ptr):
    %found = llvm.call @strchr(%p, %bs) : (!llvm.ptr,i32) -> !llvm.ptr
    %end = llvm.icmp "eq" %found, %null : !llvm.ptr
    cf.cond_br %end, ^time, ^unambiguous
  ^unambiguous:
    %after = llvm.getelementptr %found[1] : (!llvm.ptr) -> !llvm.ptr, i8
    %digits = llvm.call @strspn(%after, %oct) : (!llvm.ptr,!llvm.ptr) -> i64
    %three = arith.constant 3 : i64
    %maybe_escaped = arith.cmpi uge, %digits, %three : i64
    cf.cond_br %maybe_escaped, ^fail, ^slash(%after : !llvm.ptr)
  ^time:
    %sec = llvm.call @oil_sftp_date(%mo, %day, %clock) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i64
    %bad_stamp = arith.cmpi eq, %sec, %min : i64
    %szi = llvm.ptrtoint %sz : !llvm.ptr to i64
    %szl = llvm.call @strlen(%szi) : (i64) -> i64
    %false = arith.constant false
    %value = llvm.call @oil_record_uint(%szi, %z, %szl, %false) : (i64,i64,i64,i1) -> i64
    %bad_size = arith.cmpi slt, %value, %z : i64
    %bad_row = arith.ori %bad_stamp, %bad_size : i1
    cf.cond_br %bad_row, ^fail, ^emit
  ^emit:
    %fmt = llvm.mlir.addressof @s_ssh_num : !llvm.ptr
    %tl = llvm.call @snprintf(%stamp, %twenty, %fmt, %sec) vararg(!llvm.func<i32 (!llvm.ptr, i64, !llvm.ptr, ...)>) : (!llvm.ptr,i64,!llvm.ptr,i64) -> i32
    %sl = arith.trunci %szl : i64 to i32
    %res = llvm.call @oil_transport_record(%out, %cap, %used, %kind, %sz, %sl, %stamp, %tl, %nm, %nl) : (i64,i64,i64,i32,!llvm.ptr,i32,!llvm.ptr,i32,!llvm.ptr,i64) -> i64
    llvm.return %res : i64
  ^skip:
    llvm.return %used : i64
  ^fail:
    llvm.return %m1 : i64
  }

  llvm.func internal @oil_ssh_list_stream(%ep: !llvm.ptr, %cmd: !llvm.ptr, %fd: i64, %sftp: i1, %out: i64, %cap: i64, %lenp: !llvm.ptr) -> i64 {
    %z = arith.constant 0 : i64
    %zero = arith.constant 0 : i32
    %nl = arith.constant 10 : i32
    %one = arith.constant 1 : i64
    %m1 = arith.constant -1 : i64
    %m2 = arith.constant -2 : i64
    %null = llvm.mlir.zero : !llvm.ptr
    %false = arith.constant false
    %true = arith.constant true
    %opts = llvm.alloca %one x !llvm.ptr : (i64) -> !llvm.ptr
    %pidp = llvm.alloca %one x i64 : (i64) -> !llvm.ptr
    %line = llvm.alloca %one x !llvm.ptr : (i64) -> !llvm.ptr
    %capline = llvm.alloca %one x i64 : (i64) -> !llvm.ptr
    %argv = llvm.call @oil_ssh_argv(%ep, %sftp, %false, %cmd, %opts) : (!llvm.ptr,i1,i1,!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %o = llvm.load %opts : !llvm.ptr -> !llvm.ptr
    %bad = llvm.icmp "eq" %argv, %null : !llvm.ptr
    cf.cond_br %bad, ^free_opt, ^open
  ^open:
    %fp = llvm.call @oil_stream_open(%argv, %fd, %false, %pidp) : (!llvm.ptr,i64,i1,!llvm.ptr) -> !llvm.ptr
    llvm.call @free(%argv) : (!llvm.ptr) -> ()
    %no = llvm.icmp "eq" %fp, %null : !llvm.ptr
    cf.cond_br %no, ^free_opt, ^begin
  ^begin:
    %pid = llvm.load %pidp : !llvm.ptr -> i64
    %sep = arith.select %sftp, %nl, %zero : i32
    llvm.store %null, %line : !llvm.ptr, !llvm.ptr
    llvm.store %z, %capline : i64, !llvm.ptr
    cf.br ^next(%z, %true, %false : i64,i1,i1)
  ^next(%used: i64, %valid: i1, %limited: i1):
    %n = llvm.call @getdelim(%line, %capline, %sep, %fp) : (!llvm.ptr,!llvm.ptr,i32,!llvm.ptr) -> i64
    %end = arith.cmpi slt, %n, %z : i64
    cf.cond_br %end, ^finish, ^row_check
  ^row_check:
    // Drain an invalid response too: fallback is only allowed when find itself failed.
    cf.cond_br %valid, ^row, ^next(%used, %false, %limited : i64,i1,i1)
  ^row:
    %p = llvm.load %line : !llvm.ptr -> !llvm.ptr
    %pi = llvm.ptrtoint %p : !llvm.ptr to i64
    %len = arith.subi %n, %one : i64
    %e = llvm.call @load_byte(%pi, %len) : (i64,i64) -> i64
    %sep64 = arith.extui %sep : i32 to i64
    %complete = arith.cmpi eq, %e, %sep64 : i64
    cf.cond_br %complete, ^parse, ^next(%used, %false, %limited : i64,i1,i1)
  ^parse:
    %space = arith.select %limited, %used, %cap : i64
    cf.cond_br %sftp, ^sftp, ^find
  ^sftp:
    %end0 = llvm.call @store_byte(%pi, %len, %z) : (i64,i64,i64) -> i64
    %actual = llvm.call @strlen(%pi) : (i64) -> i64
    %raw = arith.cmpi eq, %actual, %len : i64
    cf.cond_br %raw, ^sftp_row, ^next(%used, %false, %limited : i64,i1,i1)
  ^sftp_row:
    %sr = llvm.call @oil_sftp_row(%p, %len, %out, %space, %used) : (!llvm.ptr,i64,i64,i64,i64) -> i64
    cf.br ^check(%sr : i64)
  ^find:
    %fr = llvm.call @oil_ssh_find_row(%p, %len, %out, %space, %used) : (!llvm.ptr,i64,i64,i64,i64) -> i64
    cf.br ^check(%fr : i64)
  ^check(%r: i64):
    %ok = arith.cmpi sge, %r, %z : i64
    cf.cond_br %ok, ^next(%r, %true, %limited : i64,i1,i1), ^check_limit
  ^check_limit:
    %overflow = arith.cmpi eq, %r, %m2 : i64
    cf.cond_br %overflow, ^next(%used, %true, %true : i64,i1,i1), ^next(%used, %false, %limited : i64,i1,i1)
  ^finish:
    %rc = llvm.call @oil_stream_close(%fp, %pid, %true) : (!llvm.ptr,i64,i1) -> i64
    %lp = llvm.load %line : !llvm.ptr -> !llvm.ptr
    llvm.call @free(%lp) : (!llvm.ptr) -> ()
    %noerror = arith.cmpi eq, %rc, %z : i64
    %commit = arith.andi %noerror, %valid : i1
    cf.cond_br %commit, ^publish, ^error
  ^publish:
    llvm.store %used, %lenp : i64, !llvm.ptr
    %status = arith.select %limited, %m2, %z : i64
    cf.br ^free_result(%status : i64)
  ^error:
    %result = arith.select %noerror, %m1, %rc : i64
    cf.br ^free_result(%result : i64)
  ^free_opt:
    cf.br ^free_result(%m1 : i64)
  ^free_result(%res: i64):
    llvm.call @free(%o) : (!llvm.ptr) -> ()
    llvm.return %res : i64
  }

  llvm.func internal @oil_ssh_list(%ep: !llvm.ptr, %path: !llvm.ptr, %out: i64, %cap: i64, %lenp: !llvm.ptr) -> i64 {
    %z = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %m1 = arith.constant -1 : i64
    %zero = arith.constant 0 : i32
    %null = llvm.mlir.zero : !llvm.ptr
    %true = arith.constant true
    %false = arith.constant false
    %slot = llvm.alloca %one x !llvm.ptr : (i64) -> !llvm.ptr
    %fmt = llvm.mlir.addressof @s_ssh_find_fmt : !llvm.ptr
    %slash = llvm.mlir.addressof @s_ot_slash : !llvm.ptr
    %empty = llvm.mlir.addressof @s_ot_empty : !llvm.ptr
    %has = llvm.call @oil_has_slash(%path) : (!llvm.ptr) -> i1
    %suffix = arith.select %has, %empty, %slash : !llvm.ptr
    %cmd = llvm.call @oil_ssh_format(%fmt, %path, %suffix) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %no = llvm.icmp "eq" %cmd, %null : !llvm.ptr
    cf.cond_br %no, ^fail, ^find
  ^find:
    %r = llvm.call @oil_ssh_list_stream(%ep, %cmd, %m1, %false, %out, %cap, %lenp) : (!llvm.ptr,!llvm.ptr,i64,i1,i64,i64,!llvm.ptr) -> i64
    llvm.call @free(%cmd) : (!llvm.ptr) -> ()
    %fallback = arith.cmpi sgt, %r, %z : i64
    cf.cond_br %fallback, ^quote, ^return(%r : i64)
  ^quote:
    %q = llvm.call @oil_sftp_quote(%path) : (!llvm.ptr) -> !llvm.ptr
    %bad = llvm.icmp "eq" %q, %null : !llvm.ptr
    cf.cond_br %bad, ^fail, ^batch
  ^batch:
    %sfmt = llvm.mlir.addressof @s_sftp_ls_fmt : !llvm.ptr
    %ar = llvm.call @asprintf(%slot, %sfmt, %q) vararg(!llvm.func<i32 (!llvm.ptr, !llvm.ptr, ...)>) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i32
    llvm.call @free(%q) : (!llvm.ptr) -> ()
    %oom = arith.cmpi slt, %ar, %zero : i32
    cf.cond_br %oom, ^fail, ^fd
  ^fd:
    %cmd2 = llvm.load %slot : !llvm.ptr -> !llvm.ptr
    %batchfd = llvm.call @oil_ssh_new_batch(%cmd2) : (!llvm.ptr) -> i64
    llvm.call @free(%cmd2) : (!llvm.ptr) -> ()
    %fd_bad = arith.cmpi slt, %batchfd, %z : i64
    cf.cond_br %fd_bad, ^fail, ^sftp
  ^sftp:
    %res = llvm.call @oil_ssh_list_stream(%ep, %null, %batchfd, %true, %out, %cap, %lenp) : (!llvm.ptr,!llvm.ptr,i64,i1,i64,i64,!llvm.ptr) -> i64
    %c = llvm.call @sys_close(%batchfd) : (i64) -> i64
    cf.br ^return(%res : i64)
  ^fail:
    cf.br ^return(%m1 : i64)
  ^return(%result: i64):
    llvm.return %result : i64
  }

  llvm.func internal @oil_ssh_upload_command(%path: !llvm.ptr, %replace: i1, %n: i64, %mode: i64) -> !llvm.ptr {
    %one = arith.constant 1 : i64
    %z = arith.constant 0 : i32
    %null = llvm.mlir.zero : !llvm.ptr
    %slot = llvm.alloca %one x !llvm.ptr : (i64) -> !llvm.ptr
    %tail = llvm.call @oil_has_slash(%path) : (!llvm.ptr) -> i1
    cf.cond_br %tail, ^fail, ^quote
  ^quote:
    %quoted = llvm.call @oil_shell_quote(%path) : (!llvm.ptr) -> !llvm.ptr
    %bad = llvm.icmp "eq" %quoted, %null : !llvm.ptr
    cf.cond_br %bad, ^fail, ^format
  ^format:
    %fmt = llvm.mlir.addressof @s_ssh_put_fmt : !llvm.ptr
    %replace32 = arith.extui %replace : i1 to i32
    %limit = arith.addi %n, %one : i64
    %r = llvm.call @asprintf(%slot, %fmt, %quoted, %replace32, %n, %limit, %mode) vararg(!llvm.func<i32 (!llvm.ptr, !llvm.ptr, ...)>) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,i32,i64,i64,i64) -> i32
    llvm.call @free(%quoted) : (!llvm.ptr) -> ()
    %oom = arith.cmpi slt, %r, %z : i32
    cf.cond_br %oom, ^fail, ^done
  ^done:
    %cmd = llvm.load %slot : !llvm.ptr -> !llvm.ptr
    llvm.return %cmd : !llvm.ptr
  ^fail:
    llvm.return %null : !llvm.ptr
  }

  llvm.func internal @oil_ssh_trim(%path: !llvm.ptr) -> !llvm.ptr {
    %one = arith.constant 1 : i64
    %slash = arith.constant 47 : i64
    %p = llvm.ptrtoint %path : !llvm.ptr to i64
    %len = llvm.call @strlen(%p) : (i64) -> i64
    cf.br ^scan(%len : i64)
  ^scan(%n: i64):
    %last = arith.subi %n, %one : i64
    %root = arith.cmpi ule, %n, %one : i64
    cf.cond_br %root, ^trimmed, ^byte
  ^byte:
    %b = llvm.call @load_byte(%p, %last) : (i64,i64) -> i64
    %yes = arith.cmpi eq, %b, %slash : i64
    cf.cond_br %yes, ^scan(%last : i64), ^trimmed
  ^trimmed:
    %out = llvm.call @strndup(%path, %n) : (!llvm.ptr,i64) -> !llvm.ptr
    llvm.return %out : !llvm.ptr
  }

  llvm.func internal @oil_ssh_pair(%ep: !llvm.ptr, %path: !llvm.ptr, %other: i64, %move: i1, %out: i64, %cap: i64, %lenp: !llvm.ptr) -> i64 {
    %four = arith.constant 4 : i64
    %z = arith.constant 0 : i64
    %m1 = arith.constant -1 : i64
    %z32 = arith.constant 0 : i32
    %null = llvm.mlir.zero : !llvm.ptr
    %true = arith.constant true
    %false = arith.constant false
    %ep2 = llvm.alloca %four x !llvm.ptr : (i64) -> !llvm.ptr
    %parsed = llvm.call @oil_ssh_split(%other, %ep2) : (i64,!llvm.ptr) -> i1
    cf.cond_br %parsed, ^compare, ^fail
  ^compare:
    %equal = llvm.call @oil_ssh_eq(%ep, %ep2) : (!llvm.ptr,!llvm.ptr) -> i1
    cf.cond_br %equal, ^paths, ^free_ep(%m1 : i64)
  ^paths:
    %p2 = llvm.getelementptr %ep2[3] : (!llvm.ptr) -> !llvm.ptr, !llvm.ptr
    %dest = llvm.load %p2 : !llvm.ptr -> !llvm.ptr
    %src = llvm.call @oil_ssh_trim(%path) : (!llvm.ptr) -> !llvm.ptr
    %dst = llvm.call @oil_ssh_trim(%dest) : (!llvm.ptr) -> !llvm.ptr
    %bad1 = llvm.icmp "eq" %src, %null : !llvm.ptr
    %bad2 = llvm.icmp "eq" %dst, %null : !llvm.ptr
    %bad = arith.ori %bad1, %bad2 : i1
    cf.cond_br %bad, ^free_path(%m1 : i64), ^roots
  ^roots:
    %slash = llvm.mlir.addressof @s_ot_slash : !llvm.ptr
    %a = llvm.call @strcmp(%src, %slash) : (!llvm.ptr,!llvm.ptr) -> i32
    %b = llvm.call @strcmp(%dst, %slash) : (!llvm.ptr,!llvm.ptr) -> i32
    %sroot = arith.cmpi eq, %a, %z32 : i32
    %droot = arith.cmpi eq, %b, %z32 : i32
    %root = arith.ori %sroot, %droot : i1
    cf.cond_br %root, ^free_path(%m1 : i64), ^quote
  ^quote:
    %q = llvm.call @oil_shell_quote(%dst) : (!llvm.ptr) -> !llvm.ptr
    %qbad = llvm.icmp "eq" %q, %null : !llvm.ptr
    cf.cond_br %qbad, ^free_path(%m1 : i64), ^format
  ^format:
    %mv = llvm.mlir.addressof @s_ssh_move_fmt : !llvm.ptr
    %cp = llvm.mlir.addressof @s_ssh_copy_fmt : !llvm.ptr
    %fmt = arith.select %move, %mv, %cp : !llvm.ptr
    %cmd = llvm.call @oil_ssh_format(%fmt, %src, %q) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    llvm.call @free(%q) : (!llvm.ptr) -> ()
    %oom = llvm.icmp "eq" %cmd, %null : !llvm.ptr
    cf.cond_br %oom, ^free_path(%m1 : i64), ^run
  ^run:
    %r = llvm.call @oil_ssh_capture(%ep, %cmd, %z, %z, %out, %cap, %lenp, %false, %true) : (!llvm.ptr,!llvm.ptr,i64,i64,i64,i64,!llvm.ptr,i1,i1) -> i64
    llvm.call @free(%cmd) : (!llvm.ptr) -> ()
    cf.br ^free_path(%r : i64)
  ^free_path(%rc: i64):
    llvm.call @free(%src) : (!llvm.ptr) -> ()
    llvm.call @free(%dst) : (!llvm.ptr) -> ()
    cf.br ^free_ep(%rc : i64)
  ^free_ep(%result: i64):
    llvm.call @oil_ssh_free(%ep2) : (!llvm.ptr) -> ()
    llvm.return %result : i64
  ^fail:
    llvm.return %m1 : i64
  }

  llvm.func internal @oil_ssh_chmod(%ep: !llvm.ptr, %path: !llvm.ptr, %value: i64, %out: i64, %cap: i64, %lenp: !llvm.ptr) -> i64 {
    %z = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %m1 = arith.constant -1 : i64
    %z32 = arith.constant 0 : i32
    %max = arith.constant 4095 : i64
    %limit = arith.constant 2047 : i32
    %null = llvm.mlir.zero : !llvm.ptr
    %true = arith.constant true
    %false = arith.constant false
    %slot = llvm.alloca %one x !llvm.ptr : (i64) -> !llvm.ptr
    %too_large = arith.cmpi ugt, %value, %max : i64
    cf.cond_br %too_large, ^fail, ^sftp
  ^sftp:
    %nl = arith.constant 10 : i32
    %newline = llvm.call @strchr(%path, %nl) : (!llvm.ptr,i32) -> !llvm.ptr
    %has_nl = llvm.icmp "ne" %newline, %null : !llvm.ptr
    cf.cond_br %has_nl, ^ssh, ^sftp_quote
  ^sftp_quote:
    %sq = llvm.call @oil_sftp_quote(%path) : (!llvm.ptr) -> !llvm.ptr
    %sbad = llvm.icmp "eq" %sq, %null : !llvm.ptr
    cf.cond_br %sbad, ^fail, ^batch
  ^batch:
    %bfmt = llvm.mlir.addressof @s_sftp_chmod_fmt : !llvm.ptr
    %bl = llvm.call @asprintf(%slot, %bfmt, %value, %sq) vararg(!llvm.func<i32 (!llvm.ptr, !llvm.ptr, ...)>) : (!llvm.ptr,!llvm.ptr,i64,!llvm.ptr) -> i32
    llvm.call @free(%sq) : (!llvm.ptr) -> ()
    %oom = arith.cmpi slt, %bl, %z32 : i32
    cf.cond_br %oom, ^fail, ^limit
  ^limit:
    %batchp = llvm.load %slot : !llvm.ptr -> !llvm.ptr
    %over = arith.cmpi sgt, %bl, %limit : i32
    cf.cond_br %over, ^large, ^sftp_run
  ^large:
    llvm.call @free(%batchp) : (!llvm.ptr) -> ()
    cf.br ^ssh
  ^sftp_run:
    %bi = llvm.ptrtoint %batchp : !llvm.ptr to i64
    %bn = arith.extui %bl : i32 to i64
    %bresult = llvm.call @oil_ssh_capture(%ep, %null, %bi, %bn, %out, %cap, %lenp, %true, %true) : (!llvm.ptr,!llvm.ptr,i64,i64,i64,i64,!llvm.ptr,i1,i1) -> i64
    llvm.call @free(%batchp) : (!llvm.ptr) -> ()
    llvm.return %bresult : i64
  ^ssh:
    %q = llvm.call @oil_shell_quote(%path) : (!llvm.ptr) -> !llvm.ptr
    %qbad = llvm.icmp "eq" %q, %null : !llvm.ptr
    cf.cond_br %qbad, ^fail, ^cmd
  ^cmd:
    %fmt = llvm.mlir.addressof @s_ssh_chmod_fmt : !llvm.ptr
    %c = llvm.call @asprintf(%slot, %fmt, %value, %q) vararg(!llvm.func<i32 (!llvm.ptr, !llvm.ptr, ...)>) : (!llvm.ptr,!llvm.ptr,i64,!llvm.ptr) -> i32
    llvm.call @free(%q) : (!llvm.ptr) -> ()
    %cbad = arith.cmpi slt, %c, %z32 : i32
    cf.cond_br %cbad, ^fail, ^run
  ^run:
    %cmdp = llvm.load %slot : !llvm.ptr -> !llvm.ptr
    %r = llvm.call @oil_ssh_capture(%ep, %cmdp, %z, %z, %out, %cap, %lenp, %false, %true) : (!llvm.ptr,!llvm.ptr,i64,i64,i64,i64,!llvm.ptr,i1,i1) -> i64
    llvm.call @free(%cmdp) : (!llvm.ptr) -> ()
    llvm.return %r : i64
  ^fail:
    llvm.return %m1 : i64
  }

  llvm.func internal @oil_ssh_run(%op: i64, %url: i64, %arg: i64, %input: i64, %n: i64, %out: i64, %cap: i64, %lenp: !llvm.ptr) -> i64 {
    %z = arith.constant 0 : i64
    %four = arith.constant 4 : i64
    %mode_create = arith.constant 420 : i64
    %mode_save = arith.constant 384 : i64
    %m1 = arith.constant -1 : i64
    %null = llvm.mlir.zero : !llvm.ptr
    %false = arith.constant false
    %true = arith.constant true
    %ep = llvm.alloca %four x !llvm.ptr : (i64) -> !llvm.ptr
    %ok = llvm.call @oil_ssh_split(%url, %ep) : (i64,!llvm.ptr) -> i1
    cf.cond_br %ok, ^select, ^fail
  ^select:
    %path_slot = llvm.getelementptr %ep[3] : (!llvm.ptr) -> !llvm.ptr, !llvm.ptr
    %path = llvm.load %path_slot : !llvm.ptr -> !llvm.ptr
    %listop = llvm.mlir.addressof @s_op_list : !llvm.ptr
    %islist = llvm.call @oil_op(%op, %listop) : (i64,!llvm.ptr) -> i1
    cf.cond_br %islist, ^list, ^pair
  ^list:
    %listing = llvm.call @oil_ssh_list(%ep, %path, %out, %cap, %lenp) : (!llvm.ptr,!llvm.ptr,i64,i64,!llvm.ptr) -> i64
    cf.br ^done(%listing : i64)
  ^pair:
    %mvop = llvm.mlir.addressof @s_op_mv : !llvm.ptr
    %cpop = llvm.mlir.addressof @s_op_copy : !llvm.ptr
    %mv = llvm.call @oil_op(%op, %mvop) : (i64,!llvm.ptr) -> i1
    %cp = llvm.call @oil_op(%op, %cpop) : (i64,!llvm.ptr) -> i1
    %pair = arith.ori %mv, %cp : i1
    cf.cond_br %pair, ^two_paths, ^perm
  ^two_paths:
    %moved = llvm.call @oil_ssh_pair(%ep, %path, %arg, %mv, %out, %cap, %lenp) : (!llvm.ptr,!llvm.ptr,i64,i1,i64,i64,!llvm.ptr) -> i64
    cf.br ^done(%moved : i64)
  ^perm:
    %perm = llvm.mlir.addressof @s_op_chmod : !llvm.ptr
    %ch = llvm.call @oil_op(%op, %perm) : (i64,!llvm.ptr) -> i1
    cf.cond_br %ch, ^chmod, ^upload
  ^chmod:
    %cr = llvm.call @oil_ssh_chmod(%ep, %path, %arg, %out, %cap, %lenp) : (!llvm.ptr,!llvm.ptr,i64,i64,i64,!llvm.ptr) -> i64
    cf.br ^done(%cr : i64)
  ^upload:
    %touch = llvm.mlir.addressof @s_op_touch : !llvm.ptr
    %put = llvm.mlir.addressof @s_op_put : !llvm.ptr
    %replace = llvm.call @oil_op(%op, %put) : (i64,!llvm.ptr) -> i1
    %create = llvm.call @oil_op(%op, %touch) : (i64,!llvm.ptr) -> i1
    %upload = arith.ori %replace, %create : i1
    cf.cond_br %upload, ^put, ^paths
  ^put:
    %bytes = arith.select %replace, %n, %z : i64
    %mode = arith.select %replace, %mode_save, %mode_create : i64
    %up = llvm.call @oil_ssh_upload_command(%path, %replace, %bytes, %mode) : (!llvm.ptr,i1,i64,i64) -> !llvm.ptr
    cf.br ^capture(%up, %input, %bytes, %true : !llvm.ptr,i64,i64,i1)
  ^paths:
    %getop = llvm.mlir.addressof @s_op_get : !llvm.ptr
    %mkop = llvm.mlir.addressof @s_op_mkdir : !llvm.ptr
    %rmop = llvm.mlir.addressof @s_op_rm : !llvm.ptr
    %get = llvm.call @oil_op(%op, %getop) : (i64,!llvm.ptr) -> i1
    %mk = llvm.call @oil_op(%op, %mkop) : (i64,!llvm.ptr) -> i1
    %rm = llvm.call @oil_op(%op, %rmop) : (i64,!llvm.ptr) -> i1
    %mutation = arith.ori %mk, %rm : i1
    %known = arith.ori %mutation, %get : i1
    cf.cond_br %known, ^path_cmd, ^done(%m1 : i64)
  ^path_cmd:
    %gf = llvm.mlir.addressof @s_ssh_get_fmt : !llvm.ptr
    %mf = llvm.mlir.addressof @s_ssh_mkdir_fmt : !llvm.ptr
    %rf = llvm.mlir.addressof @s_ssh_rm_fmt : !llvm.ptr
    %mf_or_rf = arith.select %mk, %mf, %rf : !llvm.ptr
    %fmt = arith.select %get, %gf, %mf_or_rf : !llvm.ptr
    %cmd = llvm.call @oil_ssh_format(%fmt, %path, %null) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    cf.br ^capture(%cmd, %z, %z, %mutation : !llvm.ptr,i64,i64,i1)
  ^capture(%command: !llvm.ptr, %in: i64, %nin: i64, %merge: i1):
    %bad = llvm.icmp "eq" %command, %null : !llvm.ptr
    cf.cond_br %bad, ^done(%m1 : i64), ^run
  ^run:
    %status = llvm.call @oil_ssh_capture(%ep, %command, %in, %nin, %out, %cap, %lenp, %false, %merge) : (!llvm.ptr,!llvm.ptr,i64,i64,i64,i64,!llvm.ptr,i1,i1) -> i64
    llvm.call @free(%command) : (!llvm.ptr) -> ()
    cf.br ^done(%status : i64)
  ^done(%rc: i64):
    llvm.call @oil_ssh_free(%ep) : (!llvm.ptr) -> ()
    llvm.return %rc : i64
  ^fail:
    llvm.return %m1 : i64
  }

  llvm.func internal @oil_ssh_fd_command(%ep: !llvm.ptr, %command: !llvm.ptr, %input: i64, %output: i64) -> i64 {
    %z = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %m1 = arith.constant -1 : i64
    %false = arith.constant false
    %null = llvm.mlir.zero : !llvm.ptr
    %opts = llvm.alloca %one x !llvm.ptr : (i64) -> !llvm.ptr
    %bad = llvm.icmp "eq" %command, %null : !llvm.ptr
    cf.cond_br %bad, ^fail, ^args
  ^args:
    %args = llvm.call @oil_ssh_argv(%ep, %false, %false, %command, %opts) : (!llvm.ptr,i1,i1,!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %o = llvm.load %opts : !llvm.ptr -> !llvm.ptr
    %oom = llvm.icmp "eq" %args, %null : !llvm.ptr
    cf.cond_br %oom, ^done(%m1 : i64), ^start
  ^start:
    %pid = llvm.call @oil_spawn(%args, %input, %output, %false, %false) : (!llvm.ptr,i64,i64,i1,i1) -> i64
    llvm.call @free(%args) : (!llvm.ptr) -> ()
    %started = arith.cmpi sgt, %pid, %z : i64
    cf.cond_br %started, ^wait, ^done(%m1 : i64)
  ^wait:
    %rc = llvm.call @oil_wait(%pid) : (i64) -> i64
    cf.br ^done(%rc : i64)
  ^done(%r: i64):
    llvm.call @free(%o) : (!llvm.ptr) -> ()
    llvm.return %r : i64
  ^fail:
    llvm.return %m1 : i64
  }

  llvm.func internal @oil_ssh_file_transfer(%ep: !llvm.ptr, %path: !llvm.ptr, %local: !llvm.ptr, %upload: i1, %new_local: i1, %mode: i64) -> i64 {
    %z = arith.constant 0 : i64
    %m1 = arith.constant -1 : i64
    %readf = arith.constant 526592 : i64 // O_CLOEXEC | O_NONBLOCK | O_NOCTTY
    %writef = arith.constant 524801 : i64 // O_CLOEXEC | O_TRUNC | O_WRONLY
    %write_new = arith.constant 524481 : i64 // O_CLOEXEC | O_CREAT | O_EXCL | O_WRONLY
    %perm = arith.constant 420 : i64
    %null = llvm.mlir.zero : !llvm.ptr
    %false = arith.constant false
    %st_slots = arith.constant 18 : i64
    %st = llvm.alloca %st_slots x i64 : (i64) -> !llvm.ptr
    %dlflags = arith.select %new_local, %write_new, %writef : i64
    %flags = arith.select %upload, %readf, %dlflags : i64
    %li = llvm.ptrtoint %local : !llvm.ptr to i64
    %fd = llvm.call @sys_open(%li, %flags, %perm) : (i64,i64,i64) -> i64
    %bad = arith.cmpi slt, %fd, %z : i64
    cf.cond_br %bad, ^fail, ^direction
  ^direction:
    cf.cond_br %upload, ^stat, ^download
  ^stat:
    %si = llvm.ptrtoint %st : !llvm.ptr to i64
    %sr = llvm.call @sys_fstat(%fd, %si) : (i64,i64) -> i64
    %badstat = arith.cmpi ne, %sr, %z : i64
    cf.cond_br %badstat, ^close(%m1 : i64), ^validate
  ^validate:
    %mp = llvm.getelementptr %st[6] : (!llvm.ptr) -> !llvm.ptr, i32
    %sp = llvm.getelementptr %st[6] : (!llvm.ptr) -> !llvm.ptr, i64
    %m = llvm.load %mp : !llvm.ptr -> i32
    %size = llvm.load %sp : !llvm.ptr -> i64
    %m_mask = arith.constant 61440 : i32
    %m_file = arith.constant 32768 : i32
    %kind = arith.andi %m, %m_mask : i32
    %regular = arith.cmpi eq, %kind, %m_file : i32
    %valid = arith.cmpi sge, %size, %z : i64
    %ok = arith.andi %regular, %valid : i1
    cf.cond_br %ok, ^upload, ^close(%m1 : i64)
  ^upload:
    %up = llvm.call @oil_ssh_upload_command(%path, %false, %size, %mode) : (!llvm.ptr,i1,i64,i64) -> !llvm.ptr
    cf.br ^run(%up, %fd, %m1 : !llvm.ptr,i64,i64)
  ^download:
    %fmt = llvm.mlir.addressof @s_ssh_get_fmt : !llvm.ptr
    %dn = llvm.call @oil_ssh_format(%fmt, %path, %null) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    cf.br ^run(%dn, %m1, %fd : !llvm.ptr,i64,i64)
  ^run(%cmd: !llvm.ptr, %in: i64, %out: i64):
    %r = llvm.call @oil_ssh_fd_command(%ep, %cmd, %in, %out) : (!llvm.ptr,!llvm.ptr,i64,i64) -> i64
    llvm.call @free(%cmd) : (!llvm.ptr) -> ()
    cf.br ^close(%r : i64)
  ^close(%rc: i64):
    %c = llvm.call @sys_close(%fd) : (i64) -> i64
    %closed = arith.cmpi eq, %c, %z : i64
    %res = arith.select %closed, %rc, %m1 : i64
    llvm.return %res : i64
  ^fail:
    llvm.return %m1 : i64
  }

  llvm.func internal @oil_ssh_join(%parent: !llvm.ptr, %name: !llvm.ptr) -> !llvm.ptr {
    %fmt = llvm.mlir.addressof @s_ssh_child_fmt : !llvm.ptr
    %slash = llvm.mlir.addressof @s_ot_slash : !llvm.ptr
    %empty = llvm.mlir.addressof @s_ot_empty : !llvm.ptr
    %ends = llvm.call @oil_has_slash(%parent) : (!llvm.ptr) -> i1
    %sep = arith.select %ends, %empty, %slash : !llvm.ptr
    %p = llvm.call @oil_s3_fmt(%fmt, %parent, %sep, %name) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    llvm.return %p : !llvm.ptr
  }

  llvm.func internal @oil_ssh_link_transfer(%ep: !llvm.ptr, %path: !llvm.ptr, %local: !llvm.ptr, %upload: i1) -> i64 {
    %z = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %m1 = arith.constant -1 : i64
    %cwd = arith.constant -100 : i64
    %max = arith.constant 4096 : i64
    %slots = arith.constant 4097 : i64
    %z32 = arith.constant 0 : i32
    %false = arith.constant false
    %null = llvm.mlir.zero : !llvm.ptr
    %buf = llvm.alloca %slots x i8 : (i64) -> !llvm.ptr
    %lp = llvm.alloca %one x i64 : (i64) -> !llvm.ptr
    %bi = llvm.ptrtoint %buf : !llvm.ptr to i64
    cf.cond_br %upload, ^local, ^remote
  ^local:
    %li = llvm.ptrtoint %local : !llvm.ptr to i64
    %n = llvm.call @sys_readlinkat(%cwd, %li, %bi, %max) : (i64,i64,i64,i64) -> i64
    %positive = arith.cmpi sgt, %n, %z : i64
    %fits = arith.cmpi slt, %n, %max : i64
    %valid = arith.andi %positive, %fits : i1
    cf.cond_br %valid, ^link, ^fail
  ^link:
    %at = llvm.call @store_byte(%bi, %n, %z) : (i64,i64,i64) -> i64
    %qp = llvm.call @oil_shell_quote(%path) : (!llvm.ptr) -> !llvm.ptr
    %bad = llvm.icmp "eq" %qp, %null : !llvm.ptr
    cf.cond_br %bad, ^fail, ^make
  ^make:
    %fmt = llvm.mlir.addressof @s_ssh_link_fmt : !llvm.ptr
    %cmd = llvm.call @oil_ssh_format(%fmt, %buf, %qp) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    llvm.call @free(%qp) : (!llvm.ptr) -> ()
    %up = llvm.call @oil_ssh_fd_command(%ep, %cmd, %m1, %m1) : (!llvm.ptr,!llvm.ptr,i64,i64) -> i64
    llvm.call @free(%cmd) : (!llvm.ptr) -> ()
    llvm.return %up : i64
  ^remote:
    %rfmt = llvm.mlir.addressof @s_ssh_readlink_fmt : !llvm.ptr
    %read = llvm.call @oil_ssh_format(%rfmt, %path, %null) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %oom = llvm.icmp "eq" %read, %null : !llvm.ptr
    cf.cond_br %oom, ^fail, ^receive
  ^receive:
    %run = llvm.call @oil_ssh_capture(%ep, %read, %z, %z, %bi, %max, %lp, %false, %false) : (!llvm.ptr,!llvm.ptr,i64,i64,i64,i64,!llvm.ptr,i1,i1) -> i64
    llvm.call @free(%read) : (!llvm.ptr) -> ()
    %ok = arith.cmpi eq, %run, %z : i64
    cf.cond_br %ok, ^check, ^fail
  ^check:
    %length = llvm.load %lp : !llvm.ptr -> i64
    %term = llvm.call @store_byte(%bi, %length, %z) : (i64,i64,i64) -> i64
    %actual = llvm.call @strlen(%bi) : (i64) -> i64
    %full = arith.cmpi eq, %length, %actual : i64
    %nonempty = arith.cmpi ne, %length, %z : i64
    %good = arith.andi %nonempty, %full : i1
    cf.cond_br %good, ^publish, ^fail
  ^publish:
    %s = llvm.call @symlink(%buf, %local) : (!llvm.ptr,!llvm.ptr) -> i32
    %rc = arith.extsi %s : i32 to i64
    llvm.return %rc : i64
  ^fail:
    llvm.return %m1 : i64
  }

  llvm.func internal @oil_ssh_download_tree(%ep: !llvm.ptr, %path: !llvm.ptr, %local: !llvm.ptr) -> i64 {
    %z = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %cwd = arith.constant -100 : i64
    %perm = arith.constant 493 : i64
    %m1 = arith.constant -1 : i64
    %dir = arith.constant 100 : i64
    %link = arith.constant 108 : i64
    %file = arith.constant 45 : i64
    %tmp_n = arith.constant 256 : i64
    %true = arith.constant true
    %false = arith.constant false
    %null = llvm.mlir.zero : !llvm.ptr
    %lenp = llvm.alloca %one x i64 : (i64) -> !llvm.ptr
    %namep = llvm.alloca %tmp_n x i8 : (i64) -> !llvm.ptr
    %nm = llvm.ptrtoint %namep : !llvm.ptr to i64
    // Use the same bound as an ordinary Oil listing. Only this directory's
    // records are retained while its children are visited.
    %capp = llvm.mlir.addressof @g_remote_out_cap : !llvm.ptr
    %cap = llvm.load %capp : !llvm.ptr -> i64
    %buf = llvm.call @malloc(%cap) : (i64) -> !llvm.ptr
    %oom = llvm.icmp "eq" %buf, %null : !llvm.ptr
    cf.cond_br %oom, ^fail, ^list
  ^list:
    %out = llvm.ptrtoint %buf : !llvm.ptr to i64
    %r = llvm.call @oil_ssh_list(%ep, %path, %out, %cap, %lenp) : (!llvm.ptr,!llvm.ptr,i64,i64,!llvm.ptr) -> i64
    %ok = arith.cmpi eq, %r, %z : i64
    cf.cond_br %ok, ^first, ^done(%r : i64)
  ^first:
    %len = llvm.load %lenp : !llvm.ptr -> i64
    cf.br ^row(%z : i64)
  ^row(%i: i64):
    %end = arith.cmpi uge, %i, %len : i64
    cf.cond_br %end, ^done(%z : i64), ^decode
  ^decode:
    %nle = llvm.call @line_end_at(%out, %len, %i) : (i64,i64,i64) -> i64
    %t1 = llvm.call @find_tab(%out, %i, %nle) : (i64,i64,i64) -> i64
    %s1 = arith.addi %t1, %one : i64
    %t2 = llvm.call @find_tab(%out, %s1, %nle) : (i64,i64,i64) -> i64
    %s2 = arith.addi %t2, %one : i64
    %t3 = llvm.call @find_tab(%out, %s2, %nle) : (i64,i64,i64) -> i64
    %s3 = arith.addi %t3, %one : i64
    %bytes = arith.subi %nle, %s3 : i64
    %hex = arith.addi %out, %s3 : i64
    %count = llvm.call @decode_hex_pairs(%hex, %bytes, %nm, %z) : (i64,i64,i64,i64) -> i64
    %valid = arith.cmpi sgt, %count, %z : i64
    cf.cond_br %valid, ^paths, ^done(%m1 : i64)
  ^paths:
    %src = llvm.call @oil_ssh_join(%path, %namep) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %dst = llvm.call @oil_ssh_join(%local, %namep) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %sb = llvm.icmp "eq" %src, %null : !llvm.ptr
    %db = llvm.icmp "eq" %dst, %null : !llvm.ptr
    %bad_paths = arith.ori %sb, %db : i1
    cf.cond_br %bad_paths, ^free_paths(%m1 : i64), ^type
  ^type:
    %kind = llvm.call @load_byte(%out, %i) : (i64,i64) -> i64
    %isd = arith.cmpi eq, %kind, %dir : i64
    %isl = arith.cmpi eq, %kind, %link : i64
    %isf = arith.cmpi eq, %kind, %file : i64
    cf.cond_br %isd, ^mkdir, ^nondir
  ^mkdir:
    %di = llvm.ptrtoint %dst : !llvm.ptr to i64
    %mk = llvm.call @sys_mkdirat(%cwd, %di, %perm) : (i64,i64,i64) -> i64
    %made = arith.cmpi eq, %mk, %z : i64
    cf.cond_br %made, ^recurse, ^free_paths(%mk : i64)
  ^recurse:
    %rr = llvm.call @oil_ssh_download_tree(%ep, %src, %dst) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i64
    cf.br ^free_paths(%rr : i64)
  ^nondir:
    cf.cond_br %isl, ^link, ^file_check
  ^link:
    %rl = llvm.call @oil_ssh_link_transfer(%ep, %src, %dst, %false) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,i1) -> i64
    cf.br ^free_paths(%rl : i64)
  ^file_check:
    cf.cond_br %isf, ^file, ^free_paths(%m1 : i64)
  ^file:
    %rf = llvm.call @oil_ssh_file_transfer(%ep, %src, %dst, %false, %true, %perm) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,i1,i1,i64) -> i64
    cf.br ^free_paths(%rf : i64)
  ^free_paths(%row_rc: i64):
    llvm.call @free(%dst) : (!llvm.ptr) -> ()
    llvm.call @free(%src) : (!llvm.ptr) -> ()
    %row_ok = arith.cmpi eq, %row_rc, %z : i64
    %next = arith.addi %nle, %one : i64
    cf.cond_br %row_ok, ^row(%next : i64), ^done(%row_rc : i64)
  ^done(%rc: i64):
    llvm.call @free(%buf) : (!llvm.ptr) -> ()
    llvm.return %rc : i64
  ^fail:
    llvm.return %m1 : i64
  }

  llvm.func internal @oil_ssh_upload_tree(%ep: !llvm.ptr, %path: !llvm.ptr, %local: !llvm.ptr) -> i64 {
    %z = arith.constant 0 : i64
    %z32 = arith.constant 0 : i32
    %m1 = arith.constant -1 : i64
    %perm = arith.constant 511 : i64
    %st_slots = arith.constant 18 : i64
    %flags = arith.constant 589824 : i64
    %true = arith.constant true
    %false = arith.constant false
    %null = llvm.mlir.zero : !llvm.ptr
    %st = llvm.alloca %st_slots x i64 : (i64) -> !llvm.ptr
    %locali = llvm.ptrtoint %local : !llvm.ptr to i64
    %fd = llvm.call @sys_open(%locali, %flags, %z) : (i64,i64,i64) -> i64
    %badfd = arith.cmpi slt, %fd, %z : i64
    cf.cond_br %badfd, ^fail, ^dir
  ^dir:
    %f = arith.trunci %fd : i64 to i32
    %dir = llvm.call @fdopendir(%f) : (i32) -> !llvm.ptr
    %bad = llvm.icmp "eq" %dir, %null : !llvm.ptr
    cf.cond_br %bad, ^close_fd, ^mkdir
  ^mkdir:
    %fmt = llvm.mlir.addressof @s_ssh_newdir_fmt : !llvm.ptr
    %cmd = llvm.call @oil_ssh_format(%fmt, %path, %null) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %rc = llvm.call @oil_ssh_fd_command(%ep, %cmd, %m1, %m1) : (!llvm.ptr,!llvm.ptr,i64,i64) -> i64
    llvm.call @free(%cmd) : (!llvm.ptr) -> ()
    %ok = arith.cmpi eq, %rc, %z : i64
    cf.cond_br %ok, ^open, ^close(%rc : i64)
  ^open:
    %err = llvm.call @__errno_location() : () -> !llvm.ptr
    cf.br ^next
  ^next:
    llvm.store %z32, %err : i32, !llvm.ptr
    %de = llvm.call @readdir(%dir) : (!llvm.ptr) -> !llvm.ptr
    %end = llvm.icmp "eq" %de, %null : !llvm.ptr
    cf.cond_br %end, ^err_check, ^name
  ^name:
    %name = llvm.getelementptr %de[19] : (!llvm.ptr) -> !llvm.ptr, i8
    %valid = llvm.call @oil_basename_valid(%name) : (!llvm.ptr) -> i1
    cf.cond_br %valid, ^paths, ^next
  ^paths:
    %src = llvm.call @oil_ssh_join(%local, %name) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %dst = llvm.call @oil_ssh_join(%path, %name) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %bs = llvm.icmp "eq" %src, %null : !llvm.ptr
    %bd = llvm.icmp "eq" %dst, %null : !llvm.ptr
    %oom = arith.ori %bs, %bd : i1
    cf.cond_br %oom, ^free_paths(%m1 : i64), ^stat
  ^stat:
    %sr = llvm.call @lstat(%src, %st) : (!llvm.ptr,!llvm.ptr) -> i32
    %success = arith.cmpi eq, %sr, %z32 : i32
    cf.cond_br %success, ^mode, ^free_paths(%m1 : i64)
  ^mode:
    %mp = llvm.getelementptr %st[6] : (!llvm.ptr) -> !llvm.ptr, i32
    %m = llvm.load %mp : !llvm.ptr -> i32
    %mask = arith.constant 61440 : i32
    %kind = arith.andi %m, %mask : i32
    %dt = arith.constant 16384 : i32
    %lt = arith.constant 40960 : i32
    %ft = arith.constant 32768 : i32
    %d = arith.cmpi eq, %kind, %dt : i32
    %l = arith.cmpi eq, %kind, %lt : i32
    %r = arith.cmpi eq, %kind, %ft : i32
    cf.cond_br %d, ^subtree, ^nondir
  ^subtree:
    %sub = llvm.call @oil_ssh_upload_tree(%ep, %dst, %src) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i64
    cf.br ^free_paths(%sub : i64)
  ^nondir:
    cf.cond_br %l, ^link, ^regular
  ^link:
    %linked = llvm.call @oil_ssh_link_transfer(%ep, %dst, %src, %true) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,i1) -> i64
    cf.br ^free_paths(%linked : i64)
  ^regular:
    cf.cond_br %r, ^file, ^free_paths(%m1 : i64)
  ^file:
    %m64 = arith.extui %m : i32 to i64
    %mode = arith.andi %m64, %perm : i64
    %sent = llvm.call @oil_ssh_file_transfer(%ep, %dst, %src, %true, %false, %mode) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,i1,i1,i64) -> i64
    cf.br ^free_paths(%sent : i64)
  ^free_paths(%res: i64):
    llvm.call @free(%src) : (!llvm.ptr) -> ()
    llvm.call @free(%dst) : (!llvm.ptr) -> ()
    %entry_ok = arith.cmpi eq, %res, %z : i64
    cf.cond_br %entry_ok, ^next, ^close(%res : i64)
  ^err_check:
    %errno = llvm.load %err : !llvm.ptr -> i32
    %good = arith.cmpi eq, %errno, %z32 : i32
    %re = arith.select %good, %z, %m1 : i64
    cf.br ^close(%re : i64)
  ^close(%last: i64):
    %cl = llvm.call @closedir(%dir) : (!llvm.ptr) -> i32
    %closed = arith.cmpi eq, %cl, %z32 : i32
    %result = arith.select %closed, %last, %m1 : i64
    llvm.return %result : i64
  ^close_fd:
    %clfd = llvm.call @sys_close(%fd) : (i64) -> i64
    cf.br ^fail
  ^fail:
    llvm.return %m1 : i64
  }

  // Keep directory contents under an exclusively acquired wrapper until the
  // complete tree can be renamed into place without replacing a destination.
  llvm.func internal @oil_ssh_upload_staged(%ep: !llvm.ptr, %path: !llvm.ptr, %local: !llvm.ptr) -> i64 {
    %zero = arith.constant 0 : i64
    %m1 = arith.constant -1 : i64
    %one = arith.constant 1 : i64
    %two = arith.constant 2 : i64
    %entropy_size = arith.constant 16 : i64
    %z8 = arith.constant 0 : i8
    %z32 = arith.constant 0 : i32
    %slash = arith.constant 47 : i32
    %null = llvm.mlir.zero : !llvm.ptr
    %entropy = llvm.alloca %two x i64 : (i64) -> !llvm.ptr
    %slot = llvm.alloca %one x !llvm.ptr : (i64) -> !llvm.ptr
    %dst = llvm.call @oil_ssh_trim(%path) : (!llvm.ptr) -> !llvm.ptr
    %bad_dst = llvm.icmp "eq" %dst, %null : !llvm.ptr
    cf.cond_br %bad_dst, ^fail, ^root_check
  ^root_check:
    %rest = llvm.getelementptr %dst[1] : (!llvm.ptr) -> !llvm.ptr, i8
    %second = llvm.load %rest : !llvm.ptr -> i8
    %root = arith.cmpi eq, %second, %z8 : i8
    cf.cond_br %root, ^free_dst(%m1 : i64), ^random
  ^random:
    %generated = llvm.call @getentropy(%entropy, %entropy_size) : (!llvm.ptr,i64) -> i32
    %bad_random = arith.cmpi ne, %generated, %z32 : i32
    cf.cond_br %bad_random, ^free_dst(%m1 : i64), ^stage_path
  ^stage_path:
    %lo = llvm.load %entropy : !llvm.ptr -> i64
    %hip = llvm.getelementptr %entropy[1] : (!llvm.ptr) -> !llvm.ptr, i64
    %hi = llvm.load %hip : !llvm.ptr -> i64
    %sep = llvm.call @strrchr(%dst, %slash) : (!llvm.ptr,i32) -> !llvm.ptr
    %sep_addr = llvm.ptrtoint %sep : !llvm.ptr to i64
    %dst_addr = llvm.ptrtoint %dst : !llvm.ptr to i64
    %parent = arith.subi %sep_addr, %dst_addr : i64
    %prefix = arith.addi %parent, %one : i64
    %prec = arith.trunci %prefix : i64 to i32
    %fmt = llvm.mlir.addressof @s_ssh_stage_path_fmt : !llvm.ptr
    %length = llvm.call @asprintf(%slot, %fmt, %prec, %dst, %lo, %hi) vararg(!llvm.func<i32 (!llvm.ptr, !llvm.ptr, ...)>) : (!llvm.ptr,!llvm.ptr,i32,!llvm.ptr,i64,i64) -> i32
    %oom = arith.cmpi slt, %length, %z32 : i32
    cf.cond_br %oom, ^free_dst(%m1 : i64), ^paths
  ^paths:
    %stage = llvm.load %slot : !llvm.ptr -> !llvm.ptr
    %name = llvm.mlir.addressof @oil_fs_payload : !llvm.ptr
    %payload = llvm.call @oil_ssh_join(%stage, %name) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %qdst = llvm.call @oil_shell_quote(%dst) : (!llvm.ptr) -> !llvm.ptr
    %bad_payload = llvm.icmp "eq" %payload, %null : !llvm.ptr
    %bad_quote = llvm.icmp "eq" %qdst, %null : !llvm.ptr
    %bad_paths = arith.ori %bad_payload, %bad_quote : i1
    cf.cond_br %bad_paths, ^free_paths(%m1 : i64), ^commands
  ^commands:
    %acquire_fmt = llvm.mlir.addressof @s_ssh_stage_create_fmt : !llvm.ptr
    %publish_fmt = llvm.mlir.addressof @s_ssh_move_fmt : !llvm.ptr
    %drop_fmt = llvm.mlir.addressof @s_ssh_stage_drop_fmt : !llvm.ptr
    %acquire = llvm.call @oil_ssh_format(%acquire_fmt, %stage, %qdst) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %publish = llvm.call @oil_ssh_format(%publish_fmt, %payload, %qdst) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %drop = llvm.call @oil_ssh_format(%drop_fmt, %stage, %null) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %bad_acquire = llvm.icmp "eq" %acquire, %null : !llvm.ptr
    %bad_publish = llvm.icmp "eq" %publish, %null : !llvm.ptr
    %bad_drop = llvm.icmp "eq" %drop, %null : !llvm.ptr
    %bad_mutate = arith.ori %bad_acquire, %bad_publish : i1
    %bad_commands = arith.ori %bad_mutate, %bad_drop : i1
    cf.cond_br %bad_commands, ^free_commands(%m1 : i64), ^acquire
  ^acquire:
    %created = llvm.call @oil_ssh_fd_command(%ep, %acquire, %m1, %m1) : (!llvm.ptr,!llvm.ptr,i64,i64) -> i64
    %owned = arith.cmpi eq, %created, %zero : i64
    cf.cond_br %owned, ^upload, ^free_commands(%created : i64)
  ^upload:
    %uploaded = llvm.call @oil_ssh_upload_tree(%ep, %payload, %local) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i64
    %complete = arith.cmpi eq, %uploaded, %zero : i64
    cf.cond_br %complete, ^publish, ^cleanup(%uploaded : i64)
  ^publish:
    %published = llvm.call @oil_ssh_fd_command(%ep, %publish, %m1, %m1) : (!llvm.ptr,!llvm.ptr,i64,i64) -> i64
    cf.br ^cleanup(%published : i64)
  ^cleanup(%prior: i64):
    %removed = llvm.call @oil_ssh_fd_command(%ep, %drop, %m1, %m1) : (!llvm.ptr,!llvm.ptr,i64,i64) -> i64
    %ok = arith.cmpi eq, %prior, %zero : i64
    %result = arith.select %ok, %removed, %prior : i64
    cf.br ^free_commands(%result : i64)
  ^free_commands(%rc: i64):
    llvm.call @free(%drop) : (!llvm.ptr) -> ()
    llvm.call @free(%publish) : (!llvm.ptr) -> ()
    llvm.call @free(%acquire) : (!llvm.ptr) -> ()
    cf.br ^free_paths(%rc : i64)
  ^free_paths(%path_status: i64):
    llvm.call @free(%qdst) : (!llvm.ptr) -> ()
    llvm.call @free(%payload) : (!llvm.ptr) -> ()
    llvm.call @free(%stage) : (!llvm.ptr) -> ()
    cf.br ^free_dst(%path_status : i64)
  ^free_dst(%status: i64):
    llvm.call @free(%dst) : (!llvm.ptr) -> ()
    llvm.return %status : i64
  ^fail:
    llvm.return %m1 : i64
  }

  llvm.func internal @oil_ssh_transfer(%url: i64, %local: i64, %upload: i1, %directory: i1) -> i64 {
    %n = arith.constant 4 : i64
    %m1 = arith.constant -1 : i64
    %perm = arith.constant 420 : i64
    %false = arith.constant false
    %ep = llvm.alloca %n x !llvm.ptr : (i64) -> !llvm.ptr
    %parsed = llvm.call @oil_ssh_split(%url, %ep) : (i64,!llvm.ptr) -> i1
    cf.cond_br %parsed, ^path, ^fail
  ^path:
    %pp = llvm.getelementptr %ep[3] : (!llvm.ptr) -> !llvm.ptr, !llvm.ptr
    %path = llvm.load %pp : !llvm.ptr -> !llvm.ptr
    %dest = llvm.inttoptr %local : i64 to !llvm.ptr
    cf.cond_br %directory, ^tree, ^file
  ^tree:
    cf.cond_br %upload, ^upload, ^download
  ^upload:
    %r = llvm.call @oil_ssh_upload_staged(%ep, %path, %dest) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i64
    cf.br ^done(%r : i64)
  ^download:
    %d = llvm.call @oil_ssh_download_tree(%ep, %path, %dest) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i64
    cf.br ^done(%d : i64)
  ^file:
    %f = llvm.call @oil_ssh_file_transfer(%ep, %path, %dest, %upload, %false, %perm) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,i1,i1,i64) -> i64
    cf.br ^done(%f : i64)
  ^done(%rc: i64):
    llvm.call @oil_ssh_free(%ep) : (!llvm.ptr) -> ()
    llvm.return %rc : i64
  ^fail:
    llvm.return %m1 : i64
  }
