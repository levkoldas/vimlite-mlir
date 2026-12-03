// vimlite, implemented as MLIR.
//
// The sources listed in src/modules.txt are compiled by tools/vlc:
//   * canonicalize/CSE
//   * arith, cf, scf and func -> LLVM dialect
//   * vl.syscall -> llvm.inline_asm ("syscall")
//   * LLVM IR -> LLVM middle-end -> native ELF object
//
// The resulting program is a freestanding, libc-free editor. A document is
// stored in a contiguous anonymous mapping with a separate newline index.
//
// Addresses and ordinary scalar results are represented as i64.

// ---------------------------------------------------------------------------
// Immutable data
// ---------------------------------------------------------------------------
  llvm.mlir.global internal constant @esc_home("\1B[H") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @esc_clear("\1B[2J") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @esc_eol("\1B[K") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @esc_rev("\1B[7m") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @esc_reset("\1B[0m") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @esc_show_cursor("\1B[0m\1B[?25h") : !llvm.array<10 x i8>

// ---------------------------------------------------------------------------
// Modern terminal protocol strings.  Payloads (OSC 8/52/7, title, pointer and
// notification text) are assembled by the emitters in ui/output.mlir.
// ---------------------------------------------------------------------------
  llvm.mlir.global internal constant @osc8_prefix("\1B]8;id=") : !llvm.array<7 x i8>
  llvm.mlir.global internal constant @osc8_close("\1B]8;;\1B\5C") : !llvm.array<7 x i8>
  llvm.mlir.global internal constant @osc52_prefix("\1B]52;c;") : !llvm.array<7 x i8>
  llvm.mlir.global internal constant @osc7_prefix("\1B]7;file://") : !llvm.array<11 x i8>
  llvm.mlir.global internal constant @title_prefix("\1B]0;vimlite - ") : !llvm.array<14 x i8>
  llvm.mlir.global internal constant @osc_st("\1B\5C") : !llvm.array<2 x i8>
  llvm.mlir.global internal constant @mouse_on("\1B[?1006h\1B[?1002h") : !llvm.array<16 x i8>
  llvm.mlir.global internal constant @mouse_off("\1B[?1002l\1B[?1006l") : !llvm.array<16 x i8>
  llvm.mlir.global internal constant @mouse_motion_on("\1B[?1003h") : !llvm.array<8 x i8>
  llvm.mlir.global internal constant @mouse_motion_off("\1B[?1003l") : !llvm.array<8 x i8>
  llvm.mlir.global internal constant @focus_on("\1B[?1004h") : !llvm.array<8 x i8>
  llvm.mlir.global internal constant @focus_off("\1B[?1004l") : !llvm.array<8 x i8>
  llvm.mlir.global internal constant @paste_on("\1B[?2004h") : !llvm.array<8 x i8>
  llvm.mlir.global internal constant @paste_off("\1B[?2004l") : !llvm.array<8 x i8>
  llvm.mlir.global internal constant @alt_on("\1B[?1049h") : !llvm.array<8 x i8>
  llvm.mlir.global internal constant @alt_off("\1B[?1049l") : !llvm.array<8 x i8>
  llvm.mlir.global internal constant @cursor_hide("\1B[?25l") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @sync_on("\1B[?2026h") : !llvm.array<8 x i8>
  llvm.mlir.global internal constant @sync_off("\1B[?2026l") : !llvm.array<8 x i8>
  llvm.mlir.global internal constant @kitty_push("\1B[>1u") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @kitty_pop("\1B[<u") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @kitty_query("\1B[?u") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @modify_other_on("\1B[>4;2m") : !llvm.array<7 x i8>
  llvm.mlir.global internal constant @modify_other_off("\1B[>4;0m") : !llvm.array<7 x i8>
  llvm.mlir.global internal constant @query_da1("\1B[c") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @query_osc52("\1B]52;c;?\1B\5C") : !llvm.array<10 x i8>
  llvm.mlir.global internal constant @pointer_prefix("\1B]22;") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @notify_prefix("\1B]9;") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @s_pointer_default("default") : !llvm.array<7 x i8>
  llvm.mlir.global internal constant @s_pointer_text("text") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @s_env_term_caps("VIMLITE_TERM_CAPS=") : !llvm.array<18 x i8>
  llvm.mlir.global internal constant @s_env_term_disable("VIMLITE_TERM_DISABLE=") : !llvm.array<21 x i8>
  llvm.mlir.global internal constant @s_env_altscreen("VIMLITE_ALTSCREEN=") : !llvm.array<18 x i8>
  llvm.mlir.global internal constant @s_env_hostname("HOSTNAME=") : !llvm.array<9 x i8>
  llvm.mlir.global internal constant @s_base64("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/") : !llvm.array<64 x i8>
  llvm.mlir.global internal constant @s_cap_kitty("kitty\00") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @s_cap_osc8("osc8\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @s_cap_osc52("osc52\00") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @s_cap_mouse("mouse\00") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @s_cap_focus("focus\00") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @s_cap_paste("paste\00") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @s_cap_sync("sync\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @s_cap_graphics("graphics\00") : !llvm.array<9 x i8>
  llvm.mlir.global internal constant @s_cap_alt("altscreen\00") : !llvm.array<10 x i8>
  llvm.mlir.global internal constant @s_cap_pointer("pointer\00") : !llvm.array<8 x i8>
  llvm.mlir.global internal constant @s_cap_all("all\00") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @s_one("1\00") : !llvm.array<2 x i8>
  llvm.mlir.global internal constant @s_rep_csi_priv("\1B[?") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_localhost("localhost\00") : !llvm.array<10 x i8>
  llvm.mlir.global internal constant @s_uri_http("http://") : !llvm.array<7 x i8>
  llvm.mlir.global internal constant @s_uri_https("https://") : !llvm.array<8 x i8>
  llvm.mlir.global internal constant @s_uri_ftp("ftp://") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @s_uri_mailto("mailto:") : !llvm.array<7 x i8>
  llvm.mlir.global internal constant @s_uri_filelink("file://") : !llvm.array<7 x i8>
  llvm.mlir.global internal constant @s_cap_kittyimg("kittyimg\00") : !llvm.array<9 x i8>
  llvm.mlir.global internal constant @s_cap_iterm("iterm\00") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @s_newline("\n") : !llvm.array<1 x i8>
  llvm.mlir.global internal constant @s_tilde("~") : !llvm.array<1 x i8>
  llvm.mlir.global internal constant @s_spaces("   ") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_dirty_mark(" [+]") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @s_normal(" NORMAL ") : !llvm.array<8 x i8>
  llvm.mlir.global internal constant @s_preview(" PREVIEW ") : !llvm.array<9 x i8>
  llvm.mlir.global internal constant @s_oil_label(" OIL ") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @s_insert(" INSERT ") : !llvm.array<8 x i8>
  llvm.mlir.global internal constant @s_unnamed("[No Name]") : !llvm.array<9 x i8>
  llvm.mlir.global internal constant @s_slash("/") : !llvm.array<1 x i8>
  llvm.mlir.global internal constant @s_question("?") : !llvm.array<1 x i8>
  llvm.mlir.global internal constant @s_colon(":") : !llvm.array<1 x i8>
  llvm.mlir.global internal constant @s_xdg_open("/usr/bin/xdg-open\00") : !llvm.array<18 x i8>
  llvm.mlir.global internal constant @s_dotdot("../\00") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @s_slash2("/") : !llvm.array<1 x i8>
  llvm.mlir.global internal constant @s_permchars("rwxrwxrwx") : !llvm.array<9 x i8>
  llvm.mlir.global internal constant @s_env_icon_font("OIL_ICON_FONT=") : !llvm.array<14 x i8>
  llvm.mlir.global internal constant @s_nerd("nerd") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @s_env_home("HOME=") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @s_trash_all("oil-trash://all/") : !llvm.array<16 x i8>

  llvm.mlir.global internal constant @m_insert("-- INSERT --") : !llvm.array<12 x i8>
  llvm.mlir.global internal constant @m_written("written") : !llvm.array<7 x i8>
  llvm.mlir.global internal constant @m_dirty("No write since last change (use :q! to discard)") : !llvm.array<47 x i8>
  llvm.mlir.global internal constant @m_no_name("No file name; use :w filename") : !llvm.array<29 x i8>
  llvm.mlir.global internal constant @m_open_error("Could not open file") : !llvm.array<19 x i8>
  llvm.mlir.global internal constant @m_write_error("Could not write file") : !llvm.array<20 x i8>
  llvm.mlir.global internal constant @m_bad_command("Unknown command (try :w, :w file, :q, :q!)") : !llvm.array<42 x i8>
  llvm.mlir.global internal constant @m_no_undo("Nothing to undo") : !llvm.array<15 x i8>
  llvm.mlir.global internal constant @m_no_redo("No redo available") : !llvm.array<17 x i8>
  llvm.mlir.global internal constant @m_undone("undo") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @m_redone("redo") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @m_history_memory("Could not allocate undo state") : !llvm.array<29 x i8>
  llvm.mlir.global internal constant @m_match("match") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @m_not_found("pattern not found") : !llvm.array<17 x i8>
  llvm.mlir.global internal constant @m_visual("-- VISUAL --") : !llvm.array<12 x i8>
  llvm.mlir.global internal constant @m_yanked("yanked") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @m_deleted("deleted") : !llvm.array<7 x i8>
  llvm.mlir.global internal constant @m_pasted("pasted") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @m_jump("jump") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @m_search_memory("Not enough memory to grow the search pattern") : !llvm.array<44 x i8>
  llvm.mlir.global internal constant @m_no_match("no match") : !llvm.array<8 x i8>
  llvm.mlir.global internal constant @m_read_error("Could not read file") : !llvm.array<19 x i8>
  llvm.mlir.global internal constant @m_repeat("repeat") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @m_oil_ready("Oil: Enter select, - parent, g. hidden, Ctrl-L refresh") : !llvm.array<54 x i8>
  llvm.mlir.global internal constant @m_recording("recording") : !llvm.array<9 x i8>
  llvm.mlir.global internal constant @m_macro_saved("macro saved") : !llvm.array<11 x i8>
  llvm.mlir.global internal constant @m_macro_played("macro played") : !llvm.array<12 x i8>
  llvm.mlir.global internal constant @m_number_on("number on") : !llvm.array<9 x i8>
  llvm.mlir.global internal constant @m_number_off("number off") : !llvm.array<10 x i8>
  llvm.mlir.global internal constant @m_incsearch_on("incsearch on") : !llvm.array<12 x i8>
  llvm.mlir.global internal constant @m_incsearch_off("incsearch off") : !llvm.array<13 x i8>
  llvm.mlir.global internal @g_wrapscan(1 : i64) : i64
  llvm.mlir.global internal constant @s_wrapscan("wrapscan\00") : !llvm.array<9 x i8>
  llvm.mlir.global internal constant @s_nowrapscan("nowrapscan\00") : !llvm.array<11 x i8>
  llvm.mlir.global internal constant @m_wrapscan_on("wrapscan on") : !llvm.array<11 x i8>
  llvm.mlir.global internal constant @m_wrapscan_off("wrapscan off") : !llvm.array<12 x i8>
  llvm.mlir.global internal constant @m_hlsearch_on("hlsearch on") : !llvm.array<11 x i8>
  llvm.mlir.global internal constant @m_hlsearch_off("hlsearch off") : !llvm.array<12 x i8>
  llvm.mlir.global internal constant @m_expandtab_on("expandtab on") : !llvm.array<12 x i8>
  llvm.mlir.global internal constant @m_expandtab_off("expandtab off") : !llvm.array<13 x i8>
  llvm.mlir.global internal constant @m_tabstop_set("tabstop set") : !llvm.array<11 x i8>
  llvm.mlir.global internal constant @m_shiftwidth_set("shiftwidth set") : !llvm.array<14 x i8>
  llvm.mlir.global internal constant @m_bad_pattern("E33: Invalid pattern") : !llvm.array<20 x i8>
  llvm.mlir.global internal constant @m_fold_summary("+-- fold") : !llvm.array<8 x i8>
  llvm.mlir.global internal constant @m_grep_none("no matches" ) : !llvm.array<10 x i8>
  llvm.mlir.global internal constant @m_grep_done("matches in quickfix") : !llvm.array<19 x i8>
  llvm.mlir.global internal constant @m_make_done("make finished") : !llvm.array<13 x i8>
  llvm.mlir.global internal constant @s_search_hl("\1B[43m") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @cmd_s("s\00") : !llvm.array<2 x i8>
  llvm.mlir.global internal constant @cmd_grep("grep\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @cmd_make("make\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @arg_grep_flags("-rHnEZI\00") : !llvm.array<8 x i8>
  llvm.mlir.global internal constant @arg_dashdash("--\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @arg_dot(".\00") : !llvm.array<2 x i8>
  llvm.mlir.global internal constant @arg_grep_path("/usr/bin/grep\00") : !llvm.array<14 x i8>
  llvm.mlir.global internal constant @arg_make_path("/usr/bin/make\00") : !llvm.array<14 x i8>
  llvm.mlir.global internal constant @cmd_sub("substitute\00") : !llvm.array<11 x i8>
  llvm.mlir.global internal constant @cmd_split("split\00") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @cmd_vsplit("vsplit\00") : !llvm.array<7 x i8>
  llvm.mlir.global internal constant @cmd_tabnew("tabnew\00") : !llvm.array<7 x i8>
  llvm.mlir.global internal constant @cmd_tabnext("tabnext\00") : !llvm.array<8 x i8>
  llvm.mlir.global internal constant @cmd_tabprev("tabprev\00") : !llvm.array<8 x i8>
  llvm.mlir.global internal constant @cmd_only("only\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @cmd_close("close\00") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @cmd_copen("copen\00") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @cmd_normal("normal\00") : !llvm.array<7 x i8>
  llvm.mlir.global internal constant @cmd_cclose("cclose\00") : !llvm.array<7 x i8>
  llvm.mlir.global internal constant @s_incsearch("incsearch\00") : !llvm.array<10 x i8>
  llvm.mlir.global internal constant @s_noincsearch("noincsearch\00") : !llvm.array<12 x i8>
  llvm.mlir.global internal constant @s_hlsearch("hlsearch\00") : !llvm.array<9 x i8>
  llvm.mlir.global internal constant @s_nohlsearch("nohlsearch\00") : !llvm.array<11 x i8>
  llvm.mlir.global internal constant @s_expandtab("expandtab\00") : !llvm.array<10 x i8>
  llvm.mlir.global internal constant @s_noexpandtab("noexpandtab\00") : !llvm.array<12 x i8>
  llvm.mlir.global internal constant @s_tabstop("tabstop\00") : !llvm.array<8 x i8>
  llvm.mlir.global internal constant @s_shiftwidth("shiftwidth\00") : !llvm.array<11 x i8>
  llvm.mlir.global internal constant @m_relnum_on("relativenumber on") : !llvm.array<17 x i8>
  llvm.mlir.global internal constant @m_relnum_off("relativenumber off") : !llvm.array<18 x i8>
  llvm.mlir.global internal constant @m_ic_on("ignorecase on") : !llvm.array<13 x i8>
  llvm.mlir.global internal constant @m_ic_off("ignorecase off") : !llvm.array<14 x i8>
  llvm.mlir.global internal constant @m_oil_unsaved("Write Oil changes before navigating") : !llvm.array<35 x i8>
  llvm.mlir.global internal constant @m_oil_refresh_confirm("Discard staged Oil changes and refresh? [y/N]") : !llvm.array<45 x i8>
  llvm.mlir.global internal constant @m_oil_confirm("Apply directory changes? [y/N]") : !llvm.array<30 x i8>
  llvm.mlir.global internal constant @m_oil_cancelled("Directory changes cancelled") : !llvm.array<27 x i8>
  llvm.mlir.global internal constant @m_oil_clean("No directory changes") : !llvm.array<20 x i8>
  llvm.mlir.global internal constant @m_oil_applied("Directory changes applied") : !llvm.array<25 x i8>
  llvm.mlir.global internal constant @m_oil_apply_error("Could not apply all directory changes") : !llvm.array<37 x i8>
  llvm.mlir.global internal constant @m_oil_sort_prompt("Sort keys: n name, t type, z size, m modified, c changed, a accessed, b born, r reverse, Esc cancel") : !llvm.array<99 x i8>
  llvm.mlir.global internal constant @m_oil_columns_prompt("Columns: i icon, t type, z size, p permissions, m mtime, c ctime, a atime, b birthtime, n none, Esc done") : !llvm.array<104 x i8>
  llvm.mlir.global internal constant @m_oil_cwd_changed("Process working directory changed") : !llvm.array<33 x i8>
  llvm.mlir.global internal constant @m_oil_cwd_failed("Could not change process working directory") : !llvm.array<42 x i8>
  llvm.mlir.global internal constant @m_oil_trash_on("Oil deletes will move entries to Trash") : !llvm.array<38 x i8>
  llvm.mlir.global internal constant @m_oil_trash_off("Oil deletes will be permanent") : !llvm.array<29 x i8>
  llvm.mlir.global internal constant @m_oil_chmod_prompt("Permissions octal (0000-7777), Enter stage, Esc cancel: ") : !llvm.array<56 x i8>
  llvm.mlir.global internal constant @m_oil_chmod_staged("Permissions change staged; :w to apply") : !llvm.array<38 x i8>
  llvm.mlir.global internal constant @m_oil_chmod_invalid("Select an existing entry to change permissions") : !llvm.array<46 x i8>
  llvm.mlir.global internal constant @m_oil_chmod_unavailable("Cannot change permissions in Trash") : !llvm.array<34 x i8>
  llvm.mlir.global internal constant @m_oil_copied("Entry copied to Oil clipboard") : !llvm.array<29 x i8>
  llvm.mlir.global internal constant @m_oil_copy_invalid("Select an original entry with y first") : !llvm.array<37 x i8>
  llvm.mlir.global internal constant @m_oil_copy_staged("Copy staged; edit its name before saving") : !llvm.array<40 x i8>
  llvm.mlir.global internal constant @m_oil_clipboard_copied("Entry path copied to system clipboard") : !llvm.array<37 x i8>
  llvm.mlir.global internal constant @m_oil_clipboard_unavailable("System clipboard unavailable or not a local path") : !llvm.array<48 x i8>
  llvm.mlir.global internal constant @s_help_text("Oil: Enter open files/directories; - parent; _ process cwd\0ACtrl-S vertical split; Ctrl-H horizontal split\0ACtrl-T open file tab; gt/gT cycle Oil and file tabs\0ACtrl-P preview; Ctrl-C close Oil\0ACtrl-L refresh; prompt before discarding staged edits\0A` global cwd; g~ tab-local cwd\0Ag. hidden; gs sort keys; gC choose columns\0AgS/gM size/mtime sort; gI case; gN natural order\0AgR chmod; gD delete to Trash; g\5C browse Trash\0Agx external open; g! terminal; g: edit entry path\0AgY copy; gP paste URI; gQ qf / gA append / gL loclist\0Ai/o create or rename; trailing / creates a directory\0Add remove row; D delete from cursor to name end\0Ay/p copy entry; u undo; Ctrl-R redo listing edit\0A/ ? search; n/N repeat; w/b/e word motions\0A0/^/$ line motions; gg/G first and last entry\0APageUp/PageDown and Ctrl-F/B scroll a full page\0ACtrl-U/D half-page scroll; zH/zL horizontal scroll\0AEnter ../ for parent; Enter a directory to enter it\0A:w applies staged changes; confirm the operation plan\0A:q close Oil; :q! discard staged listing edits\0AEsc closes preview or help; q closes this help panel\0AHelp scrolls with j/k, Ctrl-F/B, and PageUp/PageDown") : !llvm.array<1114 x i8>
  llvm.mlir.global internal constant @m_help_footer("j/k or PageUp/PageDown to scroll  |  Esc or q close") : !llvm.array<51 x i8>
  llvm.mlir.global internal constant @m_oil_external_open("Opened entry externally") : !llvm.array<23 x i8>
  llvm.mlir.global internal constant @m_oil_external_error("Could not open entry externally (xdg-open)") : !llvm.array<42 x i8>
  llvm.mlir.global internal constant @m_oil_preview_unavailable("No regular file under cursor to preview") : !llvm.array<39 x i8>
  llvm.mlir.global internal constant @m_oil_tab_error("Could not allocate tab snapshot") : !llvm.array<31 x i8>
  llvm.mlir.global internal constant @m_oil_too_many("Oil entry path too long or memory unavailable") : !llvm.array<45 x i8>
  llvm.mlir.global internal constant @m_oil_chmod_missing("Cannot change permissions for a removed entry") : !llvm.array<45 x i8>
  llvm.mlir.global internal constant @m_oil_help("Oil: Enter open, g: edit path, D delete, y/p copy, gR chmod, gs sort, gC columns, gQ quickfix, gI/gN, `/g~ cd, gY/gP clipboard, gx open, g! shell, Ctrl-P preview, Ctrl-S/H split, Ctrl-T tabs, gt/gT cycle, gD trash mode") : !llvm.array<218 x i8>
  llvm.mlir.global internal constant @m_oil_help_open("Oil keymaps opened; j/k or PageUp/PageDown scroll, Esc closes") : !llvm.array<61 x i8>
  llvm.mlir.global internal constant @s_bar("|") : !llvm.array<1 x i8>

// ---------------------------------------------------------------------------
// Mutable state
// ---------------------------------------------------------------------------
  llvm.mlir.global internal @g_arena(0 : i64) : i64
  llvm.mlir.global internal @g_path(0 : i64) : i64
  llvm.mlir.global internal @g_cmd(0 : i64) : i64
  llvm.mlir.global internal @g_search(0 : i64) : i64
  llvm.mlir.global internal @g_search_cap(0 : i64) : i64
  llvm.mlir.global internal @g_last(0 : i64) : i64
  llvm.mlir.global internal @g_last_cap(0 : i64) : i64
  llvm.mlir.global internal @g_status(0 : i64) : i64
  llvm.mlir.global internal @g_out(0 : i64) : i64
  llvm.mlir.global internal @g_in(0 : i64) : i64
  llvm.mlir.global internal @g_term(0 : i64) : i64
  llvm.mlir.global internal @g_oldterm(0 : i64) : i64
  llvm.mlir.global internal @g_winsize(0 : i64) : i64
  llvm.mlir.global internal @g_stat(0 : i64) : i64
  llvm.mlir.global internal @g_numbuf(0 : i64) : i64
  llvm.mlir.global internal @g_col_cache_valid(0 : i64) : i64
  llvm.mlir.global internal @g_col_cache_cursor(0 : i64) : i64
  llvm.mlir.global internal @g_col_cache_line(0 : i64) : i64
  llvm.mlir.global internal @g_col_cache_col(0 : i64) : i64
  llvm.mlir.global internal @g_envp(0 : i64) : i64
  llvm.mlir.global internal @g_oil_cwd(0 : i64) : i64
  llvm.mlir.global internal @g_oil_statx(0 : i64) : i64
  llvm.mlir.global internal @g_oil_lstat(0 : i64) : i64
  // Packed child path and selected basename, each NUL-terminated.
  llvm.mlir.global internal @g_oil_mem_path(0 : i64) : i64
  llvm.mlir.global internal @g_oil_mem_path_cap(0 : i64) : i64
  llvm.mlir.global internal @g_oil_mem_sel(0 : i64) : i64
  llvm.mlir.global internal constant @m_qf_ready("Quickfix list updated; use :cnext, :cprev, :cfirst, :clast") : !llvm.array<58 x i8>
  llvm.mlir.global internal constant @m_loc_ready("Location list updated; use :lnext, :lprev, :lfirst, :llast") : !llvm.array<58 x i8>
  llvm.mlir.global internal constant @m_oil_qf_failed("Could not allocate the Oil quickfix list") : !llvm.array<40 x i8>
  llvm.mlir.global internal constant @m_oil_qf_empty("The quickfix list is empty or has no next entry") : !llvm.array<47 x i8>
  llvm.mlir.global internal constant @m_oil_qf_no_previous("No previous quickfix entry") : !llvm.array<26 x i8>
  llvm.mlir.global internal @g_qf_paths(0 : i64) : i64
  llvm.mlir.global internal @g_qf_paths_cap(0 : i64) : i64
  llvm.mlir.global internal @g_qf_used(1 : i64) : i64
  llvm.mlir.global internal @g_qf_offsets(0 : i64) : i64
  llvm.mlir.global internal @g_qf_offsets_cap(0 : i64) : i64
  llvm.mlir.global internal @g_qf_count(0 : i64) : i64
  llvm.mlir.global internal @g_qf_index(-1 : i64) : i64
  llvm.mlir.global internal @g_loc_paths(0 : i64) : i64
  llvm.mlir.global internal @g_loc_paths_cap(0 : i64) : i64
  llvm.mlir.global internal @g_loc_used(1 : i64) : i64
  llvm.mlir.global internal @g_loc_offsets(0 : i64) : i64
  llvm.mlir.global internal @g_loc_offsets_cap(0 : i64) : i64
  llvm.mlir.global internal @g_loc_count(0 : i64) : i64
  llvm.mlir.global internal @g_loc_index(-1 : i64) : i64
  llvm.mlir.global internal @g_proc_status(0 : i64) : i64
  llvm.mlir.global internal @g_proc_argv(0 : i64) : i64
  llvm.mlir.global internal @g_proc_argv_cap(0 : i64) : i64
  llvm.mlir.global internal @g_clip_out(0 : i64) : i64
  llvm.mlir.global internal @g_clip_out_cap(0 : i64) : i64
  llvm.mlir.global internal @g_clip_out_len(0 : i64) : i64
  llvm.mlir.global internal @g_uri_path(0 : i64) : i64
  llvm.mlir.global internal @g_uri_path_cap(0 : i64) : i64
  llvm.mlir.global internal @g_ext_srcs(0 : i64) : i64
  llvm.mlir.global internal @g_ext_srcs_cap(0 : i64) : i64
  llvm.mlir.global internal @g_ext_cut(0 : i64) : i64
  llvm.mlir.global internal @g_ext_cut_cap(0 : i64) : i64
  llvm.mlir.global internal @g_ext_count(0 : i64) : i64
  llvm.mlir.global internal @g_trash_view(0 : i64) : i64
  llvm.mlir.global internal @g_trash_aggregate(0 : i64) : i64
  llvm.mlir.global internal @g_trash_files_url(0 : i64) : i64
  llvm.mlir.global internal @g_trash_files_url_cap(0 : i64) : i64
  llvm.mlir.global internal @g_trash_return_cwd(0 : i64) : i64
  llvm.mlir.global internal @g_trash_return_cwd_cap(0 : i64) : i64
  llvm.mlir.global internal @g_trash_sources(0 : i64) : i64
  llvm.mlir.global internal @g_trash_sources_cap(0 : i64) : i64
  llvm.mlir.global internal @g_trash_aliases(0 : i64) : i64
  llvm.mlir.global internal @g_trash_aliases_cap(0 : i64) : i64
  llvm.mlir.global internal constant @m_source_prefix("Source: ") : !llvm.array<8 x i8>
  llvm.mlir.global internal constant @m_oil_trash_unavailable("Trash unavailable: set HOME or XDG_DATA_HOME") : !llvm.array<44 x i8>
  llvm.mlir.global internal constant @m_trash_delete_on("Oil deletes will move entries to Trash") : !llvm.array<38 x i8>
  llvm.mlir.global internal constant @m_trash_delete_off("Oil deletes will be permanent") : !llvm.array<29 x i8>
  llvm.mlir.global internal constant @s_op_trash_path("trash-path\00") : !llvm.array<11 x i8>
  llvm.mlir.global internal constant @s_op_trash_list("trash-list\00") : !llvm.array<11 x i8>
  llvm.mlir.global internal constant @s_op_trash_list_remote("trash-list-remote\00") : !llvm.array<18 x i8>
  llvm.mlir.global internal constant @s_op_trash_rm_remote("trash-rm-remote\00") : !llvm.array<16 x i8>
  llvm.mlir.global internal constant @s_op_trash_restore("trash-restore-remote\00") : !llvm.array<21 x i8>
  llvm.mlir.global internal constant @s_info_name("info\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @s_op_trash_put("trash-put\00") : !llvm.array<10 x i8>
  llvm.mlir.global internal @g_use_trash(0 : i64) : i64
  llvm.mlir.global internal @g_remote_out(0 : i64) : i64
  llvm.mlir.global internal @g_remote_out_cap(0 : i64) : i64
  llvm.mlir.global internal @g_remote_out_len(0 : i64) : i64
  llvm.mlir.global internal @g_remote_file_active(0 : i64) : i64
  llvm.mlir.global internal constant @s_ssh_prefix("oil-ssh://") : !llvm.array<10 x i8>
  llvm.mlir.global internal constant @s_s3_prefix("oil-s3://") : !llvm.array<9 x i8>
  llvm.mlir.global internal constant @s_s3_scheme("s3://") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @m_remote_read_error("Could not read remote file") : !llvm.array<26 x i8>
  llvm.mlir.global internal constant @m_remote_write_error("Could not write remote file") : !llvm.array<27 x i8>
  llvm.mlir.global internal constant @m_shell_returned("Returned from shell") : !llvm.array<19 x i8>
  llvm.mlir.global internal constant @m_shell_failed("Could not start shell") : !llvm.array<21 x i8>
  llvm.mlir.global internal constant @m_shell_unavailable("No shell is available for this Oil directory") : !llvm.array<44 x i8>
  llvm.mlir.global internal constant @s_bin_sh("/bin/sh\00") : !llvm.array<8 x i8>
  llvm.mlir.global internal constant @s_sh_name("sh\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_op_list("list\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @s_op_get("get\00") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @s_op_put("put\00") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @s_op_mv("mv\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_op_rm("rm\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_op_mkdir("mkdir\00") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @s_op_touch("touch\00") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @s_op_copy("copy\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @s_op_chmod("chmod\00") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @s_env_clip_copy("OIL_CLIP_COPY") : !llvm.array<13 x i8>
  llvm.mlir.global internal constant @s_env_clip_copy_arg("OIL_CLIP_COPY_ARG") : !llvm.array<17 x i8>
  llvm.mlir.global internal constant @s_env_clip_paste("OIL_CLIP_PASTE") : !llvm.array<14 x i8>
  llvm.mlir.global internal constant @s_env_clip_paste_arg("OIL_CLIP_PASTE_ARG") : !llvm.array<18 x i8>
  llvm.mlir.global internal constant @s_env_desktop("XDG_CURRENT_DESKTOP") : !llvm.array<19 x i8>
  llvm.mlir.global internal constant @s_gnome("GNOME") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @s_uri_gnome("copy\nfile://") : !llvm.array<12 x i8>
  llvm.mlir.global internal constant @s_uri_gnome_cut("cut\nfile://") : !llvm.array<11 x i8>
  llvm.mlir.global internal constant @s_uri_copyline("copy") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @s_uri_cutline("cut") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_file_uri("file://") : !llvm.array<7 x i8>
  llvm.mlir.global internal @g_buffers(0 : i64) : i64
  llvm.mlir.global internal @g_buf_next_nr(1 : i64) : i64
  llvm.mlir.global internal @g_cur_buf(0 : i64) : i64
  llvm.mlir.global internal @g_wins(0 : i64) : i64
  llvm.mlir.global internal @g_cur_win(0 : i64) : i64
  llvm.mlir.global internal @g_nodes(0 : i64) : i64
  llvm.mlir.global internal @g_tabs(0 : i64) : i64
  llvm.mlir.global internal @g_tab_order(0 : i64) : i64
  llvm.mlir.global internal @g_tab_count(1 : i64) : i64
  llvm.mlir.global internal @g_tab_cur_pos(0 : i64) : i64
  llvm.mlir.global internal @g_cur_tab(0 : i64) : i64
  llvm.mlir.global internal @g_buf_tmp_path(0 : i64) : i64
  llvm.mlir.global internal @g_hidden(0 : i64) : i64
  llvm.mlir.global internal @g_syntax_dirty(0 : i64) : i64
  llvm.mlir.global internal @g_hl_range_start(0 : i64) : i64
  llvm.mlir.global internal @g_hl_range_end(0 : i64) : i64
  llvm.mlir.global internal @g_syntax_timed_out(0 : i64) : i64
  llvm.mlir.global internal @g_lsp_version(0 : i64) : i64
  llvm.mlir.global internal constant @m_buf_deleted("buffer deleted") : !llvm.array<14 x i8>
  llvm.mlir.global internal constant @m_buf_not_found("buffer not found") : !llvm.array<16 x i8>
  llvm.mlir.global internal constant @m_last_tab("Cannot close last tab") : !llvm.array<21 x i8>
  llvm.mlir.global internal constant @m_all_written("all written") : !llvm.array<11 x i8>
  llvm.mlir.global internal constant @m_write_all_error("Could not write all buffers") : !llvm.array<27 x i8>
  llvm.mlir.global internal constant @m_hidden_on("hidden on") : !llvm.array<9 x i8>
  llvm.mlir.global internal constant @m_hidden_off("hidden off") : !llvm.array<10 x i8>
  llvm.mlir.global internal constant @s_hidden("hidden\00") : !llvm.array<7 x i8>
  llvm.mlir.global internal constant @s_nohidden("nohidden\00") : !llvm.array<9 x i8>
  llvm.mlir.global internal @g_oil_name(0 : i64) : i64
  llvm.mlir.global internal @g_oil_fullpath(0 : i64) : i64
  llvm.mlir.global internal @g_oil_dirbuf(0 : i64) : i64
  llvm.mlir.global internal @g_oil_float_content_rows(0 : i64) : i64

  llvm.mlir.global internal @g_oil_active(0 : i64) : i64
  llvm.mlir.global internal constant @s_opt_trash("--trash\00") : !llvm.array<8 x i8>
  llvm.mlir.global internal constant @s_opt_float("--float\00") : !llvm.array<8 x i8>
  llvm.mlir.global internal constant @s_opt_toggle("--toggle-float\00") : !llvm.array<15 x i8>
  llvm.mlir.global internal @g_oil_float_fullscreen(0 : i64) : i64
  llvm.mlir.global internal @g_oil_float_active(0 : i64) : i64
  llvm.mlir.global internal @g_oil_show_hidden(0 : i64) : i64
  llvm.mlir.global internal @g_oil_has_parent(0 : i64) : i64
  llvm.mlir.global internal @g_oil_nerd_font(0 : i64) : i64
  llvm.mlir.global internal @g_oil_columns_custom(0 : i64) : i64
  llvm.mlir.global internal @g_oil_custom_mask(0 : i64) : i64
  llvm.mlir.global internal @g_oil_column_mode(0 : i64) : i64
  llvm.mlir.global internal @g_oil_line_origin_count(0 : i64) : i64
  llvm.mlir.global internal @g_oil_file_from_oil(0 : i64) : i64

  llvm.mlir.global internal @g_oil_count(0 : i64) : i64
  llvm.mlir.global internal @g_oil_orig(0 : i64) : i64
  llvm.mlir.global internal @g_oil_orig_cap(0 : i64) : i64
  llvm.mlir.global internal @g_oil_names(0 : i64) : i64
  llvm.mlir.global internal @g_oil_names_cap(0 : i64) : i64
  llvm.mlir.global internal @g_oil_names_len(0 : i64) : i64
  llvm.mlir.global internal @g_oil_display(0 : i64) : i64
  llvm.mlir.global internal @g_oil_display_cap(0 : i64) : i64
  llvm.mlir.global internal @g_oil_line_origin(0 : i64) : i64
  llvm.mlir.global internal @g_oil_line_origin_cap(0 : i64) : i64
  llvm.mlir.global internal @g_oil_preview(0 : i64) : i64
  llvm.mlir.global internal @g_oil_preview_active(0 : i64) : i64
  llvm.mlir.global internal @g_oil_preview_len(0 : i64) : i64
  llvm.mlir.global internal @g_oil_preview_cap(0 : i64) : i64
  llvm.mlir.global internal @g_oil_preview_cursor(0 : i64) : i64
  llvm.mlir.global internal @g_oil_preview_rowoff(0 : i64) : i64
  llvm.mlir.global internal @g_oil_preview_coloff(0 : i64) : i64
  llvm.mlir.global internal @g_oil_preview_z(0 : i64) : i64
  llvm.mlir.global internal @g_oil_preview_lines(0 : i64) : i64
  llvm.mlir.global internal constant @m_oil_tab_cwd_changed("Tab-local Oil directory changed") : !llvm.array<31 x i8>
  llvm.mlir.global internal @g_oil_help_active(0 : i64) : i64
  llvm.mlir.global internal @g_oil_help_scroll(0 : i64) : i64
  llvm.mlir.global internal @g_help_max_scroll(0 : i64) : i64
  llvm.mlir.global internal @g_help_content_rows(0 : i64) : i64
  llvm.mlir.global internal @g_oil_sort_prompt(0 : i64) : i64
  llvm.mlir.global internal @g_oil_column_prompt(0 : i64) : i64
  llvm.mlir.global internal constant @m_oil_nav_write("Write Oil changes before navigating") : !llvm.array<35 x i8>
  llvm.mlir.global internal @g_oil_chmod_prompt(0 : i64) : i64
  llvm.mlir.global internal @g_oil_chmod_ids(0 : i64) : i64
  llvm.mlir.global internal @g_oil_chmod_modes(0 : i64) : i64
  llvm.mlir.global internal @g_oil_chmod_cap(0 : i64) : i64
  llvm.mlir.global internal @g_oil_chmod_buf(0 : i64) : i64
  llvm.mlir.global internal @g_oil_chmod_len(0 : i64) : i64
  llvm.mlir.global internal @g_oil_refresh_confirm(0 : i64) : i64
  llvm.mlir.global internal @g_oil_confirm_pending(0 : i64) : i64
  llvm.mlir.global internal @g_oil_confirm_answer(0 : i64) : i64
  llvm.mlir.global internal @g_oil_clipboard(0 : i64) : i64
  llvm.mlir.global internal @g_oil_clipboard_len(0 : i64) : i64
  llvm.mlir.global internal @g_oil_clipboard_cap(0 : i64) : i64
  llvm.mlir.global internal @g_oil_yank_name(0 : i64) : i64
  llvm.mlir.global internal @g_oil_yank_cap(0 : i64) : i64
  llvm.mlir.global internal @g_oil_yank_type(0 : i64) : i64
  llvm.mlir.global internal @g_oil_copy_paths(0 : i64) : i64
  llvm.mlir.global internal @g_oil_copy_paths_cap(0 : i64) : i64
  llvm.mlir.global internal @g_oil_copy_paths_len(0 : i64) : i64
  llvm.mlir.global internal @g_oil_yank_valid(0 : i64) : i64
  llvm.mlir.global internal @g_oil_yank_path(0 : i64) : i64
  llvm.mlir.global internal @g_oil_yank_path_cap(0 : i64) : i64
  llvm.mlir.global internal @g_oil_pending_layer(0 : i64) : i64
  llvm.mlir.global internal @g_oil_return(0 : i64) : i64
  llvm.mlir.global internal @g_oil_return_valid(0 : i64) : i64
  llvm.mlir.global internal @g_oil_tmp(0 : i64) : i64
  llvm.mlir.global internal @g_oil_chmod_count(0 : i64) : i64
  llvm.mlir.global internal @g_oil_chmod_modes_cap(0 : i64) : i64
  llvm.mlir.global internal @g_oil_cmp_pa(0 : i64) : i64
  llvm.mlir.global internal @g_oil_cmp_pb(0 : i64) : i64
  llvm.mlir.global internal @g_oil_origin_undo(0 : i64) : i64
  llvm.mlir.global internal @g_oil_origin_undo_cap(0 : i64) : i64
  llvm.mlir.global internal @g_oil_origin_undo_count(0 : i64) : i64
  llvm.mlir.global internal @g_oil_pending_chmod(0 : i64) : i64
  llvm.mlir.global internal @g_oil_delete_trash(0 : i64) : i64
  llvm.mlir.global internal @g_oil_plan_count(0 : i64) : i64
  llvm.mlir.global internal @g_oil_ops(0 : i64) : i64
  llvm.mlir.global internal @g_oil_ops_cap(0 : i64) : i64
  llvm.mlir.global internal @g_oil_plan_names(0 : i64) : i64
  llvm.mlir.global internal @g_oil_plan_names_cap(0 : i64) : i64
  llvm.mlir.global internal @g_oil_plan_names_len(0 : i64) : i64
  llvm.mlir.global internal @g_oil_used(0 : i64) : i64
  llvm.mlir.global internal @g_oil_used_cap(0 : i64) : i64
  llvm.mlir.global internal @g_oil_cur_dir(0 : i64) : i64
  llvm.mlir.global internal @g_oil_path2(0 : i64) : i64

  llvm.mlir.global internal @g_doclen(0 : i64) : i64
  llvm.mlir.global internal @g_doc_text(0 : i64) : i64
  llvm.mlir.global internal @g_doc_text_cap(0 : i64) : i64
  llvm.mlir.global internal @g_doc_nl(0 : i64) : i64
  llvm.mlir.global internal @g_doc_nl_cap(0 : i64) : i64
  llvm.mlir.global internal @g_doc_nl_count(0 : i64) : i64
  llvm.mlir.global internal @g_history_text(0 : i64) : i64
  llvm.mlir.global internal @g_history_text_cap(0 : i64) : i64
  llvm.mlir.global internal @g_history_text_len(0 : i64) : i64
  llvm.mlir.global internal @g_history_nl(0 : i64) : i64
  llvm.mlir.global internal @g_history_nl_cap(0 : i64) : i64
  llvm.mlir.global internal @g_history_nl_count(0 : i64) : i64
  llvm.mlir.global internal @g_history_cursor(0 : i64) : i64
  llvm.mlir.global internal @g_history_dirty(0 : i64) : i64
  llvm.mlir.global internal @g_undo_valid(0 : i64) : i64
  llvm.mlir.global internal @g_redo_valid(0 : i64) : i64
  llvm.mlir.global internal @g_pt_io(0 : i64) : i64
  llvm.mlir.global internal @g_pt_io_cap(0 : i64) : i64
  llvm.mlir.global internal @g_cursor(0 : i64) : i64
  llvm.mlir.global internal @g_number(0 : i64) : i64
  llvm.mlir.global internal @g_gutter_width(1 : i64) : i64
  llvm.mlir.global internal @g_relativenum(0 : i64) : i64
  llvm.mlir.global internal @g_lsp_pid(-1 : i64) : i64
  llvm.mlir.global internal @g_lsp_in(-1 : i64) : i64
  llvm.mlir.global internal @g_lsp_buf(0 : i64) : i64
  llvm.mlir.global internal @g_lsp_buf_cap(0 : i64) : i64
  llvm.mlir.global internal @g_lsp_buf_len(0 : i64) : i64
  llvm.mlir.global internal @g_lsp_req_id(1 : i64) : i64
  llvm.mlir.global internal @g_diag_line(0 : i64) : i64
  llvm.mlir.global internal @g_diag_active(0 : i64) : i64
  llvm.mlir.global internal @g_hl_spans(0 : i64) : i64
  llvm.mlir.global internal @g_hl_count(0 : i64) : i64
  llvm.mlir.global internal @g_hl_cap(0 : i64) : i64
  llvm.mlir.global internal @g_sem_spans(0 : i64) : i64
  llvm.mlir.global internal @g_sem_count(0 : i64) : i64
  llvm.mlir.global internal @g_sem_cap(0 : i64) : i64
  llvm.mlir.global internal @g_visual_active(0 : i64) : i64
  llvm.mlir.global internal @g_visual_anchor(0 : i64) : i64
  llvm.mlir.global internal @g_reg_name(-1 : i64) : i64
  llvm.mlir.global internal @g_reg_last(26 : i64) : i64
  llvm.mlir.global internal @g_regs(0 : i64) : i64
  llvm.mlir.global internal @g_regs_cap(0 : i64) : i64
  llvm.mlir.global internal @g_yank_tmp(0 : i64) : i64
  llvm.mlir.global internal @g_yank_tmp_cap(0 : i64) : i64
  llvm.mlir.global internal @g_visual_linewise(0 : i64) : i64
  llvm.mlir.global internal @g_marks(0 : i64) : i64
  llvm.mlir.global internal @g_dot_kind(0 : i64) : i64
  llvm.mlir.global internal @g_dot_active(0 : i64) : i64
  llvm.mlir.global internal @g_dot_text(0 : i64) : i64
  llvm.mlir.global internal @g_dot_text_cap(0 : i64) : i64
  llvm.mlir.global internal @g_dot_text_len(0 : i64) : i64
  llvm.mlir.global internal @g_dot_count(0 : i64) : i64
  llvm.mlir.global internal @g_dot_argument(0 : i64) : i64
  llvm.mlir.global internal constant @s_env_lsp("VIMLITE_LSP_SERVER") : !llvm.array<18 x i8>
  llvm.mlir.global internal @g_lsp_synced_buf(-1 : i64) : i64
  llvm.mlir.global internal @g_lsp_synced_ver(-1 : i64) : i64
  llvm.mlir.global internal constant @s_lang_cpp("cpp\00") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @s_lang_rust("rust\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @s_lang_python("python\00") : !llvm.array<7 x i8>
  llvm.mlir.global internal constant @s_lang_go("go\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_lang_ts("typescript\00") : !llvm.array<11 x i8>
  llvm.mlir.global internal constant @s_lang_js("javascript\00") : !llvm.array<11 x i8>
  llvm.mlir.global internal @g_macro_active(0 : i64) : i64
  llvm.mlir.global internal @g_macro_reg(0 : i64) : i64
  llvm.mlir.global internal @g_macro_buf(0 : i64) : i64
  llvm.mlir.global internal @g_macro_cap(0 : i64) : i64
  llvm.mlir.global internal @g_macro_len(0 : i64) : i64
  llvm.mlir.global internal @g_macro_regs() : !llvm.array<26 x !llvm.struct<(i64,i64,i64)>> {
    %zero = llvm.mlir.zero : !llvm.array<26 x !llvm.struct<(i64,i64,i64)>>
    llvm.return %zero : !llvm.array<26 x !llvm.struct<(i64,i64,i64)>>
  }
  llvm.mlir.global internal @g_macro_suppress(0 : i64) : i64
  llvm.mlir.global internal @g_macro_playing(0 : i64) : i64
  llvm.mlir.global internal @g_macro_interrupted(0 : i1) : i1
  llvm.mlir.global internal constant @m_macro_cycle("recursive macro stopped") : !llvm.array<23 x i8>
  llvm.mlir.global internal @g_macro_last_reg(-1 : i64) : i64
  llvm.mlir.global internal @g_macro_last_recorded(-1 : i64) : i64
  llvm.mlir.global internal constant @m_replace("-- REPLACE --") : !llvm.array<13 x i8>



  llvm.mlir.global internal @g_hl_active(0 : i64) : i64

