// S3 keys are literal argv operands. Delimited listings use URL-encoded
// projections so tabs, newlines, and percent signs cannot split a record.
  llvm.mlir.global internal constant @s_s3_aws("aws\00") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @s_s3_api("s3api\00") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @s_s3_high("s3\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_s3_ls("list-objects-v2\00") : !llvm.array<16 x i8>
  llvm.mlir.global internal constant @s_s3_buckets("list-buckets\00") : !llvm.array<13 x i8>
  llvm.mlir.global internal constant @s_s3_bucket("--bucket\00") : !llvm.array<9 x i8>
  llvm.mlir.global internal constant @s_s3_prefix_fmt("--prefix=%s\00") : !llvm.array<12 x i8>
  llvm.mlir.global internal constant @s_s3_key_fmt("--key=%s%s\00") : !llvm.array<11 x i8>
  llvm.mlir.global internal constant @s_s3_type("--encoding-type\00") : !llvm.array<16 x i8>
  llvm.mlir.global internal constant @s_s3_urlenc("url\00") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @s_s3_query("--query\00") : !llvm.array<8 x i8>
  llvm.mlir.global internal constant @s_s3_output("--output\00") : !llvm.array<9 x i8>
  llvm.mlir.global internal constant @s_s3_text("text\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @s_s3_delimiter("--delimiter=/\00") : !llvm.array<14 x i8>
  llvm.mlir.global internal constant @s_s3_query_list("[CommonPrefixes[*].['d',Prefix,`0`,`null`] || `[]`,Contents[*].['-',Key,Size,LastModified] || `[]`]\00") : !llvm.array<100 x i8>
  llvm.mlir.global internal constant @s_s3_query_buckets("Buckets[*].['d',Name,`0`,CreationDate] || `[]`\00") : !llvm.array<47 x i8>
  llvm.mlir.global internal constant @s_s3_query_markers("[(Contents && [['present']]) || `[]`,Contents[?Size == `0` && (ends_with(Key, '/') || ends_with(Key, '%2F') || ends_with(Key, '%2f'))].[Key] || `[]`]\00") : !llvm.array<150 x i8>
  llvm.mlir.global internal constant @s_s3_query_download("Contents[*].[Key,Size] || `[]`\00") : !llvm.array<31 x i8>
  llvm.mlir.global internal constant @s_s3_none("None\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @s_s3_missing("-\00") : !llvm.array<2 x i8>
  llvm.mlir.global internal constant @s_s3_iso("%Y-%m-%dT%H:%M:%S\00") : !llvm.array<18 x i8>
  llvm.mlir.global internal constant @s_s3_tz("%z\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_s3_with_ns("%ld.%09ld\00") : !llvm.array<10 x i8>
  llvm.mlir.global internal constant @s_s3_uri_fmt("s3://%s/%s%s\00") : !llvm.array<13 x i8>
  llvm.mlir.global internal constant @s_s3_bucket_fmt("s3://%s\00") : !llvm.array<8 x i8>
  llvm.mlir.global internal constant @s_s3_join_fmt("%s%s\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @s_s3_cp("cp\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_s3_sync("sync\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @s_s3_mb("mb\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_s3_rb("rb\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_s3_only_errors("--only-show-errors\00") : !llvm.array<19 x i8>
  llvm.mlir.global internal constant @s_s3_recursive("--recursive\00") : !llvm.array<12 x i8>
  llvm.mlir.global internal constant @s_s3_head("head-object\00") : !llvm.array<12 x i8>
  llvm.mlir.global internal constant @s_s3_put("put-object\00") : !llvm.array<11 x i8>
  llvm.mlir.global internal constant @s_s3_no_match("--if-none-match\00") : !llvm.array<16 x i8>
  llvm.mlir.global internal constant @s_s3_any("*\00") : !llvm.array<2 x i8>
  llvm.mlir.global internal constant @s_s3_body("--body\00") : !llvm.array<7 x i8>
  llvm.mlir.global internal constant @s_s3_404("(404) when calling the HeadObject operation\00") : !llvm.array<44 x i8>
  llvm.mlir.global internal constant @s_s3_nosuch("(NoSuchKey) when calling the HeadObject operation\00") : !llvm.array<50 x i8>
  llvm.mlir.global internal constant @s_s3_maxkeys("--max-keys\00") : !llvm.array<11 x i8>
  llvm.mlir.global internal constant @s_s3_one("1\00") : !llvm.array<2 x i8>
  llvm.mlir.global internal constant @s_s3_no_page("--no-paginate\00") : !llvm.array<14 x i8>
  llvm.mlir.global internal constant @s_s3_key_count("KeyCount\00") : !llvm.array<9 x i8>
  llvm.mlir.global internal constant @s_s3_whitespace(" \09\0D\0A\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @s_s3_present("present\00") : !llvm.array<8 x i8>

  llvm.func internal @oil_s3_fmt(%fmt: !llvm.ptr, %a: !llvm.ptr, %b: !llvm.ptr, %c: !llvm.ptr) -> !llvm.ptr {
    %z = arith.constant 0 : i32
    %one = arith.constant 1 : i64
    %null = llvm.mlir.zero : !llvm.ptr
    %slot = llvm.alloca %one x !llvm.ptr : (i64) -> !llvm.ptr
    %n = llvm.call @asprintf(%slot, %fmt, %a, %b, %c) vararg(!llvm.func<i32 (!llvm.ptr, !llvm.ptr, ...)>) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i32
    %bad = arith.cmpi slt, %n, %z : i32
    cf.cond_br %bad, ^fail, ^done
  ^done:
    %p = llvm.load %slot : !llvm.ptr -> !llvm.ptr
    llvm.return %p : !llvm.ptr
  ^fail:
    llvm.return %null : !llvm.ptr
  }

  llvm.func internal @oil_s3_split(%url: i64, %keyp: !llvm.ptr) -> !llvm.ptr {
    %nine = arith.constant 9 : i64
    %slash = arith.constant 47 : i32
    %null = llvm.mlir.zero : !llvm.ptr
    %base_i = arith.addi %url, %nine : i64
    %base = llvm.inttoptr %base_i : i64 to !llvm.ptr
    %cut = llvm.call @strchr(%base, %slash) : (!llvm.ptr,i32) -> !llvm.ptr
    %complete = llvm.icmp "eq" %cut, %null : !llvm.ptr
    cf.cond_br %complete, ^plain, ^split
  ^plain:
    %empty = llvm.mlir.addressof @s_ot_empty : !llvm.ptr
    llvm.store %empty, %keyp : !llvm.ptr, !llvm.ptr
    %p = llvm.call @strdup(%base) : (!llvm.ptr) -> !llvm.ptr
    llvm.return %p : !llvm.ptr
  ^split:
    %sep = llvm.ptrtoint %cut : !llvm.ptr to i64
    %n = arith.subi %sep, %base_i : i64
    %key = llvm.getelementptr %cut[1] : (!llvm.ptr) -> !llvm.ptr, i8
    llvm.store %key, %keyp : !llvm.ptr, !llvm.ptr
    %b = llvm.call @strndup(%base, %n) : (!llvm.ptr,i64) -> !llvm.ptr
    llvm.return %b : !llvm.ptr
  }

  llvm.func internal @oil_s3_suffix(%key: !llvm.ptr, %directory: i1) -> !llvm.ptr {
    %z = arith.constant 0 : i8
    %true = arith.constant true
    %empty = llvm.mlir.addressof @s_ot_empty : !llvm.ptr
    %slash = llvm.mlir.addressof @s_ot_slash : !llvm.ptr
    %b = llvm.load %key : !llvm.ptr -> i8
    %root = arith.cmpi eq, %b, %z : i8
    %has = llvm.call @oil_has_slash(%key) : (!llvm.ptr) -> i1
    %already = arith.ori %has, %root : i1
    %need = arith.xori %already, %true : i1
    %qualify = arith.andi %directory, %need : i1
    %suffix = arith.select %qualify, %slash, %empty : !llvm.ptr
    llvm.return %suffix : !llvm.ptr
  }

  llvm.func internal @oil_s3_uri(%bucket: !llvm.ptr, %key: !llvm.ptr, %directory: i1) -> !llvm.ptr {
    %fmt = llvm.mlir.addressof @s_s3_uri_fmt : !llvm.ptr
    %tail = llvm.call @oil_s3_suffix(%key, %directory) : (!llvm.ptr,i1) -> !llvm.ptr
    %uri = llvm.call @oil_s3_fmt(%fmt, %bucket, %key, %tail) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    llvm.return %uri : !llvm.ptr
  }

  llvm.func internal @oil_s3_begin(%argv: !llvm.ptr, %service: !llvm.ptr, %op: !llvm.ptr) -> !llvm.ptr {
    %aws = llvm.mlir.addressof @s_s3_aws : !llvm.ptr
    %a = llvm.call @oil_arg(%argv, %aws) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %b = llvm.call @oil_arg(%a, %service) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %c = llvm.call @oil_arg(%b, %op) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    llvm.return %c : !llvm.ptr
  }

  llvm.func internal @oil_s3_high_run(%op: !llvm.ptr, %src: !llvm.ptr, %dst: !llvm.ptr, %recursive: i1, %in: i64, %n: i64, %out: i64, %cap: i64, %lenp: !llvm.ptr, %merge: i1) -> i64 {
    %eight = arith.constant 8 : i64
    %true = arith.constant true
    %null = llvm.mlir.zero : !llvm.ptr
    %args = llvm.alloca %eight x !llvm.ptr : (i64) -> !llvm.ptr
    %service = llvm.mlir.addressof @s_s3_high : !llvm.ptr
    %a = llvm.call @oil_s3_begin(%args, %service, %op) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %b = llvm.call @oil_arg(%a, %src) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %has_dest = llvm.icmp "ne" %dst, %null : !llvm.ptr
    cf.cond_br %has_dest, ^dest, ^recurse(%b : !llvm.ptr)
  ^dest:
    %c = llvm.call @oil_arg(%b, %dst) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    cf.br ^recurse(%c : !llvm.ptr)
  ^recurse(%tail: !llvm.ptr):
    cf.cond_br %recursive, ^recursive, ^end(%tail : !llvm.ptr)
  ^recursive:
    %r = llvm.mlir.addressof @s_s3_recursive : !llvm.ptr
    %ca = llvm.call @oil_arg(%tail, %r) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    cf.br ^end(%ca : !llvm.ptr)
  ^end(%last: !llvm.ptr):
    %err = llvm.mlir.addressof @s_s3_only_errors : !llvm.ptr
    %mb = llvm.mlir.addressof @s_s3_mb : !llvm.ptr
    %rb = llvm.mlir.addressof @s_s3_rb : !llvm.ptr
    %a1 = llvm.icmp "eq" %op, %mb : !llvm.ptr
    %b1 = llvm.icmp "eq" %op, %rb : !llvm.ptr
    %bucket_verb = arith.ori %a1, %b1 : i1
    cf.cond_br %bucket_verb, ^run(%last : !llvm.ptr), ^errors
  ^errors:
    %e = llvm.call @oil_arg(%last, %err) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    cf.br ^run(%e : !llvm.ptr)
  ^run(%arg_end: !llvm.ptr):
    llvm.store %null, %arg_end : !llvm.ptr, !llvm.ptr
    %rc = llvm.call @oil_capture(%args, %in, %n, %out, %cap, %lenp, %merge, %true) : (!llvm.ptr,i64,i64,i64,i64,!llvm.ptr,i1,i1) -> i64
    llvm.return %rc : i64
  }

  llvm.func internal @oil_s3_open_list(%bucket: !llvm.ptr, %prefix: !llvm.ptr, %query: !llvm.ptr, %delimited: i1, %pidp: !llvm.ptr) -> !llvm.ptr {
    %m1 = arith.constant -1 : i64
    %slots = arith.constant 14 : i64
    %z = arith.constant 0 : i8
    %true = arith.constant true
    %null = llvm.mlir.zero : !llvm.ptr
    %args = llvm.alloca %slots x !llvm.ptr : (i64) -> !llvm.ptr
    %first = llvm.load %bucket : !llvm.ptr -> i8
    %root = arith.cmpi eq, %first, %z : i8
    %api = llvm.mlir.addressof @s_s3_api : !llvm.ptr
    cf.cond_br %root, ^buckets, ^prefix
  ^buckets:
    %bop = llvm.mlir.addressof @s_s3_buckets : !llvm.ptr
    %bq = llvm.mlir.addressof @s_s3_query_buckets : !llvm.ptr
    %b = llvm.call @oil_s3_begin(%args, %api, %bop) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    cf.br ^query(%b, %bq, %null : !llvm.ptr,!llvm.ptr,!llvm.ptr)
  ^prefix:
    %fmt = llvm.mlir.addressof @s_s3_prefix_fmt : !llvm.ptr
    %pf = llvm.call @oil_s3_fmt(%fmt, %prefix, %null, %null) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %no = llvm.icmp "eq" %pf, %null : !llvm.ptr
    cf.cond_br %no, ^fail, ^objects
  ^objects:
    %op = llvm.mlir.addressof @s_s3_ls : !llvm.ptr
    %bucket_flag = llvm.mlir.addressof @s_s3_bucket : !llvm.ptr
    %type = llvm.mlir.addressof @s_s3_type : !llvm.ptr
    %url = llvm.mlir.addressof @s_s3_urlenc : !llvm.ptr
    %a0 = llvm.call @oil_s3_begin(%args, %api, %op) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %a1 = llvm.call @oil_arg(%a0, %bucket_flag) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %a2 = llvm.call @oil_arg(%a1, %bucket) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %a3 = llvm.call @oil_arg(%a2, %pf) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %a4 = llvm.call @oil_arg(%a3, %type) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %a5 = llvm.call @oil_arg(%a4, %url) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    cf.cond_br %delimited, ^delimiter, ^query(%a5, %query, %pf : !llvm.ptr,!llvm.ptr,!llvm.ptr)
  ^delimiter:
    %dl = llvm.mlir.addressof @s_s3_delimiter : !llvm.ptr
    %delim = llvm.call @oil_arg(%a5, %dl) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    cf.br ^query(%delim, %query, %pf : !llvm.ptr,!llvm.ptr,!llvm.ptr)
  ^query(%end: !llvm.ptr, %q: !llvm.ptr, %alloc: !llvm.ptr):
    %qopt = llvm.mlir.addressof @s_s3_query : !llvm.ptr
    %outopt = llvm.mlir.addressof @s_s3_output : !llvm.ptr
    %text = llvm.mlir.addressof @s_s3_text : !llvm.ptr
    %q1 = llvm.call @oil_arg(%end, %qopt) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %q2 = llvm.call @oil_arg(%q1, %q) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %q3 = llvm.call @oil_arg(%q2, %outopt) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %q4 = llvm.call @oil_arg(%q3, %text) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    llvm.store %null, %q4 : !llvm.ptr, !llvm.ptr
    %f = llvm.call @oil_stream_open(%args, %m1, %true, %pidp) : (!llvm.ptr,i64,i1,!llvm.ptr) -> !llvm.ptr
    llvm.call @free(%alloc) : (!llvm.ptr) -> ()
    llvm.return %f : !llvm.ptr
  ^fail:
    llvm.return %null : !llvm.ptr
  }

  llvm.func internal @oil_s3_timestamp(%text: !llvm.ptr, %out: !llvm.ptr, %cap: i64) -> i32 {
    %zero = arith.constant 0 : i64
    %ten = arith.constant 10 : i64
    %nine = arith.constant 9 : i64
    %one = arith.constant 1 : i64
    %seven = arith.constant 7 : i64
    %dot = arith.constant 46 : i8
    %zb = arith.constant 0 : i8
    %ascii = arith.constant 48 : i64
    %tm_size = arith.constant 56 : i64
    %minus = arith.constant -1 : i32
    %null = llvm.mlir.zero : !llvm.ptr
    %tm = llvm.alloca %seven x i64 : (i64) -> !llvm.ptr
    %tmi = llvm.ptrtoint %tm : !llvm.ptr to i64
    %cl = llvm.call @memset(%tmi, %zero, %tm_size) : (i64,i64,i64) -> i64
    %fmt = llvm.mlir.addressof @s_s3_iso : !llvm.ptr
    %trend = llvm.call @strptime(%text, %fmt, %tm) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %bad = llvm.icmp "eq" %trend, %null : !llvm.ptr
    cf.cond_br %bad, ^fail, ^fraction
  ^fraction:
    %first = llvm.load %trend : !llvm.ptr -> i8
    %sub = arith.cmpi eq, %first, %dot : i8
    cf.cond_br %sub, ^start, ^zone(%trend, %zero : !llvm.ptr,i64)
  ^start:
    %start = llvm.getelementptr %trend[1] : (!llvm.ptr) -> !llvm.ptr, i8
    cf.br ^digit(%start, %zero, %zero : !llvm.ptr,i64,i64)
  ^digit(%p: !llvm.ptr, %nd: i64, %frac: i64):
    %b = llvm.load %p : !llvm.ptr -> i8
    %u = arith.extui %b : i8 to i64
    %digit = arith.subi %u, %ascii : i64
    %numeric = arith.cmpi ule, %digit, %nine : i64
    cf.cond_br %numeric, ^accum, ^ndigits
  ^accum:
    %over = arith.cmpi uge, %nd, %nine : i64
    %n = arith.addi %nd, %one : i64
    %v = arith.muli %frac, %ten : i64
    %f = arith.addi %v, %digit : i64
    %next = llvm.getelementptr %p[1] : (!llvm.ptr) -> !llvm.ptr, i8
    cf.cond_br %over, ^fail, ^digit(%next, %n, %f : !llvm.ptr,i64,i64)
  ^ndigits:
    %nodigits = arith.cmpi eq, %nd, %zero : i64
    cf.cond_br %nodigits, ^fail, ^pad(%nd, %frac : i64,i64)
  ^pad(%j: i64, %fn: i64):
    %full = arith.cmpi eq, %j, %nine : i64
    %padded = arith.muli %fn, %ten : i64
    %j2 = arith.addi %j, %one : i64
    cf.cond_br %full, ^zone(%p, %fn : !llvm.ptr,i64), ^pad(%j2, %padded : i64,i64)
  ^zone(%zone: !llvm.ptr, %ns: i64):
    %tzfmt = llvm.mlir.addressof @s_s3_tz : !llvm.ptr
    %zp = llvm.call @strptime(%zone, %tzfmt, %tm) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %zbad = llvm.icmp "eq" %zp, %null : !llvm.ptr
    cf.cond_br %zbad, ^fail, ^tail
  ^tail:
    %term = llvm.load %zp : !llvm.ptr -> i8
    %end = arith.cmpi eq, %term, %zb : i8
    cf.cond_br %end, ^format, ^fail
  ^format:
    %offp = llvm.getelementptr %tm[5] : (!llvm.ptr) -> !llvm.ptr, i64
    %off = llvm.load %offp : !llvm.ptr -> i64
    %dp = llvm.getelementptr %tm[3] : (!llvm.ptr) -> !llvm.ptr, i32
    %day = llvm.load %dp : !llvm.ptr -> i32
    %tick = llvm.call @timegm(%tm) : (!llvm.ptr) -> i64
    %day_after = llvm.load %dp : !llvm.ptr -> i32
    %valid = arith.cmpi eq, %day, %day_after : i32
    cf.cond_br %valid, ^emit, ^fail
  ^emit:
    %unix = arith.subi %tick, %off : i64
    %fmt2 = llvm.mlir.addressof @s_s3_with_ns : !llvm.ptr
    %count = llvm.call @snprintf(%out, %cap, %fmt2, %unix, %ns) vararg(!llvm.func<i32 (!llvm.ptr, i64, !llvm.ptr, ...)>) : (!llvm.ptr,i64,!llvm.ptr,i64,i64) -> i32
    llvm.return %count : i32
  ^fail:
    llvm.return %minus : i32
  }

  llvm.func internal @oil_s3_list_row(%row: !llvm.ptr, %len: i64, %prefix: !llvm.ptr, %prefix_len: i64, %out: i64, %cap: i64, %used: i64) -> i64 {
    %z = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %two = arith.constant 2 : i64
    %time_cap = arith.constant 32 : i64
    %max_name = arith.constant 1024 : i64
    %m1 = arith.constant -1 : i64
    %dir = arith.constant 100 : i64
    %dash = arith.constant 45 : i64
    %z32 = arith.constant 0 : i32
    %true = arith.constant true
    %false = arith.constant false
    %ts = llvm.alloca %time_cap x i8 : (i64) -> !llvm.ptr
    %absent = llvm.mlir.addressof @s_s3_missing : !llvm.ptr
    %one32 = arith.constant 1 : i32
    %ri = llvm.ptrtoint %row : !llvm.ptr to i64
    %kind = llvm.call @load_byte(%ri, %z) : (i64,i64) -> i64
    %t1 = llvm.call @find_tab(%ri, %z, %len) : (i64,i64,i64) -> i64
    %valid1 = arith.cmpi eq, %t1, %one : i64
    %d = arith.cmpi eq, %kind, %dir : i64
    %f = arith.cmpi eq, %kind, %dash : i64
    %valid2 = arith.ori %d, %f : i1
    %valid = arith.andi %valid1, %valid2 : i1
    cf.cond_br %valid, ^columns, ^fail
  ^columns:
    %t2 = llvm.call @find_tab(%ri, %two, %len) : (i64,i64,i64) -> i64
    %size_start = arith.addi %t2, %one : i64
    %t2bad = arith.cmpi uge, %size_start, %len : i64
    %no_name = arith.cmpi eq, %t2, %two : i64
    %malformed = arith.ori %t2bad, %no_name : i1
    cf.cond_br %malformed, ^fail, ^size
  ^size:
    %t3 = llvm.call @find_tab(%ri, %size_start, %len) : (i64,i64,i64) -> i64
    %size = llvm.call @oil_record_uint(%ri, %size_start, %t3, %false) : (i64,i64,i64,i1) -> i64
    %bad_size = arith.cmpi slt, %size, %z : i64
    %stamp_start = arith.addi %t3, %one : i64
    %no_time = arith.cmpi uge, %stamp_start, %len : i64
    %bad = arith.ori %bad_size, %no_time : i1
    cf.cond_br %bad, ^fail, ^name
  ^name:
    %clip = llvm.call @store_byte(%ri, %t2, %z) : (i64,i64,i64) -> i64
    %encoded = arith.addi %ri, %two : i64
    %enc_len = arith.subi %t2, %two : i64
    %p = llvm.inttoptr %encoded : i64 to !llvm.ptr
    %null = llvm.mlir.zero : !llvm.ptr
    %bucket_list = llvm.icmp "eq" %prefix, %null : !llvm.ptr
    cf.cond_br %bucket_list, ^stamp(%p, %enc_len, %false : !llvm.ptr,i64,i1), ^decode
  ^decode:
    %decoded = llvm.call @uri_decode(%encoded, %enc_len, %encoded) : (i64,i64,i64) -> i64
    %short = arith.cmpi slt, %decoded, %prefix_len : i64
    %prefix_rc = llvm.call @strncmp(%p, %prefix, %prefix_len) : (!llvm.ptr,!llvm.ptr,i64) -> i32
    %wrong = arith.cmpi ne, %prefix_rc, %z32 : i32
    %bad_prefix = arith.ori %short, %wrong : i1
    cf.cond_br %bad_prefix, ^fail, ^suffix
  ^suffix:
    %base = llvm.getelementptr %p[%prefix_len] : (!llvm.ptr,i64) -> !llvm.ptr, i8
    %remaining = arith.subi %decoded, %prefix_len : i64
    cf.cond_br %d, ^directory, ^stamp(%base, %remaining, %false : !llvm.ptr,i64,i1)
  ^directory:
    %ends = llvm.call @oil_has_slash(%p) : (!llvm.ptr) -> i1
    %nonempty = arith.cmpi ne, %remaining, %z : i64
    %folder = arith.andi %ends, %nonempty : i1
    %trim = arith.subi %remaining, %one : i64
    %endp = llvm.getelementptr %base[%trim] : (!llvm.ptr,i64) -> !llvm.ptr, i8
    cf.cond_br %folder, ^cut_dir, ^skip_marker
  ^cut_dir:
    %zb = arith.constant 0 : i8
    llvm.store %zb, %endp : i8, !llvm.ptr
    cf.br ^stamp(%base, %trim, %true : !llvm.ptr,i64,i1)
  ^skip_marker:
    cf.cond_br %nonempty, ^fail, ^stamp(%base, %z, %true : !llvm.ptr,i64,i1)
  ^stamp(%name: !llvm.ptr, %n: i64, %common: i1):
    %stamp_i = arith.addi %ri, %stamp_start : i64
    %stamp_p = llvm.inttoptr %stamp_i : i64 to !llvm.ptr
    cf.cond_br %common, ^none, ^time
  ^none:
    %none = llvm.mlir.addressof @s_s3_none : !llvm.ptr
    %c = llvm.call @strcmp(%stamp_p, %none) : (!llvm.ptr,!llvm.ptr) -> i32
    %dir_stamp = arith.cmpi eq, %c, %z32 : i32
    cf.cond_br %dir_stamp, ^check(%absent, %one32 : !llvm.ptr,i32), ^fail
  ^time:
    %tlen = llvm.call @oil_s3_timestamp(%stamp_p, %ts, %time_cap) : (!llvm.ptr,!llvm.ptr,i64) -> i32
    %time_ok = arith.cmpi sge, %tlen, %z32 : i32
    cf.cond_br %time_ok, ^check(%ts, %tlen : !llvm.ptr,i32), ^fail
  ^check(%stamp_out: !llvm.ptr, %stamp_len: i32):
    %marker = arith.cmpi eq, %n, %z : i64
    cf.cond_br %marker, ^skip, ^basename
  ^basename:
    %valid_name = llvm.call @oil_basename_valid(%name) : (!llvm.ptr) -> i1
    %fits = arith.cmpi ule, %n, %max_name : i64
    %ok = arith.andi %valid_name, %fits : i1
    cf.cond_br %ok, ^emit, ^fail
  ^emit:
    %kt = arith.trunci %kind : i64 to i32
    %szi = arith.addi %ri, %size_start : i64
    %sz = llvm.inttoptr %szi : i64 to !llvm.ptr
    %szlen = arith.subi %t3, %size_start : i64
    %sz32 = arith.trunci %szlen : i64 to i32
    // Neither buckets nor common prefixes have an object size.
    %size_out = arith.select %d, %absent, %sz : !llvm.ptr
    %size_len = arith.select %d, %one32, %sz32 : i32
    %new = llvm.call @oil_transport_record(%out, %cap, %used, %kt, %size_out, %size_len, %stamp_out, %stamp_len, %name, %n) : (i64,i64,i64,i32,!llvm.ptr,i32,!llvm.ptr,i32,!llvm.ptr,i64) -> i64
    llvm.return %new : i64
  ^skip:
    llvm.return %used : i64
  ^fail:
    llvm.return %m1 : i64
  }

  llvm.func internal @oil_s3_list(%bucket: !llvm.ptr, %key: !llvm.ptr, %out: i64, %cap: i64, %lenp: !llvm.ptr) -> i64 {
    %z = arith.constant 0 : i64
    %zb = arith.constant 0 : i8
    %one = arith.constant 1 : i64
    %nl = arith.constant 10 : i32
    %nl64 = arith.constant 10 : i64
    %m1 = arith.constant -1 : i64
    %m2 = arith.constant -2 : i64
    %null = llvm.mlir.zero : !llvm.ptr
    %true = arith.constant true
    %false = arith.constant false
    %pidp = llvm.alloca %one x i64 : (i64) -> !llvm.ptr
    %lp = llvm.alloca %one x !llvm.ptr : (i64) -> !llvm.ptr
    %lc = llvm.alloca %one x i64 : (i64) -> !llvm.ptr
    %suffix = llvm.call @oil_s3_suffix(%key, %true) : (!llvm.ptr,i1) -> !llvm.ptr
    %join = llvm.mlir.addressof @s_s3_join_fmt : !llvm.ptr
    %prefix = llvm.call @oil_s3_fmt(%join, %key, %suffix, %null) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %bad = llvm.icmp "eq" %prefix, %null : !llvm.ptr
    cf.cond_br %bad, ^fail, ^open
  ^open:
    %q = llvm.mlir.addressof @s_s3_query_list : !llvm.ptr
    %f = llvm.call @oil_s3_open_list(%bucket, %prefix, %q, %true, %pidp) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,i1,!llvm.ptr) -> !llvm.ptr
    %no_stream = llvm.icmp "eq" %f, %null : !llvm.ptr
    cf.cond_br %no_stream, ^free(%m1 : i64), ^begin
  ^begin:
    %pid = llvm.load %pidp : !llvm.ptr -> i64
    llvm.store %null, %lp : !llvm.ptr, !llvm.ptr
    llvm.store %z, %lc : i64, !llvm.ptr
    %b = llvm.load %bucket : !llvm.ptr -> i8
    %root = arith.cmpi eq, %b, %zb : i8
    %pfx = arith.select %root, %null, %prefix : !llvm.ptr
    %pi = llvm.ptrtoint %pfx : !llvm.ptr to i64
    %length = arith.cmpi ne, %pi, %z : i64
    cf.cond_br %length, ^size, ^rows(%z : i64)
  ^size:
    %pn = llvm.call @strlen(%pi) : (i64) -> i64
    cf.br ^rows(%pn : i64)
  ^rows(%plen: i64):
    cf.br ^next(%z, %false : i64,i1)
  ^next(%used: i64, %limited: i1):
    %read = llvm.call @getdelim(%lp, %lc, %nl, %f) : (!llvm.ptr,!llvm.ptr,i32,!llvm.ptr) -> i64
    %done = arith.cmpi slt, %read, %z : i64
    cf.cond_br %done, ^close(%true, %used, %limited : i1,i64,i1), ^row
  ^row:
    %p = llvm.load %lp : !llvm.ptr -> !llvm.ptr
    %i = llvm.ptrtoint %p : !llvm.ptr to i64
    %len = arith.subi %read, %one : i64
    %b_end = llvm.call @load_byte(%i, %len) : (i64,i64) -> i64
    %complete = arith.cmpi eq, %b_end, %nl64 : i64
    %cut = llvm.call @store_byte(%i, %len, %z) : (i64,i64,i64) -> i64
    %actual = llvm.call @strlen(%i) : (i64) -> i64
    %no_nul = arith.cmpi eq, %actual, %len : i64
    %good = arith.andi %complete, %no_nul : i1
    cf.cond_br %good, ^record, ^close(%false, %z, %false : i1,i64,i1)
  ^record:
    %space = arith.select %limited, %used, %cap : i64
    %r = llvm.call @oil_s3_list_row(%p, %len, %pfx, %plen, %out, %space, %used) : (!llvm.ptr,i64,!llvm.ptr,i64,i64,i64,i64) -> i64
    %ok = arith.cmpi sge, %r, %z : i64
    cf.cond_br %ok, ^next(%r, %limited : i64,i1), ^check_limit
  ^check_limit:
    %overflow = arith.cmpi eq, %r, %m2 : i64
    cf.cond_br %overflow, ^next(%used, %true : i64,i1), ^close(%false, %z, %false : i1,i64,i1)
  ^close(%valid: i1, %n: i64, %limit_reached: i1):
    %rc = llvm.call @oil_stream_close(%f, %pid, %valid) : (!llvm.ptr,i64,i1) -> i64
    %line = llvm.load %lp : !llvm.ptr -> !llvm.ptr
    llvm.call @free(%line) : (!llvm.ptr) -> ()
    %okrc = arith.cmpi eq, %rc, %z : i64
    cf.cond_br %okrc, ^publish, ^free(%rc : i64)
  ^publish:
    llvm.store %n, %lenp : i64, !llvm.ptr
    %status = arith.select %limit_reached, %m2, %z : i64
    cf.br ^free(%status : i64)
  ^free(%result: i64):
    llvm.call @free(%prefix) : (!llvm.ptr) -> ()
    llvm.return %result : i64
  ^fail:
    llvm.return %m1 : i64
  }

  llvm.func internal @oil_s3_api_key(%verb: !llvm.ptr, %bucket: !llvm.ptr, %key: !llvm.ptr, %directory: i1, %body: !llvm.ptr, %create: i1, %out: i64, %cap: i64, %lenp: !llvm.ptr) -> i64 {
    %z = arith.constant 0 : i64
    %slots = arith.constant 11 : i64
    %m1 = arith.constant -1 : i64
    %true = arith.constant true
    %null = llvm.mlir.zero : !llvm.ptr
    %argv = llvm.alloca %slots x !llvm.ptr : (i64) -> !llvm.ptr
    %fmt = llvm.mlir.addressof @s_s3_key_fmt : !llvm.ptr
    %tail = llvm.call @oil_s3_suffix(%key, %directory) : (!llvm.ptr,i1) -> !llvm.ptr
    %kp = llvm.call @oil_s3_fmt(%fmt, %key, %tail, %null) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %bad = llvm.icmp "eq" %kp, %null : !llvm.ptr
    cf.cond_br %bad, ^fail, ^args
  ^args:
    %service = llvm.mlir.addressof @s_s3_api : !llvm.ptr
    %bucket_flag = llvm.mlir.addressof @s_s3_bucket : !llvm.ptr
    %a0 = llvm.call @oil_s3_begin(%argv, %service, %verb) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %a1 = llvm.call @oil_arg(%a0, %bucket_flag) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %a2 = llvm.call @oil_arg(%a1, %bucket) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %a3 = llvm.call @oil_arg(%a2, %kp) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    cf.cond_br %create, ^conditional, ^run(%a3 : !llvm.ptr)
  ^conditional:
    %nm = llvm.mlir.addressof @s_s3_no_match : !llvm.ptr
    %any = llvm.mlir.addressof @s_s3_any : !llvm.ptr
    %a4 = llvm.call @oil_arg(%a3, %nm) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %a5 = llvm.call @oil_arg(%a4, %any) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %has_body = llvm.icmp "ne" %body, %null : !llvm.ptr
    cf.cond_br %has_body, ^body, ^run(%a5 : !llvm.ptr)
  ^body:
    %flag = llvm.mlir.addressof @s_s3_body : !llvm.ptr
    %a6 = llvm.call @oil_arg(%a5, %flag) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %a7 = llvm.call @oil_arg(%a6, %body) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    cf.br ^run(%a7 : !llvm.ptr)
  ^run(%last: !llvm.ptr):
    llvm.store %null, %last : !llvm.ptr, !llvm.ptr
    %rc = llvm.call @oil_capture(%argv, %z, %z, %out, %cap, %lenp, %true, %true) : (!llvm.ptr,i64,i64,i64,i64,!llvm.ptr,i1,i1) -> i64
    llvm.call @free(%kp) : (!llvm.ptr) -> ()
    llvm.return %rc : i64
  ^fail:
    llvm.return %m1 : i64
  }

  llvm.func internal @oil_s3_object_exists(%bucket: !llvm.ptr, %key: !llvm.ptr) -> i64 {
    %z = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %m1 = arith.constant -1 : i64
    %cap = arith.constant 4096 : i64
    %len = arith.constant 4097 : i64
    %null = llvm.mlir.zero : !llvm.ptr
    %false = arith.constant false
    %buf = llvm.alloca %len x i8 : (i64) -> !llvm.ptr
    %lp = llvm.alloca %one x i64 : (i64) -> !llvm.ptr
    %head = llvm.mlir.addressof @s_s3_head : !llvm.ptr
    %out = llvm.ptrtoint %buf : !llvm.ptr to i64
    %rc = llvm.call @oil_s3_api_key(%head, %bucket, %key, %false, %null, %false, %out, %cap, %lp) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,i1,!llvm.ptr,i1,i64,i64,!llvm.ptr) -> i64
    %exists = arith.cmpi eq, %rc, %z : i64
    %child_failed = arith.cmpi sgt, %rc, %z : i64
    cf.cond_br %exists, ^return(%one : i64), ^error
  ^error:
    cf.cond_br %child_failed, ^missing, ^return(%m1 : i64)
  ^missing:
    %n = llvm.load %lp : !llvm.ptr -> i64
    %c = llvm.call @store_byte(%out, %n, %z) : (i64,i64,i64) -> i64
    %notfound = llvm.mlir.addressof @s_s3_404 : !llvm.ptr
    %nosuch = llvm.mlir.addressof @s_s3_nosuch : !llvm.ptr
    %h1 = llvm.call @strstr(%buf, %notfound) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %h2 = llvm.call @strstr(%buf, %nosuch) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %nf = llvm.icmp "ne" %h1, %null : !llvm.ptr
    %nk = llvm.icmp "ne" %h2, %null : !llvm.ptr
    %ok = arith.ori %nf, %nk : i1
    %r = arith.select %ok, %z, %m1 : i64
    cf.br ^return(%r : i64)
  ^return(%r2: i64):
    llvm.return %r2 : i64
  }

  llvm.func internal @oil_s3_prefix_exists(%bucket: !llvm.ptr, %key: !llvm.ptr) -> i64 {
    %z = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %max = arith.constant 4096 : i64
    %size = arith.constant 4097 : i64
    %slots = arith.constant 14 : i64
    %m1 = arith.constant -1 : i64
    %zeroascii = arith.constant 48 : i64
    %true = arith.constant true
    %false = arith.constant false
    %null = llvm.mlir.zero : !llvm.ptr
    %buf = llvm.alloca %size x i8 : (i64) -> !llvm.ptr
    %lp = llvm.alloca %one x i64 : (i64) -> !llvm.ptr
    %argv = llvm.alloca %slots x !llvm.ptr : (i64) -> !llvm.ptr
    %tail = llvm.call @oil_s3_suffix(%key, %true) : (!llvm.ptr,i1) -> !llvm.ptr
    %prefix_fmt = llvm.mlir.addressof @s_s3_prefix_directory_fmt : !llvm.ptr
    %prefix_arg = llvm.call @oil_s3_fmt(%prefix_fmt, %key, %tail, %null) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %bad = llvm.icmp "eq" %prefix_arg, %null : !llvm.ptr
    cf.cond_br %bad, ^fail, ^args
  ^args:
    %api = llvm.mlir.addressof @s_s3_api : !llvm.ptr
    %list = llvm.mlir.addressof @s_s3_ls : !llvm.ptr
    %bf = llvm.mlir.addressof @s_s3_bucket : !llvm.ptr
    %mk = llvm.mlir.addressof @s_s3_maxkeys : !llvm.ptr
    %k1 = llvm.mlir.addressof @s_s3_one : !llvm.ptr
    %np = llvm.mlir.addressof @s_s3_no_page : !llvm.ptr
    %q = llvm.mlir.addressof @s_s3_query : !llvm.ptr
    %count = llvm.mlir.addressof @s_s3_key_count : !llvm.ptr
    %of = llvm.mlir.addressof @s_s3_output : !llvm.ptr
    %text = llvm.mlir.addressof @s_s3_text : !llvm.ptr
    %a0 = llvm.call @oil_s3_begin(%argv, %api, %list) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %a1 = llvm.call @oil_arg(%a0, %bf) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %a2 = llvm.call @oil_arg(%a1, %bucket) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %a3 = llvm.call @oil_arg(%a2, %prefix_arg) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %a4 = llvm.call @oil_arg(%a3, %mk) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %a5 = llvm.call @oil_arg(%a4, %k1) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %a6 = llvm.call @oil_arg(%a5, %np) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %a7 = llvm.call @oil_arg(%a6, %q) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %a8 = llvm.call @oil_arg(%a7, %count) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %a9 = llvm.call @oil_arg(%a8, %of) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %a10 = llvm.call @oil_arg(%a9, %text) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    llvm.store %null, %a10 : !llvm.ptr, !llvm.ptr
    %out = llvm.ptrtoint %buf : !llvm.ptr to i64
    %r = llvm.call @oil_capture(%argv, %z, %z, %out, %max, %lp, %false, %true) : (!llvm.ptr,i64,i64,i64,i64,!llvm.ptr,i1,i1) -> i64
    llvm.call @free(%prefix_arg) : (!llvm.ptr) -> ()
    %ok = arith.cmpi eq, %r, %z : i64
    cf.cond_br %ok, ^parse, ^fail
  ^parse:
    %n = llvm.load %lp : !llvm.ptr -> i64
    %end = llvm.call @store_byte(%out, %n, %z) : (i64,i64,i64) -> i64
    %bytes = llvm.call @strlen(%out) : (i64) -> i64
    %all = arith.cmpi eq, %bytes, %n : i64
    %white = llvm.mlir.addressof @s_s3_whitespace : !llvm.ptr
    %lead = llvm.call @strspn(%buf, %white) : (!llvm.ptr,!llvm.ptr) -> i64
    %b = llvm.call @load_byte(%out, %lead) : (i64,i64) -> i64
    %value = arith.subi %b, %zeroascii : i64
    %valid = arith.cmpi ule, %value, %one : i64
    %good = arith.andi %valid, %all : i1
    cf.cond_br %good, ^rest, ^fail
  ^rest:
    %off = arith.addi %lead, %one : i64
    %rp = llvm.getelementptr %buf[%off] : (!llvm.ptr,i64) -> !llvm.ptr, i8
    %trail = llvm.call @strspn(%rp, %white) : (!llvm.ptr,!llvm.ptr) -> i64
    %consumed = arith.addi %off, %trail : i64
    %done = arith.cmpi eq, %consumed, %n : i64
    %res = arith.select %done, %value, %m1 : i64
    llvm.return %res : i64
  ^fail:
    llvm.return %m1 : i64
  }

  llvm.mlir.global internal constant @s_s3_prefix_directory_fmt("--prefix=%s%s\00") : !llvm.array<14 x i8>

  llvm.func internal @oil_s3_path_exists(%bucket: !llvm.ptr, %key: !llvm.ptr) -> i64 {
    %z = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %m1 = arith.constant -1 : i64
    %null = llvm.mlir.zero : !llvm.ptr
    %zb = arith.constant 0 : i8
    %b = llvm.load %bucket : !llvm.ptr -> i8
    %first = llvm.load %key : !llvm.ptr -> i8
    %no_bucket = arith.cmpi eq, %b, %zb : i8
    %no_key = arith.cmpi eq, %first, %zb : i8
    %root = arith.ori %no_bucket, %no_key : i1
    cf.cond_br %root, ^fail, ^kind
  ^kind:
    %has = llvm.call @oil_has_slash(%key) : (!llvm.ptr) -> i1
    cf.cond_br %has, ^trim, ^probe(%key, %null : !llvm.ptr,!llvm.ptr)
  ^trim:
    %ki = llvm.ptrtoint %key : !llvm.ptr to i64
    %n = llvm.call @strlen(%ki) : (i64) -> i64
    %len = arith.subi %n, %one : i64
    %bare = llvm.call @strndup(%key, %len) : (!llvm.ptr,i64) -> !llvm.ptr
    %oom = llvm.icmp "eq" %bare, %null : !llvm.ptr
    cf.cond_br %oom, ^fail, ^probe(%bare, %bare : !llvm.ptr,!llvm.ptr)
  ^probe(%k: !llvm.ptr, %alloc: !llvm.ptr):
    %head = llvm.call @oil_s3_object_exists(%bucket, %k) : (!llvm.ptr,!llvm.ptr) -> i64
    llvm.call @free(%alloc) : (!llvm.ptr) -> ()
    %missing = arith.cmpi eq, %head, %z : i64
    cf.cond_br %missing, ^prefix, ^done(%head : i64)
  ^prefix:
    %pref = llvm.call @oil_s3_prefix_exists(%bucket, %key) : (!llvm.ptr,!llvm.ptr) -> i64
    cf.br ^done(%pref : i64)
  ^done(%r: i64):
    llvm.return %r : i64
  ^fail:
    llvm.return %m1 : i64
  }

  llvm.func internal @oil_s3_markers_free(%head: !llvm.ptr) {
    %null = llvm.mlir.zero : !llvm.ptr
    cf.br ^loop(%head : !llvm.ptr)
  ^loop(%node: !llvm.ptr):
    %final = llvm.icmp "eq" %node, %null : !llvm.ptr
    cf.cond_br %final, ^done, ^free
  ^free:
    %next = llvm.load %node : !llvm.ptr -> !llvm.ptr
    llvm.call @free(%node) : (!llvm.ptr) -> ()
    cf.br ^loop(%next : !llvm.ptr)
  ^done:
    llvm.return
  }

  // Buffer only markers (not ordinary objects) until the paginated scan has
  // succeeded, so a failed listing never publishes a destination prefix.
  llvm.func internal @oil_s3_markers_read(%bucket: !llvm.ptr, %prefix: !llvm.ptr, %markers: !llvm.ptr) -> i64 {
    %z = arith.constant 0 : i64
    %zb = arith.constant 0 : i8
    %z32 = arith.constant 0 : i32
    %one = arith.constant 1 : i64
    %eight = arith.constant 8 : i64
    %nl = arith.constant 10 : i32
    %m1 = arith.constant -1 : i64
    %null = llvm.mlir.zero : !llvm.ptr
    %true = arith.constant true
    %false = arith.constant false
    %pidp = llvm.alloca %one x i64 : (i64) -> !llvm.ptr
    %lp = llvm.alloca %one x !llvm.ptr : (i64) -> !llvm.ptr
    %lc = llvm.alloca %one x i64 : (i64) -> !llvm.ptr
    %q = llvm.mlir.addressof @s_s3_query_markers : !llvm.ptr
    llvm.store %null, %markers : !llvm.ptr, !llvm.ptr
    %f = llvm.call @oil_s3_open_list(%bucket, %prefix, %q, %false, %pidp) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,i1,!llvm.ptr) -> !llvm.ptr
    %bad = llvm.icmp "eq" %f, %null : !llvm.ptr
    cf.cond_br %bad, ^fail, ^init
  ^init:
    %pid = llvm.load %pidp : !llvm.ptr -> i64
    llvm.store %null, %lp : !llvm.ptr, !llvm.ptr
    llvm.store %z, %lc : i64, !llvm.ptr
    %pi = llvm.ptrtoint %prefix : !llvm.ptr to i64
    %pn = llvm.call @strlen(%pi) : (i64) -> i64
    cf.br ^next(%false, %markers : i1,!llvm.ptr)
  ^next(%seen: i1, %tail: !llvm.ptr):
    %n = llvm.call @getdelim(%lp, %lc, %nl, %f) : (!llvm.ptr,!llvm.ptr,i32,!llvm.ptr) -> i64
    %done = arith.cmpi slt, %n, %z : i64
    cf.cond_br %done, ^close(%seen : i1), ^row
  ^row:
    %line = llvm.load %lp : !llvm.ptr -> !llvm.ptr
    %li = llvm.ptrtoint %line : !llvm.ptr to i64
    %len = arith.subi %n, %one : i64
    %b = llvm.call @load_byte(%li, %len) : (i64,i64) -> i64
    %nl64 = arith.extui %nl : i32 to i64
    %line_end = arith.cmpi eq, %b, %nl64 : i64
    %term = llvm.call @store_byte(%li, %len, %z) : (i64,i64,i64) -> i64
    %real = llvm.call @strlen(%li) : (i64) -> i64
    %full = arith.cmpi eq, %len, %real : i64
    %valid = arith.andi %full, %line_end : i1
    cf.cond_br %valid, ^presence, ^close(%false : i1)
  ^presence:
    %present = llvm.mlir.addressof @s_s3_present : !llvm.ptr
    %same = llvm.call @strcmp(%line, %present) : (!llvm.ptr,!llvm.ptr) -> i32
    %signal = arith.cmpi eq, %same, %z32 : i32
    cf.cond_br %signal, ^next(%true, %tail : i1,!llvm.ptr), ^key
  ^key:
    %decoded = llvm.call @uri_decode(%li, %len, %li) : (i64,i64,i64) -> i64
    %correct_size = arith.cmpi sge, %decoded, %pn : i64
    %pfx = llvm.call @strncmp(%line, %prefix, %pn) : (!llvm.ptr,!llvm.ptr,i64) -> i32
    %matches = arith.cmpi eq, %pfx, %z32 : i32
    %slash = llvm.call @oil_has_slash(%line) : (!llvm.ptr) -> i1
    %good0 = arith.andi %correct_size, %matches : i1
    %good = arith.andi %good0, %slash : i1
    cf.cond_br %good, ^alloc, ^close(%false : i1)
  ^alloc:
    %keyn = arith.addi %decoded, %one : i64
    %bytes = arith.addi %keyn, %eight : i64
    %node = llvm.call @malloc(%bytes) : (i64) -> !llvm.ptr
    %oom = llvm.icmp "eq" %node, %null : !llvm.ptr
    cf.cond_br %oom, ^close(%false : i1), ^add
  ^add:
    %key = llvm.getelementptr %node[1] : (!llvm.ptr) -> !llvm.ptr, !llvm.ptr
    %ki = llvm.ptrtoint %key : !llvm.ptr to i64
    %copy = llvm.call @copy_bytes(%ki, %li, %keyn) : (i64,i64,i64) -> i64
    llvm.store %null, %node : !llvm.ptr, !llvm.ptr
    llvm.store %node, %tail : !llvm.ptr, !llvm.ptr
    cf.br ^next(%seen, %node : i1,!llvm.ptr)
  ^close(%ok: i1):
    %rc = llvm.call @oil_stream_close(%f, %pid, %ok) : (!llvm.ptr,i64,i1) -> i64
    %last = llvm.load %lp : !llvm.ptr -> !llvm.ptr
    llvm.call @free(%last) : (!llvm.ptr) -> ()
    %success = arith.cmpi eq, %rc, %z : i64
    cf.cond_br %success, ^done, ^clean
  ^clean:
    %head = llvm.load %markers : !llvm.ptr -> !llvm.ptr
    llvm.call @oil_s3_markers_free(%head) : (!llvm.ptr) -> ()
    llvm.store %null, %markers : !llvm.ptr, !llvm.ptr
    cf.br ^fail
  ^done:
    llvm.return %z : i64
  ^fail:
    llvm.return %m1 : i64
  }

  llvm.func internal @oil_s3_apply_markers(%head: !llvm.ptr, %from: !llvm.ptr, %plen: i64, %to: !llvm.ptr, %target: !llvm.ptr, %remove: i1, %out: i64, %cap: i64, %lenp: !llvm.ptr) -> i64 {
    %z = arith.constant 0 : i64
    %m1 = arith.constant -1 : i64
    %false = arith.constant false
    %true = arith.constant true
    %null = llvm.mlir.zero : !llvm.ptr
    cf.br ^loop(%head : !llvm.ptr)
  ^loop(%node: !llvm.ptr):
    %end = llvm.icmp "eq" %node, %null : !llvm.ptr
    cf.cond_br %end, ^done(%z : i64), ^source
  ^source:
    %key = llvm.getelementptr %node[1] : (!llvm.ptr) -> !llvm.ptr, !llvm.ptr
    %uri = llvm.call @oil_s3_uri(%from, %key, %false) : (!llvm.ptr,!llvm.ptr,i1) -> !llvm.ptr
    %bad = llvm.icmp "eq" %uri, %null : !llvm.ptr
    cf.cond_br %bad, ^done(%m1 : i64), ^choose
  ^choose:
    cf.cond_br %remove, ^rm, ^dest
  ^rm:
    %rm = llvm.mlir.addressof @s_op_rm : !llvm.ptr
    %r = llvm.call @oil_s3_high_run(%rm, %uri, %null, %false, %z, %z, %out, %cap, %lenp, %true) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,i1,i64,i64,i64,i64,!llvm.ptr,i1) -> i64
    cf.br ^check(%r : i64)
  ^dest:
    %suffix = llvm.getelementptr %key[%plen] : (!llvm.ptr,i64) -> !llvm.ptr, i8
    %fmt = llvm.mlir.addressof @s_s3_uri_fmt : !llvm.ptr
    %dest = llvm.call @oil_s3_fmt(%fmt, %to, %target, %suffix) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %oom = llvm.icmp "eq" %dest, %null : !llvm.ptr
    cf.cond_br %oom, ^check(%m1 : i64), ^copy
  ^copy:
    %cp = llvm.mlir.addressof @s_s3_cp : !llvm.ptr
    %cr = llvm.call @oil_s3_high_run(%cp, %uri, %dest, %false, %z, %z, %out, %cap, %lenp, %true) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,i1,i64,i64,i64,i64,!llvm.ptr,i1) -> i64
    llvm.call @free(%dest) : (!llvm.ptr) -> ()
    cf.br ^check(%cr : i64)
  ^check(%rc: i64):
    llvm.call @free(%uri) : (!llvm.ptr) -> ()
    %ok = arith.cmpi eq, %rc, %z : i64
    %next = llvm.load %node : !llvm.ptr -> !llvm.ptr
    cf.cond_br %ok, ^loop(%next : !llvm.ptr), ^done(%rc : i64)
  ^done(%r2: i64):
    llvm.return %r2 : i64
  }

  llvm.func internal @oil_s3_pair(%src_bucket: !llvm.ptr, %src_key: !llvm.ptr, %dst_bucket: !llvm.ptr, %dst_key: !llvm.ptr, %move: i1, %attempted: !llvm.ptr, %out: i64, %cap: i64, %lenp: !llvm.ptr) -> i64 {
    %z = arith.constant 0 : i64
    %zb = arith.constant 0 : i8
    %z32 = arith.constant 0 : i32
    %one = arith.constant 1 : i64
    %m1 = arith.constant -1 : i64
    %true = arith.constant true
    %false = arith.constant false
    %null = llvm.mlir.zero : !llvm.ptr
    %mp = llvm.alloca %one x !llvm.ptr : (i64) -> !llvm.ptr
    llvm.store %null, %mp : !llvm.ptr, !llvm.ptr
    %sc = llvm.load %src_key : !llvm.ptr -> i8
    %dc = llvm.load %dst_key : !llvm.ptr -> i8
    %sb = llvm.load %src_bucket : !llvm.ptr -> i8
    %db = llvm.load %dst_bucket : !llvm.ptr -> i8
    %se = arith.cmpi eq, %sc, %zb : i8
    %de = arith.cmpi eq, %dc, %zb : i8
    %sbe = arith.cmpi eq, %sb, %zb : i8
    %dbe = arith.cmpi eq, %db, %zb : i8
    %bad1 = arith.ori %se, %de : i1
    %bad2 = arith.ori %sbe, %dbe : i1
    %bad = arith.ori %bad1, %bad2 : i1
    cf.cond_br %bad, ^fail, ^kind
  ^kind:
    %dir = llvm.call @oil_has_slash(%src_key) : (!llvm.ptr) -> i1
    %dt = llvm.call @oil_has_slash(%dst_key) : (!llvm.ptr) -> i1
    %file = arith.xori %dir, %true : i1
    %wrong = arith.andi %file, %dt : i1
    cf.cond_br %wrong, ^fail, ^target
  ^target:
    %suffix = llvm.call @oil_s3_suffix(%dst_key, %dir) : (!llvm.ptr,i1) -> !llvm.ptr
    %fmt = llvm.mlir.addressof @s_s3_join_fmt : !llvm.ptr
    %target = llvm.call @oil_s3_fmt(%fmt, %dst_key, %suffix, %null) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %oom = llvm.icmp "eq" %target, %null : !llvm.ptr
    cf.cond_br %oom, ^fail, ^validate
  ^validate:
    %sp = llvm.ptrtoint %src_key : !llvm.ptr to i64
    %plen = llvm.call @strlen(%sp) : (i64) -> i64
    %bc = llvm.call @strcmp(%src_bucket, %dst_bucket) : (!llvm.ptr,!llvm.ptr) -> i32
    %tc = llvm.call @strncmp(%target, %src_key, %plen) : (!llvm.ptr,!llvm.ptr,i64) -> i32
    %checks = arith.ori %bc, %tc : i32
    %nested = arith.cmpi eq, %checks, %z32 : i32
    %recursive = arith.andi %dir, %nested : i1
    cf.cond_br %recursive, ^free_target(%m1 : i64), ^uris
  ^uris:
    %a = llvm.call @oil_s3_uri(%src_bucket, %src_key, %false) : (!llvm.ptr,!llvm.ptr,i1) -> !llvm.ptr
    %b = llvm.call @oil_s3_uri(%dst_bucket, %target, %false) : (!llvm.ptr,!llvm.ptr,i1) -> !llvm.ptr
    %an = llvm.icmp "eq" %a, %null : !llvm.ptr
    %bn = llvm.icmp "eq" %b, %null : !llvm.ptr
    %invalid = arith.ori %an, %bn : i1
    cf.cond_br %invalid, ^free_uri(%m1 : i64), ^markers
  ^markers:
    cf.cond_br %dir, ^read, ^attempt
  ^read:
    %r = llvm.call @oil_s3_markers_read(%src_bucket, %src_key, %mp) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i64
    %ok = arith.cmpi eq, %r, %z : i64
    cf.cond_br %ok, ^attempt, ^free_uri(%r : i64)
  ^attempt:
    %track = llvm.icmp "ne" %attempted, %null : !llvm.ptr
    cf.cond_br %track, ^mark, ^apply
  ^mark:
    llvm.store %true, %attempted : i1, !llvm.ptr
    cf.br ^apply
  ^apply:
    %head = llvm.load %mp : !llvm.ptr -> !llvm.ptr
    %ap = llvm.call @oil_s3_apply_markers(%head, %src_bucket, %plen, %dst_bucket, %target, %false, %out, %cap, %lenp) : (!llvm.ptr,!llvm.ptr,i64,!llvm.ptr,!llvm.ptr,i1,i64,i64,!llvm.ptr) -> i64
    %aok = arith.cmpi eq, %ap, %z : i64
    cf.cond_br %aok, ^run, ^free_uri(%ap : i64)
  ^run:
    %mv = llvm.mlir.addressof @s_op_mv : !llvm.ptr
    %cp = llvm.mlir.addressof @s_s3_cp : !llvm.ptr
    %verb = arith.select %move, %mv, %cp : !llvm.ptr
    %rc = llvm.call @oil_s3_high_run(%verb, %a, %b, %dir, %z, %z, %out, %cap, %lenp, %true) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,i1,i64,i64,i64,i64,!llvm.ptr,i1) -> i64
    %moved = arith.cmpi eq, %rc, %z : i64
    %cleanup = arith.andi %move, %moved : i1
    cf.cond_br %cleanup, ^remove_markers, ^free_uri(%rc : i64)
  ^remove_markers:
    %removed = llvm.call @oil_s3_apply_markers(%head, %src_bucket, %plen, %null, %null, %true, %out, %cap, %lenp) : (!llvm.ptr,!llvm.ptr,i64,!llvm.ptr,!llvm.ptr,i1,i64,i64,!llvm.ptr) -> i64
    cf.br ^free_uri(%removed : i64)
  ^free_uri(%u: i64):
    %last = llvm.load %mp : !llvm.ptr -> !llvm.ptr
    llvm.call @oil_s3_markers_free(%last) : (!llvm.ptr) -> ()
    llvm.call @free(%a) : (!llvm.ptr) -> ()
    llvm.call @free(%b) : (!llvm.ptr) -> ()
    cf.br ^free_target(%u : i64)
  ^free_target(%r2: i64):
    llvm.call @free(%target) : (!llvm.ptr) -> ()
    llvm.return %r2 : i64
  ^fail:
    llvm.return %m1 : i64
  }

  llvm.func internal @oil_s3_run(%op: i64, %url: i64, %arg: i64, %in: i64, %n: i64, %out: i64, %cap: i64, %lenp: !llvm.ptr) -> i64 {
    %one = arith.constant 1 : i64
    %z = arith.constant 0 : i64
    %zb = arith.constant 0 : i8
    %m1 = arith.constant -1 : i64
    %null = llvm.mlir.zero : !llvm.ptr
    %false = arith.constant false
    %true = arith.constant true
    %keyp = llvm.alloca %one x !llvm.ptr : (i64) -> !llvm.ptr
    %destp = llvm.alloca %one x !llvm.ptr : (i64) -> !llvm.ptr
    %bucket = llvm.call @oil_s3_split(%url, %keyp) : (i64,!llvm.ptr) -> !llvm.ptr
    %bad = llvm.icmp "eq" %bucket, %null : !llvm.ptr
    cf.cond_br %bad, ^fail, ^initial
  ^initial:
    %key = llvm.load %keyp : !llvm.ptr -> !llvm.ptr
    %bucket_byte = llvm.load %bucket : !llvm.ptr -> i8
    %key_byte = llvm.load %key : !llvm.ptr -> i8
    %no_bucket = arith.cmpi eq, %bucket_byte, %zb : i8
    %bucket_only = arith.cmpi eq, %key_byte, %zb : i8
    %ls = llvm.mlir.addressof @s_op_list : !llvm.ptr
    %list = llvm.call @oil_op(%op, %ls) : (i64,!llvm.ptr) -> i1
    cf.cond_br %list, ^list, ^check_bucket
  ^list:
    %lr = llvm.call @oil_s3_list(%bucket, %key, %out, %cap, %lenp) : (!llvm.ptr,!llvm.ptr,i64,i64,!llvm.ptr) -> i64
    cf.br ^done(%lr : i64)
  ^check_bucket:
    cf.cond_br %no_bucket, ^done(%m1 : i64), ^operations
  ^operations:
    %mkdir = llvm.mlir.addressof @s_op_mkdir : !llvm.ptr
    %rm = llvm.mlir.addressof @s_op_rm : !llvm.ptr
    %get = llvm.mlir.addressof @s_op_get : !llvm.ptr
    %put = llvm.mlir.addressof @s_op_put : !llvm.ptr
    %touch = llvm.mlir.addressof @s_op_touch : !llvm.ptr
    %mv = llvm.mlir.addressof @s_op_mv : !llvm.ptr
    %copy = llvm.mlir.addressof @s_op_copy : !llvm.ptr
    %mk = llvm.call @oil_op(%op, %mkdir) : (i64,!llvm.ptr) -> i1
    %remove = llvm.call @oil_op(%op, %rm) : (i64,!llvm.ptr) -> i1
    %load = llvm.call @oil_op(%op, %get) : (i64,!llvm.ptr) -> i1
    %write = llvm.call @oil_op(%op, %put) : (i64,!llvm.ptr) -> i1
    %create = llvm.call @oil_op(%op, %touch) : (i64,!llvm.ptr) -> i1
    %move = llvm.call @oil_op(%op, %mv) : (i64,!llvm.ptr) -> i1
    %dup = llvm.call @oil_op(%op, %copy) : (i64,!llvm.ptr) -> i1
    %pair = arith.ori %move, %dup : i1
    %is_dir = llvm.call @oil_has_slash(%key) : (!llvm.ptr) -> i1
    cf.cond_br %bucket_only, ^bucket_ops, ^keys
  ^bucket_ops:
    %bucket_change = arith.ori %mk, %remove : i1
    cf.cond_br %bucket_change, ^change_bucket, ^done(%m1 : i64)
  ^change_bucket:
    %fmt = llvm.mlir.addressof @s_s3_bucket_fmt : !llvm.ptr
    %buri = llvm.call @oil_s3_fmt(%fmt, %bucket, %null, %null) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %mb = llvm.mlir.addressof @s_s3_mb : !llvm.ptr
    %rb = llvm.mlir.addressof @s_s3_rb : !llvm.ptr
    %verb = arith.select %mk, %mb, %rb : !llvm.ptr
    cf.br ^high(%verb, %buri, %null, %z, %z, %false, %true, %buri : !llvm.ptr,!llvm.ptr,!llvm.ptr,i64,i64,i1,i1,!llvm.ptr)
  ^keys:
    cf.cond_br %pair, ^other, ^create_check
  ^other:
    %ob = llvm.call @oil_s3_split(%arg, %destp) : (i64,!llvm.ptr) -> !llvm.ptr
    %obad = llvm.icmp "eq" %ob, %null : !llvm.ptr
    cf.cond_br %obad, ^done(%m1 : i64), ^collision
  ^collision:
    %okey = llvm.load %destp : !llvm.ptr -> !llvm.ptr
    %exists = llvm.call @oil_s3_path_exists(%ob, %okey) : (!llvm.ptr,!llvm.ptr) -> i64
    %free = arith.cmpi eq, %exists, %z : i64
    cf.cond_br %free, ^two_paths, ^free_other(%m1 : i64)
  ^two_paths:
    %ms = llvm.call @oil_s3_pair(%bucket, %key, %ob, %okey, %move, %null, %out, %cap, %lenp) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr,i1,!llvm.ptr,i64,i64,!llvm.ptr) -> i64
    cf.br ^free_other(%ms : i64)
  ^free_other(%o: i64):
    llvm.call @free(%ob) : (!llvm.ptr) -> ()
    cf.br ^done(%o : i64)
  ^create_check:
    %touch_dir = arith.andi %create, %is_dir : i1
    %put_dir = arith.andi %write, %is_dir : i1
    %wrong = arith.ori %touch_dir, %put_dir : i1
    cf.cond_br %wrong, ^done(%m1 : i64), ^mutation
  ^mutation:
    %new = arith.ori %mk, %create : i1
    cf.cond_br %new, ^new, ^transfer
  ^new:
    // A file and a directory prefix with the same basename are distinct
    // S3 keys, but would collide in Oil's writable directory listing.
    %present = llvm.call @oil_s3_path_exists(%bucket, %key) : (!llvm.ptr,!llvm.ptr) -> i64
    %absent = arith.cmpi eq, %present, %z : i64
    cf.cond_br %absent, ^create_exclusive, ^done(%m1 : i64)
  ^create_exclusive:
    %p = llvm.mlir.addressof @s_s3_put : !llvm.ptr
    %pr = llvm.call @oil_s3_api_key(%p, %bucket, %key, %mk, %null, %true, %out, %cap, %lenp) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,i1,!llvm.ptr,i1,i64,i64,!llvm.ptr) -> i64
    cf.br ^done(%pr : i64)
  ^transfer:
    %transfer = arith.ori %load, %write : i1
    %known = arith.ori %transfer, %remove : i1
    cf.cond_br %known, ^uri, ^done(%m1 : i64)
  ^uri:
    %uri = llvm.call @oil_s3_uri(%bucket, %key, %false) : (!llvm.ptr,!llvm.ptr,i1) -> !llvm.ptr
    cf.cond_br %remove, ^remove, ^bytes
  ^remove:
    cf.br ^high(%rm, %uri, %null, %z, %z, %is_dir, %true, %uri : !llvm.ptr,!llvm.ptr,!llvm.ptr,i64,i64,i1,i1,!llvm.ptr)
  ^bytes:
    %dash = llvm.mlir.addressof @s_ot_dash : !llvm.ptr
    %cp = llvm.mlir.addressof @s_s3_cp : !llvm.ptr
    %src = arith.select %load, %uri, %dash : !llvm.ptr
    %dst = arith.select %load, %dash, %uri : !llvm.ptr
    cf.br ^high(%cp, %src, %dst, %in, %n, %false, %write, %uri : !llvm.ptr,!llvm.ptr,!llvm.ptr,i64,i64,i1,i1,!llvm.ptr)
  ^high(%verb2: !llvm.ptr, %src2: !llvm.ptr, %dst2: !llvm.ptr, %data: i64, %len: i64, %recurse: i1, %merge: i1, %allocated: !llvm.ptr):
    %oom = llvm.icmp "eq" %allocated, %null : !llvm.ptr
    cf.cond_br %oom, ^done(%m1 : i64), ^run
  ^run:
    %status = llvm.call @oil_s3_high_run(%verb2, %src2, %dst2, %recurse, %data, %len, %out, %cap, %lenp, %merge) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,i1,i64,i64,i64,i64,!llvm.ptr,i1) -> i64
    llvm.call @free(%allocated) : (!llvm.ptr) -> ()
    cf.br ^done(%status : i64)
  ^done(%rc: i64):
    llvm.call @free(%bucket) : (!llvm.ptr) -> ()
    llvm.return %rc : i64
  ^fail:
    llvm.return %m1 : i64
  }

  // Reject keys whose local representation would alias another key or escape
  // the staging tree; distinguish a zero-byte folder marker from a data key.
  llvm.func internal @oil_s3_local_suffix(%suffix: !llvm.ptr) -> i1 {
    %z = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %two = arith.constant 2 : i64
    %max = arith.constant 255 : i64
    %slash = arith.constant 47 : i64
    %dot = arith.constant 46 : i64
    %true = arith.constant true
    %false = arith.constant false
    %p = llvm.ptrtoint %suffix : !llvm.ptr to i64
    %n = llvm.call @strlen(%p) : (i64) -> i64
    cf.br ^parts(%z : i64)
  ^parts(%at: i64):
    %done = arith.cmpi eq, %at, %n : i64
    cf.cond_br %done, ^ok, ^component
  ^component:
    %end = llvm.call @scan_byte_to(%p, %at, %n, %slash) : (i64,i64,i64,i64) -> i64
    %size = arith.subi %end, %at : i64
    %empty = arith.cmpi eq, %size, %z : i64
    %too_long = arith.cmpi ugt, %size, %max : i64
    %invalid = arith.ori %empty, %too_long : i1
    cf.cond_br %invalid, ^fail, ^first
  ^first:
    %ch = llvm.call @load_byte(%p, %at) : (i64,i64) -> i64
    %is_dot = arith.cmpi eq, %ch, %dot : i64
    %little = arith.cmpi eq, %size, %one : i64
    %bad = arith.andi %is_dot, %little : i1
    cf.cond_br %bad, ^fail, ^second_check
  ^second_check:
    %pair = arith.cmpi eq, %size, %two : i64
    %maybe = arith.andi %is_dot, %pair : i1
    cf.cond_br %maybe, ^second, ^next
  ^second:
    %at2 = arith.addi %at, %one : i64
    %ch2 = llvm.call @load_byte(%p, %at2) : (i64,i64) -> i64
    %bad2 = arith.cmpi eq, %ch2, %dot : i64
    cf.cond_br %bad2, ^fail, ^next
  ^next:
    %last = arith.cmpi eq, %end, %n : i64
    %after = arith.addi %end, %one : i64
    cf.cond_br %last, ^ok, ^parts(%after : i64)
  ^ok:
    llvm.return %true : i1
  ^fail:
    llvm.return %false : i1
  }

  llvm.func internal @oil_s3_download_check(%bucket: !llvm.ptr, %prefix: !llvm.ptr, %local: !llvm.ptr) -> i64 {
    %z = arith.constant 0 : i64
    %zb = arith.constant 0 : i8
    %z32 = arith.constant 0 : i32
    %one = arith.constant 1 : i64
    %nl = arith.constant 10 : i32
    %nl64 = arith.constant 10 : i64
    %m1 = arith.constant -1 : i64
    %null = llvm.mlir.zero : !llvm.ptr
    %true = arith.constant true
    %false = arith.constant false
    %pidp = llvm.alloca %one x i64 : (i64) -> !llvm.ptr
    %lp = llvm.alloca %one x !llvm.ptr : (i64) -> !llvm.ptr
    %lc = llvm.alloca %one x i64 : (i64) -> !llvm.ptr
    %q = llvm.mlir.addressof @s_s3_query_download : !llvm.ptr
    %f = llvm.call @oil_s3_open_list(%bucket, %prefix, %q, %false, %pidp) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,i1,!llvm.ptr) -> !llvm.ptr
    %bad = llvm.icmp "eq" %f, %null : !llvm.ptr
    cf.cond_br %bad, ^fail, ^init
  ^init:
    %pid = llvm.load %pidp : !llvm.ptr -> i64
    llvm.store %null, %lp : !llvm.ptr, !llvm.ptr
    llvm.store %z, %lc : i64, !llvm.ptr
    %pi = llvm.ptrtoint %prefix : !llvm.ptr to i64
    %plen = llvm.call @strlen(%pi) : (i64) -> i64
    cf.br ^next(%false : i1)
  ^next(%seen: i1):
    %n = llvm.call @getdelim(%lp, %lc, %nl, %f) : (!llvm.ptr,!llvm.ptr,i32,!llvm.ptr) -> i64
    %done = arith.cmpi slt, %n, %z : i64
    cf.cond_br %done, ^close(%seen : i1), ^row
  ^row:
    %line = llvm.load %lp : !llvm.ptr -> !llvm.ptr
    %li = llvm.ptrtoint %line : !llvm.ptr to i64
    %end = arith.subi %n, %one : i64
    %last = llvm.call @load_byte(%li, %end) : (i64,i64) -> i64
    %with_nl = arith.cmpi eq, %last, %nl64 : i64
    %cut = llvm.call @store_byte(%li, %end, %z) : (i64,i64,i64) -> i64
    %actual = llvm.call @strlen(%li) : (i64) -> i64
    %full = arith.cmpi eq, %actual, %end : i64
    %valid = arith.andi %full, %with_nl : i1
    cf.cond_br %valid, ^size, ^close(%false : i1)
  ^size:
    %tab = llvm.call @find_tab(%li, %z, %end) : (i64,i64,i64) -> i64
    %si = arith.addi %tab, %one : i64
    %sz = llvm.call @oil_record_uint(%li, %si, %end, %false) : (i64,i64,i64,i1) -> i64
    %bad_size = arith.cmpi slt, %sz, %z : i64
    cf.cond_br %bad_size, ^close(%false : i1), ^key
  ^key:
    %decoded = llvm.call @uri_decode(%li, %tab, %li) : (i64,i64,i64) -> i64
    %length = arith.cmpi sge, %decoded, %plen : i64
    %pfx = llvm.call @strncmp(%line, %prefix, %plen) : (!llvm.ptr,!llvm.ptr,i64) -> i32
    %match = arith.cmpi eq, %pfx, %z32 : i32
    %good = arith.andi %length, %match : i1
    cf.cond_br %good, ^suffix, ^close(%false : i1)
  ^suffix:
    %suffix = llvm.getelementptr %line[%plen] : (!llvm.ptr,i64) -> !llvm.ptr, i8
    %slash = llvm.call @oil_has_slash(%line) : (!llvm.ptr) -> i1
    %nonzero = arith.cmpi ne, %sz, %z : i64
    %bad_marker = arith.andi %slash, %nonzero : i1
    %valid_path = llvm.call @oil_s3_local_suffix(%suffix) : (!llvm.ptr) -> i1
    %not_path = arith.xori %valid_path, %true : i1
    %invalid = arith.ori %bad_marker, %not_path : i1
    cf.cond_br %invalid, ^close(%false : i1), ^directory
  ^directory:
    %first = llvm.load %suffix : !llvm.ptr -> i8
    %nonempty = arith.cmpi ne, %first, %zb : i8
    %mkdir = arith.andi %nonempty, %slash : i1
    cf.cond_br %mkdir, ^prepare, ^next(%true : i1)
  ^prepare:
    %path = llvm.call @oil_ssh_join(%local, %suffix) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %oom = llvm.icmp "eq" %path, %null : !llvm.ptr
    cf.cond_br %oom, ^close(%false : i1), ^mkdir
  ^mkdir:
    %at = llvm.ptrtoint %path : !llvm.ptr to i64
    %perm = arith.constant 511 : i64
    %exists = arith.constant -17 : i64
    %r = llvm.call @oil_mkdir_p(%at, %perm) : (i64,i64) -> i64
    %already = arith.cmpi eq, %r, %exists : i64
    cf.cond_br %already, ^check_dir, ^created
  ^check_dir:
    %flags = arith.constant 65536 : i64 // O_DIRECTORY
    %fd = llvm.call @sys_open(%at, %flags, %z) : (i64,i64,i64) -> i64
    %opened = arith.cmpi sge, %fd, %z : i64
    cf.cond_br %opened, ^close_dir, ^free(%false : i1)
  ^close_dir:
    %closed = llvm.call @sys_close(%fd) : (i64) -> i64
    %close_ok = arith.cmpi eq, %closed, %z : i64
    cf.br ^free(%close_ok : i1)
  ^created:
    %made = arith.cmpi eq, %r, %z : i64
    cf.br ^free(%made : i1)
  ^free(%ok: i1):
    llvm.call @free(%path) : (!llvm.ptr) -> ()
    cf.cond_br %ok, ^next(%true : i1), ^close(%false : i1)
  ^close(%valid_end: i1):
    %rc = llvm.call @oil_stream_close(%f, %pid, %valid_end) : (!llvm.ptr,i64,i1) -> i64
    %left = llvm.load %lp : !llvm.ptr -> !llvm.ptr
    llvm.call @free(%left) : (!llvm.ptr) -> ()
    llvm.return %rc : i64
  ^fail:
    llvm.return %m1 : i64
  }

  llvm.func internal @oil_s3_empty_dirs(%local: !llvm.ptr, %bucket: !llvm.ptr, %key: !llvm.ptr) -> i64 {
    %z = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %m1 = arith.constant -1 : i64
    %z32 = arith.constant 0 : i32
    %dir_flags = arith.constant 589824 : i64 // O_DIRECTORY | O_CLOEXEC
    %null = llvm.mlir.zero : !llvm.ptr
    %true = arith.constant true
    %false = arith.constant false
    %lp = llvm.alloca %one x i64 : (i64) -> !llvm.ptr
    %slots = arith.constant 18 : i64
    %st = llvm.alloca %slots x i64 : (i64) -> !llvm.ptr
    %lc = llvm.ptrtoint %local : !llvm.ptr to i64
    %fd = llvm.call @sys_open(%lc, %dir_flags, %z) : (i64,i64,i64) -> i64
    %bad = arith.cmpi slt, %fd, %z : i64
    cf.cond_br %bad, ^fail, ^open
  ^open:
    %f = arith.trunci %fd : i64 to i32
    %dir = llvm.call @fdopendir(%f) : (i32) -> !llvm.ptr
    %no = llvm.icmp "eq" %dir, %null : !llvm.ptr
    cf.cond_br %no, ^closefd, ^init
  ^init:
    %errp = llvm.call @__errno_location() : () -> !llvm.ptr
    cf.br ^next(%true : i1)
  ^next(%empty: i1):
    llvm.store %z32, %errp : i32, !llvm.ptr
    %de = llvm.call @readdir(%dir) : (!llvm.ptr) -> !llvm.ptr
    %end = llvm.icmp "eq" %de, %null : !llvm.ptr
    cf.cond_br %end, ^finish, ^entry
  ^entry:
    %typ = llvm.getelementptr %de[18] : (!llvm.ptr) -> !llvm.ptr, i8
    %name = llvm.getelementptr %de[19] : (!llvm.ptr) -> !llvm.ptr, i8
    %valid = llvm.call @oil_basename_valid(%name) : (!llvm.ptr) -> i1
    cf.cond_br %valid, ^kind, ^next(%empty : i1)
  ^kind:
    %b = llvm.load %typ : !llvm.ptr -> i8
    %directory = arith.constant 4 : i8
    %unknown = arith.constant 0 : i8
    %isdir = arith.cmpi eq, %b, %directory : i8
    %maybe = arith.cmpi eq, %b, %unknown : i8
    %descend = arith.ori %maybe, %isdir : i1
    cf.cond_br %descend, ^child, ^next(%false : i1)
  ^child:
    %l = llvm.call @oil_ssh_join(%local, %name) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %k = llvm.call @oil_ssh_join(%key, %name) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %lb = llvm.icmp "eq" %l, %null : !llvm.ptr
    %kb = llvm.icmp "eq" %k, %null : !llvm.ptr
    %bad2 = arith.ori %lb, %kb : i1
    cf.cond_br %bad2, ^free_child(%m1 : i64), ^regular_dir
  ^regular_dir:
    cf.cond_br %maybe, ^stat, ^recurse
  ^stat:
    %sr = llvm.call @lstat(%l, %st) : (!llvm.ptr,!llvm.ptr) -> i32
    %bad_stat = arith.cmpi ne, %sr, %z32 : i32
    cf.cond_br %bad_stat, ^free_child(%m1 : i64), ^mode
  ^mode:
    %mp = llvm.getelementptr %st[6] : (!llvm.ptr) -> !llvm.ptr, i32
    %m = llvm.load %mp : !llvm.ptr -> i32
    %mask = arith.constant 61440 : i32
    %directory32 = arith.constant 16384 : i32
    %type = arith.andi %m, %mask : i32
    %actual = arith.cmpi eq, %type, %directory32 : i32
    cf.cond_br %actual, ^recurse, ^free_child(%z : i64)
  ^recurse:
    %r = llvm.call @oil_s3_empty_dirs(%l, %bucket, %k) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i64
    cf.br ^free_child(%r : i64)
  ^free_child(%rc: i64):
    llvm.call @free(%l) : (!llvm.ptr) -> ()
    llvm.call @free(%k) : (!llvm.ptr) -> ()
    %ok = arith.cmpi eq, %rc, %z : i64
    cf.cond_br %ok, ^next(%false : i1), ^close(%false, %false : i1,i1)
  ^finish:
    %e = llvm.load %errp : !llvm.ptr -> i32
    %good = arith.cmpi eq, %e, %z32 : i32
    cf.br ^close(%good, %empty : i1,i1)
  ^close(%ok2: i1, %marker: i1):
    %cl = llvm.call @closedir(%dir) : (!llvm.ptr) -> i32
    %closed = arith.cmpi eq, %cl, %z32 : i32
    %done = arith.andi %ok2, %closed : i1
    cf.cond_br %done, ^markers, ^fail
  ^markers:
    cf.cond_br %marker, ^put, ^return(%z : i64)
  ^put:
    %verb = llvm.mlir.addressof @s_s3_put : !llvm.ptr
    %created = llvm.call @oil_s3_api_key(%verb, %bucket, %key, %true, %null, %true, %z, %z, %lp) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,i1,!llvm.ptr,i1,i64,i64,!llvm.ptr) -> i64
    cf.br ^return(%created : i64)
  ^return(%v: i64):
    llvm.return %v : i64
  ^closefd:
    %c = llvm.call @sys_close(%fd) : (i64) -> i64
    cf.br ^fail
  ^fail:
    llvm.return %m1 : i64
  }

  llvm.func internal @oil_s3_transfer_local(%url: i64, %local: i64, %upload: i1, %directory: i1) -> i64 {
    %z = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %zb = arith.constant 0 : i8
    %m1 = arith.constant -1 : i64
    %true = arith.constant true
    %false = arith.constant false
    %null = llvm.mlir.zero : !llvm.ptr
    %keyp = llvm.alloca %one x !llvm.ptr : (i64) -> !llvm.ptr
    %lp = llvm.alloca %one x i64 : (i64) -> !llvm.ptr
    %bucket = llvm.call @oil_s3_split(%url, %keyp) : (i64,!llvm.ptr) -> !llvm.ptr
    %bad = llvm.icmp "eq" %bucket, %null : !llvm.ptr
    cf.cond_br %bad, ^fail, ^check
  ^check:
    %key = llvm.load %keyp : !llvm.ptr -> !llvm.ptr
    %b = llvm.load %bucket : !llvm.ptr -> i8
    %k = llvm.load %key : !llvm.ptr -> i8
    %no_bucket = arith.cmpi eq, %b, %zb : i8
    %no_key = arith.cmpi eq, %k, %zb : i8
    %slash = llvm.call @oil_has_slash(%key) : (!llvm.ptr) -> i1
    %file = arith.xori %directory, %true : i1
    %wrong = arith.andi %slash, %file : i1
    %root = arith.ori %no_bucket, %no_key : i1
    %invalid = arith.ori %wrong, %root : i1
    %loc = llvm.inttoptr %local : i64 to !llvm.ptr
    cf.cond_br %invalid, ^free_bucket(%m1 : i64), ^upload
  ^upload:
    cf.cond_br %upload, ^probe, ^dir_check
  ^probe:
    %exists = llvm.call @oil_s3_path_exists(%bucket, %key) : (!llvm.ptr,!llvm.ptr) -> i64
    %absent = arith.cmpi eq, %exists, %z : i64
    cf.cond_br %absent, ^up_mode, ^free_bucket(%m1 : i64)
  ^up_mode:
    cf.cond_br %directory, ^dir_check, ^put
  ^put:
    %verb = llvm.mlir.addressof @s_s3_put : !llvm.ptr
    %put = llvm.call @oil_s3_api_key(%verb, %bucket, %key, %false, %loc, %true, %z, %z, %lp) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,i1,!llvm.ptr,i1,i64,i64,!llvm.ptr) -> i64
    cf.br ^free_bucket(%put : i64)
  ^dir_check:
    %tail = llvm.call @oil_s3_suffix(%key, %directory) : (!llvm.ptr,i1) -> !llvm.ptr
    %fmt = llvm.mlir.addressof @s_s3_join_fmt : !llvm.ptr
    %prefix = llvm.call @oil_s3_fmt(%fmt, %key, %tail, %null) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %oom = llvm.icmp "eq" %prefix, %null : !llvm.ptr
    cf.cond_br %oom, ^free_bucket(%m1 : i64), ^precheck
  ^precheck:
    %download = arith.xori %upload, %true : i1
    %need_check = arith.andi %download, %directory : i1
    cf.cond_br %need_check, ^validate, ^uri
  ^validate:
    %check = llvm.call @oil_s3_download_check(%bucket, %prefix, %loc) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i64
    %ok = arith.cmpi eq, %check, %z : i64
    cf.cond_br %ok, ^uri, ^free_prefix(%check : i64)
  ^uri:
    %u = llvm.call @oil_s3_uri(%bucket, %prefix, %false) : (!llvm.ptr,!llvm.ptr,i1) -> !llvm.ptr
    %bad_uri = llvm.icmp "eq" %u, %null : !llvm.ptr
    cf.cond_br %bad_uri, ^free_prefix(%m1 : i64), ^transfer
  ^transfer:
    %cp = llvm.mlir.addressof @s_s3_cp : !llvm.ptr
    %sync = llvm.mlir.addressof @s_s3_sync : !llvm.ptr
    %op = arith.select %directory, %sync, %cp : !llvm.ptr
    %src = arith.select %upload, %loc, %u : !llvm.ptr
    %dst = arith.select %upload, %u, %loc : !llvm.ptr
    %r = llvm.call @oil_s3_high_run(%op, %src, %dst, %false, %z, %z, %z, %z, %lp, %false) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,i1,i64,i64,i64,i64,!llvm.ptr,i1) -> i64
    llvm.call @free(%u) : (!llvm.ptr) -> ()
    %ok_transfer = arith.cmpi eq, %r, %z : i64
    %upldir = arith.andi %upload, %directory : i1
    %mark = arith.andi %ok_transfer, %upldir : i1
    cf.cond_br %mark, ^markers, ^free_prefix(%r : i64)
  ^markers:
    %dirs = llvm.call @oil_s3_empty_dirs(%loc, %bucket, %key) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i64
    cf.br ^free_prefix(%dirs : i64)
  ^free_prefix(%p: i64):
    llvm.call @free(%prefix) : (!llvm.ptr) -> ()
    cf.br ^free_bucket(%p : i64)
  ^free_bucket(%rc: i64):
    llvm.call @free(%bucket) : (!llvm.ptr) -> ()
    llvm.return %rc : i64
  ^fail:
    llvm.return %m1 : i64
  }
