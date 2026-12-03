// Cross-backend transfers acquire a private staging object, complete the
// transfer, then publish it. A move deletes the source only after publication.
  llvm.func @umask(i32) -> i32
  llvm.mlir.global internal constant @oil_transfer_tmp("/tmp/vimlite-transfer\00") : !llvm.array<22 x i8>

  llvm.func internal @oil_transfer_between(%src: i64, %dst: i64, %source_scheme: i64,
                                          %dest_scheme: i64, %move: i1) -> i64 {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %missing = arith.constant -1 : i64
    %cwd = arith.constant -100 : i64
    %slash = arith.constant 47 : i64
    %limit = arith.constant 4096 : i64
    %dir_kind = arith.constant 16384 : i64
    %file_kind = arith.constant 32768 : i64
    %download = arith.constant false
    %upload = arith.constant true
    %local_source = arith.cmpi eq, %source_scheme, %zero : i64
    %local_target = arith.cmpi eq, %dest_scheme, %zero : i64
    %same = llvm.call @cstr_eq(%src, %dst) : (i64,i64) -> i64
    %different = arith.cmpi eq, %same, %zero : i64
    cf.cond_br %different, ^source_kind, ^out(%missing : i64)
  ^source_kind:
    cf.cond_br %local_source, ^stat_source, ^remote_source
  ^stat_source:
    %stat_size = arith.constant 144 : i64
    %storage = llvm.alloca %stat_size x i8 : (i64) -> !llvm.ptr
    %stat = llvm.ptrtoint %storage : !llvm.ptr to i64
    %source_ptr = llvm.inttoptr %src : i64 to !llvm.ptr
    %observed = llvm.call @lstat(%source_ptr, %storage) : (!llvm.ptr,!llvm.ptr) -> i32
    %zero32 = arith.constant 0 : i32
    %inaccessible = arith.cmpi ne, %observed, %zero32 : i32
    cf.cond_br %inaccessible, ^errno, ^upload_source
  ^upload_source:
    %kind = llvm.call @stat_file_kind(%stat) : (i64) -> i64
    %symlink = arith.constant 40960 : i64
    %is_link = arith.cmpi eq, %kind, %symlink : i64
    cf.cond_br %is_link, ^follow_link, ^validate(%kind, %upload : i64,i1)
  ^follow_link:
    %followed = llvm.call @sys_stat(%src, %stat) : (i64,i64) -> i64
    %dangling = arith.cmpi slt, %followed, %zero : i64
    cf.cond_br %dangling, ^out(%followed : i64), ^link_kind
  ^link_kind:
    %referent = llvm.call @stat_file_kind(%stat) : (i64) -> i64
    cf.br ^validate(%referent, %download : i64,i1)
  ^validate(%resolved_kind: i64, %allow_dir: i1):
    %kind_dir = arith.cmpi eq, %resolved_kind, %dir_kind : i64
    %is_dir = arith.andi %kind_dir, %allow_dir : i1
    %is_file = arith.cmpi eq, %resolved_kind, %file_kind : i64
    %ordinary = arith.ori %is_dir, %is_file : i1
    cf.cond_br %ordinary, ^direct_upload, ^out(%missing : i64)
  ^direct_upload:
    %written = llvm.call @oil_transport_transfer(%dst, %src, %upload, %is_dir) : (i64,i64,i1,i1) -> i64
    cf.br ^published(%written : i64)
  ^remote_source:
    %n = llvm.call @strlen(%src) : (i64) -> i64
    %tail = arith.subi %n, %one : i64
    %last = llvm.call @load_byte(%src, %tail) : (i64,i64) -> i64
    %directory = arith.cmpi eq, %last, %slash : i64
    cf.cond_br %local_target, ^trim, ^tmp_prefix
  ^trim:
    %length = llvm.call @oil_fs_trim_len(%dst) : (i64) -> i64
    %nonempty = arith.cmpi ugt, %length, %zero : i64
    %in_bounds = arith.cmpi ult, %length, %limit : i64
    %valid_name = arith.andi %nonempty, %in_bounds : i1
    cf.cond_br %valid_name, ^local_path, ^out(%missing : i64)
  ^local_path:
    %target_mem = llvm.alloca %limit x i8 : (i64) -> !llvm.ptr
    %target = llvm.ptrtoint %target_mem : !llvm.ptr to i64
    %target_copy = llvm.call @memcpy(%target, %dst, %length) : (i64,i64,i64) -> i64
    %target_nul = llvm.call @store_byte(%target, %length, %zero) : (i64,i64,i64) -> i64
    cf.br ^stage(%target_mem, %target : !llvm.ptr,i64)
  ^tmp_prefix:
    %tmp = llvm.mlir.addressof @oil_transfer_tmp : !llvm.ptr
    cf.br ^stage(%tmp, %dst : !llvm.ptr,i64)
  ^stage(%beside: !llvm.ptr, %destination: i64):
    %stage_mem = llvm.alloca %limit x i8 : (i64) -> !llvm.ptr
    %room_for_payload = arith.constant 4088 : i64
    %created = llvm.call @oil_fs_stage(%beside, %stage_mem, %room_for_payload) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %stage_path = llvm.ptrtoint %stage_mem : !llvm.ptr to i64
    %create_failed = arith.cmpi slt, %created, %zero : i64
    cf.cond_br %create_failed, ^out(%created : i64), ^payload_path
  ^payload_path:
    %payload_mem = llvm.alloca %limit x i8 : (i64) -> !llvm.ptr
    %payload = llvm.ptrtoint %payload_mem : !llvm.ptr to i64
    %name_ptr = llvm.mlir.addressof @oil_fs_payload : !llvm.ptr
    %name = llvm.ptrtoint %name_ptr : !llvm.ptr to i64
    %joined = llvm.call @path_join(%payload, %stage_path, %name) : (i64,i64,i64) -> i64
    cf.cond_br %directory, ^stage_directory, ^stage_file
  ^stage_directory:
    %mode_dir = arith.constant 448 : i64
    %mkdir = llvm.call @sys_mkdirat(%cwd, %payload, %mode_dir) : (i64,i64,i64) -> i64
    %mkdir_failed = arith.cmpi slt, %mkdir, %zero : i64
    cf.cond_br %mkdir_failed, ^cleanup(%mkdir : i64), ^fix_dir_mode
  ^fix_dir_mode:
    %chmod_dir = llvm.call @oil_fs_chmod_nofollow(%cwd, %payload, %mode_dir) : (i64,i64,i64) -> i64
    %dir_failed = arith.cmpi slt, %chmod_dir, %zero : i64
    cf.cond_br %dir_failed, ^cleanup(%chmod_dir : i64), ^fetch
  ^stage_file:
    %file_flags = arith.constant 193 : i64
    %mode_file = arith.constant 384 : i64
    %fd = llvm.call @sys_openat(%cwd, %payload, %file_flags, %mode_file) : (i64,i64,i64,i64) -> i64
    %ok_file = arith.cmpi sge, %fd, %zero : i64
    cf.cond_br %ok_file, ^close, ^cleanup(%fd : i64)
  ^close:
    %access = llvm.call @oil_fs_fchmod(%fd, %mode_file) : (i64,i64) -> i64
    %closed = llvm.call @sys_close(%fd) : (i64) -> i64
    %close_status = arith.minsi %access, %closed : i64
    %close_failed = arith.cmpi slt, %close_status, %zero : i64
    cf.cond_br %close_failed, ^cleanup(%close_status : i64), ^fetch
  ^fetch:
    %fetched = llvm.call @oil_transport_transfer(%src, %payload, %download, %directory) : (i64,i64,i1,i1) -> i64
    %fetch_failed = arith.cmpi slt, %fetched, %zero : i64
    cf.cond_br %fetch_failed, ^cleanup(%fetched : i64), ^target_kind
  ^target_kind:
    cf.cond_br %local_target, ^local_publish, ^remote_publish
  ^remote_publish:
    %uploaded = llvm.call @oil_transport_transfer(%destination, %payload, %upload, %directory) : (i64,i64,i1,i1) -> i64
    cf.br ^cleanup(%uploaded : i64)
  ^local_publish:
    cf.cond_br %directory, ^rename, ^file_mode
  ^file_mode:
    %none = arith.constant 0 : i32
    %regular_mode = arith.constant 420 : i32
    %all_bits = arith.constant -1 : i32
    %mask = llvm.call @umask(%none) : (i32) -> i32
    %restored = llvm.call @umask(%mask) : (i32) -> i32
    %allowed = arith.xori %mask, %all_bits : i32
    %permissions = arith.andi %regular_mode, %allowed : i32
    %mode = arith.extui %permissions : i32 to i64
    %chmod = llvm.call @oil_fs_chmod_nofollow(%cwd, %payload, %mode) : (i64,i64,i64) -> i64
    %mode_failed = arith.cmpi slt, %chmod, %zero : i64
    cf.cond_br %mode_failed, ^cleanup(%chmod : i64), ^rename
  ^rename:
    %renamed = llvm.call @sys_renameat2(%cwd, %payload, %cwd, %destination, %one) : (i64,i64,i64,i64,i64) -> i64
    cf.br ^cleanup(%renamed : i64)
  ^cleanup(%status: i64):
    %removed = llvm.call @oil_fs_private_remove(%stage_path) : (i64) -> i64
    %result = arith.minsi %status, %removed : i64
    cf.br ^published(%result : i64)
  ^published(%published_result: i64):
    %success = arith.cmpi eq, %published_result, %zero : i64
    %remove_source = arith.andi %success, %move : i1
    cf.cond_br %remove_source, ^delete_source, ^out(%published_result : i64)
  ^delete_source:
    cf.cond_br %local_source, ^delete_local, ^delete_remote
  ^delete_local:
    %local_status = llvm.call @oil_remove_tree(%src) : (i64) -> i64
    cf.br ^out(%local_status : i64)
  ^delete_remote:
    %rm = llvm.mlir.addressof @s_op_rm : !llvm.ptr
    %verb = llvm.ptrtoint %rm : !llvm.ptr to i64
    %sink = llvm.alloca %one x i64 : (i64) -> !llvm.ptr
    %remote_status = llvm.call @oil_transport(%verb, %src, %zero, %zero, %zero, %zero, %zero, %sink) : (i64,i64,i64,i64,i64,i64,i64,!llvm.ptr) -> i64
    cf.br ^out(%remote_status : i64)
  ^errno:
    %failure = llvm.call @oil_fs_errno() : () -> i64
    cf.br ^out(%failure : i64)
  ^out(%result_code: i64):
    llvm.return %result_code : i64
  }
