// Remote Trash mapping, metadata, and mutation policy. Only the configured
// SSH and AWS clients perform operations outside the editor process.
  llvm.mlir.global internal constant @rt_s3_files("/.Trash/files/\00") : !llvm.array<15 x i8>
  llvm.mlir.global internal constant @rt_info_fmt("%.*s/info/%.*s.trashinfo\00") : !llvm.array<25 x i8>
  llvm.mlir.global internal constant @rt_sh_fmt("sh -c %s\00") : !llvm.array<9 x i8>
  llvm.mlir.global internal constant @rt_ssh_files("p=%s; data_home=${XDG_DATA_HOME:-}; case $data_home in /*) ;; *) case $HOME in /*) data_home=$HOME/.local/share ;; *) exit 1 ;; esac ;; esac; uid=$(id -u) || exit 1; umask 077; mkdir -p -- \22$data_home\22 || exit 1; home_root=\22$data_home/Trash\22; root=$home_root; srcdev=$(stat -c '%%d' -- \22$p\22 2>/dev/null) || exit 1; datadev=$(stat -c '%%d' -- \22$data_home\22) || exit 1; if [ \22$srcdev\22 != \22$datadev\22 ]; then mount=$(stat -c '%%m' -- \22$p\22 2>/dev/null); if [ -n \22$mount\22 ]; then if [ -d \22$mount/.Trash\22 ] && [ ! -L \22$mount/.Trash\22 ] && [ -k \22$mount/.Trash\22 ]; then root=\22$mount/.Trash/$uid\22; else root=\22$mount/.Trash-$uid\22; fi; fi; fi; private_dir() { [ ! -L \22$1\22 ] && [ -d \22$1\22 ] || return 1; owner=$(stat -c '%%u' -- \22$1\22) && mode=$(stat -c '%%a' -- \22$1\22) && [ \22$owner\22 = \22$uid\22 ] && [ \22$((0$mode & 022))\22 -eq 0 ]; }; prepare() { [ ! -L \22$root\22 ] && mkdir -p -- \22$root\22 && private_dir \22$root\22 && mkdir -p -- \22$root/files\22 \22$root/info\22 && private_dir \22$root/files\22 && private_dir \22$root/info\22; }; if ! prepare; then root=$home_root; prepare || exit 1; fi; printf '%%s/files/' \22$root\22\00") : !llvm.array<1079 x i8>
  llvm.mlir.global internal constant @rt_ssh_put("src=%s; files=%s; encoded=%s; while [ \22$src\22 != / ] && [ \22${src%%/}\22 != \22$src\22 ]; do src=${src%%/}; done; [ -e \22$src\22 ] || [ -L \22$src\22 ] || exit 1; base=${src##*/}; case $base in ''|.|..) exit 1 ;; esac; info=\22${files%%/files/}/info\22; case $src in \22${files%%/files/}\22|\22${files%%/files/}\22/*) exit 1 ;; esac; umask 077; LC_ALL=C; export LC_ALL; limit=$(getconf NAME_MAX \22$files\22) && info_limit=$(getconf NAME_MAX \22$info\22) || exit 1; info_limit=$((info_limit-10)); [ \22$limit\22 -le \22$info_limit\22 ] || limit=$info_limit; i=0; suffix=''; while [ \22$i\22 -lt 10000 ]; do space=$((limit-${#suffix})); [ \22$space\22 -gt 0 ] || exit 1; name=$(printf '%%.*s%%s_' \22$space\22 \22$base\22 \22$suffix\22); name=${name%%_}; target=\22$files$name\22; meta=\22$info/$name.trashinfo\22; if [ ! -e \22$target\22 ] && [ ! -L \22$target\22 ] && [ ! -e \22$meta\22 ] && [ ! -L \22$meta\22 ]; then lock=\22$info/.$name.lock\22; if mkdir -- \22$lock\22 2>/dev/null; then break; fi; fi; i=$((i+1)); suffix=.$i; done; [ \22$i\22 -lt 10000 ] || exit 1; tmp=\22$lock/metadata\22; if ! printf '[Trash Info]\5CnPath=%%s\5CnDeletionDate=%%s\5Cn' \22$encoded\22 \22$(date +%%Y-%%m-%%dT%%H:%%M:%%S)\22 > \22$tmp\22 || ! ln -T -- \22$tmp\22 \22$meta\22; then rm -f -- \22$tmp\22; rmdir -- \22$lock\22; exit 1; fi; rm -f -- \22$tmp\22; if ! mv -nT -- \22$src\22 \22$target\22 || [ -e \22$src\22 ] || [ -L \22$src\22 ]; then if [ ! -e \22$target\22 ] && [ ! -L \22$target\22 ]; then rm -f -- \22$meta\22; fi; rmdir -- \22$lock\22; exit 1; fi; rmdir -- \22$lock\22\00") : !llvm.array<1396 x i8>
  llvm.mlir.global internal constant @rt_metafile_header("[Trash Info]") : !llvm.array<12 x i8>
  llvm.mlir.global internal constant @rt_metadata_path("Path=") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @rt_s3_trash_prefix(".Trash/\00") : !llvm.array<8 x i8>
  llvm.mlir.global internal constant @rt_s3_data_fmt(".Trash/files/%.*s%s%s\00") : !llvm.array<22 x i8>
  llvm.mlir.global internal constant @rt_s3_meta_fmt(".Trash/info/%.*s%s.trashinfo\00") : !llvm.array<29 x i8>
  llvm.mlir.global internal constant @rt_s3_suffix_fmt(".%u\00") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @rt_s3_temp("/tmp/vimlite-s3-trash-XXXXXX\00") : !llvm.array<29 x i8>
  llvm.mlir.global internal constant @rt_s3_condition("PreconditionFailed\00") : !llvm.array<19 x i8>

  // Pointer to the slash after a nonempty authority (or its NUL if no path).
  llvm.func internal @rt_url_path(%url: i64) -> i64 {
    %zero = arith.constant 0 : i64
    %slash = arith.constant 47 : i64
    %scheme = llvm.call @remote_is(%url) : (i64) -> i64
    %remote = arith.cmpi ne, %scheme, %zero : i64
    cf.cond_br %remote, ^authority, ^out(%zero : i64)
  ^authority:
    %len = llvm.call @strlen(%url) : (i64) -> i64
    %at = llvm.call @scan_byte_to(%url, %scheme, %len, %slash) : (i64,i64,i64,i64) -> i64
    %nonempty = arith.cmpi ugt, %at, %scheme : i64
    %path = arith.addi %url, %at : i64
    %selected = arith.select %nonempty, %path, %zero : i64
    cf.br ^out(%selected : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  llvm.func internal @rt_ssh_script(%url: i64, %script: !llvm.ptr, %out: i64, %cap: i64, %len: !llvm.ptr) -> i64 {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %error = arith.constant -12 : i64
    %null = llvm.mlir.zero : !llvm.ptr
    %quote = llvm.call @oil_shell_quote(%script) : (!llvm.ptr) -> !llvm.ptr
    %quote_failed = llvm.icmp "eq" %quote, %null : !llvm.ptr
    cf.cond_br %quote_failed, ^out(%error : i64), ^command
  ^command:
    %slot = llvm.alloca %one x !llvm.ptr : (i64) -> !llvm.ptr
    %fmt = llvm.mlir.addressof @rt_sh_fmt : !llvm.ptr
    %formatted = llvm.call @asprintf(%slot, %fmt, %quote) vararg(!llvm.func<i32 (ptr,ptr,...)>) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i32
    llvm.call @free(%quote) : (!llvm.ptr) -> ()
    %status = arith.extsi %formatted : i32 to i64
    %failed = arith.cmpi slt, %status, %zero : i64
    cf.cond_br %failed, ^out(%error : i64), ^exec
  ^exec:
    %cmd = llvm.load %slot : !llvm.ptr -> !llvm.ptr
    %address = llvm.ptrtoint %cmd : !llvm.ptr to i64
    %rc = llvm.call @oil_ssh_command(%url, %address, %zero, %zero, %out, %cap, %len) : (i64,i64,i64,i64,i64,i64,!llvm.ptr) -> i64
    llvm.call @free(%cmd) : (!llvm.ptr) -> ()
    cf.br ^out(%rc : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  llvm.func internal @rt_files(%url: i64, %out: i64, %cap: i64, %len: !llvm.ptr) -> i64 {
    %one = arith.constant 1 : i64
    %zero = arith.constant 0 : i64
    %slash = arith.constant 47 : i64
    %ssh_scheme = arith.constant 10 : i64
    %no_mem = arith.constant -12 : i64
    %invalid = arith.constant -22 : i64
    %null = llvm.mlir.zero : !llvm.ptr
    %loc = llvm.call @rt_url_path(%url) : (i64) -> i64
    %no_path = arith.cmpi eq, %loc, %zero : i64
    cf.cond_br %no_path, ^out(%invalid : i64), ^prefix
  ^prefix:
    %scheme = llvm.call @remote_is(%url) : (i64) -> i64
    %prefix = arith.subi %loc, %url : i64
    %enough = arith.cmpi ult, %prefix, %cap : i64
    cf.cond_br %enough, ^path, ^out(%invalid : i64)
  ^path:
    %head = llvm.call @memcpy(%out, %url, %prefix) : (i64,i64,i64) -> i64
    %tail = arith.addi %out, %prefix : i64
    %room = arith.subi %cap, %prefix : i64
    %is_ssh = arith.cmpi eq, %scheme, %ssh_scheme : i64
    cf.cond_br %is_ssh, ^ssh, ^s3
  ^s3:
    %suffix = llvm.mlir.addressof @rt_s3_files : !llvm.ptr
    %suffix_addr = llvm.ptrtoint %suffix : !llvm.ptr to i64
    %suffix_len = llvm.call @strlen(%suffix_addr) : (i64) -> i64
    %space = arith.cmpi ult, %suffix_len, %room : i64
    cf.cond_br %space, ^append_suffix, ^out(%invalid : i64)
  ^append_suffix:
    %set = llvm.call @memcpy(%tail, %suffix_addr, %suffix_len) : (i64,i64,i64) -> i64
    cf.br ^finish(%suffix_len : i64)
  ^ssh:
    %p = llvm.inttoptr %loc : i64 to !llvm.ptr
    %q = llvm.call @oil_shell_quote(%p) : (!llvm.ptr) -> !llvm.ptr
    %failed = llvm.icmp "eq" %q, %null : !llvm.ptr
    cf.cond_br %failed, ^out(%no_mem : i64), ^script
  ^script:
    %slot = llvm.alloca %one x !llvm.ptr : (i64) -> !llvm.ptr
    %fmt = llvm.mlir.addressof @rt_ssh_files : !llvm.ptr
    %count = llvm.call @asprintf(%slot, %fmt, %q) vararg(!llvm.func<i32 (ptr,ptr,...)>) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i32
    llvm.call @free(%q) : (!llvm.ptr) -> ()
    %count64 = arith.extsi %count : i32 to i64
    %format_failed = arith.cmpi slt, %count64, %zero : i64
    cf.cond_br %format_failed, ^out(%no_mem : i64), ^lookup
  ^lookup:
    %source = llvm.load %slot : !llvm.ptr -> !llvm.ptr
    %answer_len = llvm.alloca %one x i64 : (i64) -> !llvm.ptr
    %cap_without_nul = arith.subi %room, %one : i64
    %rc = llvm.call @rt_ssh_script(%url, %source, %tail, %cap_without_nul, %answer_len) : (i64,!llvm.ptr,i64,i64,!llvm.ptr) -> i64
    llvm.call @free(%source) : (!llvm.ptr) -> ()
    %ok = arith.cmpi eq, %rc, %zero : i64
    cf.cond_br %ok, ^answer, ^out(%rc : i64)
  ^answer:
    %n = llvm.load %answer_len : !llvm.ptr -> i64
    %any = arith.cmpi ne, %n, %zero : i64
    cf.cond_br %any, ^validate, ^out(%invalid : i64)
  ^validate:
    %first = llvm.call @load_byte(%tail, %zero) : (i64,i64) -> i64
    %absolute = arith.cmpi eq, %first, %slash : i64
    %nul = llvm.call @scan_byte_to(%tail, %zero, %n, %zero) : (i64,i64,i64,i64) -> i64
    %clean = arith.cmpi eq, %nul, %n : i64
    %valid = arith.andi %absolute, %clean : i1
    cf.cond_br %valid, ^finish(%n : i64), ^out(%invalid : i64)
  ^finish(%end: i64):
    %total = arith.addi %prefix, %end : i64
    %terminated = llvm.call @store_byte(%out, %total, %zero) : (i64,i64,i64) -> i64
    llvm.store %total, %len : i64, !llvm.ptr
    cf.br ^out(%zero : i64)
  ^out(%status: i64):
    llvm.return %status : i64
  }

  llvm.func internal @rt_ssh_trash(%url: i64) -> i64 {
    %one = arith.constant 1 : i64
    %zero = arith.constant 0 : i64
    %limit = arith.constant 4096 : i64
    %code_cap = arith.constant 12286 : i64
    %no_mem = arith.constant -12 : i64
    %invalid = arith.constant -22 : i64
    %null = llvm.mlir.zero : !llvm.ptr
    %path = llvm.call @rt_url_path(%url) : (i64) -> i64
    %missing = arith.cmpi eq, %path, %zero : i64
    cf.cond_br %missing, ^out(%invalid : i64), ^size
  ^size:
    %n = llvm.call @strlen(%path) : (i64) -> i64
    %valid = arith.cmpi ult, %n, %limit : i64
    cf.cond_br %valid, ^files, ^out(%invalid : i64)
  ^files:
    %area = llvm.alloca %limit x i8 : (i64) -> !llvm.ptr
    %len = llvm.alloca %one x i64 : (i64) -> !llvm.ptr
    %address = llvm.ptrtoint %area : !llvm.ptr to i64
    %found = llvm.call @rt_files(%url, %address, %limit, %len) : (i64,i64,i64,!llvm.ptr) -> i64
    %ok = arith.cmpi eq, %found, %zero : i64
    cf.cond_br %ok, ^encode, ^out(%found : i64)
  ^encode:
    %relative = llvm.call @rt_url_path(%address) : (i64) -> i64
    %files_ptr = llvm.inttoptr %relative : i64 to !llvm.ptr
    %path_ptr = llvm.inttoptr %path : i64 to !llvm.ptr
    %encoded = llvm.alloca %code_cap x i8 : (i64) -> !llvm.ptr
    llvm.call @ot_percent_encode(%path_ptr, %encoded) : (!llvm.ptr,!llvm.ptr) -> ()
    %a = llvm.call @oil_shell_quote(%path_ptr) : (!llvm.ptr) -> !llvm.ptr
    %b = llvm.call @oil_shell_quote(%files_ptr) : (!llvm.ptr) -> !llvm.ptr
    %c = llvm.call @oil_shell_quote(%encoded) : (!llvm.ptr) -> !llvm.ptr
    %bad_a = llvm.icmp "eq" %a, %null : !llvm.ptr
    %bad_b = llvm.icmp "eq" %b, %null : !llvm.ptr
    %bad_c = llvm.icmp "eq" %c, %null : !llvm.ptr
    %bad_ab = arith.ori %bad_a, %bad_b : i1
    %bad = arith.ori %bad_ab, %bad_c : i1
    cf.cond_br %bad, ^release(%no_mem : i64), ^format
  ^format:
    %slot = llvm.alloca %one x !llvm.ptr : (i64) -> !llvm.ptr
    %fmt = llvm.mlir.addressof @rt_ssh_put : !llvm.ptr
    %printed = llvm.call @asprintf(%slot, %fmt, %a, %b, %c) vararg(!llvm.func<i32 (ptr,ptr,...)>) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i32
    %status = arith.extsi %printed : i32 to i64
    %format_failed = arith.cmpi slt, %status, %zero : i64
    cf.cond_br %format_failed, ^release(%no_mem : i64), ^move
  ^move:
    %script = llvm.load %slot : !llvm.ptr -> !llvm.ptr
    %rc = llvm.call @rt_ssh_script(%url, %script, %zero, %zero, %len) : (i64,!llvm.ptr,i64,i64,!llvm.ptr) -> i64
    llvm.call @free(%script) : (!llvm.ptr) -> ()
    cf.br ^release(%rc : i64)
  ^release(%result: i64):
    llvm.call @free(%a) : (!llvm.ptr) -> ()
    llvm.call @free(%b) : (!llvm.ptr) -> ()
    llvm.call @free(%c) : (!llvm.ptr) -> ()
    cf.br ^out(%result : i64)
  ^out(%result_code: i64):
    llvm.return %result_code : i64
  }

  // A remote Trash metadata object is next to files/, never below it.
  llvm.func internal @rt_item_info(%url: i64, %info: !llvm.ptr, %cap: i64) -> i64 {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %six = arith.constant 6 : i64
    %slash = arith.constant 47 : i8
    %invalid = arith.constant -22 : i64
    %path = llvm.call @rt_url_path(%url) : (i64) -> i64
    %remote = arith.cmpi ne, %path, %zero : i64
    cf.cond_br %remote, ^components, ^out(%invalid : i64)
  ^components:
    %begin = arith.subi %path, %url : i64
    %end = llvm.call @oil_fs_trim_len(%url) : (i64) -> i64
    %has_component = arith.cmpi ugt, %end, %begin : i64
    cf.cond_br %has_component, ^last_slash, ^out(%invalid : i64)
  ^last_slash:
    %slash_at = llvm.call @scan_byte_reverse(%url, %begin, %end, %slash) : (i64,i64,i64,i8) -> i64
    %root_len = arith.subi %slash_at, %six : i64
    %good = arith.cmpi sge, %root_len, %begin : i64
    cf.cond_br %good, ^files, ^out(%invalid : i64)
  ^files:
    %component = arith.addi %url, %root_len : i64
    %suffix = llvm.mlir.addressof @ot_files_suffix : !llvm.ptr
    %suffix_address = llvm.ptrtoint %suffix : !llvm.ptr to i64
    %compared = llvm.call @str_eq_n(%component, %suffix_address, %six) : (i64,i64,i64) -> i64
    %is_files = arith.cmpi ne, %compared, %zero : i64
    %name_at = arith.addi %slash_at, %one : i64
    %nonempty = arith.cmpi ult, %name_at, %end : i64
    %valid = arith.andi %is_files, %nonempty : i1
    cf.cond_br %valid, ^format, ^out(%invalid : i64)
  ^format:
    %name_len = arith.subi %end, %name_at : i64
    %name = arith.addi %url, %name_at : i64
    %np = llvm.inttoptr %name : i64 to !llvm.ptr
    %up = llvm.inttoptr %url : i64 to !llvm.ptr
    %r = arith.trunci %root_len : i64 to i32
    %n = arith.trunci %name_len : i64 to i32
    %fmt = llvm.mlir.addressof @rt_info_fmt : !llvm.ptr
    %print = llvm.call @snprintf(%info, %cap, %fmt, %r, %up, %n, %np) vararg(!llvm.func<i32 (ptr,i64,ptr,...)>) : (!llvm.ptr,i64,!llvm.ptr,i32,!llvm.ptr,i32,!llvm.ptr) -> i32
    %length = arith.extsi %print : i32 to i64
    %fits = arith.cmpi ult, %length, %cap : i64
    %result = arith.select %fits, %length, %invalid : i64
    cf.br ^out(%result : i64)
  ^out(%rc: i64):
    llvm.return %rc : i64
  }

  // The first Path key is authoritative. Missing or unreadable metadata does
  // not hide an otherwise recoverable item.
  llvm.func internal @rt_read_source(%info: i64, %meta: i64, %meta_cap: i64, %source: i64) {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %five = arith.constant 5 : i64
    %twelve = arith.constant 12 : i64
    %thirteen = arith.constant 13 : i64
    %eol = arith.constant 10 : i64
    %reset = llvm.call @store_byte(%source, %zero, %zero) : (i64,i64,i64) -> i64
    %slot = llvm.alloca %one x i64 : (i64) -> !llvm.ptr
    %get = llvm.mlir.addressof @s_op_get : !llvm.ptr
    %op = llvm.ptrtoint %get : !llvm.ptr to i64
    %status = llvm.call @oil_transport(%op, %info, %zero, %zero, %zero, %meta, %meta_cap, %slot) : (i64,i64,i64,i64,i64,i64,i64,!llvm.ptr) -> i64
    %good = arith.cmpi eq, %status, %zero : i64
    cf.cond_br %good, ^header_end, ^done
  ^header_end:
    %n = llvm.load %slot : !llvm.ptr -> i64
    %head_end = llvm.call @line_end_at(%meta, %n, %zero) : (i64,i64,i64) -> i64
    %unix = arith.cmpi eq, %head_end, %twelve : i64
    %crlf_size = arith.cmpi eq, %head_end, %thirteen : i64
    cf.cond_br %unix, ^header, ^maybe_crlf
  ^maybe_crlf:
    cf.cond_br %crlf_size, ^crlf, ^done
  ^crlf:
    %last = llvm.call @load_byte(%meta, %twelve) : (i64,i64) -> i64
    %cr = arith.cmpi eq, %last, %thirteen : i64
    cf.cond_br %cr, ^header, ^done
  ^header:
    %head = llvm.mlir.addressof @rt_metafile_header : !llvm.ptr
    %head_address = llvm.ptrtoint %head : !llvm.ptr to i64
    %matches = llvm.call @str_eq_n(%meta, %head_address, %twelve) : (i64,i64,i64) -> i64
    %valid = arith.cmpi ne, %matches, %zero : i64
    %next = arith.addi %head_end, %one : i64
    cf.cond_br %valid, ^lines(%next : i64), ^done
  ^lines(%i: i64):
    %more = arith.cmpi ult, %i, %n : i64
    cf.cond_br %more, ^line, ^done
  ^line:
    %end = llvm.call @scan_byte_to(%meta, %i, %n, %eol) : (i64,i64,i64,i64) -> i64
    %len = arith.subi %end, %i : i64
    %enough = arith.cmpi uge, %len, %five : i64
    %after = arith.addi %end, %one : i64
    cf.cond_br %enough, ^key, ^lines(%after : i64)
  ^key:
    %start = arith.addi %meta, %i : i64
    %path_key = llvm.mlir.addressof @rt_metadata_path : !llvm.ptr
    %k = llvm.ptrtoint %path_key : !llvm.ptr to i64
    %eq = llvm.call @str_eq_n(%start, %k, %five) : (i64,i64,i64) -> i64
    %is_path = arith.cmpi ne, %eq, %zero : i64
    cf.cond_br %is_path, ^decode, ^lines(%after : i64)
  ^decode:
    %value = arith.addi %start, %five : i64
    %value_len = arith.subi %len, %five : i64
    %decoded = llvm.call @ot_percent_decode(%value, %value_len, %source) : (i64,i64,i64) -> i64
    %malformed = arith.cmpi slt, %decoded, %zero : i64
    cf.cond_br %malformed, ^discard, ^done
  ^discard:
    %wipe = llvm.call @store_byte(%source, %zero, %zero) : (i64,i64,i64) -> i64
    cf.br ^done
  ^done:
    llvm.return
  }

  llvm.func internal @rt_list(%url: i64, %out: i64, %cap: i64, %lenp: !llvm.ptr) -> i64 {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %limit = arith.constant 4096 : i64
    %hex_limit = arith.constant 2048 : i64
    %meta_cap = arith.constant 12352 : i64
    %tab = arith.constant 9 : i64
    %lf = arith.constant 10 : i64
    %invalid = arith.constant -22 : i64
    %no_mem = arith.constant -12 : i64
    %full = arith.constant -28 : i64
    %null = llvm.mlir.zero : !llvm.ptr
    %rows = llvm.call @malloc(%cap) : (i64) -> !llvm.ptr
    %absent = llvm.icmp "eq" %rows, %null : !llvm.ptr
    cf.cond_br %absent, ^out(%no_mem : i64), ^list
  ^list:
    %store = llvm.ptrtoint %rows : !llvm.ptr to i64
    %list_op = llvm.mlir.addressof @s_op_list : !llvm.ptr
    %op = llvm.ptrtoint %list_op : !llvm.ptr to i64
    %slot = llvm.alloca %one x i64 : (i64) -> !llvm.ptr
    %listed = llvm.call @oil_transport(%op, %url, %zero, %zero, %zero, %store, %cap, %slot) : (i64,i64,i64,i64,i64,i64,i64,!llvm.ptr) -> i64
    %ok = arith.cmpi eq, %listed, %zero : i64
    cf.cond_br %ok, ^scratch, ^release(%listed : i64)
  ^scratch:
    %n = llvm.load %slot : !llvm.ptr -> i64
    %url_ptr = llvm.inttoptr %url : i64 to !llvm.ptr
    %entry = llvm.alloca %limit x i8 : (i64) -> !llvm.ptr
    %name = llvm.alloca %limit x i8 : (i64) -> !llvm.ptr
    %info = llvm.alloca %limit x i8 : (i64) -> !llvm.ptr
    %meta = llvm.alloca %meta_cap x i8 : (i64) -> !llvm.ptr
    %source = llvm.alloca %limit x i8 : (i64) -> !llvm.ptr
    %entry_addr = llvm.ptrtoint %entry : !llvm.ptr to i64
    %name_addr = llvm.ptrtoint %name : !llvm.ptr to i64
    %info_addr = llvm.ptrtoint %info : !llvm.ptr to i64
    %meta_addr = llvm.ptrtoint %meta : !llvm.ptr to i64
    %source_addr = llvm.ptrtoint %source : !llvm.ptr to i64
    cf.br ^loop(%zero, %zero : i64,i64)
  ^loop(%start: i64, %used: i64):
    %done = arith.cmpi uge, %start, %n : i64
    cf.cond_br %done, ^complete, ^row
  ^row:
    %end = llvm.call @line_end_at(%store, %n, %start) : (i64,i64,i64) -> i64
    %type_end = llvm.call @find_tab(%store, %start, %end) : (i64,i64,i64) -> i64
    %size_start = arith.addi %type_end, %one : i64
    %has_size = arith.cmpi ult, %size_start, %end : i64
    cf.cond_br %has_size, ^size, ^release(%invalid : i64)
  ^size:
    %size_end = llvm.call @find_tab(%store, %size_start, %end) : (i64,i64,i64) -> i64
    %time_start = arith.addi %size_end, %one : i64
    %has_time = arith.cmpi ult, %time_start, %end : i64
    cf.cond_br %has_time, ^time, ^release(%invalid : i64)
  ^time:
    %time_end = llvm.call @find_tab(%store, %time_start, %end) : (i64,i64,i64) -> i64
    %name_start = arith.addi %time_end, %one : i64
    %hex_size = arith.subi %end, %name_start : i64
    %bounded = arith.cmpi ule, %hex_size, %hex_limit : i64
    cf.cond_br %bounded, ^name, ^release(%invalid : i64)
  ^name:
    %encoded = arith.addi %store, %name_start : i64
    %decoded = llvm.call @decode_hex_pairs(%encoded, %hex_size, %name_addr, %zero) : (i64,i64,i64,i64) -> i64
    %nonempty = arith.cmpi sgt, %decoded, %zero : i64
    cf.cond_br %nonempty, ^valid_name, ^release(%invalid : i64)
  ^valid_name:
    %valid = llvm.call @oil_basename_valid(%name) : (!llvm.ptr) -> i1
    cf.cond_br %valid, ^meta_path, ^release(%invalid : i64)
  ^meta_path:
    %reset = llvm.call @store_byte(%source_addr, %zero, %zero) : (i64,i64,i64) -> i64
    %fits = llvm.call @ot_join(%entry, %url_ptr, %name) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i1
    cf.cond_br %fits, ^metadata_url, ^record
  ^metadata_url:
    %info_len = llvm.call @rt_item_info(%entry_addr, %info, %limit) : (i64,!llvm.ptr,i64) -> i64
    %available = arith.cmpi sgt, %info_len, %zero : i64
    cf.cond_br %available, ^read_source, ^record
  ^read_source:
    llvm.call @rt_read_source(%info_addr, %meta_addr, %meta_cap, %source_addr) : (i64,i64,i64,i64) -> ()
    cf.br ^record
  ^record:
    %row_length = arith.subi %end, %start : i64
    %tab_at = arith.addi %used, %row_length : i64
    %alias_at = arith.addi %tab_at, %one : i64
    %has_space = arith.cmpi ule, %alias_at, %cap : i64
    cf.cond_br %has_space, ^store_row, ^release(%full : i64)
  ^store_row:
    %row_ptr = arith.addi %store, %start : i64
    %address = arith.addi %out, %used : i64
    %copied = llvm.call @memcpy(%address, %row_ptr, %row_length) : (i64,i64,i64) -> i64
    %sep = llvm.call @store_byte(%out, %tab_at, %tab) : (i64,i64,i64) -> i64
    %with_alias = llvm.call @ot_field(%out, %cap, %alias_at, %name, %tab) : (i64,i64,i64,!llvm.ptr,i64) -> i64
    %alias_failed = arith.cmpi slt, %with_alias, %zero : i64
    cf.cond_br %alias_failed, ^release(%with_alias : i64), ^store_source
  ^store_source:
    %with_source = llvm.call @ot_field(%out, %cap, %with_alias, %source, %lf) : (i64,i64,i64,!llvm.ptr,i64) -> i64
    %next = arith.addi %end, %one : i64
    %source_failed = arith.cmpi slt, %with_source, %zero : i64
    cf.cond_br %source_failed, ^release(%with_source : i64), ^loop(%next, %with_source : i64,i64)
  ^complete:
    llvm.store %used, %lenp : i64, !llvm.ptr
    cf.br ^release(%zero : i64)
  ^release(%result: i64):
    llvm.call @free(%rows) : (!llvm.ptr) -> ()
    cf.br ^out(%result : i64)
  ^out(%rc: i64):
    llvm.return %rc : i64
  }

  // Probe the payload and metadata separately. Failure to distinguish a
  // missing key from denied access must not permit a mutation.
  llvm.func internal @rt_s3_trash(%url: i64) -> i64 {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %invalid = arith.constant -22 : i64
    %oom = arith.constant -12 : i64
    %cwd = arith.constant -100 : i64
    %small = arith.constant 32 : i64
    %path_cap = arith.constant 4096 : i64
    %body_cap = arith.constant 12352 : i64
    %key_cap = arith.constant 320 : i64
    %temp_size = arith.constant 29 : i64
    %err_space = arith.constant 4095 : i64
    %slash = arith.constant 47 : i8
    %no = arith.constant false
    %yes = arith.constant true
    %null = llvm.mlir.zero : !llvm.ptr
    %keyp = llvm.alloca %one x !llvm.ptr : (i64) -> !llvm.ptr
    %bucket = llvm.call @oil_s3_split(%url, %keyp) : (i64,!llvm.ptr) -> !llvm.ptr
    %missing = llvm.icmp "eq" %bucket, %null : !llvm.ptr
    cf.cond_br %missing, ^out(%oom : i64), ^key
  ^key:
    %z8 = arith.constant 0 : i8
    %empty_bucket = llvm.load %bucket : !llvm.ptr -> i8
    %bad_bucket = arith.cmpi eq, %empty_bucket, %z8 : i8
    %key = llvm.load %keyp : !llvm.ptr -> !llvm.ptr
    %key_addr = llvm.ptrtoint %key : !llvm.ptr to i64
    %end = llvm.call @oil_fs_trim_len(%key_addr) : (i64) -> i64
    %empty_key = arith.cmpi eq, %end, %zero : i64
    %trash = llvm.mlir.addressof @rt_s3_trash_prefix : !llvm.ptr
    %n7 = arith.constant 7 : i64
    %match = llvm.call @strncmp(%key, %trash, %n7) : (!llvm.ptr,!llvm.ptr,i64) -> i32
    %z32 = arith.constant 0 : i32
    %within = arith.cmpi eq, %match, %z32 : i32
    %bad_path = arith.ori %empty_key, %within : i1
    %rejected = arith.ori %bad_path, %bad_bucket : i1
    cf.cond_br %rejected, ^release(%invalid : i64), ^basename
  ^basename:
    %last = llvm.call @scan_byte_reverse(%key_addr, %zero, %end, %slash) : (i64,i64,i64,i8) -> i64
    %base_at = arith.addi %last, %one : i64
    %base_len = arith.subi %end, %base_at : i64
    %base = llvm.getelementptr %key[%base_at] : (!llvm.ptr,i64) -> !llvm.ptr, i8
    %directory = llvm.call @oil_has_slash(%key) : (!llvm.ptr) -> i1
    %uri = llvm.call @oil_s3_uri(%bucket, %key, %directory) : (!llvm.ptr,!llvm.ptr,i1) -> !llvm.ptr
    %no_uri = llvm.icmp "eq" %uri, %null : !llvm.ptr
    cf.cond_br %no_uri, ^release(%oom : i64), ^metadata
  ^metadata:
    %uri_i = llvm.ptrtoint %uri : !llvm.ptr to i64
    %uri_len = llvm.call @strlen(%uri_i) : (i64) -> i64
    %fits = arith.cmpi ult, %uri_len, %path_cap : i64
    cf.cond_br %fits, ^body, ^drop_uri
  ^drop_uri:
    llvm.call @free(%uri) : (!llvm.ptr) -> ()
    cf.br ^release(%invalid : i64)
  ^body:
    %bytes = llvm.alloca %body_cap x i8 : (i64) -> !llvm.ptr
    %body = llvm.ptrtoint %bytes : !llvm.ptr to i64
    %count = llvm.call @ot_metadata(%uri, %bytes, %body_cap) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    llvm.call @free(%uri) : (!llvm.ptr) -> ()
    %body_ok = arith.cmpi sgt, %count, %zero : i64
    cf.cond_br %body_ok, ^temp, ^release(%count : i64)
  ^temp:
    %file = llvm.alloca %temp_size x i8 : (i64) -> !llvm.ptr
    %file_i = llvm.ptrtoint %file : !llvm.ptr to i64
    %template_ptr = llvm.mlir.addressof @rt_s3_temp : !llvm.ptr
    %template = llvm.ptrtoint %template_ptr : !llvm.ptr to i64
    %copy = llvm.call @memcpy(%file_i, %template, %temp_size) : (i64,i64,i64) -> i64
    %fd32 = llvm.call @mkstemp(%file) : (!llvm.ptr) -> i32
    %fd = arith.extsi %fd32 : i32 to i64
    %opened = arith.cmpi sge, %fd, %zero : i64
    cf.cond_br %opened, ^write, ^errno
  ^errno:
    %e = llvm.call @oil_fs_errno() : () -> i64
    cf.br ^release(%e : i64)
  ^write:
    %written = llvm.call @ot_write_meta(%fd, %body, %count) : (i64,i64,i64) -> i64
    %ok = arith.cmpi eq, %written, %zero : i64
    cf.cond_br %ok, ^setup, ^cleanup(%written : i64)
  ^setup:
    %dest = llvm.alloca %key_cap x i8 : (i64) -> !llvm.ptr
    %info = llvm.alloca %key_cap x i8 : (i64) -> !llvm.ptr
    %suffix = llvm.alloca %small x i8 : (i64) -> !llvm.ptr
    %folder_sep = llvm.mlir.addressof @s_ot_slash : !llvm.ptr
    %empty = llvm.mlir.addressof @s_ot_empty : !llvm.ptr
    %tail = arith.select %directory, %folder_sep, %empty : !llvm.ptr
    %errors = llvm.alloca %path_cap x i8 : (i64) -> !llvm.ptr
    %errors_i = llvm.ptrtoint %errors : !llvm.ptr to i64
    %lenp = llvm.alloca %one x i64 : (i64) -> !llvm.ptr
    %attempted = llvm.alloca %one x i1 : (i64) -> !llvm.ptr
    %limit = arith.constant 1000000 : i64
    %name_max = arith.constant 255 : i64
    %cont_mask = arith.constant -64 : i8
    %cont_mark = arith.constant -128 : i8
    cf.br ^candidate(%zero : i64)
  ^candidate(%i: i64):
    %within_limit = arith.cmpi ult, %i, %limit : i64
    cf.cond_br %within_limit, ^suffix_kind, ^cleanup(%invalid : i64)
  ^suffix_kind:
    %first = arith.cmpi eq, %i, %zero : i64
    cf.cond_br %first, ^unsuffixed, ^numbered
  ^unsuffixed:
    llvm.store %z8, %suffix : i8, !llvm.ptr
    cf.br ^candidate_name(%zero : i64)
  ^numbered:
    %n = arith.trunci %i : i64 to i32
    %fmt = llvm.mlir.addressof @rt_s3_suffix_fmt : !llvm.ptr
    %printed = llvm.call @snprintf(%suffix, %small, %fmt, %n) vararg(!llvm.func<i32 (ptr,i64,ptr,...)>) : (!llvm.ptr,i64,!llvm.ptr,i32) -> i32
    %n_suffix = arith.extsi %printed : i32 to i64
    %suffix_ok = arith.cmpi ult, %n_suffix, %small : i64
    cf.cond_br %suffix_ok, ^candidate_name(%n_suffix : i64), ^cleanup(%invalid : i64)
  ^candidate_name(%suffix_len: i64):
    %max_base = arith.subi %name_max, %suffix_len : i64
    %truncated = arith.cmpi ugt, %base_len, %max_base : i64
    cf.cond_br %truncated, ^utf8(%max_base : i64), ^format(%base_len : i64)
  ^utf8(%clip: i64):
    %where = llvm.getelementptr %base[%clip] : (!llvm.ptr,i64) -> !llvm.ptr, i8
    %byte = llvm.load %where : !llvm.ptr -> i8
    %bits = arith.andi %byte, %cont_mask : i8
    %continuation = arith.cmpi eq, %bits, %cont_mark : i8
    %nonempty = arith.cmpi ugt, %clip, %zero : i64
    %prev = arith.subi %clip, %one : i64
    cf.cond_br %nonempty, ^align, ^cleanup(%invalid : i64)
  ^align:
    cf.cond_br %continuation, ^utf8(%prev : i64), ^format(%clip : i64)
  ^format(%name_len: i64):
    %data_fmt = llvm.mlir.addressof @rt_s3_data_fmt : !llvm.ptr
    %info_fmt = llvm.mlir.addressof @rt_s3_meta_fmt : !llvm.ptr
    %prec = arith.trunci %name_len : i64 to i32
    %data_n = llvm.call @snprintf(%dest, %key_cap, %data_fmt, %prec, %base, %suffix, %tail) vararg(!llvm.func<i32 (ptr,i64,ptr,...)>) : (!llvm.ptr,i64,!llvm.ptr,i32,!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i32
    %info_n = llvm.call @snprintf(%info, %key_cap, %info_fmt, %prec, %base, %suffix) vararg(!llvm.func<i32 (ptr,i64,ptr,...)>) : (!llvm.ptr,i64,!llvm.ptr,i32,!llvm.ptr,!llvm.ptr) -> i32
    %size32 = arith.trunci %key_cap : i64 to i32
    %data_fits = arith.cmpi ult, %data_n, %size32 : i32
    %info_fits = arith.cmpi ult, %info_n, %size32 : i32
    %both = arith.andi %data_fits, %info_fits : i1
    cf.cond_br %both, ^probe_data, ^cleanup(%invalid : i64)
  ^probe_data:
    %occupied = llvm.call @oil_s3_path_exists(%bucket, %dest) : (!llvm.ptr,!llvm.ptr) -> i64
    %free_data = arith.cmpi eq, %occupied, %zero : i64
    cf.cond_br %free_data, ^probe_info, ^probe_result(%occupied : i64)
  ^probe_info:
    %taken = llvm.call @oil_s3_object_exists(%bucket, %info) : (!llvm.ptr,!llvm.ptr) -> i64
    %free_info = arith.cmpi eq, %taken, %zero : i64
    cf.cond_br %free_info, ^install_info, ^probe_result(%taken : i64)
  ^probe_result(%probe: i64):
    %conflict = arith.cmpi sgt, %probe, %zero : i64
    cf.cond_br %conflict, ^next, ^cleanup(%probe : i64)
  ^next:
    %increment = arith.addi %i, %one : i64
    cf.br ^candidate(%increment : i64)
  ^install_info:
    llvm.store %zero, %lenp : i64, !llvm.ptr
    %put = llvm.mlir.addressof @s_s3_put : !llvm.ptr
    %set = llvm.call @oil_s3_api_key(%put, %bucket, %info, %no, %file, %yes, %errors_i, %err_space, %lenp) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,i1,!llvm.ptr,i1,i64,i64,!llvm.ptr) -> i64
    %info_ok = arith.cmpi eq, %set, %zero : i64
    cf.cond_br %info_ok, ^install_data, ^test_conflict
  ^test_conflict:
    %length = llvm.load %lenp : !llvm.ptr -> i64
    %nul = llvm.call @store_byte(%errors_i, %length, %zero) : (i64,i64,i64) -> i64
    %marker = llvm.mlir.addressof @rt_s3_condition : !llvm.ptr
    %found = llvm.call @strstr(%errors, %marker) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %race = llvm.icmp "ne" %found, %null : !llvm.ptr
    cf.cond_br %race, ^next, ^cleanup(%set : i64)
  ^install_data:
    llvm.store %no, %attempted : i1, !llvm.ptr
    %moved = llvm.call @oil_s3_pair(%bucket, %key, %bucket, %dest, %yes, %attempted, %zero, %zero, %lenp) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr,i1,!llvm.ptr,i64,i64,!llvm.ptr) -> i64
    %may_have_moved = llvm.load %attempted : !llvm.ptr -> i1
    %move_failed = arith.cmpi ne, %moved, %zero : i64
    %not_started = arith.xori %may_have_moved, %yes : i1
    %rollback = arith.andi %move_failed, %not_started : i1
    cf.cond_br %rollback, ^rollback_info, ^cleanup(%moved : i64)
  ^rollback_info:
    %metadata_uri = llvm.call @oil_s3_uri(%bucket, %info, %no) : (!llvm.ptr,!llvm.ptr,i1) -> !llvm.ptr
    %missing_uri = llvm.icmp "eq" %metadata_uri, %null : !llvm.ptr
    cf.cond_br %missing_uri, ^cleanup(%oom : i64), ^delete_info
  ^delete_info:
    %rm = llvm.mlir.addressof @s_op_rm : !llvm.ptr
    %removed = llvm.call @oil_s3_high_run(%rm, %metadata_uri, %null, %no, %zero, %zero, %zero, %zero, %lenp, %no) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,i1,i64,i64,i64,i64,!llvm.ptr,i1) -> i64
    llvm.call @free(%metadata_uri) : (!llvm.ptr) -> ()
    %remove_failed = arith.cmpi ne, %removed, %zero : i64
    %with_cleanup = arith.select %remove_failed, %removed, %moved : i64
    cf.br ^cleanup(%with_cleanup : i64)
  ^cleanup(%status: i64):
    %unlinked = llvm.call @sys_unlinkat(%cwd, %file_i, %zero) : (i64,i64,i64) -> i64
    %failed = arith.cmpi ne, %status, %zero : i64
    %result = arith.select %failed, %status, %unlinked : i64
    cf.br ^release(%result : i64)
  ^release(%after: i64):
    llvm.call @free(%bucket) : (!llvm.ptr) -> ()
    cf.br ^out(%after : i64)
  ^out(%rc: i64):
    llvm.return %rc : i64
  }

  llvm.func internal @rt_finish_entry(%url: i64, %arg: i64, %restore: i1, %lenp: !llvm.ptr) -> i64 {
    %zero = arith.constant 0 : i64
    %limit = arith.constant 4096 : i64
    %slash = arith.constant 47 : i64
    %invalid = arith.constant -22 : i64
    %info = llvm.alloca %limit x i8 : (i64) -> !llvm.ptr
    %path = llvm.ptrtoint %info : !llvm.ptr to i64
    %n = llvm.call @rt_item_info(%url, %info, %limit) : (i64,!llvm.ptr,i64) -> i64
    %bad = arith.cmpi slt, %n, %zero : i64
    cf.cond_br %bad, ^out(%n : i64), ^action
  ^action:
    %rm = llvm.mlir.addressof @s_op_rm : !llvm.ptr
    %delete = llvm.ptrtoint %rm : !llvm.ptr to i64
    cf.cond_br %restore, ^restore_target, ^purge
  ^purge:
    %removed = llvm.call @oil_transport(%delete, %url, %zero, %zero, %zero, %zero, %zero, %lenp) : (i64,i64,i64,i64,i64,i64,i64,!llvm.ptr) -> i64
    cf.br ^metadata(%removed : i64)
  ^restore_target:
    %first = llvm.call @load_byte(%arg, %zero) : (i64,i64) -> i64
    %abs = arith.cmpi eq, %first, %slash : i64
    cf.cond_br %abs, ^qualify, ^move(%arg : i64)
  ^qualify:
    %root = llvm.call @rt_url_path(%url) : (i64) -> i64
    %head_n = arith.subi %root, %url : i64
    %tail_n = llvm.call @strlen(%arg) : (i64) -> i64
    %total = arith.addi %head_n, %tail_n : i64
    %fits = arith.cmpi ult, %total, %limit : i64
    cf.cond_br %fits, ^join, ^out(%invalid : i64)
  ^join:
    %one = arith.constant 1 : i64
    %full = arith.addi %total, %one : i64
    %scratch = llvm.alloca %full x i8 : (i64) -> !llvm.ptr
    %dest = llvm.ptrtoint %scratch : !llvm.ptr to i64
    %copy_head = llvm.call @memcpy(%dest, %url, %head_n) : (i64,i64,i64) -> i64
    %end = arith.addi %dest, %head_n : i64
    %copy_tail = llvm.call @copy_cstr(%arg, %end) : (i64,i64) -> i64
    cf.br ^move(%dest : i64)
  ^move(%target: i64):
    %mv = llvm.mlir.addressof @s_op_mv : !llvm.ptr
    %move = llvm.ptrtoint %mv : !llvm.ptr to i64
    %moved = llvm.call @remote_capture(%move, %url, %target, %zero, %zero, %lenp) : (i64,i64,i64,i64,i64,!llvm.ptr) -> i64
    cf.br ^metadata(%moved : i64)
  ^metadata(%payload_result: i64):
    %ok = arith.cmpi eq, %payload_result, %zero : i64
    cf.cond_br %ok, ^remove_meta, ^out(%payload_result : i64)
  ^remove_meta:
    %result = llvm.call @oil_transport(%delete, %path, %zero, %zero, %zero, %zero, %zero, %lenp) : (i64,i64,i64,i64,i64,i64,i64,!llvm.ptr) -> i64
    cf.br ^out(%result : i64)
  ^out(%rc: i64):
    llvm.return %rc : i64
  }

  llvm.func @oil_trash_remote_capture(%op: i64, %url: i64, %arg: i64, %out: i64, %cap: i64, %lenp: !llvm.ptr) -> i64 {
    %zero = arith.constant 0 : i64
    %fail = arith.constant -1 : i64
    llvm.store %zero, %lenp : i64, !llvm.ptr
    %path = llvm.mlir.addressof @s_op_trash_path : !llvm.ptr
    %lookup = llvm.call @oil_op(%op, %path) : (i64,!llvm.ptr) -> i1
    cf.cond_br %lookup, ^files, ^check_list
  ^files:
    %where = llvm.call @rt_files(%url, %out, %cap, %lenp) : (i64,i64,i64,!llvm.ptr) -> i64
    cf.br ^status(%where : i64)
  ^check_list:
    %list = llvm.mlir.addressof @s_op_trash_list_remote : !llvm.ptr
    %listing = llvm.call @oil_op(%op, %list) : (i64,!llvm.ptr) -> i1
    cf.cond_br %listing, ^list, ^check_put
  ^list:
    %listed = llvm.call @rt_list(%url, %out, %cap, %lenp) : (i64,i64,i64,!llvm.ptr) -> i64
    cf.br ^status(%listed : i64)
  ^check_put:
    %put = llvm.mlir.addressof @s_op_trash_put : !llvm.ptr
    %adding = llvm.call @oil_op(%op, %put) : (i64,!llvm.ptr) -> i1
    cf.cond_br %adding, ^scheme, ^check_entry
  ^scheme:
    %ssh = arith.constant 10 : i64
    %scheme = llvm.call @remote_is(%url) : (i64) -> i64
    %is_ssh = arith.cmpi eq, %scheme, %ssh : i64
    cf.cond_br %is_ssh, ^ssh_put, ^s3_put
  ^ssh_put:
    %trashed_ssh = llvm.call @rt_ssh_trash(%url) : (i64) -> i64
    cf.br ^status(%trashed_ssh : i64)
  ^s3_put:
    %trashed_s3 = llvm.call @rt_s3_trash(%url) : (i64) -> i64
    cf.br ^status(%trashed_s3 : i64)
  ^check_entry:
    %move = llvm.mlir.addressof @s_op_trash_restore : !llvm.ptr
    %remove = llvm.mlir.addressof @s_op_trash_rm_remote : !llvm.ptr
    %restore = llvm.call @oil_op(%op, %move) : (i64,!llvm.ptr) -> i1
    %purge = llvm.call @oil_op(%op, %remove) : (i64,!llvm.ptr) -> i1
    %supported = arith.ori %restore, %purge : i1
    cf.cond_br %supported, ^entry, ^status(%fail : i64)
  ^entry:
    %result = llvm.call @rt_finish_entry(%url, %arg, %restore, %lenp) : (i64,i64,i1,!llvm.ptr) -> i64
    cf.br ^status(%result : i64)
  ^status(%raw: i64):
    %cli_error = arith.cmpi sgt, %raw, %zero : i64
    %status = arith.select %cli_error, %fail, %raw : i64
    llvm.return %status : i64
  }
