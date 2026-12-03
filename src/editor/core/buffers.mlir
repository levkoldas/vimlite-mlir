// ---------------------------------------------------------------------------
// Buffer table, active-buffer swap, and buffer management (Vim buffer model)
// ---------------------------------------------------------------------------
// Each Buffer slot is 896 bytes inside @g_buffers (max 64 buffers).
// Offsets:
//   0:   active              8:   listed             16:  bufnr
//   24:  path storage        32:  path_nonempty      40:  dirty
//   48:  doclen              56:  doc_text           64:  doc_text_cap
//   72:  doc_nl              80:  doc_nl_cap         88:  doc_nl_count
//                            184: history_text
//   192: history_text_cap    200: history_text_len   208: history_cursor
//   216: undo_valid          224: history_nl         232: history_nl_cap
//   240: history_nl_count                            256: redo_valid
//   264: hl_spans            272: hl_count           280: hl_cap
//   288: syntax_dirty        296: folds              304: folds_cap
//   312: fold_count          320: marks              328: diag_active
//   336: diag_line
//   360: is_oil                                     376: oil_file_from_oil
//   384: remote_file_active  392: last_cursor        400: last_rowoff
//   408: last_coloff         416: hl_range_start     424: hl_range_end
//   432: syntax_timed_out    440: lsp_version
// Oil listing metadata (mapping pointers, byte capacities, and counts):
//   448: oil_orig  456: oil_orig_cap  464: oil_count
//   472: oil_names  480: oil_names_cap  488: oil_names_len
//   496: oil_line_origin  504: oil_line_origin_cap  512: oil_line_origin_count
//   520: oil_origin_undo  528: oil_origin_undo_cap  536: oil_origin_undo_count
//   544: history_dirty
//   568: oil_has_parent
//   576: oil_chmod_ids  584: oil_chmod_cap
//   592: oil_chmod_modes  600: oil_chmod_modes_cap  608: oil_chmod_count
//   616: trash_view  624: trash_aggregate
//   632: trash_aliases  640: trash_aliases_cap
//   648: trash_sources  656: trash_sources_cap
//   664: trash_files_url  672: trash_files_url_cap
//   696: trash_return_cwd  704: trash_return_cwd_cap
//   712: ext_srcs  720: ext_srcs_cap
//   728: ext_cut  736: ext_cut_cap  744: ext_count
//   752: oil_return_state    816: oil_return_valid
//   840: oil_copy_paths  848: oil_copy_paths_cap  856: oil_copy_paths_len
//   864: history_folds   872: history_folds_cap   880: history_fold_count
//   888: fold_geometry_changed

  llvm.mlir.global internal constant @m_buffer_limit("Too many buffers") : !llvm.array<16 x i8>

  llvm.func @buf_addr(%idx: i64) -> i64 {
    %stride = llvm.mlir.constant(896 : i64) : i64
    %bp = llvm.mlir.addressof @g_buffers : !llvm.ptr
    %base = llvm.load %bp : !llvm.ptr -> i64
    %off = arith.muli %idx, %stride : i64
    %addr = arith.addi %base, %off : i64
    llvm.return %addr : i64
  }

  llvm.func @buf_get(%idx: i64, %off: i64) -> i64 {
    %base = llvm.call @buf_addr(%idx) : (i64) -> i64
    %a = arith.addi %base, %off : i64
    %v = llvm.call @ld64(%a) : (i64) -> i64
    llvm.return %v : i64
  }

  llvm.func @buf_set(%idx: i64, %off: i64, %val: i64) -> i64 {
    %base = llvm.call @buf_addr(%idx) : (i64) -> i64
    %a = arith.addi %base, %off : i64
    %v = llvm.call @st64(%a, %val) : (i64, i64) -> i64
    llvm.return %v : i64
  }

  llvm.func @buf_save_slot(%idx: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %base = llvm.call @buf_addr(%idx) : (i64) -> i64
    %c24 = llvm.mlir.constant(24 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %c40 = llvm.mlir.constant(40 : i64) : i64
    %c48 = llvm.mlir.constant(48 : i64) : i64
    %c56 = llvm.mlir.constant(56 : i64) : i64
    %c64 = llvm.mlir.constant(64 : i64) : i64
    %c72 = llvm.mlir.constant(72 : i64) : i64
    %c80 = llvm.mlir.constant(80 : i64) : i64
    %c88 = llvm.mlir.constant(88 : i64) : i64
    %c184 = llvm.mlir.constant(184 : i64) : i64
    %c192 = llvm.mlir.constant(192 : i64) : i64
    %c200 = llvm.mlir.constant(200 : i64) : i64
    %c208 = llvm.mlir.constant(208 : i64) : i64
    %c216 = llvm.mlir.constant(216 : i64) : i64
    %c224 = llvm.mlir.constant(224 : i64) : i64
    %c232 = llvm.mlir.constant(232 : i64) : i64
    %c240 = llvm.mlir.constant(240 : i64) : i64
    %c256 = llvm.mlir.constant(256 : i64) : i64
    %c264 = llvm.mlir.constant(264 : i64) : i64
    %c272 = llvm.mlir.constant(272 : i64) : i64
    %c280 = llvm.mlir.constant(280 : i64) : i64
    %c288 = llvm.mlir.constant(288 : i64) : i64
    %c296 = llvm.mlir.constant(296 : i64) : i64
    %c304 = llvm.mlir.constant(304 : i64) : i64
    %c312 = llvm.mlir.constant(312 : i64) : i64
    %c320 = llvm.mlir.constant(320 : i64) : i64
    %c328 = llvm.mlir.constant(328 : i64) : i64
    %c336 = llvm.mlir.constant(336 : i64) : i64
    %c360 = llvm.mlir.constant(360 : i64) : i64
    %c376 = llvm.mlir.constant(376 : i64) : i64
    %c384 = llvm.mlir.constant(384 : i64) : i64
    %c416 = llvm.mlir.constant(416 : i64) : i64
    %c424 = llvm.mlir.constant(424 : i64) : i64
    %c432 = llvm.mlir.constant(432 : i64) : i64
    %c440 = llvm.mlir.constant(440 : i64) : i64
    %c448 = llvm.mlir.constant(448 : i64) : i64
    %c456 = llvm.mlir.constant(456 : i64) : i64
    %c464 = llvm.mlir.constant(464 : i64) : i64
    %c472 = llvm.mlir.constant(472 : i64) : i64
    %c480 = llvm.mlir.constant(480 : i64) : i64
    %c488 = llvm.mlir.constant(488 : i64) : i64
    %c496 = llvm.mlir.constant(496 : i64) : i64
    %c504 = llvm.mlir.constant(504 : i64) : i64
    %c512 = llvm.mlir.constant(512 : i64) : i64
    %c520 = llvm.mlir.constant(520 : i64) : i64
    %c528 = llvm.mlir.constant(528 : i64) : i64
    %c536 = llvm.mlir.constant(536 : i64) : i64
    %c544 = llvm.mlir.constant(544 : i64) : i64
    %c568 = llvm.mlir.constant(568 : i64) : i64
    %c576 = llvm.mlir.constant(576 : i64) : i64
    %c584 = llvm.mlir.constant(584 : i64) : i64
    %c592 = llvm.mlir.constant(592 : i64) : i64
    %c600 = llvm.mlir.constant(600 : i64) : i64
    %c608 = llvm.mlir.constant(608 : i64) : i64
    %c616 = llvm.mlir.constant(616 : i64) : i64
    %c624 = llvm.mlir.constant(624 : i64) : i64
    %c632 = llvm.mlir.constant(632 : i64) : i64
    %c640 = llvm.mlir.constant(640 : i64) : i64
    %c648 = llvm.mlir.constant(648 : i64) : i64
    %c656 = llvm.mlir.constant(656 : i64) : i64
    %c664 = llvm.mlir.constant(664 : i64) : i64
    %c672 = llvm.mlir.constant(672 : i64) : i64
    %c696 = llvm.mlir.constant(696 : i64) : i64
    %c704 = llvm.mlir.constant(704 : i64) : i64
    %c712 = llvm.mlir.constant(712 : i64) : i64
    %c720 = llvm.mlir.constant(720 : i64) : i64
    %c728 = llvm.mlir.constant(728 : i64) : i64
    %c736 = llvm.mlir.constant(736 : i64) : i64
    %c744 = llvm.mlir.constant(744 : i64) : i64
    %c752 = llvm.mlir.constant(752 : i64) : i64
    %c816 = llvm.mlir.constant(816 : i64) : i64
    %c840 = llvm.mlir.constant(840 : i64) : i64
    %c848 = llvm.mlir.constant(848 : i64) : i64
    %c856 = llvm.mlir.constant(856 : i64) : i64

    // Copy path string into buffer's owned path storage
    %dst_path = llvm.call @buf_get(%idx, %c24) : (i64, i64) -> i64
    %pp = llvm.mlir.addressof @g_path : !llvm.ptr
    %src_path = llvm.load %pp : !llvm.ptr -> i64
    %has_dp = arith.cmpi ne, %dst_path, %z : i64
    cf.cond_br %has_dp, ^copypath, ^savefields
  ^copypath:
    %cp1 = llvm.call @copy_cstr(%src_path, %dst_path) : (i64, i64) -> i64
    cf.br ^savefields
  ^savefields:
    %p32 = llvm.mlir.addressof @g_path_nonempty : !llvm.ptr
    %v32 = llvm.load %p32 : !llvm.ptr -> i64
    %s32 = llvm.call @buf_set(%idx, %c32, %v32) : (i64,i64,i64) -> i64
    %p40 = llvm.mlir.addressof @g_dirty : !llvm.ptr
    %v40 = llvm.load %p40 : !llvm.ptr -> i64
    %s40 = llvm.call @buf_set(%idx, %c40, %v40) : (i64,i64,i64) -> i64
    %p48 = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %v48 = llvm.load %p48 : !llvm.ptr -> i64
    %s48 = llvm.call @buf_set(%idx, %c48, %v48) : (i64,i64,i64) -> i64
    %p56 = llvm.mlir.addressof @g_doc_text : !llvm.ptr
    %v56 = llvm.load %p56 : !llvm.ptr -> i64
    %s56 = llvm.call @buf_set(%idx, %c56, %v56) : (i64,i64,i64) -> i64
    %p64 = llvm.mlir.addressof @g_doc_text_cap : !llvm.ptr
    %v64 = llvm.load %p64 : !llvm.ptr -> i64
    %s64 = llvm.call @buf_set(%idx, %c64, %v64) : (i64,i64,i64) -> i64
    %p72 = llvm.mlir.addressof @g_doc_nl : !llvm.ptr
    %v72 = llvm.load %p72 : !llvm.ptr -> i64
    %s72 = llvm.call @buf_set(%idx, %c72, %v72) : (i64,i64,i64) -> i64
    %p80 = llvm.mlir.addressof @g_doc_nl_cap : !llvm.ptr
    %v80 = llvm.load %p80 : !llvm.ptr -> i64
    %s80 = llvm.call @buf_set(%idx, %c80, %v80) : (i64,i64,i64) -> i64
    %p88 = llvm.mlir.addressof @g_doc_nl_count : !llvm.ptr
    %v88 = llvm.load %p88 : !llvm.ptr -> i64
    %s88 = llvm.call @buf_set(%idx, %c88, %v88) : (i64,i64,i64) -> i64
    %p184 = llvm.mlir.addressof @g_history_text : !llvm.ptr
    %v184 = llvm.load %p184 : !llvm.ptr -> i64
    %s184 = llvm.call @buf_set(%idx, %c184, %v184) : (i64,i64,i64) -> i64
    %p192 = llvm.mlir.addressof @g_history_text_cap : !llvm.ptr
    %v192 = llvm.load %p192 : !llvm.ptr -> i64
    %s192 = llvm.call @buf_set(%idx, %c192, %v192) : (i64,i64,i64) -> i64
    %p200 = llvm.mlir.addressof @g_history_text_len : !llvm.ptr
    %v200 = llvm.load %p200 : !llvm.ptr -> i64
    %s200 = llvm.call @buf_set(%idx, %c200, %v200) : (i64,i64,i64) -> i64
    %p208 = llvm.mlir.addressof @g_history_cursor : !llvm.ptr
    %v208 = llvm.load %p208 : !llvm.ptr -> i64
    %s208 = llvm.call @buf_set(%idx, %c208, %v208) : (i64,i64,i64) -> i64
    %p216 = llvm.mlir.addressof @g_undo_valid : !llvm.ptr
    %v216 = llvm.load %p216 : !llvm.ptr -> i64
    %s216 = llvm.call @buf_set(%idx, %c216, %v216) : (i64,i64,i64) -> i64
    %p224 = llvm.mlir.addressof @g_history_nl : !llvm.ptr
    %v224 = llvm.load %p224 : !llvm.ptr -> i64
    %s224 = llvm.call @buf_set(%idx, %c224, %v224) : (i64,i64,i64) -> i64
    %p232 = llvm.mlir.addressof @g_history_nl_cap : !llvm.ptr
    %v232 = llvm.load %p232 : !llvm.ptr -> i64
    %s232 = llvm.call @buf_set(%idx, %c232, %v232) : (i64,i64,i64) -> i64
    %p240 = llvm.mlir.addressof @g_history_nl_count : !llvm.ptr
    %v240 = llvm.load %p240 : !llvm.ptr -> i64
    %s240 = llvm.call @buf_set(%idx, %c240, %v240) : (i64,i64,i64) -> i64
    %p256 = llvm.mlir.addressof @g_redo_valid : !llvm.ptr
    %v256 = llvm.load %p256 : !llvm.ptr -> i64
    %s256 = llvm.call @buf_set(%idx, %c256, %v256) : (i64,i64,i64) -> i64
    %p264 = llvm.mlir.addressof @g_hl_spans : !llvm.ptr
    %v264 = llvm.load %p264 : !llvm.ptr -> i64
    %s264 = llvm.call @buf_set(%idx, %c264, %v264) : (i64,i64,i64) -> i64
    %p272 = llvm.mlir.addressof @g_hl_count : !llvm.ptr
    %v272 = llvm.load %p272 : !llvm.ptr -> i64
    %s272 = llvm.call @buf_set(%idx, %c272, %v272) : (i64,i64,i64) -> i64
    %p280 = llvm.mlir.addressof @g_hl_cap : !llvm.ptr
    %v280 = llvm.load %p280 : !llvm.ptr -> i64
    %s280 = llvm.call @buf_set(%idx, %c280, %v280) : (i64,i64,i64) -> i64
    %p288 = llvm.mlir.addressof @g_syntax_dirty : !llvm.ptr
    %v288 = llvm.load %p288 : !llvm.ptr -> i64
    %s288 = llvm.call @buf_set(%idx, %c288, %v288) : (i64,i64,i64) -> i64
    %p296 = llvm.mlir.addressof @g_folds : !llvm.ptr
    %v296 = llvm.load %p296 : !llvm.ptr -> i64
    %s296 = llvm.call @buf_set(%idx, %c296, %v296) : (i64,i64,i64) -> i64
    %p304 = llvm.mlir.addressof @g_folds_cap : !llvm.ptr
    %v304 = llvm.load %p304 : !llvm.ptr -> i64
    %s304 = llvm.call @buf_set(%idx, %c304, %v304) : (i64,i64,i64) -> i64
    %p312 = llvm.mlir.addressof @g_fold_count : !llvm.ptr
    %v312 = llvm.load %p312 : !llvm.ptr -> i64
    %s312 = llvm.call @buf_set(%idx, %c312, %v312) : (i64,i64,i64) -> i64
    %p320 = llvm.mlir.addressof @g_marks : !llvm.ptr
    %v320 = llvm.load %p320 : !llvm.ptr -> i64
    %s320 = llvm.call @buf_set(%idx, %c320, %v320) : (i64,i64,i64) -> i64
    %p328 = llvm.mlir.addressof @g_diag_active : !llvm.ptr
    %v328 = llvm.load %p328 : !llvm.ptr -> i64
    %s328 = llvm.call @buf_set(%idx, %c328, %v328) : (i64,i64,i64) -> i64
    %p336 = llvm.mlir.addressof @g_diag_line : !llvm.ptr
    %v336 = llvm.load %p336 : !llvm.ptr -> i64
    %s336 = llvm.call @buf_set(%idx, %c336, %v336) : (i64,i64,i64) -> i64
    %p360 = llvm.mlir.addressof @g_oil_active : !llvm.ptr
    %v360 = llvm.load %p360 : !llvm.ptr -> i64
    %s360 = llvm.call @buf_set(%idx, %c360, %v360) : (i64,i64,i64) -> i64
    %p376 = llvm.mlir.addressof @g_oil_file_from_oil : !llvm.ptr
    %v376 = llvm.load %p376 : !llvm.ptr -> i64
    %s376 = llvm.call @buf_set(%idx, %c376, %v376) : (i64,i64,i64) -> i64
    %p384 = llvm.mlir.addressof @g_remote_file_active : !llvm.ptr
    %v384 = llvm.load %p384 : !llvm.ptr -> i64
    %s384 = llvm.call @buf_set(%idx, %c384, %v384) : (i64,i64,i64) -> i64
    %p416 = llvm.mlir.addressof @g_hl_range_start : !llvm.ptr
    %v416 = llvm.load %p416 : !llvm.ptr -> i64
    %s416 = llvm.call @buf_set(%idx, %c416, %v416) : (i64,i64,i64) -> i64
    %p424 = llvm.mlir.addressof @g_hl_range_end : !llvm.ptr
    %v424 = llvm.load %p424 : !llvm.ptr -> i64
    %s424 = llvm.call @buf_set(%idx, %c424, %v424) : (i64,i64,i64) -> i64
    %p432 = llvm.mlir.addressof @g_syntax_timed_out : !llvm.ptr
    %v432 = llvm.load %p432 : !llvm.ptr -> i64
    %s432 = llvm.call @buf_set(%idx, %c432, %v432) : (i64,i64,i64) -> i64
    %p440 = llvm.mlir.addressof @g_lsp_version : !llvm.ptr
    %v440 = llvm.load %p440 : !llvm.ptr -> i64
    %s440 = llvm.call @buf_set(%idx, %c440, %v440) : (i64,i64,i64) -> i64

    // Save the listing mappings without copying their contents.
    %p448 = llvm.mlir.addressof @g_oil_orig : !llvm.ptr
    %v448 = llvm.load %p448 : !llvm.ptr -> i64
    %s448 = llvm.call @buf_set(%idx, %c448, %v448) : (i64,i64,i64) -> i64
    %p456 = llvm.mlir.addressof @g_oil_orig_cap : !llvm.ptr
    %v456 = llvm.load %p456 : !llvm.ptr -> i64
    %s456 = llvm.call @buf_set(%idx, %c456, %v456) : (i64,i64,i64) -> i64
    %p464 = llvm.mlir.addressof @g_oil_count : !llvm.ptr
    %v464 = llvm.load %p464 : !llvm.ptr -> i64
    %s464 = llvm.call @buf_set(%idx, %c464, %v464) : (i64,i64,i64) -> i64
    %p472 = llvm.mlir.addressof @g_oil_names : !llvm.ptr
    %v472 = llvm.load %p472 : !llvm.ptr -> i64
    %s472 = llvm.call @buf_set(%idx, %c472, %v472) : (i64,i64,i64) -> i64
    %p480 = llvm.mlir.addressof @g_oil_names_cap : !llvm.ptr
    %v480 = llvm.load %p480 : !llvm.ptr -> i64
    %s480 = llvm.call @buf_set(%idx, %c480, %v480) : (i64,i64,i64) -> i64
    %p488 = llvm.mlir.addressof @g_oil_names_len : !llvm.ptr
    %v488 = llvm.load %p488 : !llvm.ptr -> i64
    %s488 = llvm.call @buf_set(%idx, %c488, %v488) : (i64,i64,i64) -> i64
    %p496 = llvm.mlir.addressof @g_oil_line_origin : !llvm.ptr
    %v496 = llvm.load %p496 : !llvm.ptr -> i64
    %s496 = llvm.call @buf_set(%idx, %c496, %v496) : (i64,i64,i64) -> i64
    %p504 = llvm.mlir.addressof @g_oil_line_origin_cap : !llvm.ptr
    %v504 = llvm.load %p504 : !llvm.ptr -> i64
    %s504 = llvm.call @buf_set(%idx, %c504, %v504) : (i64,i64,i64) -> i64
    %p512 = llvm.mlir.addressof @g_oil_line_origin_count : !llvm.ptr
    %v512 = llvm.load %p512 : !llvm.ptr -> i64
    %s512 = llvm.call @buf_set(%idx, %c512, %v512) : (i64,i64,i64) -> i64
    %p520 = llvm.mlir.addressof @g_oil_origin_undo : !llvm.ptr
    %v520 = llvm.load %p520 : !llvm.ptr -> i64
    %s520 = llvm.call @buf_set(%idx, %c520, %v520) : (i64,i64,i64) -> i64
    %p528 = llvm.mlir.addressof @g_oil_origin_undo_cap : !llvm.ptr
    %v528 = llvm.load %p528 : !llvm.ptr -> i64
    %s528 = llvm.call @buf_set(%idx, %c528, %v528) : (i64,i64,i64) -> i64
    %p536 = llvm.mlir.addressof @g_oil_origin_undo_count : !llvm.ptr
    %v536 = llvm.load %p536 : !llvm.ptr -> i64
    %s536 = llvm.call @buf_set(%idx, %c536, %v536) : (i64,i64,i64) -> i64
    %p544 = llvm.mlir.addressof @g_history_dirty : !llvm.ptr
    %v544 = llvm.load %p544 : !llvm.ptr -> i64
    %s544 = llvm.call @buf_set(%idx, %c544, %v544) : (i64,i64,i64) -> i64
    %p568 = llvm.mlir.addressof @g_oil_has_parent : !llvm.ptr
    %v568 = llvm.load %p568 : !llvm.ptr -> i64
    %s568 = llvm.call @buf_set(%idx, %c568, %v568) : (i64,i64,i64) -> i64
    %p576 = llvm.mlir.addressof @g_oil_chmod_ids : !llvm.ptr
    %v576 = llvm.load %p576 : !llvm.ptr -> i64
    %s576 = llvm.call @buf_set(%idx, %c576, %v576) : (i64,i64,i64) -> i64
    %p584 = llvm.mlir.addressof @g_oil_chmod_cap : !llvm.ptr
    %v584 = llvm.load %p584 : !llvm.ptr -> i64
    %s584 = llvm.call @buf_set(%idx, %c584, %v584) : (i64,i64,i64) -> i64
    %p592 = llvm.mlir.addressof @g_oil_chmod_modes : !llvm.ptr
    %v592 = llvm.load %p592 : !llvm.ptr -> i64
    %s592 = llvm.call @buf_set(%idx, %c592, %v592) : (i64,i64,i64) -> i64
    %p600 = llvm.mlir.addressof @g_oil_chmod_modes_cap : !llvm.ptr
    %v600 = llvm.load %p600 : !llvm.ptr -> i64
    %s600 = llvm.call @buf_set(%idx, %c600, %v600) : (i64,i64,i64) -> i64
    %p608 = llvm.mlir.addressof @g_oil_chmod_count : !llvm.ptr
    %v608 = llvm.load %p608 : !llvm.ptr -> i64
    %s608 = llvm.call @buf_set(%idx, %c608, %v608) : (i64,i64,i64) -> i64
    %p616 = llvm.mlir.addressof @g_trash_view : !llvm.ptr
    %v616 = llvm.load %p616 : !llvm.ptr -> i64
    %s616 = llvm.call @buf_set(%idx, %c616, %v616) : (i64,i64,i64) -> i64
    %p624 = llvm.mlir.addressof @g_trash_aggregate : !llvm.ptr
    %v624 = llvm.load %p624 : !llvm.ptr -> i64
    %s624 = llvm.call @buf_set(%idx, %c624, %v624) : (i64,i64,i64) -> i64
    %p632 = llvm.mlir.addressof @g_trash_aliases : !llvm.ptr
    %v632 = llvm.load %p632 : !llvm.ptr -> i64
    %s632 = llvm.call @buf_set(%idx, %c632, %v632) : (i64,i64,i64) -> i64
    %p640 = llvm.mlir.addressof @g_trash_aliases_cap : !llvm.ptr
    %v640 = llvm.load %p640 : !llvm.ptr -> i64
    %s640 = llvm.call @buf_set(%idx, %c640, %v640) : (i64,i64,i64) -> i64
    %p648 = llvm.mlir.addressof @g_trash_sources : !llvm.ptr
    %v648 = llvm.load %p648 : !llvm.ptr -> i64
    %s648 = llvm.call @buf_set(%idx, %c648, %v648) : (i64,i64,i64) -> i64
    %p656 = llvm.mlir.addressof @g_trash_sources_cap : !llvm.ptr
    %v656 = llvm.load %p656 : !llvm.ptr -> i64
    %s656 = llvm.call @buf_set(%idx, %c656, %v656) : (i64,i64,i64) -> i64
    %p664 = llvm.mlir.addressof @g_trash_files_url : !llvm.ptr
    %v664 = llvm.load %p664 : !llvm.ptr -> i64
    %s664 = llvm.call @buf_set(%idx, %c664, %v664) : (i64,i64,i64) -> i64
    %p672 = llvm.mlir.addressof @g_trash_files_url_cap : !llvm.ptr
    %v672 = llvm.load %p672 : !llvm.ptr -> i64
    %s672 = llvm.call @buf_set(%idx, %c672, %v672) : (i64,i64,i64) -> i64
    %p696 = llvm.mlir.addressof @g_trash_return_cwd : !llvm.ptr
    %v696 = llvm.load %p696 : !llvm.ptr -> i64
    %s696 = llvm.call @buf_set(%idx, %c696, %v696) : (i64,i64,i64) -> i64
    %p704 = llvm.mlir.addressof @g_trash_return_cwd_cap : !llvm.ptr
    %v704 = llvm.load %p704 : !llvm.ptr -> i64
    %s704 = llvm.call @buf_set(%idx, %c704, %v704) : (i64,i64,i64) -> i64
    %p712 = llvm.mlir.addressof @g_ext_srcs : !llvm.ptr
    %v712 = llvm.load %p712 : !llvm.ptr -> i64
    %s712 = llvm.call @buf_set(%idx, %c712, %v712) : (i64,i64,i64) -> i64
    %p720 = llvm.mlir.addressof @g_ext_srcs_cap : !llvm.ptr
    %v720 = llvm.load %p720 : !llvm.ptr -> i64
    %s720 = llvm.call @buf_set(%idx, %c720, %v720) : (i64,i64,i64) -> i64
    %p728 = llvm.mlir.addressof @g_ext_cut : !llvm.ptr
    %v728 = llvm.load %p728 : !llvm.ptr -> i64
    %s728 = llvm.call @buf_set(%idx, %c728, %v728) : (i64,i64,i64) -> i64
    %p736 = llvm.mlir.addressof @g_ext_cut_cap : !llvm.ptr
    %v736 = llvm.load %p736 : !llvm.ptr -> i64
    %s736 = llvm.call @buf_set(%idx, %c736, %v736) : (i64,i64,i64) -> i64
    %p744 = llvm.mlir.addressof @g_ext_count : !llvm.ptr
    %v744 = llvm.load %p744 : !llvm.ptr -> i64
    %s744 = llvm.call @buf_set(%idx, %c744, %v744) : (i64,i64,i64) -> i64
    %p752 = llvm.mlir.addressof @g_oil_return : !llvm.ptr
    %v752 = llvm.load %p752 : !llvm.ptr -> i64
    %s752 = llvm.call @buf_set(%idx, %c752, %v752) : (i64,i64,i64) -> i64
    %p816 = llvm.mlir.addressof @g_oil_return_valid : !llvm.ptr
    %v816 = llvm.load %p816 : !llvm.ptr -> i64
    %s816 = llvm.call @buf_set(%idx, %c816, %v816) : (i64,i64,i64) -> i64
    %p840 = llvm.mlir.addressof @g_oil_copy_paths : !llvm.ptr
    %v840 = llvm.load %p840 : !llvm.ptr -> i64
    %s840 = llvm.call @buf_set(%idx, %c840, %v840) : (i64,i64,i64) -> i64
    %p848 = llvm.mlir.addressof @g_oil_copy_paths_cap : !llvm.ptr
    %v848 = llvm.load %p848 : !llvm.ptr -> i64
    %s848 = llvm.call @buf_set(%idx, %c848, %v848) : (i64,i64,i64) -> i64
    %p856 = llvm.mlir.addressof @g_oil_copy_paths_len : !llvm.ptr
    %v856 = llvm.load %p856 : !llvm.ptr -> i64
    %s856 = llvm.call @buf_set(%idx, %c856, %v856) : (i64,i64,i64) -> i64
    %c864 = llvm.mlir.constant(864 : i64) : i64
    %c872 = llvm.mlir.constant(872 : i64) : i64
    %c880 = llvm.mlir.constant(880 : i64) : i64
    %c888 = llvm.mlir.constant(888 : i64) : i64
    %p864 = llvm.mlir.addressof @g_history_folds : !llvm.ptr
    %p872 = llvm.mlir.addressof @g_history_folds_cap : !llvm.ptr
    %p880 = llvm.mlir.addressof @g_history_fold_count : !llvm.ptr
    %p888 = llvm.mlir.addressof @g_fold_geometry_changed : !llvm.ptr
    %v864 = llvm.load %p864 : !llvm.ptr -> i64
    %v872 = llvm.load %p872 : !llvm.ptr -> i64
    %v880 = llvm.load %p880 : !llvm.ptr -> i64
    %v888 = llvm.load %p888 : !llvm.ptr -> i64
    %s864 = llvm.call @buf_set(%idx, %c864, %v864) : (i64,i64,i64) -> i64
    %s872 = llvm.call @buf_set(%idx, %c872, %v872) : (i64,i64,i64) -> i64
    %s880 = llvm.call @buf_set(%idx, %c880, %v880) : (i64,i64,i64) -> i64
    %s888 = llvm.call @buf_set(%idx, %c888, %v888) : (i64,i64,i64) -> i64

    // The second page of the owned path mapping preserves the Oil cwd.
    // A buffer switch must not allocate memory to save its current state.
    %oil_context = arith.ori %v360, %v376 : i64
    %has_context = arith.cmpi ne, %oil_context, %z : i64
    cf.cond_br %has_context, ^saveoil, ^done
  ^saveoil:
    %page = llvm.mlir.constant(4096 : i64) : i64
    %dcwd = arith.addi %dst_path, %page : i64
    %ocp = llvm.mlir.addressof @g_oil_cwd : !llvm.ptr
    %sc = llvm.load %ocp : !llvm.ptr -> i64
    %cp2 = llvm.call @copy_cstr(%sc, %dcwd) : (i64, i64) -> i64
    cf.br ^done
  ^done:
    llvm.return %z : i64
  }

  llvm.func @buf_save_active() -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %cbp = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %cb = llvm.load %cbp : !llvm.ptr -> i64
    %valid = arith.cmpi sge, %cb, %z : i64
    cf.cond_br %valid, ^do, ^out
  ^do:
    // Only the actual active view may update the buffer's fallback position.
    %c392 = llvm.mlir.constant(392 : i64) : i64
    %c400 = llvm.mlir.constant(400 : i64) : i64
    %c408 = llvm.mlir.constant(408 : i64) : i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %s_cur = llvm.call @buf_set(%cb, %c392, %cur) : (i64, i64, i64) -> i64
    %rop = llvm.mlir.addressof @g_rowoff : !llvm.ptr
    %ro = llvm.load %rop : !llvm.ptr -> i64
    %s_ro = llvm.call @buf_set(%cb, %c400, %ro) : (i64, i64, i64) -> i64
    %cop = llvm.mlir.addressof @g_coloff : !llvm.ptr
    %co = llvm.load %cop : !llvm.ptr -> i64
    %s_co = llvm.call @buf_set(%cb, %c408, %co) : (i64, i64, i64) -> i64
    %r = llvm.call @buf_save_slot(%cb) : (i64) -> i64
    cf.br ^out
  ^out:
    llvm.return %z : i64
  }

  llvm.func @buf_load_slot(%idx: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %c24 = llvm.mlir.constant(24 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %c40 = llvm.mlir.constant(40 : i64) : i64
    %c48 = llvm.mlir.constant(48 : i64) : i64
    %c56 = llvm.mlir.constant(56 : i64) : i64
    %c64 = llvm.mlir.constant(64 : i64) : i64
    %c72 = llvm.mlir.constant(72 : i64) : i64
    %c80 = llvm.mlir.constant(80 : i64) : i64
    %c88 = llvm.mlir.constant(88 : i64) : i64
    %c184 = llvm.mlir.constant(184 : i64) : i64
    %c192 = llvm.mlir.constant(192 : i64) : i64
    %c200 = llvm.mlir.constant(200 : i64) : i64
    %c208 = llvm.mlir.constant(208 : i64) : i64
    %c216 = llvm.mlir.addressof @g_undo_valid : !llvm.ptr
    %k216 = llvm.mlir.constant(216 : i64) : i64
    %c224 = llvm.mlir.constant(224 : i64) : i64
    %c232 = llvm.mlir.constant(232 : i64) : i64
    %c240 = llvm.mlir.constant(240 : i64) : i64
    %c256 = llvm.mlir.constant(256 : i64) : i64
    %c264 = llvm.mlir.constant(264 : i64) : i64
    %c272 = llvm.mlir.constant(272 : i64) : i64
    %c280 = llvm.mlir.constant(280 : i64) : i64
    %c288 = llvm.mlir.constant(288 : i64) : i64
    %c296 = llvm.mlir.constant(296 : i64) : i64
    %c304 = llvm.mlir.constant(304 : i64) : i64
    %c312 = llvm.mlir.constant(312 : i64) : i64
    %c320 = llvm.mlir.constant(320 : i64) : i64
    %c328 = llvm.mlir.constant(328 : i64) : i64
    %c336 = llvm.mlir.constant(336 : i64) : i64
    %c360 = llvm.mlir.constant(360 : i64) : i64
    %c376 = llvm.mlir.constant(376 : i64) : i64
    %c384 = llvm.mlir.constant(384 : i64) : i64
    %c416 = llvm.mlir.constant(416 : i64) : i64
    %c424 = llvm.mlir.constant(424 : i64) : i64
    %c432 = llvm.mlir.constant(432 : i64) : i64
    %c440 = llvm.mlir.constant(440 : i64) : i64
    %c448 = llvm.mlir.constant(448 : i64) : i64
    %c456 = llvm.mlir.constant(456 : i64) : i64
    %c464 = llvm.mlir.constant(464 : i64) : i64
    %c472 = llvm.mlir.constant(472 : i64) : i64
    %c480 = llvm.mlir.constant(480 : i64) : i64
    %c488 = llvm.mlir.constant(488 : i64) : i64
    %c496 = llvm.mlir.constant(496 : i64) : i64
    %c504 = llvm.mlir.constant(504 : i64) : i64
    %c512 = llvm.mlir.constant(512 : i64) : i64
    %c520 = llvm.mlir.constant(520 : i64) : i64
    %c528 = llvm.mlir.constant(528 : i64) : i64
    %c536 = llvm.mlir.constant(536 : i64) : i64
    %c544 = llvm.mlir.constant(544 : i64) : i64
    %c568 = llvm.mlir.constant(568 : i64) : i64
    %c576 = llvm.mlir.constant(576 : i64) : i64
    %c584 = llvm.mlir.constant(584 : i64) : i64
    %c592 = llvm.mlir.constant(592 : i64) : i64
    %c600 = llvm.mlir.constant(600 : i64) : i64
    %c608 = llvm.mlir.constant(608 : i64) : i64
    %c616 = llvm.mlir.constant(616 : i64) : i64
    %c624 = llvm.mlir.constant(624 : i64) : i64
    %c632 = llvm.mlir.constant(632 : i64) : i64
    %c640 = llvm.mlir.constant(640 : i64) : i64
    %c648 = llvm.mlir.constant(648 : i64) : i64
    %c656 = llvm.mlir.constant(656 : i64) : i64
    %c664 = llvm.mlir.constant(664 : i64) : i64
    %c672 = llvm.mlir.constant(672 : i64) : i64
    %c696 = llvm.mlir.constant(696 : i64) : i64
    %c704 = llvm.mlir.constant(704 : i64) : i64
    %c712 = llvm.mlir.constant(712 : i64) : i64
    %c720 = llvm.mlir.constant(720 : i64) : i64
    %c728 = llvm.mlir.constant(728 : i64) : i64
    %c736 = llvm.mlir.constant(736 : i64) : i64
    %c744 = llvm.mlir.constant(744 : i64) : i64
    %c752 = llvm.mlir.constant(752 : i64) : i64
    %c816 = llvm.mlir.constant(816 : i64) : i64
    %c840 = llvm.mlir.constant(840 : i64) : i64
    %c848 = llvm.mlir.constant(848 : i64) : i64
    %c856 = llvm.mlir.constant(856 : i64) : i64

    %cbp = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    llvm.store %idx, %cbp : i64, !llvm.ptr

    %src_path = llvm.call @buf_get(%idx, %c24) : (i64, i64) -> i64
    %pp = llvm.mlir.addressof @g_path : !llvm.ptr
    %dst_path = llvm.load %pp : !llvm.ptr -> i64
    %has_sp = arith.cmpi ne, %src_path, %z : i64
    cf.cond_br %has_sp, ^copypath, ^clearpath
  ^copypath:
    %cp1 = llvm.call @copy_cstr(%src_path, %dst_path) : (i64, i64) -> i64
    cf.br ^loadfields
  ^clearpath:
    %stz = llvm.call @store_byte(%dst_path, %z, %z) : (i64, i64, i64) -> i64
    cf.br ^loadfields
  ^loadfields:
    %v32 = llvm.call @buf_get(%idx, %c32) : (i64, i64) -> i64
    %p32 = llvm.mlir.addressof @g_path_nonempty : !llvm.ptr
    llvm.store %v32, %p32 : i64, !llvm.ptr
    %v40 = llvm.call @buf_get(%idx, %c40) : (i64, i64) -> i64
    %p40 = llvm.mlir.addressof @g_dirty : !llvm.ptr
    llvm.store %v40, %p40 : i64, !llvm.ptr
    %v48 = llvm.call @buf_get(%idx, %c48) : (i64, i64) -> i64
    %p48 = llvm.mlir.addressof @g_doclen : !llvm.ptr
    llvm.store %v48, %p48 : i64, !llvm.ptr
    %v56 = llvm.call @buf_get(%idx, %c56) : (i64, i64) -> i64
    %p56 = llvm.mlir.addressof @g_doc_text : !llvm.ptr
    llvm.store %v56, %p56 : i64, !llvm.ptr
    %v64 = llvm.call @buf_get(%idx, %c64) : (i64, i64) -> i64
    %p64 = llvm.mlir.addressof @g_doc_text_cap : !llvm.ptr
    llvm.store %v64, %p64 : i64, !llvm.ptr
    %v72 = llvm.call @buf_get(%idx, %c72) : (i64, i64) -> i64
    %p72 = llvm.mlir.addressof @g_doc_nl : !llvm.ptr
    llvm.store %v72, %p72 : i64, !llvm.ptr
    %v80 = llvm.call @buf_get(%idx, %c80) : (i64, i64) -> i64
    %p80 = llvm.mlir.addressof @g_doc_nl_cap : !llvm.ptr
    llvm.store %v80, %p80 : i64, !llvm.ptr
    %v88 = llvm.call @buf_get(%idx, %c88) : (i64, i64) -> i64
    %p88 = llvm.mlir.addressof @g_doc_nl_count : !llvm.ptr
    llvm.store %v88, %p88 : i64, !llvm.ptr
    %v184 = llvm.call @buf_get(%idx, %c184) : (i64, i64) -> i64
    %p184 = llvm.mlir.addressof @g_history_text : !llvm.ptr
    llvm.store %v184, %p184 : i64, !llvm.ptr
    %v192 = llvm.call @buf_get(%idx, %c192) : (i64, i64) -> i64
    %p192 = llvm.mlir.addressof @g_history_text_cap : !llvm.ptr
    llvm.store %v192, %p192 : i64, !llvm.ptr
    %v200 = llvm.call @buf_get(%idx, %c200) : (i64, i64) -> i64
    %p200 = llvm.mlir.addressof @g_history_text_len : !llvm.ptr
    llvm.store %v200, %p200 : i64, !llvm.ptr
    %v208 = llvm.call @buf_get(%idx, %c208) : (i64, i64) -> i64
    %p208 = llvm.mlir.addressof @g_history_cursor : !llvm.ptr
    llvm.store %v208, %p208 : i64, !llvm.ptr
    %v216 = llvm.call @buf_get(%idx, %k216) : (i64, i64) -> i64
    llvm.store %v216, %c216 : i64, !llvm.ptr
    %v224 = llvm.call @buf_get(%idx, %c224) : (i64, i64) -> i64
    %p224 = llvm.mlir.addressof @g_history_nl : !llvm.ptr
    llvm.store %v224, %p224 : i64, !llvm.ptr
    %v232 = llvm.call @buf_get(%idx, %c232) : (i64, i64) -> i64
    %p232 = llvm.mlir.addressof @g_history_nl_cap : !llvm.ptr
    llvm.store %v232, %p232 : i64, !llvm.ptr
    %v240 = llvm.call @buf_get(%idx, %c240) : (i64, i64) -> i64
    %p240 = llvm.mlir.addressof @g_history_nl_count : !llvm.ptr
    llvm.store %v240, %p240 : i64, !llvm.ptr
    %v256 = llvm.call @buf_get(%idx, %c256) : (i64, i64) -> i64
    %p256 = llvm.mlir.addressof @g_redo_valid : !llvm.ptr
    llvm.store %v256, %p256 : i64, !llvm.ptr
    %v264 = llvm.call @buf_get(%idx, %c264) : (i64, i64) -> i64
    %p264 = llvm.mlir.addressof @g_hl_spans : !llvm.ptr
    llvm.store %v264, %p264 : i64, !llvm.ptr
    %v272 = llvm.call @buf_get(%idx, %c272) : (i64, i64) -> i64
    %p272 = llvm.mlir.addressof @g_hl_count : !llvm.ptr
    llvm.store %v272, %p272 : i64, !llvm.ptr
    %v280 = llvm.call @buf_get(%idx, %c280) : (i64, i64) -> i64
    %p280 = llvm.mlir.addressof @g_hl_cap : !llvm.ptr
    llvm.store %v280, %p280 : i64, !llvm.ptr
    %v288 = llvm.call @buf_get(%idx, %c288) : (i64, i64) -> i64
    %p288 = llvm.mlir.addressof @g_syntax_dirty : !llvm.ptr
    llvm.store %v288, %p288 : i64, !llvm.ptr
    %v296 = llvm.call @buf_get(%idx, %c296) : (i64, i64) -> i64
    %p296 = llvm.mlir.addressof @g_folds : !llvm.ptr
    llvm.store %v296, %p296 : i64, !llvm.ptr
    %v304 = llvm.call @buf_get(%idx, %c304) : (i64, i64) -> i64
    %p304 = llvm.mlir.addressof @g_folds_cap : !llvm.ptr
    llvm.store %v304, %p304 : i64, !llvm.ptr
    %v312 = llvm.call @buf_get(%idx, %c312) : (i64, i64) -> i64
    %p312 = llvm.mlir.addressof @g_fold_count : !llvm.ptr
    llvm.store %v312, %p312 : i64, !llvm.ptr
    %v320 = llvm.call @buf_get(%idx, %c320) : (i64, i64) -> i64
    %p320 = llvm.mlir.addressof @g_marks : !llvm.ptr
    llvm.store %v320, %p320 : i64, !llvm.ptr
    %v328 = llvm.call @buf_get(%idx, %c328) : (i64, i64) -> i64
    %p328 = llvm.mlir.addressof @g_diag_active : !llvm.ptr
    llvm.store %v328, %p328 : i64, !llvm.ptr
    %v336 = llvm.call @buf_get(%idx, %c336) : (i64, i64) -> i64
    %p336 = llvm.mlir.addressof @g_diag_line : !llvm.ptr
    llvm.store %v336, %p336 : i64, !llvm.ptr
    %v360 = llvm.call @buf_get(%idx, %c360) : (i64, i64) -> i64
    %p360 = llvm.mlir.addressof @g_oil_active : !llvm.ptr
    llvm.store %v360, %p360 : i64, !llvm.ptr
    %v376 = llvm.call @buf_get(%idx, %c376) : (i64, i64) -> i64
    %p376 = llvm.mlir.addressof @g_oil_file_from_oil : !llvm.ptr
    llvm.store %v376, %p376 : i64, !llvm.ptr
    %v384 = llvm.call @buf_get(%idx, %c384) : (i64, i64) -> i64
    %p384 = llvm.mlir.addressof @g_remote_file_active : !llvm.ptr
    llvm.store %v384, %p384 : i64, !llvm.ptr
    %v416 = llvm.call @buf_get(%idx, %c416) : (i64, i64) -> i64
    %p416 = llvm.mlir.addressof @g_hl_range_start : !llvm.ptr
    llvm.store %v416, %p416 : i64, !llvm.ptr
    %v424 = llvm.call @buf_get(%idx, %c424) : (i64, i64) -> i64
    %p424 = llvm.mlir.addressof @g_hl_range_end : !llvm.ptr
    llvm.store %v424, %p424 : i64, !llvm.ptr
    %v432 = llvm.call @buf_get(%idx, %c432) : (i64, i64) -> i64
    %p432 = llvm.mlir.addressof @g_syntax_timed_out : !llvm.ptr
    llvm.store %v432, %p432 : i64, !llvm.ptr
    %v440 = llvm.call @buf_get(%idx, %c440) : (i64, i64) -> i64
    %p440 = llvm.mlir.addressof @g_lsp_version : !llvm.ptr
    llvm.store %v440, %p440 : i64, !llvm.ptr

    // Swapping the mapping pointers also restores the listing's edit history.
    %v448 = llvm.call @buf_get(%idx, %c448) : (i64, i64) -> i64
    %p448 = llvm.mlir.addressof @g_oil_orig : !llvm.ptr
    llvm.store %v448, %p448 : i64, !llvm.ptr
    %v456 = llvm.call @buf_get(%idx, %c456) : (i64, i64) -> i64
    %p456 = llvm.mlir.addressof @g_oil_orig_cap : !llvm.ptr
    llvm.store %v456, %p456 : i64, !llvm.ptr
    %v464 = llvm.call @buf_get(%idx, %c464) : (i64, i64) -> i64
    %p464 = llvm.mlir.addressof @g_oil_count : !llvm.ptr
    llvm.store %v464, %p464 : i64, !llvm.ptr
    %v472 = llvm.call @buf_get(%idx, %c472) : (i64, i64) -> i64
    %p472 = llvm.mlir.addressof @g_oil_names : !llvm.ptr
    llvm.store %v472, %p472 : i64, !llvm.ptr
    %v480 = llvm.call @buf_get(%idx, %c480) : (i64, i64) -> i64
    %p480 = llvm.mlir.addressof @g_oil_names_cap : !llvm.ptr
    llvm.store %v480, %p480 : i64, !llvm.ptr
    %v488 = llvm.call @buf_get(%idx, %c488) : (i64, i64) -> i64
    %p488 = llvm.mlir.addressof @g_oil_names_len : !llvm.ptr
    llvm.store %v488, %p488 : i64, !llvm.ptr
    %v496 = llvm.call @buf_get(%idx, %c496) : (i64, i64) -> i64
    %p496 = llvm.mlir.addressof @g_oil_line_origin : !llvm.ptr
    llvm.store %v496, %p496 : i64, !llvm.ptr
    %v504 = llvm.call @buf_get(%idx, %c504) : (i64, i64) -> i64
    %p504 = llvm.mlir.addressof @g_oil_line_origin_cap : !llvm.ptr
    llvm.store %v504, %p504 : i64, !llvm.ptr
    %v512 = llvm.call @buf_get(%idx, %c512) : (i64, i64) -> i64
    %p512 = llvm.mlir.addressof @g_oil_line_origin_count : !llvm.ptr
    llvm.store %v512, %p512 : i64, !llvm.ptr
    %v520 = llvm.call @buf_get(%idx, %c520) : (i64, i64) -> i64
    %p520 = llvm.mlir.addressof @g_oil_origin_undo : !llvm.ptr
    llvm.store %v520, %p520 : i64, !llvm.ptr
    %v528 = llvm.call @buf_get(%idx, %c528) : (i64, i64) -> i64
    %p528 = llvm.mlir.addressof @g_oil_origin_undo_cap : !llvm.ptr
    llvm.store %v528, %p528 : i64, !llvm.ptr
    %v536 = llvm.call @buf_get(%idx, %c536) : (i64, i64) -> i64
    %p536 = llvm.mlir.addressof @g_oil_origin_undo_count : !llvm.ptr
    llvm.store %v536, %p536 : i64, !llvm.ptr
    %v544 = llvm.call @buf_get(%idx, %c544) : (i64, i64) -> i64
    %p544 = llvm.mlir.addressof @g_history_dirty : !llvm.ptr
    llvm.store %v544, %p544 : i64, !llvm.ptr
    %v568 = llvm.call @buf_get(%idx, %c568) : (i64, i64) -> i64
    %p568 = llvm.mlir.addressof @g_oil_has_parent : !llvm.ptr
    llvm.store %v568, %p568 : i64, !llvm.ptr
    %v576 = llvm.call @buf_get(%idx, %c576) : (i64, i64) -> i64
    %p576 = llvm.mlir.addressof @g_oil_chmod_ids : !llvm.ptr
    llvm.store %v576, %p576 : i64, !llvm.ptr
    %v584 = llvm.call @buf_get(%idx, %c584) : (i64, i64) -> i64
    %p584 = llvm.mlir.addressof @g_oil_chmod_cap : !llvm.ptr
    llvm.store %v584, %p584 : i64, !llvm.ptr
    %v592 = llvm.call @buf_get(%idx, %c592) : (i64, i64) -> i64
    %p592 = llvm.mlir.addressof @g_oil_chmod_modes : !llvm.ptr
    llvm.store %v592, %p592 : i64, !llvm.ptr
    %v600 = llvm.call @buf_get(%idx, %c600) : (i64, i64) -> i64
    %p600 = llvm.mlir.addressof @g_oil_chmod_modes_cap : !llvm.ptr
    llvm.store %v600, %p600 : i64, !llvm.ptr
    %v608 = llvm.call @buf_get(%idx, %c608) : (i64, i64) -> i64
    %p608 = llvm.mlir.addressof @g_oil_chmod_count : !llvm.ptr
    llvm.store %v608, %p608 : i64, !llvm.ptr
    %v616 = llvm.call @buf_get(%idx, %c616) : (i64, i64) -> i64
    %p616 = llvm.mlir.addressof @g_trash_view : !llvm.ptr
    llvm.store %v616, %p616 : i64, !llvm.ptr
    %v624 = llvm.call @buf_get(%idx, %c624) : (i64, i64) -> i64
    %p624 = llvm.mlir.addressof @g_trash_aggregate : !llvm.ptr
    llvm.store %v624, %p624 : i64, !llvm.ptr
    %v632 = llvm.call @buf_get(%idx, %c632) : (i64, i64) -> i64
    %p632 = llvm.mlir.addressof @g_trash_aliases : !llvm.ptr
    llvm.store %v632, %p632 : i64, !llvm.ptr
    %v640 = llvm.call @buf_get(%idx, %c640) : (i64, i64) -> i64
    %p640 = llvm.mlir.addressof @g_trash_aliases_cap : !llvm.ptr
    llvm.store %v640, %p640 : i64, !llvm.ptr
    %v648 = llvm.call @buf_get(%idx, %c648) : (i64, i64) -> i64
    %p648 = llvm.mlir.addressof @g_trash_sources : !llvm.ptr
    llvm.store %v648, %p648 : i64, !llvm.ptr
    %v656 = llvm.call @buf_get(%idx, %c656) : (i64, i64) -> i64
    %p656 = llvm.mlir.addressof @g_trash_sources_cap : !llvm.ptr
    llvm.store %v656, %p656 : i64, !llvm.ptr
    %v664 = llvm.call @buf_get(%idx, %c664) : (i64, i64) -> i64
    %p664 = llvm.mlir.addressof @g_trash_files_url : !llvm.ptr
    llvm.store %v664, %p664 : i64, !llvm.ptr
    %v672 = llvm.call @buf_get(%idx, %c672) : (i64, i64) -> i64
    %p672 = llvm.mlir.addressof @g_trash_files_url_cap : !llvm.ptr
    llvm.store %v672, %p672 : i64, !llvm.ptr
    %v696 = llvm.call @buf_get(%idx, %c696) : (i64, i64) -> i64
    %p696 = llvm.mlir.addressof @g_trash_return_cwd : !llvm.ptr
    llvm.store %v696, %p696 : i64, !llvm.ptr
    %v704 = llvm.call @buf_get(%idx, %c704) : (i64, i64) -> i64
    %p704 = llvm.mlir.addressof @g_trash_return_cwd_cap : !llvm.ptr
    llvm.store %v704, %p704 : i64, !llvm.ptr
    %v712 = llvm.call @buf_get(%idx, %c712) : (i64, i64) -> i64
    %p712 = llvm.mlir.addressof @g_ext_srcs : !llvm.ptr
    llvm.store %v712, %p712 : i64, !llvm.ptr
    %v720 = llvm.call @buf_get(%idx, %c720) : (i64, i64) -> i64
    %p720 = llvm.mlir.addressof @g_ext_srcs_cap : !llvm.ptr
    llvm.store %v720, %p720 : i64, !llvm.ptr
    %v728 = llvm.call @buf_get(%idx, %c728) : (i64, i64) -> i64
    %p728 = llvm.mlir.addressof @g_ext_cut : !llvm.ptr
    llvm.store %v728, %p728 : i64, !llvm.ptr
    %v736 = llvm.call @buf_get(%idx, %c736) : (i64, i64) -> i64
    %p736 = llvm.mlir.addressof @g_ext_cut_cap : !llvm.ptr
    llvm.store %v736, %p736 : i64, !llvm.ptr
    %v744 = llvm.call @buf_get(%idx, %c744) : (i64, i64) -> i64
    %p744 = llvm.mlir.addressof @g_ext_count : !llvm.ptr
    llvm.store %v744, %p744 : i64, !llvm.ptr
    %v752 = llvm.call @buf_get(%idx, %c752) : (i64, i64) -> i64
    %p752 = llvm.mlir.addressof @g_oil_return : !llvm.ptr
    llvm.store %v752, %p752 : i64, !llvm.ptr
    %v816 = llvm.call @buf_get(%idx, %c816) : (i64, i64) -> i64
    %p816 = llvm.mlir.addressof @g_oil_return_valid : !llvm.ptr
    llvm.store %v816, %p816 : i64, !llvm.ptr
    %v840 = llvm.call @buf_get(%idx, %c840) : (i64, i64) -> i64
    %p840 = llvm.mlir.addressof @g_oil_copy_paths : !llvm.ptr
    llvm.store %v840, %p840 : i64, !llvm.ptr
    %v848 = llvm.call @buf_get(%idx, %c848) : (i64, i64) -> i64
    %p848 = llvm.mlir.addressof @g_oil_copy_paths_cap : !llvm.ptr
    llvm.store %v848, %p848 : i64, !llvm.ptr
    %v856 = llvm.call @buf_get(%idx, %c856) : (i64, i64) -> i64
    %p856 = llvm.mlir.addressof @g_oil_copy_paths_len : !llvm.ptr
    llvm.store %v856, %p856 : i64, !llvm.ptr
    %c864 = llvm.mlir.constant(864 : i64) : i64
    %c872 = llvm.mlir.constant(872 : i64) : i64
    %c880 = llvm.mlir.constant(880 : i64) : i64
    %c888 = llvm.mlir.constant(888 : i64) : i64
    %v864 = llvm.call @buf_get(%idx, %c864) : (i64, i64) -> i64
    %v872 = llvm.call @buf_get(%idx, %c872) : (i64, i64) -> i64
    %v880 = llvm.call @buf_get(%idx, %c880) : (i64, i64) -> i64
    %v888 = llvm.call @buf_get(%idx, %c888) : (i64, i64) -> i64
    %p864 = llvm.mlir.addressof @g_history_folds : !llvm.ptr
    %p872 = llvm.mlir.addressof @g_history_folds_cap : !llvm.ptr
    %p880 = llvm.mlir.addressof @g_history_fold_count : !llvm.ptr
    %p888 = llvm.mlir.addressof @g_fold_geometry_changed : !llvm.ptr
    llvm.store %v864, %p864 : i64, !llvm.ptr
    llvm.store %v872, %p872 : i64, !llvm.ptr
    llvm.store %v880, %p880 : i64, !llvm.ptr
    llvm.store %v888, %p888 : i64, !llvm.ptr

    %iv = llvm.call @col_cache_invalidate() : () -> i64
    %oil_context = arith.ori %v360, %v376 : i64
    %has_context = arith.cmpi ne, %oil_context, %z : i64
    cf.cond_br %has_context, ^loadoil, ^done
  ^loadoil:
    %page = llvm.mlir.constant(4096 : i64) : i64
    %src_cwd = arith.addi %src_path, %page : i64
    %ocp = llvm.mlir.addressof @g_oil_cwd : !llvm.ptr
    %dc = llvm.load %ocp : !llvm.ptr -> i64
    %cp2 = llvm.call @copy_cstr(%src_cwd, %dc) : (i64, i64) -> i64
    cf.br ^done
  ^done:
    llvm.return %z : i64
  }

  llvm.func internal @buf_unmap(%addr: i64, %len: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %present = arith.cmpi ne, %addr, %z : i64
    cf.cond_br %present, ^unmap, ^out(%z : i64)
  ^unmap:
    %nr = llvm.mlir.constant(11 : i64) : i64
    %r = vl.syscall %nr(%addr, %len) : i64
    cf.br ^out(%r : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  // Release the owned mappings of a detached slot, then clear the slot.
  llvm.func @buf_dispose(%idx: i64) -> i64 {
    llvm.call @syntax_forget_buffer(%idx) : (i64) -> ()
    llvm.call @lsp_document_closed(%idx) : (i64) -> ()
    %addr = llvm.call @buf_addr(%idx) : (i64) -> i64
    %return_field = arith.constant 752 : i64
    %state_at = arith.addi %addr, %return_field : i64
    %state = llvm.call @ld64(%state_at) : (i64) -> i64
    %return_status = llvm.call @oil_dispose_return(%state) : (i64) -> i64
    %payload_status = llvm.call @buf_dispose_payload(%addr) : (i64) -> i64
    %zero = arith.constant 0 : i64
    %size = arith.constant 896 : i64
    %cleared = llvm.call @memset(%addr, %zero, %size) : (i64,i64,i64) -> i64
    %status = arith.minsi %return_status, %payload_status : i64
    llvm.return %status : i64
  }

  // Offsets of owned mappings and their byte capacities in a buffer payload.
  llvm.mlir.global internal constant @buf_owned_mappings(dense<[
    56, 64, 72, 80, 184, 192, 224, 232, 264, 280, 296, 304,
    448, 456, 472, 480, 496, 504, 520, 528, 576, 584, 592, 600,
    632, 640, 648, 656, 664, 672, 696, 704, 712, 720, 728, 736,
    840, 848, 864, 872
  ]> : tensor<40xi64>) : !llvm.array<40 x i64>

  // The Oil return record itself is managed separately. A suspended
  // document and a normal buffer use the same allocation layout.
  llvm.func internal @buf_dispose_payload(%base: i64) -> i64 {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %two = arith.constant 2 : i64
    %count = arith.constant 40 : i64
    %path_field = arith.constant 24 : i64
    %path_capacity = arith.constant 8192 : i64
    %marks_field = arith.constant 320 : i64
    %marks_capacity = arith.constant 208 : i64
    %path_at = arith.addi %base, %path_field : i64
    %path = llvm.call @ld64(%path_at) : (i64) -> i64
    %path_status = llvm.call @buf_unmap(%path, %path_capacity) : (i64,i64) -> i64
    %marks_at = arith.addi %base, %marks_field : i64
    %marks = llvm.call @ld64(%marks_at) : (i64) -> i64
    %marks_status = llvm.call @buf_unmap(%marks, %marks_capacity) : (i64,i64) -> i64
    %fixed_status = arith.minsi %path_status, %marks_status : i64
    %tablep = llvm.mlir.addressof @buf_owned_mappings : !llvm.ptr
    %table = llvm.ptrtoint %tablep : !llvm.ptr to i64
    cf.br ^release(%zero, %fixed_status : i64,i64)
  ^release(%i: i64, %status: i64):
    %offset = llvm.call @load_u64(%table, %i) : (i64,i64) -> i64
    %capacity_index = arith.addi %i, %one : i64
    %capacity_offset = llvm.call @load_u64(%table, %capacity_index) : (i64,i64) -> i64
    %mapping_at = arith.addi %base, %offset : i64
    %capacity_at = arith.addi %base, %capacity_offset : i64
    %mapping = llvm.call @ld64(%mapping_at) : (i64) -> i64
    %capacity = llvm.call @ld64(%capacity_at) : (i64) -> i64
    %released = llvm.call @buf_unmap(%mapping, %capacity) : (i64,i64) -> i64
    %result = arith.minsi %status, %released : i64
    %next = arith.addi %i, %two : i64
    %done = arith.cmpi eq, %next, %count : i64
    cf.cond_br %done, ^out, ^release(%next, %result : i64,i64)
  ^out:
    llvm.return %result : i64
  }

  // Slot identity (active, listed, bufnr) never moves with owned data.
  llvm.func internal @buf_copy_payload(%src: i64, %dst: i64) {
    %header = arith.constant 24 : i64
    %size = arith.constant 872 : i64
    %from = arith.addi %src, %header : i64
    %to = arith.addi %dst, %header : i64
    %copied = llvm.call @memcpy(%to, %from, %size) : (i64,i64,i64) -> i64
    llvm.return
  }

  llvm.func internal @buf_clear_payload(%base: i64) {
    %zero = arith.constant 0 : i64
    %header = arith.constant 24 : i64
    %size = arith.constant 872 : i64
    %at = arith.addi %base, %header : i64
    %cleared = llvm.call @memset(%at, %zero, %size) : (i64,i64,i64) -> i64
    llvm.return
  }

  llvm.func internal @buf_alloc_path() -> i64 {
    %size = arith.constant 8192 : i64
    %zero = arith.constant 0 : i64
    %path = llvm.call @sys_mmap(%size) : (i64) -> i64
    %failed = arith.cmpi slt, %path, %zero : i64
    cf.cond_br %failed, ^error, ^out(%path : i64)
  ^error:
    %reported = llvm.call @edit_memory_error(%path) : (i64) -> i64
    cf.br ^out(%reported : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  // Promoting Oil to its own slot must not reset sibling listing views.
  llvm.func internal @buf_rebind_views(%from: i64, %to: i64) {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %buffer_field = arith.constant 8 : i64
    %max = arith.constant 64 : i64
    cf.br ^loop(%zero : i64)
  ^loop(%window: i64):
    %active = llvm.call @win_get(%window, %zero) : (i64,i64) -> i64
    %on = arith.cmpi ne, %active, %zero : i64
    cf.cond_br %on, ^check, ^next
  ^check:
    %buffer = llvm.call @win_get(%window, %buffer_field) : (i64,i64) -> i64
    %matches = arith.cmpi eq, %buffer, %from : i64
    cf.cond_br %matches, ^rebind, ^next
  ^rebind:
    %bound = llvm.call @win_set(%window, %buffer_field, %to) : (i64,i64,i64) -> i64
    cf.br ^next
  ^next:
    %next_window = arith.addi %window, %one : i64
    %done = arith.cmpi eq, %next_window, %max : i64
    cf.cond_br %done, ^out, ^loop(%next_window : i64)
  ^out:
    llvm.return
  }

  // Allocate a brand-new empty buffer slot and return its index, or an error.
  llvm.func @buf_alloc_empty() -> i64 {
    %new_path = arith.constant true
    %slot = llvm.call @buf_alloc_slot(%new_path) : (i1) -> i64
    llvm.return %slot : i64
  }

  // A caller transferring a payload already owns its path.
  llvm.func internal @buf_alloc_slot(%new_path: i1) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    %max = llvm.mlir.constant(64 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c16 = llvm.mlir.constant(16 : i64) : i64
    %c24 = llvm.mlir.constant(24 : i64) : i64
    cf.br ^scan(%z : i64)
  ^scan(%i: i64):
    %done = arith.cmpi uge, %i, %max : i64
    cf.cond_br %done, ^fail, ^chk(%i : i64)
  ^chk(%i2: i64):
    %act = llvm.call @buf_get(%i2, %z) : (i64, i64) -> i64
    %free = arith.cmpi eq, %act, %z : i64
    %ni = arith.addi %i2, %one : i64
    cf.cond_br %free, ^init(%i2 : i64), ^scan(%ni : i64)
  ^init(%slot: i64):
    cf.cond_br %new_path, ^allocate_path, ^assign(%z : i64)
  ^allocate_path:
    %pmem = llvm.call @buf_alloc_path() : () -> i64
    %pmem_bad = arith.cmpi slt, %pmem, %z : i64
    cf.cond_br %pmem_bad, ^mapping_error, ^assign(%pmem : i64)
  ^assign(%path: i64):
    %s24 = llvm.call @buf_set(%slot, %c24, %path) : (i64,i64,i64) -> i64
    %nrp = llvm.mlir.addressof @g_buf_next_nr : !llvm.ptr
    %nr = llvm.load %nrp : !llvm.ptr -> i64
    %nrnext = arith.addi %nr, %one : i64
    llvm.store %nrnext, %nrp : i64, !llvm.ptr
    %s2 = llvm.call @buf_set(%slot, %c16, %nr) : (i64, i64, i64) -> i64
    %s1 = llvm.call @buf_set(%slot, %c8, %one) : (i64, i64, i64) -> i64
    %s0 = llvm.call @buf_set(%slot, %z, %one) : (i64, i64, i64) -> i64
    llvm.return %slot : i64
  ^mapping_error:
    llvm.return %pmem : i64
  ^fail:
    %msg = llvm.mlir.addressof @m_buffer_limit : !llvm.ptr
    %len = llvm.mlir.constant(16 : i64) : i64
    %status = llvm.call @set_status_global(%msg, %len) : (!llvm.ptr, i64) -> i64
    llvm.return %m1 : i64
  }

  // Initialize buffer 0 from the initial mappings set up by init_state(),
  // plus window 0, node 0, and tab 0.
  llvm.func @buf_init_system() -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c16 = llvm.mlir.constant(16 : i64) : i64
    %c24 = llvm.mlir.constant(24 : i64) : i64
    %c40 = llvm.mlir.constant(40 : i64) : i64
    %c88 = llvm.mlir.constant(88 : i64) : i64
    %c4096 = llvm.mlir.constant(4096 : i64) : i64
    %bsize = llvm.mlir.constant(57344 : i64) : i64
    %wsize = llvm.mlir.constant(8192 : i64) : i64
    %nsize = llvm.mlir.constant(8192 : i64) : i64
    %tsize = llvm.mlir.constant(4096 : i64) : i64

    %bm = llvm.call @sys_mmap(%bsize) : (i64) -> i64
    %bm_bad = arith.cmpi slt, %bm, %z : i64
    cf.cond_br %bm_bad, ^fail(%bm : i64), ^bm_ready
  ^bm_ready:
    %bp = llvm.mlir.addressof @g_buffers : !llvm.ptr
    llvm.store %bm, %bp : i64, !llvm.ptr

    %wm = llvm.call @sys_mmap(%wsize) : (i64) -> i64
    %wm_bad = arith.cmpi slt, %wm, %z : i64
    cf.cond_br %wm_bad, ^fail(%wm : i64), ^wm_ready
  ^wm_ready:
    %wp = llvm.mlir.addressof @g_wins : !llvm.ptr
    llvm.store %wm, %wp : i64, !llvm.ptr

    %nm = llvm.call @sys_mmap(%nsize) : (i64) -> i64
    %nm_bad = arith.cmpi slt, %nm, %z : i64
    cf.cond_br %nm_bad, ^fail(%nm : i64), ^nm_ready
  ^nm_ready:
    %np = llvm.mlir.addressof @g_nodes : !llvm.ptr
    llvm.store %nm, %np : i64, !llvm.ptr

    %tm = llvm.call @sys_mmap(%tsize) : (i64) -> i64
    %tm_bad = arith.cmpi slt, %tm, %z : i64
    cf.cond_br %tm_bad, ^fail(%tm : i64), ^tm_ready
  ^tm_ready:
    %tp = llvm.mlir.addressof @g_tabs : !llvm.ptr
    llvm.store %tm, %tp : i64, !llvm.ptr

    %tom = llvm.call @sys_mmap(%c4096) : (i64) -> i64
    %tom_bad = arith.cmpi slt, %tom, %z : i64
    cf.cond_br %tom_bad, ^fail(%tom : i64), ^tom_ready
  ^tom_ready:
    %top = llvm.mlir.addressof @g_tab_order : !llvm.ptr
    llvm.store %tom, %top : i64, !llvm.ptr

    %btp = llvm.call @sys_mmap(%c4096) : (i64) -> i64
    %btp_bad = arith.cmpi slt, %btp, %z : i64
    cf.cond_br %btp_bad, ^fail(%btp : i64), ^btp_ready
  ^btp_ready:
    %btpp = llvm.mlir.addressof @g_buf_tmp_path : !llvm.ptr
    llvm.store %btp, %btpp : i64, !llvm.ptr

    %path_storage = llvm.mlir.constant(8192 : i64) : i64
    %p0mem = llvm.call @sys_mmap(%path_storage) : (i64) -> i64
    %p0mem_bad = arith.cmpi slt, %p0mem, %z : i64
    cf.cond_br %p0mem_bad, ^fail(%p0mem : i64), ^p0mem_ready
  ^p0mem_ready:

    // Initialize the first empty buffer.
    %s0 = llvm.call @buf_set(%z, %z, %one) : (i64, i64, i64) -> i64
    %s1 = llvm.call @buf_set(%z, %c8, %one) : (i64, i64, i64) -> i64
    %s2 = llvm.call @buf_set(%z, %c16, %one) : (i64, i64, i64) -> i64
    %s3 = llvm.call @buf_set(%z, %c24, %p0mem) : (i64, i64, i64) -> i64
    %nrp = llvm.mlir.addressof @g_buf_next_nr : !llvm.ptr
    %two = llvm.mlir.constant(2 : i64) : i64
    llvm.store %two, %nrp : i64, !llvm.ptr
    %cbp = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    llvm.store %z, %cbp : i64, !llvm.ptr
    %sv = llvm.call @buf_save_slot(%z) : (i64) -> i64

    // Initialize node 0 (leaf -> win 0, parent = -1)
    %ns0 = llvm.call @node_set(%z, %z, %one) : (i64, i64, i64) -> i64
    %ns1 = llvm.call @node_set(%z, %c8, %z) : (i64, i64, i64) -> i64
    %ns2 = llvm.call @node_set(%z, %c16, %z) : (i64, i64, i64) -> i64
    %ns3 = llvm.call @node_set(%z, %c40, %m1) : (i64, i64, i64) -> i64

    // Initialize win 0 (active=1, buf=0, tab=0, node=0, alt_buf=-1)
    %ws0 = llvm.call @win_set(%z, %z, %one) : (i64, i64, i64) -> i64
    %ws1 = llvm.call @win_set(%z, %c8, %z) : (i64, i64, i64) -> i64
    %ws2 = llvm.call @win_set(%z, %c88, %m1) : (i64, i64, i64) -> i64

    // Initialize tab 0 (active=1, root_node=0, active_win=0, win_count=1)
    %ts0 = llvm.call @tab_set(%z, %z, %one) : (i64, i64, i64) -> i64
    %ts1 = llvm.call @tab_set(%z, %c8, %z) : (i64, i64, i64) -> i64
    %ts2 = llvm.call @tab_set(%z, %c16, %z) : (i64, i64, i64) -> i64
    %ts3 = llvm.call @tab_set(%z, %c24, %one) : (i64, i64, i64) -> i64

    // Tab order: [0], tab_count = 1, tab_cur_pos = 0, cur_tab = 0, cur_win = 0
    %st0 = llvm.call @st64(%tom, %z) : (i64, i64) -> i64
    %tcp = llvm.mlir.addressof @g_tab_count : !llvm.ptr
    llvm.store %one, %tcp : i64, !llvm.ptr
    %tpp = llvm.mlir.addressof @g_tab_cur_pos : !llvm.ptr
    llvm.store %z, %tpp : i64, !llvm.ptr
    %ctp = llvm.mlir.addressof @g_cur_tab : !llvm.ptr
    llvm.store %z, %ctp : i64, !llvm.ptr
    %cwp = llvm.mlir.addressof @g_cur_win : !llvm.ptr
    llvm.store %z, %cwp : i64, !llvm.ptr
    llvm.return %z : i64

  ^fail(%err: i64):
    llvm.return %err : i64
  }

  // Exact NUL-terminated string equality check.
  llvm.func @cstr_eq(%a: i64, %b: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %la = llvm.call @strlen(%a) : (i64) -> i64
    %lb = llvm.call @strlen(%b) : (i64) -> i64
    %same = arith.cmpi eq, %la, %lb : i64
    cf.cond_br %same, ^cmp, ^no
  ^cmp:
    %eq = llvm.call @str_eq_n(%a, %b, %la) : (i64, i64, i64) -> i64
    llvm.return %eq : i64
  ^no:
    llvm.return %z : i64
  }

  // Prefer the stored name. On a miss, match existing local regular files by
  // device and inode so an alias cannot create an independent dirty buffer.
  llvm.func @buf_find_by_path(%path: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    %max = llvm.mlir.constant(64 : i64) : i64
    %c24 = llvm.mlir.constant(24 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %c360 = llvm.mlir.constant(360 : i64) : i64
    %inode_offset = llvm.mlir.constant(8 : i64) : i64
    %stat_size = llvm.mlir.constant(144 : i64) : i64
    %total_size = llvm.mlir.constant(288 : i64) : i64
    %stats = llvm.alloca %total_size x i8 : (i64) -> !llvm.ptr
    %target_stat = llvm.ptrtoint %stats : !llvm.ptr to i64
    %candidate_stat = arith.addi %target_stat, %stat_size : i64
    %by_name = arith.constant false
    %by_inode = arith.constant true
    %sv = llvm.call @buf_save_active() : () -> i64
    cf.br ^loop(%z, %by_name : i64, i1)
  ^loop(%i: i64, %inode_search: i1):
    %done = arith.cmpi uge, %i, %max : i64
    cf.cond_br %done, ^check_alias, ^chk(%i : i64)
  ^check_alias:
    cf.cond_br %inode_search, ^miss, ^alias_probe
  ^alias_probe:
    %regular = llvm.call @buf_stat_regular(%path, %target_stat) : (i64, i64) -> i1
    cf.cond_br %regular, ^loop(%z, %by_inode : i64, i1), ^miss
  ^chk(%i2: i64):
    %act = llvm.call @buf_get(%i2, %z) : (i64, i64) -> i64
    %on = arith.cmpi ne, %act, %z : i64
    cf.cond_br %on, ^chk2(%i2 : i64), ^next(%i2 : i64)
  ^chk2(%i3: i64):
    %isoil = llvm.call @buf_get(%i3, %c360) : (i64, i64) -> i64
    %notoil = arith.cmpi eq, %isoil, %z : i64
    %ne = llvm.call @buf_get(%i3, %c32) : (i64, i64) -> i64
    %hasname = arith.cmpi ne, %ne, %z : i64
    %ok = arith.andi %notoil, %hasname : i1
    cf.cond_br %ok, ^cmp(%i3 : i64), ^next(%i3 : i64)
  ^cmp(%i4: i64):
    %bp = llvm.call @buf_get(%i4, %c24) : (i64, i64) -> i64
    cf.cond_br %inode_search, ^stat_candidate, ^same_name
  ^same_name:
    %eq = llvm.call @cstr_eq(%bp, %path) : (i64, i64) -> i64
    %hit = arith.cmpi ne, %eq, %z : i64
    cf.cond_br %hit, ^found(%i4 : i64), ^next(%i4 : i64)
  ^stat_candidate:
    %candidate_regular = llvm.call @buf_stat_regular(%bp, %candidate_stat) : (i64, i64) -> i1
    cf.cond_br %candidate_regular, ^same_inode, ^next(%i4 : i64)
  ^same_inode:
    %vd = llvm.call @ld64(%target_stat) : (i64) -> i64
    %cd = llvm.call @ld64(%candidate_stat) : (i64) -> i64
    %vi_ptr = arith.addi %target_stat, %inode_offset : i64
    %ci_ptr = arith.addi %candidate_stat, %inode_offset : i64
    %vi = llvm.call @ld64(%vi_ptr) : (i64) -> i64
    %ci = llvm.call @ld64(%ci_ptr) : (i64) -> i64
    %same_dev = arith.cmpi eq, %vd, %cd : i64
    %same_ino = arith.cmpi eq, %vi, %ci : i64
    %same_file = arith.andi %same_dev, %same_ino : i1
    cf.cond_br %same_file, ^found(%i4 : i64), ^next(%i4 : i64)
  ^next(%i5: i64):
    %ni = arith.addi %i5, %one : i64
    cf.br ^loop(%ni, %inode_search : i64, i1)
  ^found(%res: i64):
    llvm.return %res : i64
  ^miss:
    llvm.return %m1 : i64
  }

  llvm.func internal @buf_stat_regular(%path: i64, %scratch: i64) -> i1 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %mode_offset = llvm.mlir.constant(24 : i64) : i64
    %mask = llvm.mlir.constant(61440 : i64) : i64
    %regular = llvm.mlir.constant(32768 : i64) : i64
    %remote = llvm.call @remote_is(%path) : (i64) -> i64
    %local = arith.cmpi eq, %remote, %z : i64
    cf.cond_br %local, ^stat, ^no
  ^stat:
    %st = llvm.call @sys_stat(%path, %scratch) : (i64, i64) -> i64
    %ok = arith.cmpi eq, %st, %z : i64
    cf.cond_br %ok, ^mode, ^no
  ^mode:
    %p = arith.addi %scratch, %mode_offset : i64
    %m = llvm.call @ld32(%p) : (i64) -> i64
    %kind = arith.andi %m, %mask : i64
    %file = arith.cmpi eq, %kind, %regular : i64
    llvm.return %file : i1
  ^no:
    %f = arith.constant false
    llvm.return %f : i1
  }

  // Find active buffer by 1-based bufnr. Returns slot index or -1.
  llvm.func @buf_find_by_nr(%nr: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    %max = llvm.mlir.constant(64 : i64) : i64
    %c16 = llvm.mlir.constant(16 : i64) : i64
    cf.br ^loop(%z : i64)
  ^loop(%i: i64):
    %done = arith.cmpi uge, %i, %max : i64
    cf.cond_br %done, ^miss, ^chk(%i : i64)
  ^chk(%i2: i64):
    %act = llvm.call @buf_get(%i2, %z) : (i64, i64) -> i64
    %on = arith.cmpi ne, %act, %z : i64
    cf.cond_br %on, ^cmp(%i2 : i64), ^next(%i2 : i64)
  ^cmp(%i3: i64):
    %bn = llvm.call @buf_get(%i3, %c16) : (i64, i64) -> i64
    %eq = arith.cmpi eq, %bn, %nr : i64
    cf.cond_br %eq, ^found(%i3 : i64), ^next(%i3 : i64)
  ^next(%i4: i64):
    %ni = arith.addi %i4, %one : i64
    cf.br ^loop(%ni : i64)
  ^found(%r: i64):
    llvm.return %r : i64
  ^miss:
    llvm.return %m1 : i64
  }

  // Return 1 if ANY active buffer has dirty != 0, else 0.
  llvm.func @buf_any_dirty() -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %max = llvm.mlir.constant(64 : i64) : i64
    %c40 = llvm.mlir.constant(40 : i64) : i64
    %sv = llvm.call @buf_save_active() : () -> i64
    cf.br ^loop(%z : i64)
  ^loop(%i: i64):
    %done = arith.cmpi uge, %i, %max : i64
    cf.cond_br %done, ^no, ^chk(%i : i64)
  ^chk(%i2: i64):
    %act = llvm.call @buf_get(%i2, %z) : (i64, i64) -> i64
    %on = arith.cmpi ne, %act, %z : i64
    cf.cond_br %on, ^chk2(%i2 : i64), ^next(%i2 : i64)
  ^chk2(%i3: i64):
    %d = llvm.call @buf_get(%i3, %c40) : (i64, i64) -> i64
    %isd = arith.cmpi ne, %d, %z : i64
    cf.cond_br %isd, ^yes, ^next(%i3 : i64)
  ^next(%i4: i64):
    %ni = arith.addi %i4, %one : i64
    cf.br ^loop(%ni : i64)
  ^yes:
    llvm.return %one : i64
  ^no:
    llvm.return %z : i64
  }

  // Count how many active windows currently display %buf_idx.
  llvm.func @buf_window_count(%buf_idx: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %max = llvm.mlir.constant(64 : i64) : i64
    cf.br ^loop(%z, %z : i64, i64)
  ^loop(%i: i64, %cnt: i64):
    %done = arith.cmpi uge, %i, %max : i64
    cf.cond_br %done, ^out(%cnt : i64), ^chk(%i, %cnt : i64, i64)
  ^chk(%i2: i64, %c2: i64):
    %act = llvm.call @win_get(%i2, %z) : (i64, i64) -> i64
    %on = arith.cmpi ne, %act, %z : i64
    cf.cond_br %on, ^cmp(%i2, %c2 : i64, i64), ^next(%i2, %c2 : i64, i64)
  ^cmp(%i3: i64, %c3: i64):
    %b = llvm.call @win_get(%i3, %c8) : (i64, i64) -> i64
    %eq = arith.cmpi eq, %b, %buf_idx : i64
    %inc = arith.select %eq, %one, %z : i64
    %nc = arith.addi %c3, %inc : i64
    cf.br ^next(%i3, %nc : i64, i64)
  ^next(%i4: i64, %c4: i64):
    %ni = arith.addi %i4, %one : i64
    cf.br ^loop(%ni, %c4 : i64, i64)
  ^out(%r: i64):
    llvm.return %r : i64
  }

  // Return 1 if current buffer can be abandoned in current window (clean, hidden=1,
  // force=1, or displayed in another window).
  llvm.func @buf_can_abandon(%force: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %isf = arith.cmpi ne, %force, %z : i64
    cf.cond_br %isf, ^yes, ^chkdirty
  ^chkdirty:
    %dp = llvm.mlir.addressof @g_dirty : !llvm.ptr
    %d = llvm.load %dp : !llvm.ptr -> i64
    %clean = arith.cmpi eq, %d, %z : i64
    cf.cond_br %clean, ^yes, ^chkhidden
  ^chkhidden:
    %hp = llvm.mlir.addressof @g_hidden : !llvm.ptr
    %h = llvm.load %hp : !llvm.ptr -> i64
    %hon = arith.cmpi ne, %h, %z : i64
    cf.cond_br %hon, ^yes, ^chkwins
  ^chkwins:
    %cbp = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %cb = llvm.load %cbp : !llvm.ptr -> i64
    %wc = llvm.call @buf_window_count(%cb) : (i64) -> i64
    %multi = arith.cmpi ugt, %wc, %one : i64
    cf.cond_br %multi, ^yes, ^no
  ^yes:
    llvm.return %one : i64
  ^no:
    llvm.return %z : i64
  }

  // Initialize a window newly displaying this buffer from its last active view.
  llvm.func @win_init_buffer_view(%w: i64, %buf: i64) -> i64 {
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c16 = llvm.mlir.constant(16 : i64) : i64
    %c24 = llvm.mlir.constant(24 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %c392 = llvm.mlir.constant(392 : i64) : i64
    %c400 = llvm.mlir.constant(400 : i64) : i64
    %c408 = llvm.mlir.constant(408 : i64) : i64
    %cur = llvm.call @buf_get(%buf, %c392) : (i64, i64) -> i64
    %ro = llvm.call @buf_get(%buf, %c400) : (i64, i64) -> i64
    %co = llvm.call @buf_get(%buf, %c408) : (i64, i64) -> i64
    %bound = llvm.call @win_set(%w, %c8, %buf) : (i64, i64, i64) -> i64
    %s_cur = llvm.call @win_set(%w, %c16, %cur) : (i64, i64, i64) -> i64
    %s_ro = llvm.call @win_set(%w, %c24, %ro) : (i64, i64, i64) -> i64
    %s_co = llvm.call @win_set(%w, %c32, %co) : (i64, i64, i64) -> i64
    llvm.call @vertical_goal_clear_window(%w) : (i64) -> ()
    llvm.return %bound : i64
  }

  llvm.func @buf_enter_mode() -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    // Entering a view ends input modes tied to the previous view, including
    // its selection. Rendering and staged loads do not enter a new mode.
    %visual = llvm.call @visual_is_active() : () -> i64
    %selecting = arith.cmpi ne, %visual, %z : i64
    cf.cond_br %selecting, ^end_visual, ^enter
  ^end_visual:
    %left = llvm.call @leave_visual() : () -> i64
    cf.br ^enter
  ^enter:
    %c4 = llvm.mlir.constant(4 : i64) : i64
    %oap = llvm.mlir.addressof @g_oil_active : !llvm.ptr
    %oil = llvm.load %oap : !llvm.ptr -> i64
    %is_oil = arith.cmpi ne, %oil, %z : i64
    %modep = llvm.mlir.addressof @g_mode : !llvm.ptr
    %mode = arith.select %is_oil, %c4, %z : i64
    llvm.store %mode, %modep : i64, !llvm.ptr
    %preview = llvm.call @oil_preview_close() : () -> i64
    llvm.return %z : i64
  }

  // Switch the active window to display buffer %target_idx (preserving current
  // buffer & cursor in memory).
  llvm.func @buf_switch_in_win(%target_idx: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %c16 = llvm.mlir.constant(16 : i64) : i64
    %c88 = llvm.mlir.constant(88 : i64) : i64
    %cwp = llvm.mlir.addressof @g_cur_win : !llvm.ptr
    %cw = llvm.load %cwp : !llvm.ptr -> i64
    %cbp = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %old_buf = llvm.load %cbp : !llvm.ptr -> i64

    %same = arith.cmpi eq, %old_buf, %target_idx : i64
    cf.cond_br %same, ^done, ^do
  ^do:
    %sv = llvm.call @buf_save_active() : () -> i64
    // Keep the alternate number, not a slot that may be recycled.
    %old_nr = llvm.call @buf_get(%old_buf, %c16) : (i64, i64) -> i64
    %sa = llvm.call @win_set(%cw, %c88, %old_nr) : (i64, i64, i64) -> i64
    %view = llvm.call @win_init_buffer_view(%cw, %target_idx) : (i64, i64) -> i64
    %loaded = llvm.call @win_load_view(%cw) : (i64) -> i64
    %mode = llvm.call @buf_enter_mode() : () -> i64
    cf.br ^done
  ^done:
    llvm.return %z : i64
  }

  // Open %path in a buffer (reusing existing open buffer if already loaded,
  // else creating and loading a new buffer). Returns a slot or negative error.
  llvm.func @buf_open_path(%path: i64, %require_existing: i1, %local_file_only: i1) -> i64 {
    %attach = arith.constant true
    %slot = llvm.call @buf_open_for_view(%path, %attach, %require_existing, %local_file_only) : (i64,i1,i1,i1) -> i64
    llvm.return %slot : i64
  }

  // Stage an empty or named buffer without replacing the current window
  // when the caller intends to attach it to a new view.
  llvm.func internal @buf_open_for_view(%path: i64, %stay: i1, %require_existing: i1, %local_file_only: i1) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %named = arith.cmpi ne, %path, %z : i64
    cf.cond_br %named, ^prepare, ^create(%z : i64)
  ^prepare:
    // Copy path into scratch because %path might point inside g_path or g_cmd
    %btpp = llvm.mlir.addressof @g_buf_tmp_path : !llvm.ptr
    %tmp = llvm.load %btpp : !llvm.ptr -> i64
    %prepared = llvm.call @prepare_document_path(%path, %tmp) : (i64, i64) -> i64
    %invalid_path = arith.cmpi slt, %prepared, %z : i64
    cf.cond_br %invalid_path, ^error(%prepared : i64), ^lookup
  ^lookup:
    // Check if already open in an existing buffer
    %existing = llvm.call @buf_find_by_path(%tmp) : (i64) -> i64
    %found = arith.cmpi sge, %existing, %z : i64
    %strict = arith.ori %require_existing, %local_file_only : i1
    cf.cond_br %found, ^check_reuse, ^check_missing_alias
  ^check_reuse:
    cf.cond_br %strict, ^probe_reuse, ^reuse(%existing : i64)
  ^probe_reuse:
    // An exact-name hit can be a buffer for a file that no longer exists.
    %statp = llvm.mlir.addressof @g_stat : !llvm.ptr
    %stat = llvm.load %statp : !llvm.ptr -> i64
    %regular = llvm.call @buf_stat_regular(%tmp, %stat) : (i64,i64) -> i1
    cf.cond_br %regular, ^reuse(%existing : i64), ^check_remote_reuse
  ^check_remote_reuse:
    %scheme = llvm.call @remote_is(%tmp) : (i64) -> i64
    %no = arith.constant false
    %remote = arith.cmpi ne, %scheme, %z : i64
    %remote_allowed = arith.select %local_file_only, %no, %remote : i1
    cf.cond_br %remote_allowed, ^reuse(%existing : i64), ^create(%tmp : i64)
  ^check_missing_alias:
    cf.cond_br %strict, ^create(%tmp : i64), ^lookup_missing_alias
  ^lookup_missing_alias:
    %alias = llvm.call @document_find_missing_buffer(%tmp) : (i64) -> i64
    %missing_match = arith.cmpi sge, %alias, %z : i64
    cf.cond_br %missing_match, ^reuse(%alias : i64), ^create(%tmp : i64)
  ^reuse(%ex: i64):
    // Ensure listed
    %sl = llvm.call @buf_set(%ex, %c8, %one) : (i64, i64, i64) -> i64
    cf.cond_br %stay, ^focus, ^found_slot
  ^focus:
    %sw = llvm.call @buf_switch_in_win(%ex) : (i64) -> i64
    cf.br ^found_slot
  ^found_slot:
    llvm.return %ex : i64
  ^create(%name: i64):
    %slot = llvm.call @buf_alloc_empty() : () -> i64
    %ok = arith.cmpi sge, %slot, %z : i64
    cf.cond_br %ok, ^loadnew(%slot : i64), ^error(%slot : i64)
  ^loadnew(%ns: i64):
    %loaded_slot = llvm.call @buf_read_new_slot(%ns, %name, %stay, %require_existing, %local_file_only) : (i64,i64,i1,i1,i1) -> i64
    llvm.return %loaded_slot : i64
  ^error(%reason: i64):
    llvm.return %reason : i64
  }

  // Stage a fresh buffer using the document globals without rebinding the
  // current window. Attach it only after loading succeeds, if requested.
  llvm.func @buf_read_new_slot(%slot: i64, %path: i64, %stay: i1, %require_existing: i1, %local_file_only: i1) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %cbp = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %previous = llvm.load %cbp : !llvm.ptr -> i64
    %save = llvm.call @buf_save_active() : () -> i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %rop = llvm.mlir.addressof @g_rowoff : !llvm.ptr
    %cop = llvm.mlir.addressof @g_coloff : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %ro = llvm.load %rop : !llvm.ptr -> i64
    %co = llvm.load %cop : !llvm.ptr -> i64
    %modep = llvm.mlir.addressof @g_mode : !llvm.ptr
    %old_mode = llvm.load %modep : !llvm.ptr -> i64
    %loaded = llvm.call @buf_load_slot(%slot) : (i64) -> i64
    llvm.store %zero, %curp : i64, !llvm.ptr
    llvm.store %zero, %rop : i64, !llvm.ptr
    llvm.store %zero, %cop : i64, !llvm.ptr
    %named = arith.cmpi ne, %path, %zero : i64
    cf.cond_br %named, ^file, ^empty
  ^file:
    %sp = llvm.call @set_path_from(%path) : (i64) -> i64
    %true = arith.constant true
    %allow_missing = arith.xori %require_existing, %true : i1
    cf.cond_br %local_file_only, ^local_file, ^path_kind
  ^local_file:
    // The file loader checks the open descriptor; a directory must not
    // become an Oil listing when the caller only accepts a text file.
    %local = llvm.call @load_local_document(%path, %allow_missing) : (i64,i1) -> i64
    cf.br ^result(%local : i64)
  ^path_kind:
    %scheme = llvm.call @remote_is(%path) : (i64) -> i64
    %remote = arith.cmpi ne, %scheme, %zero : i64
    %existing_remote = arith.andi %remote, %require_existing : i1
    cf.cond_br %existing_remote, ^remote_entry, ^open_path
  ^remote_entry:
    %len = llvm.call @strlen(%path) : (i64) -> i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %tail = arith.subi %len, %one : i64
    %last = llvm.call @load_byte(%path, %tail) : (i64,i64) -> i64
    %slash = llvm.mlir.constant(47 : i64) : i64
    %dir = arith.cmpi eq, %last, %slash : i64
    cf.cond_br %dir, ^open_path, ^remote_file
  ^remote_file:
    %rr = llvm.call @load_remote_document(%path) : (i64) -> i64
    %remote_ok = arith.cmpi sge, %rr, %zero : i64
    cf.cond_br %remote_ok, ^remote_mode, ^result(%rr : i64)
  ^remote_mode:
    %rfp = llvm.mlir.addressof @g_remote_file_active : !llvm.ptr
    llvm.store %one, %rfp : i64, !llvm.ptr
    cf.br ^result(%rr : i64)
  ^open_path:
    %lf = llvm.call @open_document_path(%path, %allow_missing) : (i64,i1) -> i64
    cf.br ^result(%lf : i64)
  ^empty:
    %lt = llvm.call @pt_load_text(%zero, %zero) : (i64, i64) -> i64
    %empty_failed = arith.cmpi slt, %lt, %zero : i64
    cf.cond_br %empty_failed, ^empty_error, ^result(%lt : i64)
  ^empty_error:
    %reported = llvm.call @document_read_error(%lt) : (i64) -> i64
    cf.br ^result(%reported : i64)
  ^result(%res: i64):
    %saved = llvm.call @buf_save_active() : () -> i64
    %failed = arith.cmpi slt, %res, %zero : i64
    %ok = arith.cmpi sge, %res, %zero : i64
    %attach = arith.andi %ok, %stay : i1
    cf.cond_br %attach, ^commit, ^restore
  ^commit:
    %c16 = llvm.mlir.constant(16 : i64) : i64
    %c88 = llvm.mlir.constant(88 : i64) : i64
    %cwp = llvm.mlir.addressof @g_cur_win : !llvm.ptr
    %window = llvm.load %cwp : !llvm.ptr -> i64
    %nr = llvm.call @buf_get(%previous, %c16) : (i64, i64) -> i64
    %alternate = llvm.call @win_set(%window, %c88, %nr) : (i64, i64, i64) -> i64
    %view = llvm.call @win_init_buffer_view(%window, %slot) : (i64, i64) -> i64
    %mode = llvm.call @buf_enter_mode() : () -> i64
    cf.br ^success
  ^restore:
    %restored = llvm.call @buf_load_slot(%previous) : (i64) -> i64
    llvm.store %cur, %curp : i64, !llvm.ptr
    llvm.store %ro, %rop : i64, !llvm.ptr
    llvm.store %co, %cop : i64, !llvm.ptr
    llvm.store %old_mode, %modep : i64, !llvm.ptr
    cf.cond_br %failed, ^discard, ^success
  ^discard:
    %dispose = llvm.call @buf_dispose(%slot) : (i64) -> i64
    %error = arith.minsi %res, %dispose : i64
    llvm.return %error : i64
  ^success:
    llvm.return %slot : i64
  }

  // Create a brand-new empty unnamed buffer and switch the current window to it.
  llvm.func @buf_enew(%force: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %ok = llvm.call @buf_can_abandon(%force) : (i64) -> i64
    %can = arith.cmpi ne, %ok, %z : i64
    cf.cond_br %can, ^do, ^dirty
  ^dirty:
    %dp = llvm.mlir.addressof @m_dirty : !llvm.ptr
    %c47 = llvm.mlir.constant(47 : i64) : i64
    %st = llvm.call @set_status_global(%dp, %c47) : (!llvm.ptr, i64) -> i64
    llvm.return %z : i64
  ^do:
    %slot = llvm.call @buf_alloc_empty() : () -> i64
    %valid = arith.cmpi sge, %slot, %z : i64
    cf.cond_br %valid, ^load, ^failed
  ^load:
    %stay = arith.constant true
    %unrestricted = arith.constant false
    %loaded = llvm.call @buf_read_new_slot(%slot, %z, %stay, %unrestricted, %unrestricted) : (i64,i64,i1,i1,i1) -> i64
    %result = arith.minsi %loaded, %z : i64
    llvm.return %result : i64
  ^failed:
    llvm.return %slot : i64
  }

  // Cycle through listed buffers: %dir = +1 (bnext), -1 (bprev), 2 (bfirst), -2 (blast).
  llvm.func @buf_cycle(%dir: i64, %force: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c16 = llvm.mlir.constant(16 : i64) : i64
    %max = llvm.mlir.constant(64 : i64) : i64
    %cbp = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %cur = llvm.load %cbp : !llvm.ptr -> i64
    %nr = llvm.call @buf_get(%cur, %c16) : (i64, i64) -> i64
    %next = arith.cmpi eq, %dir, %one : i64
    %prev = arith.cmpi eq, %dir, %m1 : i64
    %relative = arith.ori %next, %prev : i1
    %origin = arith.select %relative, %nr, %z : i64
    %forward = arith.cmpi sgt, %dir, %z : i64
    cf.br ^loop(%z, %cur, %m1 : i64, i64, i64)
  ^loop(%i: i64, %best: i64, %best_distance: i64):
    %done = arith.cmpi uge, %i, %max : i64
    cf.cond_br %done, ^check, ^listed
  ^listed:
    %flags = llvm.call @buf_get(%i, %c8) : (i64, i64) -> i64
    %on = arith.cmpi ne, %flags, %z : i64
    %ni = arith.addi %i, %one : i64
    cf.cond_br %on, ^compare, ^loop(%ni, %best, %best_distance : i64, i64, i64)
  ^compare:
    // Unsigned distance wraps from the highest buffer number to the lowest
    // (or vice versa). Physical slot order is unrelated after a deletion.
    %candidate = llvm.call @buf_get(%i, %c16) : (i64, i64) -> i64
    %fwd = arith.subi %candidate, %origin : i64
    %back = arith.subi %origin, %candidate : i64
    %distance = arith.select %forward, %fwd, %back : i64
    %nonzero = arith.cmpi ne, %distance, %z : i64
    %better = arith.cmpi ule, %distance, %best_distance : i64
    %pick = arith.andi %nonzero, %better : i1
    %new_best = arith.select %pick, %i, %best : i64
    %new_distance = arith.select %pick, %distance, %best_distance : i64
    cf.br ^loop(%ni, %new_best, %new_distance : i64, i64, i64)
  ^check:
    %change = arith.cmpi ne, %best, %cur : i64
    cf.cond_br %change, ^abandon, ^out
  ^abandon:
    %can = llvm.call @buf_can_abandon(%force) : (i64) -> i64
    %ok = arith.cmpi ne, %can, %z : i64
    cf.cond_br %ok, ^switch, ^dirty
  ^dirty:
    %dp = llvm.mlir.addressof @m_dirty : !llvm.ptr
    %c47 = llvm.mlir.constant(47 : i64) : i64
    %st = llvm.call @set_status_global(%dp, %c47) : (!llvm.ptr, i64) -> i64
    cf.br ^out
  ^switch:
    %sw = llvm.call @buf_switch_in_win(%best) : (i64) -> i64
    cf.br ^out
  ^out:
    llvm.return %z : i64
  }

  // Delete buffer (%target_idx == -1 means current buffer).
  llvm.func @buf_delete(%target_idx: i64, %force: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c40 = llvm.mlir.constant(40 : i64) : i64
    %max = llvm.mlir.constant(64 : i64) : i64
    %sv = llvm.call @buf_save_active() : () -> i64
    %cbp = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %cur = llvm.load %cbp : !llvm.ptr -> i64
    %usecur = arith.cmpi slt, %target_idx, %z : i64
    %tid = arith.select %usecur, %cur, %target_idx : i64
    %act = llvm.call @buf_get(%tid, %z) : (i64, i64) -> i64
    %on = arith.cmpi ne, %act, %z : i64
    cf.cond_br %on, ^chkdirty, ^notfound
  ^notfound:
    %nfp = llvm.mlir.addressof @m_buf_not_found : !llvm.ptr
    %c16n = llvm.mlir.constant(16 : i64) : i64
    %st0 = llvm.call @set_status_global(%nfp, %c16n) : (!llvm.ptr, i64) -> i64
    llvm.return %z : i64
  ^chkdirty:
    %isf = arith.cmpi ne, %force, %z : i64
    cf.cond_br %isf, ^findrepl, ^chkd2
  ^chkd2:
    %d = llvm.call @buf_get(%tid, %c40) : (i64, i64) -> i64
    %isd = arith.cmpi ne, %d, %z : i64
    cf.cond_br %isd, ^dirtyerr, ^findrepl
  ^dirtyerr:
    %dp = llvm.mlir.addressof @m_dirty : !llvm.ptr
    %c47 = llvm.mlir.constant(47 : i64) : i64
    %st1 = llvm.call @set_status_global(%dp, %c47) : (!llvm.ptr, i64) -> i64
    llvm.return %z : i64
  ^findrepl:
    // Find another listed buffer to replace %tid in any window showing %tid
    cf.br ^rloop(%z : i64)
  ^rloop(%i: i64):
    %done = arith.cmpi uge, %i, %max : i64
    cf.cond_br %done, ^makenew, ^rchk(%i : i64)
  ^rchk(%i2: i64):
    %diff = arith.cmpi ne, %i2, %tid : i64
    %ra = llvm.call @buf_get(%i2, %z) : (i64, i64) -> i64
    %rl = llvm.call @buf_get(%i2, %c8) : (i64, i64) -> i64
    %ral = arith.andi %ra, %rl : i64
    %ralnz = arith.cmpi ne, %ral, %z : i64
    %ok = arith.andi %diff, %ralnz : i1
    %ni = arith.addi %i2, %one : i64
    cf.cond_br %ok, ^have_repl(%i2 : i64), ^rloop(%ni : i64)
  ^makenew:
    %ns = llvm.call @buf_alloc_empty() : () -> i64
    %allocated = arith.cmpi sge, %ns, %z : i64
    cf.cond_br %allocated, ^have_repl(%ns : i64), ^allocfail
  ^allocfail:
    llvm.return %ns : i64
  ^have_repl(%repl: i64):
    // Rebind all windows showing %tid to %repl
    cf.br ^wloop(%z : i64)
  ^wloop(%wi: i64):
    %wdone = arith.cmpi uge, %wi, %max : i64
    cf.cond_br %wdone, ^afterwins, ^wchk(%wi : i64)
  ^wchk(%wi2: i64):
    %wa = llvm.call @win_get(%wi2, %z) : (i64, i64) -> i64
    %won = arith.cmpi ne, %wa, %z : i64
    cf.cond_br %won, ^wcmp(%wi2 : i64), ^wnext(%wi2 : i64)
  ^wcmp(%wi3: i64):
    %wb = llvm.call @win_get(%wi3, %c8) : (i64, i64) -> i64
    %match = arith.cmpi eq, %wb, %tid : i64
    cf.cond_br %match, ^wset(%wi3 : i64), ^wnext(%wi3 : i64)
  ^wset(%wi4: i64):
    %view = llvm.call @win_init_buffer_view(%wi4, %repl) : (i64, i64) -> i64
    cf.br ^wnext(%wi4 : i64)
  ^wnext(%wi5: i64):
    %nwi = arith.addi %wi5, %one : i64
    cf.br ^wloop(%nwi : i64)
  ^afterwins:
    // If current buffer was deleted, load %repl
    %wascur = arith.cmpi eq, %cur, %tid : i64
    cf.cond_br %wascur, ^loadrepl, ^msg
  ^loadrepl:
    %cwp = llvm.mlir.addressof @g_cur_win : !llvm.ptr
    %window = llvm.load %cwp : !llvm.ptr -> i64
    %view_loaded = llvm.call @win_load_view(%window) : (i64) -> i64
    %mode = llvm.call @buf_enter_mode() : () -> i64
    cf.br ^msg
  ^msg:
    %released = llvm.call @buf_dispose(%tid) : (i64) -> i64
    %failed = arith.cmpi slt, %released, %z : i64
    cf.cond_br %failed, ^releaseerr, ^deleted
  ^releaseerr:
    llvm.return %released : i64
  ^deleted:
    %mp = llvm.mlir.addressof @m_buf_deleted : !llvm.ptr
    %c14 = llvm.mlir.constant(14 : i64) : i64
    %st2 = llvm.call @set_status_global(%mp, %c14) : (!llvm.ptr, i64) -> i64
    llvm.return %z : i64
  }

  // Write all modified file buffers (:wa / :wall), reporting any left unsaved.
  llvm.func @buf_write_all(%force: i1) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %max = llvm.mlir.constant(64 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %c40 = llvm.mlir.constant(40 : i64) : i64
    %c360 = llvm.mlir.constant(360 : i64) : i64
    %c544 = llvm.mlir.constant(544 : i64) : i64
    %sv0 = llvm.call @buf_save_active() : () -> i64
    %cbp = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %orig = llvm.load %cbp : !llvm.ptr -> i64
    cf.br ^loop(%z, %one : i64, i64)
  ^loop(%i: i64, %ok_so_far: i64):
    %done = arith.cmpi uge, %i, %max : i64
    cf.cond_br %done, ^restore, ^chk(%i : i64)
  ^chk(%i2: i64):
    %act = llvm.call @buf_get(%i2, %z) : (i64, i64) -> i64
    %dirty = llvm.call @buf_get(%i2, %c40) : (i64, i64) -> i64
    %named = llvm.call @buf_get(%i2, %c32) : (i64, i64) -> i64
    %isoil = llvm.call @buf_get(%i2, %c360) : (i64, i64) -> i64
    %b1 = arith.cmpi ne, %act, %z : i64
    %b2 = arith.cmpi ne, %dirty, %z : i64
    %b3 = arith.cmpi ne, %named, %z : i64
    %b4 = arith.cmpi eq, %isoil, %z : i64
    %needs_write = arith.andi %b1, %b2 : i1
    cf.cond_br %needs_write, ^check_file, ^next(%i2, %ok_so_far : i64, i64)
  ^check_file:
    // Oil changes require their own confirmation; an unnamed buffer has no
    // destination. Neither is written by :wall, but both remain unsaved.
    %writable = arith.andi %b3, %b4 : i1
    cf.cond_br %writable, ^write(%i2 : i64), ^next(%i2, %z : i64, i64)
  ^write(%i3: i64):
    %ld = llvm.call @buf_load_slot(%i3) : (i64) -> i64
    %sf = llvm.call @save_file(%force) : (i1) -> i64
    %dp = llvm.mlir.addressof @g_dirty : !llvm.ptr
    %after_save = llvm.load %dp : !llvm.ptr -> i64
    %sd = llvm.call @buf_set(%i3, %c40, %after_save) : (i64, i64, i64) -> i64
    %hdp = llvm.mlir.addressof @g_history_dirty : !llvm.ptr
    %after_history = llvm.load %hdp : !llvm.ptr -> i64
    %shd = llvm.call @buf_set(%i3, %c544, %after_history) : (i64, i64, i64) -> i64
    %still_ok = arith.andi %ok_so_far, %sf : i64
    cf.br ^next(%i3, %still_ok : i64, i64)
  ^next(%i4: i64, %result: i64):
    %ni = arith.addi %i4, %one : i64
    cf.br ^loop(%ni, %result : i64, i64)
  ^restore:
    %ld0 = llvm.call @buf_load_slot(%orig) : (i64) -> i64
    %all_saved = arith.cmpi ne, %ok_so_far, %z : i64
    cf.cond_br %all_saved, ^success, ^failed
  ^success:
    %mp = llvm.mlir.addressof @m_all_written : !llvm.ptr
    %c11 = llvm.mlir.constant(11 : i64) : i64
    %st = llvm.call @set_status_global(%mp, %c11) : (!llvm.ptr, i64) -> i64
    llvm.return %one : i64
  ^failed:
    %err = llvm.mlir.addressof @m_write_all_error : !llvm.ptr
    %len = llvm.mlir.constant(27 : i64) : i64
    %msg = llvm.call @set_status_global(%err, %len) : (!llvm.ptr, i64) -> i64
    llvm.return %z : i64
  }

  // Format buffer list (:ls / :buffers) into the status line.
  llvm.func @buf_list_show() -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %max = llvm.mlir.constant(64 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c16 = llvm.mlir.constant(16 : i64) : i64
    %c24 = llvm.mlir.constant(24 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %c40 = llvm.mlir.constant(40 : i64) : i64
    %c88 = llvm.mlir.constant(88 : i64) : i64
    %c32sp = llvm.mlir.constant(32 : i64) : i64
    %c37pct = llvm.mlir.constant(37 : i64) : i64
    %c35hash = llvm.mlir.constant(35 : i64) : i64
    %c43plus = llvm.mlir.constant(43 : i64) : i64
    %c58col = llvm.mlir.constant(58 : i64) : i64
    %lim = llvm.mlir.constant(900 : i64) : i64
    %sv = llvm.call @buf_save_active() : () -> i64
    %cbp = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %cur = llvm.load %cbp : !llvm.ptr -> i64
    %cwp = llvm.mlir.addressof @g_cur_win : !llvm.ptr
    %cw = llvm.load %cwp : !llvm.ptr -> i64
    %alt = llvm.call @win_get(%cw, %c88) : (i64, i64) -> i64
    %stp = llvm.mlir.addressof @g_status : !llvm.ptr
    %out = llvm.load %stp : !llvm.ptr -> i64
    cf.br ^loop(%z, %z : i64, i64)
  ^loop(%i: i64, %pos: i64):
    %done = arith.cmpi uge, %i, %max : i64
    %full = arith.cmpi uge, %pos, %lim : i64
    %stop = arith.ori %done, %full : i1
    cf.cond_br %stop, ^finish(%pos : i64), ^chk(%i, %pos : i64, i64)
  ^chk(%i2: i64, %p2: i64):
    %act = llvm.call @buf_get(%i2, %z) : (i64, i64) -> i64
    %lst = llvm.call @buf_get(%i2, %c8) : (i64, i64) -> i64
    %ok = arith.andi %act, %lst : i64
    %on = arith.cmpi ne, %ok, %z : i64
    cf.cond_br %on, ^emit(%i2, %p2 : i64, i64), ^next(%i2, %p2 : i64, i64)
  ^emit(%i3: i64, %p3: i64):
    // Optional separator space between entries
    %hasprev = arith.cmpi ugt, %p3, %z : i64
    cf.cond_br %hasprev, ^addsp(%i3, %p3 : i64, i64), ^num(%i3, %p3 : i64, i64)
  ^addsp(%i3a: i64, %p3a: i64):
    %wsp = llvm.call @store_byte(%out, %p3a, %c32sp) : (i64, i64, i64) -> i64
    %p3b = arith.addi %p3a, %one : i64
    %wsp2 = llvm.call @store_byte(%out, %p3b, %c32sp) : (i64, i64, i64) -> i64
    %p3c = arith.addi %p3b, %one : i64
    cf.br ^num(%i3a, %p3c : i64, i64)
  ^num(%i4: i64, %p4: i64):
    %bn = llvm.call @buf_get(%i4, %c16) : (i64, i64) -> i64
    %dstn = arith.addi %out, %p4 : i64
    %nlen = llvm.call @u64str(%bn, %dstn) : (i64, i64) -> i64
    %p5 = arith.addi %p4, %nlen : i64
    %iscur = arith.cmpi eq, %i4, %cur : i64
    %isalt = arith.cmpi eq, %bn, %alt : i64
    cf.cond_br %iscur, ^putpct(%i4, %p5 : i64, i64), ^chkalt(%i4, %p5, %isalt : i64, i64, i1)
  ^putpct(%i5: i64, %p5a: i64):
    %wp = llvm.call @store_byte(%out, %p5a, %c37pct) : (i64, i64, i64) -> i64
    %p5b = arith.addi %p5a, %one : i64
    cf.br ^chkdirty(%i5, %p5b : i64, i64)
  ^chkalt(%i5b: i64, %p5c: i64, %ia: i1):
    cf.cond_br %ia, ^puthash(%i5b, %p5c : i64, i64), ^chkdirty(%i5b, %p5c : i64, i64)
  ^puthash(%i5c: i64, %p5d: i64):
    %wh = llvm.call @store_byte(%out, %p5d, %c35hash) : (i64, i64, i64) -> i64
    %p5e = arith.addi %p5d, %one : i64
    cf.br ^chkdirty(%i5c, %p5e : i64, i64)
  ^chkdirty(%i6: i64, %p6: i64):
    %d = llvm.call @buf_get(%i6, %c40) : (i64, i64) -> i64
    %isd = arith.cmpi ne, %d, %z : i64
    cf.cond_br %isd, ^putplus(%i6, %p6 : i64, i64), ^putcol(%i6, %p6 : i64, i64)
  ^putplus(%i6a: i64, %p6a: i64):
    %wpl = llvm.call @store_byte(%out, %p6a, %c43plus) : (i64, i64, i64) -> i64
    %p6b = arith.addi %p6a, %one : i64
    cf.br ^putcol(%i6a, %p6b : i64, i64)
  ^putcol(%i7: i64, %p7: i64):
    %wc = llvm.call @store_byte(%out, %p7, %c58col) : (i64, i64, i64) -> i64
    %p8 = arith.addi %p7, %one : i64
    %named = llvm.call @buf_get(%i7, %c32) : (i64, i64) -> i64
    %hasn = arith.cmpi ne, %named, %z : i64
    %over = arith.cmpi uge, %p8, %lim : i64
    cf.cond_br %over, ^finish(%lim : i64), ^entry_name(%i7, %p8 : i64, i64)
  ^entry_name(%entry: i64, %start: i64):
    cf.cond_br %hasn, ^copyname(%entry, %start : i64, i64), ^unnamed(%entry, %start : i64, i64)
  ^copyname(%i8: i64, %p8a: i64):
    %path = llvm.call @buf_get(%i8, %c24) : (i64, i64) -> i64
    %plen = llvm.call @strlen(%path) : (i64) -> i64
    %rem = arith.subi %lim, %p8a : i64
    %take = arith.minui %plen, %rem : i64
    %dst = arith.addi %out, %p8a : i64
    %cp = llvm.call @copy_bytes(%dst, %path, %take) : (i64, i64, i64) -> i64
    %p9 = arith.addi %p8a, %take : i64
    cf.br ^next(%i8, %p9 : i64, i64)
  ^unnamed(%i8b: i64, %p8b: i64):
    %unp = llvm.mlir.addressof @s_unnamed : !llvm.ptr
    %uni = llvm.ptrtoint %unp : !llvm.ptr to i64
    %c9 = llvm.mlir.constant(9 : i64) : i64
    %unnamed_room = arith.subi %lim, %p8b : i64
    %unnamed_take = arith.minui %c9, %unnamed_room : i64
    %dst2 = arith.addi %out, %p8b : i64
    %cp2 = llvm.call @copy_bytes(%dst2, %uni, %unnamed_take) : (i64, i64, i64) -> i64
    %p9b = arith.addi %p8b, %unnamed_take : i64
    cf.br ^next(%i8b, %p9b : i64, i64)
  ^next(%i9: i64, %p10: i64):
    %ni = arith.addi %i9, %one : i64
    cf.br ^loop(%ni, %p10 : i64, i64)
  ^finish(%len: i64):
    %published = llvm.call @set_status_len(%len) : (i64) -> i64
    llvm.return %published : i64
  }

  llvm.mlir.global internal constant @m_buf_ambiguous("multiple buffers match") : !llvm.array<22 x i8>

  // Switch to a buffer by number, alternate token, or unambiguous name.
  llvm.func @buf_cmd_switch(%arg: i64, %force: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %none = llvm.mlir.constant(-1 : i64) : i64
    %unique = arith.constant false
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c24 = llvm.mlir.constant(24 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %c35 = llvm.mlir.constant(35 : i64) : i64
    %c88 = llvm.mlir.constant(88 : i64) : i64
    %max = llvm.mlir.constant(64 : i64) : i64
    %b0 = llvm.call @load_byte(%arg, %z) : (i64, i64) -> i64
    %empty = arith.cmpi eq, %b0, %z : i64
    cf.cond_br %empty, ^out, ^chkhash
  ^chkhash:
    %ishash = arith.cmpi eq, %b0, %c35 : i64
    cf.cond_br %ishash, ^hash_token, ^chknum
  ^hash_token:
    %tail = arith.addi %arg, %one : i64
    %end = llvm.call @skip_spaces(%tail) : (i64) -> i64
    %next = llvm.call @load_byte(%end, %z) : (i64, i64) -> i64
    %bare_hash = arith.cmpi eq, %next, %z : i64
    cf.cond_br %bare_hash, ^alt, ^byname
  ^alt:
    %cwp = llvm.mlir.addressof @g_cur_win : !llvm.ptr
    %cw = llvm.load %cwp : !llvm.ptr -> i64
    %ab = llvm.call @win_get(%cw, %c88) : (i64, i64) -> i64
    cf.br ^findnr(%ab : i64)
  ^chknum:
    %nr = llvm.call @cmd_positive_number(%arg) : (i64) -> i64
    %numbered = arith.cmpi ne, %nr, %z : i64
    cf.cond_br %numbered, ^findnr(%nr : i64), ^byname
  ^findnr(%wanted: i64):
    %slot = llvm.call @buf_find_by_nr(%wanted) : (i64) -> i64
    %found = arith.cmpi sge, %slot, %z : i64
    cf.cond_br %found, ^sw(%slot : i64), ^notfound
  ^byname:
    %saved = llvm.call @buf_save_active() : () -> i64
    %alen = llvm.call @strlen(%arg) : (i64) -> i64
    cf.br ^nloop(%z, %none, %z, %unique : i64, i64, i64, i1)
  ^nloop(%i: i64, %best: i64, %rank: i64, %ambiguous: i1):
    %done = arith.cmpi uge, %i, %max : i64
    cf.cond_br %done, ^name_result, ^nchk
  ^nchk:
    %act = llvm.call @buf_get(%i, %z) : (i64, i64) -> i64
    %lst = llvm.call @buf_get(%i, %c8) : (i64, i64) -> i64
    %ne = llvm.call @buf_get(%i, %c32) : (i64, i64) -> i64
    %ok1 = arith.andi %act, %lst : i64
    %ok2 = arith.andi %ok1, %ne : i64
    %on = arith.cmpi ne, %ok2, %z : i64
    cf.cond_br %on, ^name, ^nnext(%best, %rank, %ambiguous : i64, i64, i1)
  ^name:
    %path = llvm.call @buf_get(%i, %c24) : (i64, i64) -> i64
    %plen = llvm.call @strlen(%path) : (i64) -> i64
    %fits = arith.cmpi ule, %alen, %plen : i64
    cf.cond_br %fits, ^suffix, ^nnext(%best, %rank, %ambiguous : i64, i64, i1)
  ^suffix:
    %from = arith.subi %plen, %alen : i64
    %tail_path = arith.addi %path, %from : i64
    %eq = llvm.call @str_eq_n(%tail_path, %arg, %alen) : (i64, i64, i64) -> i64
    %exact = arith.cmpi ne, %eq, %z : i64
    cf.cond_br %exact, ^exact_suffix, ^partial_check
  ^exact_suffix:
    %full_path = arith.cmpi eq, %from, %z : i64
    cf.cond_br %full_path, ^sw(%i : i64), ^component
  ^component:
    %prior = arith.subi %from, %one : i64
    %byte = llvm.call @load_byte(%path, %prior) : (i64, i64) -> i64
    %slash = llvm.mlir.constant(47 : i64) : i64
    %boundary = arith.cmpi eq, %byte, %slash : i64
    cf.cond_br %boundary, ^match(%two : i64), ^match(%one : i64)
  ^partial_check:
    %stronger = arith.cmpi eq, %rank, %two : i64
    cf.cond_br %stronger, ^nnext(%best, %rank, %ambiguous : i64, i64, i1), ^partial
  ^partial:
    %pos = llvm.call @lsp_find(%path, %plen, %arg, %alen) : (i64, i64, i64, i64) -> i64
    %hit = arith.cmpi sge, %pos, %z : i64
    cf.cond_br %hit, ^match(%one : i64), ^nnext(%best, %rank, %ambiguous : i64, i64, i1)
  ^match(%quality: i64):
    %better = arith.cmpi ugt, %quality, %rank : i64
    %tied = arith.cmpi eq, %quality, %rank : i64
    %unclear = arith.ori %ambiguous, %tied : i1
    %next_ambiguous = arith.select %better, %unique, %unclear : i1
    %next_best = arith.select %better, %i, %best : i64
    %next_rank = arith.maxui %quality, %rank : i64
    cf.br ^nnext(%next_best, %next_rank, %next_ambiguous : i64, i64, i1)
  ^nnext(%candidate: i64, %quality_next: i64, %many: i1):
    %ni = arith.addi %i, %one : i64
    cf.br ^nloop(%ni, %candidate, %quality_next, %many : i64, i64, i64, i1)
  ^name_result:
    cf.cond_br %ambiguous, ^name_ambiguous, ^name_found
  ^name_ambiguous:
    %msg = llvm.mlir.addressof @m_buf_ambiguous : !llvm.ptr
    %len = llvm.mlir.constant(22 : i64) : i64
    %status = llvm.call @set_status_global(%msg, %len) : (!llvm.ptr, i64) -> i64
    cf.br ^out
  ^name_found:
    %has_name = arith.cmpi sge, %best, %z : i64
    cf.cond_br %has_name, ^sw(%best : i64), ^notfound
  ^sw(%target: i64):
    %cbp = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %current = llvm.load %cbp : !llvm.ptr -> i64
    %same = arith.cmpi eq, %target, %current : i64
    cf.cond_br %same, ^out, ^abandon
  ^abandon:
    %can = llvm.call @buf_can_abandon(%force) : (i64) -> i64
    %ok = arith.cmpi ne, %can, %z : i64
    cf.cond_br %ok, ^switch, ^dirty
  ^dirty:
    %dp = llvm.mlir.addressof @m_dirty : !llvm.ptr
    %c47 = llvm.mlir.constant(47 : i64) : i64
    %st = llvm.call @set_status_global(%dp, %c47) : (!llvm.ptr, i64) -> i64
    cf.br ^out
  ^switch:
    %r = llvm.call @buf_switch_in_win(%target) : (i64) -> i64
    cf.br ^out
  ^notfound:
    %nfp = llvm.mlir.addressof @m_buf_not_found : !llvm.ptr
    %c16n = llvm.mlir.constant(16 : i64) : i64
    %st2 = llvm.call @set_status_global(%nfp, %c16n) : (!llvm.ptr, i64) -> i64
    cf.br ^out
  ^out:
    llvm.return %z : i64
  }
