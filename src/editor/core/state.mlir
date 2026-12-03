  llvm.func @init_state() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %arena_size = llvm.mlir.constant(262144 : i64) : i64
    %arena = llvm.call @sys_mmap(%arena_size) : (i64) -> i64
    %bad = arith.cmpi slt, %arena, %c0 : i64
    cf.cond_br %bad, ^fail(%arena : i64), ^ready

  ^ready:
    %ap = llvm.mlir.addressof @g_arena : !llvm.ptr
    llvm.store %arena, %ap : i64, !llvm.ptr

    // Arena sub-buffers.
    %path = arith.addi %arena, %c0 : i64
    // The command prompt accepts 4095 bytes plus a NUL; keep status separate.
    %cmd_offset = llvm.mlir.constant(4096 : i64) : i64
    %cmd = arith.addi %arena, %cmd_offset : i64
    %status_offset = llvm.mlir.constant(8192 : i64) : i64
    %status = arith.addi %arena, %status_offset : i64
    %s5 = llvm.mlir.constant(139264 : i64) : i64
    %inbuf = arith.addi %arena, %s5 : i64
    %outcap0 = llvm.mlir.constant(131072 : i64) : i64
    %out = llvm.call @sys_mmap(%outcap0) : (i64) -> i64
    %out_bad = arith.cmpi slt, %out, %c0 : i64
    cf.cond_br %out_bad, ^fail(%out : i64), ^out_ready
  ^out_ready:
    %s6 = llvm.mlir.constant(147456 : i64) : i64
    %term = arith.addi %arena, %s6 : i64
    %s7 = llvm.mlir.constant(147584 : i64) : i64
    %oldterm = arith.addi %arena, %s7 : i64
    %s8 = llvm.mlir.constant(147712 : i64) : i64
    %winsize = arith.addi %arena, %s8 : i64
    %s9 = llvm.mlir.constant(147728 : i64) : i64
    %stat = arith.addi %arena, %s9 : i64
    %s10 = llvm.mlir.constant(148240 : i64) : i64
    %numbuf = arith.addi %arena, %s10 : i64
    %s11 = llvm.mlir.constant(150000 : i64) : i64
    %oilcwd = arith.addi %arena, %s11 : i64
    %s13 = llvm.mlir.constant(165000 : i64) : i64
    %oilstatx = arith.addi %arena, %s13 : i64
    %s14 = llvm.mlir.constant(165256 : i64) : i64
    %oillstat = arith.addi %arena, %s14 : i64
    %s15 = llvm.mlir.constant(165512 : i64) : i64
    %oilname = arith.addi %arena, %s15 : i64
    // The preceding name buffer holds a 1024-byte S3 name plus a NUL.
    %s16 = llvm.mlir.constant(166544 : i64) : i64
    %oilfull = arith.addi %arena, %s16 : i64
    %s17 = llvm.mlir.constant(175000 : i64) : i64
    %oildirbuf = arith.addi %arena, %s17 : i64
    %s18 = llvm.mlir.constant(207000 : i64) : i64
    %oilchmod = arith.addi %arena, %s18 : i64
    %s19 = llvm.mlir.constant(207256 : i64) : i64
    %oiltmp = arith.addi %arena, %s19 : i64
    %s21 = llvm.mlir.constant(211608 : i64) : i64
    %oilpath2 = arith.addi %arena, %s21 : i64

    %pp = llvm.mlir.addressof @g_path : !llvm.ptr
    llvm.store %path, %pp : i64, !llvm.ptr
    %pc = llvm.mlir.addressof @g_cmd : !llvm.ptr
    llvm.store %cmd, %pc : i64, !llvm.ptr
    %ps = llvm.mlir.addressof @g_search : !llvm.ptr
    %czero = llvm.mlir.constant(0 : i64) : i64
    llvm.store %czero, %ps : i64, !llvm.ptr
    %pl = llvm.mlir.addressof @g_last : !llvm.ptr
    llvm.store %czero, %pl : i64, !llvm.ptr
    %pst = llvm.mlir.addressof @g_status : !llvm.ptr
    llvm.store %status, %pst : i64, !llvm.ptr
    %po = llvm.mlir.addressof @g_out : !llvm.ptr
    llvm.store %out, %po : i64, !llvm.ptr
    %pi = llvm.mlir.addressof @g_in : !llvm.ptr
    llvm.store %inbuf, %pi : i64, !llvm.ptr
    %pt = llvm.mlir.addressof @g_term : !llvm.ptr
    llvm.store %term, %pt : i64, !llvm.ptr
    %pot = llvm.mlir.addressof @g_oldterm : !llvm.ptr
    llvm.store %oldterm, %pot : i64, !llvm.ptr
    %pw = llvm.mlir.addressof @g_winsize : !llvm.ptr
    llvm.store %winsize, %pw : i64, !llvm.ptr
    %pstt = llvm.mlir.addressof @g_stat : !llvm.ptr
    llvm.store %stat, %pstt : i64, !llvm.ptr
    %pn = llvm.mlir.addressof @g_numbuf : !llvm.ptr
    llvm.store %numbuf, %pn : i64, !llvm.ptr
    %poc = llvm.mlir.addressof @g_oil_cwd : !llvm.ptr
    llvm.store %oilcwd, %poc : i64, !llvm.ptr
    %pos = llvm.mlir.addressof @g_oil_statx : !llvm.ptr
    llvm.store %oilstatx, %pos : i64, !llvm.ptr
    %pol = llvm.mlir.addressof @g_oil_lstat : !llvm.ptr
    llvm.store %oillstat, %pol : i64, !llvm.ptr
    %pon = llvm.mlir.addressof @g_oil_name : !llvm.ptr
    llvm.store %oilname, %pon : i64, !llvm.ptr
    %pof = llvm.mlir.addressof @g_oil_fullpath : !llvm.ptr
    llvm.store %oilfull, %pof : i64, !llvm.ptr
    %pod = llvm.mlir.addressof @g_oil_dirbuf : !llvm.ptr
    llvm.store %oildirbuf, %pod : i64, !llvm.ptr
    %pcm = llvm.mlir.addressof @g_oil_chmod_buf : !llvm.ptr
    llvm.store %oilchmod, %pcm : i64, !llvm.ptr
    %ptmp = llvm.mlir.addressof @g_oil_tmp : !llvm.ptr
    llvm.store %oiltmp, %ptmp : i64, !llvm.ptr
    %pp2 = llvm.mlir.addressof @g_oil_path2 : !llvm.ptr
    llvm.store %oilpath2, %pp2 : i64, !llvm.ptr

    %outcap = llvm.mlir.addressof @g_out_cap : !llvm.ptr
    %outcapv = llvm.mlir.constant(131072 : i64) : i64
    llvm.store %outcapv, %outcap : i64, !llvm.ptr

    %c4096 = llvm.mlir.constant(4096 : i64) : i64
    %c8192 = llvm.mlir.constant(8192 : i64) : i64
    %lbp = llvm.mlir.addressof @g_lsp_buf : !llvm.ptr
    %lbc = llvm.mlir.addressof @g_lsp_buf_cap : !llvm.ptr
    %r2d = llvm.call @ensure_mapping(%lbp, %lbc, %c8192) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %r2d_bad = arith.cmpi slt, %r2d, %c0 : i64
    cf.cond_br %r2d_bad, ^fail(%r2d : i64), ^r2d_ready
  ^r2d_ready:

    // Terminal integration scratch buffers.
    %tkp = llvm.mlir.addressof @g_key_buf : !llvm.ptr
    %tkc = llvm.mlir.addressof @g_key_buf_cap : !llvm.ptr
    %rtk = llvm.call @ensure_mapping(%tkp, %tkc, %c4096) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %rtk_bad = arith.cmpi slt, %rtk, %c0 : i64
    cf.cond_br %rtk_bad, ^fail(%rtk : i64), ^rtk_ready
  ^rtk_ready:
    %tqp = llvm.mlir.addressof @g_query_buf : !llvm.ptr
    %tqc = llvm.mlir.addressof @g_query_cap : !llvm.ptr
    %rtq = llvm.call @ensure_mapping(%tqp, %tqc, %c4096) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %rtq_bad = arith.cmpi slt, %rtq, %c0 : i64
    cf.cond_br %rtq_bad, ^fail(%rtq : i64), ^rtq_ready
  ^rtq_ready:
    %trp = llvm.mlir.addressof @g_query_raw : !llvm.ptr
    %trc = llvm.mlir.addressof @g_query_raw_cap : !llvm.ptr
    %rtr = llvm.call @ensure_mapping(%trp, %trc, %c8192) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %rtr_bad = arith.cmpi slt, %rtr, %c0 : i64
    cf.cond_br %rtr_bad, ^fail(%rtr : i64), ^rtr_ready
  ^rtr_ready:
    %ttp = llvm.mlir.addressof @g_title_buf : !llvm.ptr
    %ttc = llvm.mlir.addressof @g_title_buf_cap : !llvm.ptr
    %rtt = llvm.call @ensure_mapping(%ttp, %ttc, %c4096) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %rtt_bad = arith.cmpi slt, %rtt, %c0 : i64
    cf.cond_br %rtt_bad, ^fail(%rtt : i64), ^rtt_ready
  ^rtt_ready:
    %csb = llvm.mlir.addressof @g_csi_buf : !llvm.ptr
    %csc = llvm.mlir.addressof @g_csi_cap : !llvm.ptr
    %rcs = llvm.call @ensure_mapping(%csb, %csc, %c4096) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %rcs_bad = arith.cmpi slt, %rcs, %c0 : i64
    cf.cond_br %rcs_bad, ^fail(%rcs : i64), ^rcs_ready
  ^rcs_ready:

    // Oil working storage.
    %oentp = llvm.mlir.addressof @g_oil_orig : !llvm.ptr
    %oentc = llvm.mlir.addressof @g_oil_orig_cap : !llvm.ptr
    %c65536 = llvm.mlir.constant(65536 : i64) : i64
    %r3 = llvm.call @ensure_mapping(%oentp, %oentc, %c65536) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %r3_bad = arith.cmpi slt, %r3, %c0 : i64
    cf.cond_br %r3_bad, ^fail(%r3 : i64), ^r3_ready
  ^r3_ready:
    %onamesp = llvm.mlir.addressof @g_oil_names : !llvm.ptr
    %onamesc = llvm.mlir.addressof @g_oil_names_cap : !llvm.ptr
    %r4 = llvm.call @ensure_mapping(%onamesp, %onamesc, %c65536) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %r4_bad = arith.cmpi slt, %r4, %c0 : i64
    cf.cond_br %r4_bad, ^fail(%r4 : i64), ^r4_ready
  ^r4_ready:
    %odisp = llvm.mlir.addressof @g_oil_display : !llvm.ptr
    %odispc = llvm.mlir.addressof @g_oil_display_cap : !llvm.ptr
    %r5 = llvm.call @ensure_mapping(%odisp, %odispc, %c8192) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %r5_bad = arith.cmpi slt, %r5, %c0 : i64
    cf.cond_br %r5_bad, ^fail(%r5 : i64), ^r5_ready
  ^r5_ready:
    %oorigp = llvm.mlir.addressof @g_oil_line_origin : !llvm.ptr
    %oorigc = llvm.mlir.addressof @g_oil_line_origin_cap : !llvm.ptr
    %r6 = llvm.call @ensure_mapping(%oorigp, %oorigc, %c8192) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %r6_bad = arith.cmpi slt, %r6, %c0 : i64
    cf.cond_br %r6_bad, ^fail(%r6 : i64), ^r6_ready
  ^r6_ready:
    %oprevp = llvm.mlir.addressof @g_oil_preview : !llvm.ptr
    %oprevc = llvm.mlir.addressof @g_oil_preview_cap : !llvm.ptr
    %c262144 = llvm.mlir.constant(262144 : i64) : i64
    %r7 = llvm.call @ensure_mapping(%oprevp, %oprevc, %c262144) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %r7_bad = arith.cmpi slt, %r7, %c0 : i64
    cf.cond_br %r7_bad, ^fail(%r7 : i64), ^r7_ready
  ^r7_ready:
    %omp = llvm.mlir.addressof @g_oil_mem_path : !llvm.ptr
    %ompc = llvm.mlir.addressof @g_oil_mem_path_cap : !llvm.ptr
    %r7d = llvm.call @ensure_mapping(%omp, %ompc, %c8192) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %r7d_bad = arith.cmpi slt, %r7d, %c0 : i64
    cf.cond_br %r7d_bad, ^fail(%r7d : i64), ^r7d_ready
  ^r7d_ready:
    %ctp = llvm.mlir.constant(65536 : i64) : i64
    %oqf = llvm.mlir.addressof @g_qf_paths : !llvm.ptr
    %oqfc = llvm.mlir.addressof @g_qf_paths_cap : !llvm.ptr
    %r7f = llvm.call @ensure_mapping(%oqf, %oqfc, %ctp) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %r7f_bad = arith.cmpi slt, %r7f, %c0 : i64
    cf.cond_br %r7f_bad, ^fail(%r7f : i64), ^r7f_ready
  ^r7f_ready:
    %olc = llvm.mlir.addressof @g_loc_paths : !llvm.ptr
    %olcc = llvm.mlir.addressof @g_loc_paths_cap : !llvm.ptr
    %r7g = llvm.call @ensure_mapping(%olc, %olcc, %ctp) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %r7g_bad = arith.cmpi slt, %r7g, %c0 : i64
    cf.cond_br %r7g_bad, ^fail(%r7g : i64), ^r7g_ready
  ^r7g_ready:
    %ochi = llvm.mlir.addressof @g_oil_chmod_ids : !llvm.ptr
    %ochic = llvm.mlir.addressof @g_oil_chmod_cap : !llvm.ptr
    %cmap = llvm.mlir.constant(8192 : i64) : i64
    %r7h = llvm.call @ensure_mapping(%ochi, %ochic, %cmap) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %r7h_bad = arith.cmpi slt, %r7h, %c0 : i64
    cf.cond_br %r7h_bad, ^fail(%r7h : i64), ^r7h_ready
  ^r7h_ready:
    %ochm = llvm.mlir.addressof @g_oil_chmod_modes : !llvm.ptr
    %ochmc = llvm.mlir.addressof @g_oil_chmod_modes_cap : !llvm.ptr
    %r7i = llvm.call @ensure_mapping(%ochm, %ochmc, %cmap) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %r7i_bad = arith.cmpi slt, %r7i, %c0 : i64
    cf.cond_br %r7i_bad, ^fail(%r7i : i64), ^r7i_ready
  ^r7i_ready:
    %oco = llvm.mlir.addressof @g_clip_out : !llvm.ptr
    %ococ = llvm.mlir.addressof @g_clip_out_cap : !llvm.ptr
    %cco = llvm.mlir.constant(65536 : i64) : i64
    %r7k = llvm.call @ensure_mapping(%oco, %ococ, %cco) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %r7k_bad = arith.cmpi slt, %r7k, %c0 : i64
    cf.cond_br %r7k_bad, ^fail(%r7k : i64), ^r7k_ready
  ^r7k_ready:
    %opa = llvm.mlir.addressof @g_proc_argv : !llvm.ptr
    %opac = llvm.mlir.addressof @g_proc_argv_cap : !llvm.ptr
    %cpa = llvm.mlir.constant(256 : i64) : i64
    %r7l = llvm.call @ensure_mapping(%opa, %opac, %cpa) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %r7l_bad = arith.cmpi slt, %r7l, %c0 : i64
    cf.cond_br %r7l_bad, ^fail(%r7l : i64), ^r7l_ready
  ^r7l_ready:
    %oec = llvm.mlir.addressof @g_ext_cut : !llvm.ptr
    %oecc = llvm.mlir.addressof @g_ext_cut_cap : !llvm.ptr
    %cec = llvm.mlir.constant(8192 : i64) : i64
    %r7m = llvm.call @ensure_mapping(%oec, %oecc, %cec) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %r7m_bad = arith.cmpi slt, %r7m, %c0 : i64
    cf.cond_br %r7m_bad, ^fail(%r7m : i64), ^r7m_ready
  ^r7m_ready:
    %oup = llvm.mlir.addressof @g_uri_path : !llvm.ptr
    %oupc = llvm.mlir.addressof @g_uri_path_cap : !llvm.ptr
    %c4k2 = llvm.mlir.constant(4096 : i64) : i64
    %r7n = llvm.call @ensure_mapping(%oup, %oupc, %c4k2) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %r7n_bad = arith.cmpi slt, %r7n, %c0 : i64
    cf.cond_br %r7n_bad, ^fail(%r7n : i64), ^r7n_ready
  ^r7n_ready:
    %oro = llvm.mlir.addressof @g_remote_out : !llvm.ptr
    %oroc = llvm.mlir.addressof @g_remote_out_cap : !llvm.ptr
    %crb = llvm.mlir.constant(1048576 : i64) : i64
    %r7o = llvm.call @ensure_mapping(%oro, %oroc, %crb) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %r7o_bad = arith.cmpi slt, %r7o, %c0 : i64
    cf.cond_br %r7o_bad, ^fail(%r7o : i64), ^r7o_ready
  ^r7o_ready:
    %otf = llvm.mlir.addressof @g_trash_files_url : !llvm.ptr
    %otfc = llvm.mlir.addressof @g_trash_files_url_cap : !llvm.ptr
    %r7r = llvm.call @ensure_mapping(%otf, %otfc, %c4k2) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %r7r_bad = arith.cmpi slt, %r7r, %c0 : i64
    cf.cond_br %r7r_bad, ^fail(%r7r : i64), ^r7r_ready
  ^r7r_ready:
    %otr = llvm.mlir.addressof @g_trash_return_cwd : !llvm.ptr
    %otrc = llvm.mlir.addressof @g_trash_return_cwd_cap : !llvm.ptr
    %r7s2 = llvm.call @ensure_mapping(%otr, %otrc, %c4k2) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %r7s2_bad = arith.cmpi slt, %r7s2, %c0 : i64
    cf.cond_br %r7s2_bad, ^fail(%r7s2 : i64), ^r7s2_ready
  ^r7s2_ready:
    %ots = llvm.mlir.addressof @g_trash_sources : !llvm.ptr
    %otsc = llvm.mlir.addressof @g_trash_sources_cap : !llvm.ptr
    %ctb = llvm.mlir.constant(8192 : i64) : i64
    %r7t = llvm.call @ensure_mapping(%ots, %otsc, %ctb) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %r7t_bad = arith.cmpi slt, %r7t, %c0 : i64
    cf.cond_br %r7t_bad, ^fail(%r7t : i64), ^r7t_ready
  ^r7t_ready:
    %ota = llvm.mlir.addressof @g_trash_aliases : !llvm.ptr
    %otac = llvm.mlir.addressof @g_trash_aliases_cap : !llvm.ptr
    %r7u = llvm.call @ensure_mapping(%ota, %otac, %ctb) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %r7u_bad = arith.cmpi slt, %r7u, %c0 : i64
    cf.cond_br %r7u_bad, ^fail(%r7u : i64), ^r7u_ready
  ^r7u_ready:
    %oclip = llvm.mlir.addressof @g_oil_clipboard : !llvm.ptr
    %oclipc = llvm.mlir.addressof @g_oil_clipboard_cap : !llvm.ptr
    %r8 = llvm.call @ensure_mapping(%oclip, %oclipc, %c65536) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %r8_bad = arith.cmpi slt, %r8, %c0 : i64
    cf.cond_br %r8_bad, ^fail(%r8 : i64), ^r8_ready
  ^r8_ready:
    %oop = llvm.mlir.addressof @g_oil_ops : !llvm.ptr
    %oopc = llvm.mlir.addressof @g_oil_ops_cap : !llvm.ptr
    %r12 = llvm.call @ensure_mapping(%oop, %oopc, %c8192) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %r12_bad = arith.cmpi slt, %r12, %c0 : i64
    cf.cond_br %r12_bad, ^fail(%r12 : i64), ^r12_ready
  ^r12_ready:
    %opnp = llvm.mlir.addressof @g_oil_plan_names : !llvm.ptr
    %opnc = llvm.mlir.addressof @g_oil_plan_names_cap : !llvm.ptr
    %r13 = llvm.call @ensure_mapping(%opnp, %opnc, %c8192) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %r13_bad = arith.cmpi slt, %r13, %c0 : i64
    cf.cond_br %r13_bad, ^fail(%r13 : i64), ^r13_ready
  ^r13_ready:
    %ousp = llvm.mlir.addressof @g_oil_used : !llvm.ptr
    %ousc = llvm.mlir.addressof @g_oil_used_cap : !llvm.ptr
    %r14 = llvm.call @ensure_mapping(%ousp, %ousc, %c8192) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %r14_bad = arith.cmpi slt, %r14, %c0 : i64
    cf.cond_br %r14_bad, ^fail(%r14 : i64), ^r14_ready
  ^r14_ready:


    // Empty path.
    %pathp = llvm.load %pp : !llvm.ptr -> i64
    %z = llvm.call @store_byte(%pathp, %c0, %c0) : (i64,i64,i64) -> i64

    // Terminal defaults until the first ioctl.
    %rowp = llvm.mlir.addressof @g_rows : !llvm.ptr
    %colp = llvm.mlir.addressof @g_cols : !llvm.ptr
    %c24 = llvm.mlir.constant(24 : i64) : i64
    %c80 = llvm.mlir.constant(80 : i64) : i64
    llvm.store %c24, %rowp : i64, !llvm.ptr
    llvm.store %c80, %colp : i64, !llvm.ptr
    %suboutp = llvm.mlir.addressof @g_sub_out : !llvm.ptr
    %suboutc = llvm.mlir.addressof @g_sub_out_cap : !llvm.ptr
    %subcap = llvm.mlir.constant(8192 : i64) : i64
    %es1 = llvm.call @ensure_mapping(%suboutp, %suboutc, %subcap) : (!llvm.ptr, !llvm.ptr, i64) -> i64
    %es1_bad = arith.cmpi slt, %es1, %c0 : i64
    cf.cond_br %es1_bad, ^fail(%es1 : i64), ^es1_ready
  ^es1_ready:
    %capsp = llvm.mlir.addressof @g_rx_caps : !llvm.ptr
    %capcp = llvm.mlir.addressof @g_rx_caps_cap : !llvm.ptr
    %capbytes = llvm.mlir.constant(256 : i64) : i64
    %es2 = llvm.call @ensure_mapping(%capsp, %capcp, %capbytes) : (!llvm.ptr, !llvm.ptr, i64) -> i64
    %es2_bad = arith.cmpi slt, %es2, %c0 : i64
    cf.cond_br %es2_bad, ^fail(%es2 : i64), ^buffers_ready
  ^buffers_ready:
    %bi = llvm.call @buf_init_system() : () -> i64
    llvm.return %bi : i64
  ^fail(%err: i64):
    llvm.return %err : i64
  }

