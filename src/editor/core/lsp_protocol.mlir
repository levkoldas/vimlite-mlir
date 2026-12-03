  llvm.mlir.global internal constant @s_rpc_line("line\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @s_rpc_character("character\00") : !llvm.array<10 x i8>
  llvm.mlir.global internal constant @s_rpc_length_prefix("Content-Length: \00") : !llvm.array<17 x i8>
  llvm.mlir.global internal constant @s_rpc_jsonrpc("jsonrpc\00") : !llvm.array<8 x i8>
  llvm.mlir.global internal constant @s_rpc_version_2("2.0\00") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @s_rpc_method("method\00") : !llvm.array<7 x i8>
  llvm.mlir.global internal constant @s_rpc_params("params\00") : !llvm.array<7 x i8>
  llvm.mlir.global internal constant @s_rpc_id("id\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_rpc_c("c\00") : !llvm.array<2 x i8>
  llvm.mlir.global internal constant @s_rpc_server_clangd("clangd\00") : !llvm.array<7 x i8>
  llvm.mlir.global internal constant @s_rpc_cpp("cpp\00") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @s_rpc_python("python\00") : !llvm.array<7 x i8>
  llvm.mlir.global internal constant @s_rpc_server_pyright("pyright-langserver --stdio\00") : !llvm.array<27 x i8>
  llvm.mlir.global internal constant @s_rpc_rust("rust\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @s_rpc_server_rust_analyzer("rust-analyzer\00") : !llvm.array<14 x i8>
  llvm.mlir.global internal constant @s_rpc_go("go\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_rpc_server_gopls("gopls\00") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @s_rpc_typescript("typescript\00") : !llvm.array<11 x i8>
  llvm.mlir.global internal constant @s_rpc_server_typescript("typescript-language-server --stdio\00") : !llvm.array<35 x i8>
  llvm.mlir.global internal constant @s_rpc_javascript("javascript\00") : !llvm.array<11 x i8>
  llvm.mlir.global internal constant @s_rpc_typescriptreact("typescriptreact\00") : !llvm.array<16 x i8>
  llvm.mlir.global internal constant @s_rpc_javascriptreact("javascriptreact\00") : !llvm.array<16 x i8>
  llvm.mlir.global internal constant @s_rpc_dev_null("/dev/null\00") : !llvm.array<10 x i8>
  llvm.mlir.global internal constant @s_rpc_root_uri("rootUri\00") : !llvm.array<8 x i8>
  llvm.mlir.global internal constant @s_rpc_process_id("processId\00") : !llvm.array<10 x i8>
  llvm.mlir.global internal constant @s_rpc_client_capabilities("{\22textDocument\22:{\22synchronization\22:{\22dynamicRegistration\22:false,\22didSave\22:true},\22publishDiagnostics\22:{\22versionSupport\22:true},\22completion\22:{\22completionItem\22:{\22snippetSupport\22:false}},\22hover\22:{\22contentFormat\22:[\22plaintext\22]},\22definition\22:{\22linkSupport\22:true}},\22general\22:{\22positionEncodings\22:[\22utf-8\22,\22utf-16\22,\22utf-32\22]}}\00") : !llvm.array<318 x i8>
  llvm.mlir.global internal constant @s_rpc_capabilities("capabilities\00") : !llvm.array<13 x i8>
  llvm.mlir.global internal constant @s_rpc_initialize("initialize\00") : !llvm.array<11 x i8>
  llvm.mlir.global internal constant @s_rpc_version("version\00") : !llvm.array<8 x i8>
  llvm.mlir.global internal constant @s_rpc_text_document("textDocument\00") : !llvm.array<13 x i8>
  llvm.mlir.global internal constant @s_rpc_uri("uri\00") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @s_rpc_language_id("languageId\00") : !llvm.array<11 x i8>
  llvm.mlir.global internal constant @s_rpc_text("text\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @s_rpc_text_document_did_open("textDocument/didOpen\00") : !llvm.array<21 x i8>
  llvm.mlir.global internal constant @s_rpc_content_changes("contentChanges\00") : !llvm.array<15 x i8>
  llvm.mlir.global internal constant @s_rpc_text_document_did_change("textDocument/didChange\00") : !llvm.array<23 x i8>
  llvm.mlir.global internal constant @s_rpc_text_document_did_close("textDocument/didClose\00") : !llvm.array<22 x i8>
  llvm.mlir.global internal constant @s_rpc_text_document_did_save("textDocument/didSave\00") : !llvm.array<21 x i8>
  llvm.mlir.global internal constant @s_rpc_end("end\00") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @s_rpc_start("start\00") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @s_rpc_range("range\00") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @s_rpc_epoch("epoch\00") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @s_rpc_buffer_number("bufferNumber\00") : !llvm.array<13 x i8>
  llvm.mlir.global internal constant @s_rpc_start_disconnected("LSP: cannot start language server: disconnected\00") : !llvm.array<48 x i8>
  llvm.mlir.global internal constant @s_rpc_length_key("Content-Length:\00") : !llvm.array<16 x i8>
  llvm.mlir.global internal constant @s_rpc_position_encoding("positionEncoding\00") : !llvm.array<17 x i8>
  llvm.mlir.global internal constant @s_rpc_utf_8("utf-8\00") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @s_rpc_utf_16("utf-16\00") : !llvm.array<7 x i8>
  llvm.mlir.global internal constant @s_rpc_utf_32("utf-32\00") : !llvm.array<7 x i8>
  llvm.mlir.global internal constant @s_rpc_definition_provider("definitionProvider\00") : !llvm.array<19 x i8>
  llvm.mlir.global internal constant @s_rpc_hover_provider("hoverProvider\00") : !llvm.array<14 x i8>
  llvm.mlir.global internal constant @s_rpc_completion_provider("completionProvider\00") : !llvm.array<19 x i8>
  llvm.mlir.global internal constant @s_rpc_text_document_sync("textDocumentSync\00") : !llvm.array<17 x i8>
  llvm.mlir.global internal constant @s_rpc_open_close("openClose\00") : !llvm.array<10 x i8>
  llvm.mlir.global internal constant @s_rpc_change("change\00") : !llvm.array<7 x i8>
  llvm.mlir.global internal constant @s_rpc_save("save\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @s_rpc_include_text("includeText\00") : !llvm.array<12 x i8>
  llvm.mlir.global internal constant @s_rpc_result("result\00") : !llvm.array<7 x i8>
  llvm.mlir.global internal constant @s_rpc_error("error\00") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @s_rpc_method_not_found("Method not found\00") : !llvm.array<17 x i8>
  llvm.mlir.global internal constant @s_rpc_code("code\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @s_rpc_message("message\00") : !llvm.array<8 x i8>
  llvm.mlir.global internal constant @s_rpc_text_document_publish_diagnostics("textDocument/publishDiagnostics\00") : !llvm.array<32 x i8>
  llvm.mlir.global internal constant @s_rpc_initialized("initialized\00") : !llvm.array<12 x i8>
  llvm.mlir.global internal constant @s_rpc_initialize_failed("initialize failed or unsupported server capabilities\00") : !llvm.array<53 x i8>
  llvm.mlir.global internal constant @s_rpc_request_failed("request failed\00") : !llvm.array<15 x i8>
  llvm.mlir.global internal constant @s_rpc_file_scheme("file:\00") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @s_rpc_authority_prefix("//\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_rpc_localhost("localhost/\00") : !llvm.array<11 x i8>
  llvm.mlir.global internal constant @s_rpc_status_prefix("LSP: \00") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @s_rpc_target_uri("targetUri\00") : !llvm.array<10 x i8>
  llvm.mlir.global internal constant @s_rpc_target_selection_range("targetSelectionRange\00") : !llvm.array<21 x i8>
  llvm.mlir.global internal constant @s_rpc_contents("contents\00") : !llvm.array<9 x i8>
  llvm.mlir.global internal constant @s_rpc_no_hover("LSP: no hover information\00") : !llvm.array<26 x i8>
  llvm.mlir.global internal constant @s_rpc_items("items\00") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @s_rpc_completion_separator(", \00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_rpc_no_completions("LSP: no completion items\00") : !llvm.array<25 x i8>
  llvm.mlir.global internal constant @s_rpc_value("value\00") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @s_rpc_label("label\00") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @s_rpc_diagnostics("diagnostics\00") : !llvm.array<12 x i8>
  llvm.mlir.global internal constant @s_rpc_shutdown("shutdown\00") : !llvm.array<9 x i8>
  llvm.mlir.global internal constant @s_rpc_exit("exit\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @s_rpc_method_definition("textDocument/definition\00") : !llvm.array<24 x i8>
  llvm.mlir.global internal constant @s_rpc_method_hover("textDocument/hover\00") : !llvm.array<19 x i8>
  llvm.mlir.global internal constant @s_rpc_method_completion("textDocument/completion\00") : !llvm.array<24 x i8>
  llvm.mlir.global internal constant @s_rpc_no_definition_provider("definition not supported\00") : !llvm.array<25 x i8>
  llvm.mlir.global internal constant @s_rpc_no_hover_provider("hover not supported\00") : !llvm.array<20 x i8>
  llvm.mlir.global internal constant @s_rpc_no_completion_provider("completion not supported\00") : !llvm.array<25 x i8>
  llvm.mlir.global internal constant @s_rpc_position("position\00") : !llvm.array<9 x i8>

  // json-c owns JSON trees; all protocol state and transport are editor-owned.
  llvm.func @json_tokener_new() -> !llvm.ptr
  llvm.func @json_tokener_free(!llvm.ptr)
  llvm.func @json_tokener_set_flags(!llvm.ptr, i32)
  llvm.func @json_tokener_parse_ex(!llvm.ptr, !llvm.ptr, i32) -> !llvm.ptr
  llvm.func @json_tokener_get_error(!llvm.ptr) -> i32
  llvm.func @json_tokener_get_parse_end(!llvm.ptr) -> i64
  llvm.func @json_object_get_type(!llvm.ptr) -> i32
  llvm.func @json_object_object_length(!llvm.ptr) -> i32
  llvm.func @json_object_new_object() -> !llvm.ptr
  llvm.func @json_object_new_array() -> !llvm.ptr
  llvm.func @json_object_new_string(!llvm.ptr) -> !llvm.ptr
  llvm.func @json_object_new_string_len(!llvm.ptr, i32) -> !llvm.ptr
  llvm.func @json_object_new_int64(i64) -> !llvm.ptr
  llvm.func @json_object_get_int64(!llvm.ptr) -> i64
  llvm.func @json_object_get_string(!llvm.ptr) -> !llvm.ptr
  llvm.func @json_object_get_string_len(!llvm.ptr) -> i32
  llvm.func @json_object_put(!llvm.ptr) -> i32
  llvm.func @json_object_get(!llvm.ptr) -> !llvm.ptr
  llvm.func @json_object_object_add(!llvm.ptr, !llvm.ptr, !llvm.ptr) -> i32
  llvm.func @json_object_object_get(!llvm.ptr, !llvm.ptr) -> !llvm.ptr
  llvm.func @json_object_object_get_ex(!llvm.ptr, !llvm.ptr, !llvm.ptr) -> i32
  llvm.func @json_object_object_del(!llvm.ptr, !llvm.ptr)
  llvm.func @json_object_array_add(!llvm.ptr, !llvm.ptr) -> i32
  llvm.func @json_object_array_length(!llvm.ptr) -> i64
  llvm.func @json_object_array_get_idx(!llvm.ptr, i64) -> !llvm.ptr
  llvm.func @json_object_to_json_string_length(!llvm.ptr, i32, !llvm.ptr) -> !llvm.ptr
  llvm.func @strtok_r(!llvm.ptr, !llvm.ptr, !llvm.ptr) -> !llvm.ptr
  llvm.func @strncasecmp(!llvm.ptr, !llvm.ptr, i64) -> i32

  llvm.func internal @rpc_parse(%body: !llvm.ptr, %len: i32) -> !llvm.ptr {
    %tok = llvm.call @json_tokener_new() : () -> !llvm.ptr
    %null = llvm.mlir.zero : !llvm.ptr
    %available = llvm.icmp "ne" %tok, %null : !llvm.ptr
    cf.cond_br %available, ^parse, ^out(%null : !llvm.ptr)
  ^parse:
    %flags = arith.constant 17 : i32 // JSON_TOKENER_STRICT | JSON_TOKENER_VALIDATE_UTF8
    llvm.call @json_tokener_set_flags(%tok, %flags) : (!llvm.ptr, i32) -> ()
    %obj = llvm.call @json_tokener_parse_ex(%tok, %body, %len) : (!llvm.ptr, !llvm.ptr, i32) -> !llvm.ptr
    %rc = llvm.call @json_tokener_get_error(%tok) : (!llvm.ptr) -> i32
    %consumed = llvm.call @json_tokener_get_parse_end(%tok) : (!llvm.ptr) -> i64
    %length = arith.extui %len : i32 to i64
    %complete = arith.cmpi eq, %consumed, %length : i64
    llvm.call @json_tokener_free(%tok) : (!llvm.ptr) -> ()
    %zero = arith.constant 0 : i32
    %success = arith.cmpi eq, %rc, %zero : i32
    %valid = arith.andi %success, %complete : i1
    cf.cond_br %valid, ^check_root, ^invalid
  ^check_root:
    %type = llvm.call @json_object_get_type(%obj) : (!llvm.ptr) -> i32
    %object_type = arith.constant 4 : i32
    %object = arith.cmpi eq, %type, %object_type : i32
    cf.cond_br %object, ^check_keys, ^invalid
  ^check_keys:
    %addr = llvm.ptrtoint %body : !llvm.ptr to i64
    %original = llvm.call @rpc_root_members(%addr, %length) : (i64, i64) -> i32
    %parsed = llvm.call @json_object_object_length(%obj) : (!llvm.ptr) -> i32
    %unambiguous = arith.cmpi eq, %original, %parsed : i32
    cf.cond_br %unambiguous, ^out(%obj : !llvm.ptr), ^invalid
  ^invalid:
    %drop = llvm.call @json_object_put(%obj) : (!llvm.ptr) -> i32
    cf.br ^out(%null : !llvm.ptr)
  ^out(%result: !llvm.ptr):
    llvm.return %result : !llvm.ptr
  }

  // json-c resolves duplicate object keys by keeping the last value. RPC
  // envelopes must instead reject ambiguity, including escaped spellings.
  // Once grammar is validated, count unquoted separators at root depth.
  llvm.func internal @rpc_root_members(%body: i64, %len: i64) -> i32 {
    %z = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %two = arith.constant 2 : i64
    %count = arith.constant 0 : i32
    %no = arith.constant false
    %yes = arith.constant true
    %quote = arith.constant 34 : i64
    %colon = arith.constant 58 : i64
    %backslash = arith.constant 92 : i64
    %left_brace = arith.constant 123 : i64
    %right_brace = arith.constant 125 : i64
    %left_bracket = arith.constant 91 : i64
    %right_bracket = arith.constant 93 : i64
    cf.br ^byte(%z, %z, %count, %no : i64, i64, i32, i1)
  ^byte(%i: i64, %depth: i64, %members: i32, %in_string: i1):
    %done = arith.cmpi uge, %i, %len : i64
    cf.cond_br %done, ^done, ^step
  ^step:
    %ch = llvm.call @load_byte(%body, %i) : (i64, i64) -> i64
    %next = arith.addi %i, %one : i64
    %is_quote = arith.cmpi eq, %ch, %quote : i64
    cf.cond_br %in_string, ^string, ^structural
  ^string:
    %escaped = arith.cmpi eq, %ch, %backslash : i64
    %skip = arith.addi %i, %two : i64
    %advance = arith.select %escaped, %skip, %next : i64
    %inside = arith.xori %is_quote, %yes : i1
    cf.br ^byte(%advance, %depth, %members, %inside : i64, i64, i32, i1)
  ^structural:
    // json-c accepts NaN and Infinity even in strict mode. Neither is JSON.
    %nan_marker = arith.constant 78 : i64
    %inf_marker = arith.constant 73 : i64
    %nan = arith.cmpi eq, %ch, %nan_marker : i64
    %infinite = arith.cmpi eq, %ch, %inf_marker : i64
    %nonfinite = arith.ori %nan, %infinite : i1
    cf.cond_br %nonfinite, ^invalid, ^structure
  ^structure:
    %open_brace = arith.cmpi eq, %ch, %left_brace : i64
    %open_bracket = arith.cmpi eq, %ch, %left_bracket : i64
    %opens = arith.ori %open_brace, %open_bracket : i1
    %close_brace = arith.cmpi eq, %ch, %right_brace : i64
    %close_bracket = arith.cmpi eq, %ch, %right_bracket : i64
    %closes = arith.ori %close_brace, %close_bracket : i1
    %up = arith.extui %opens : i1 to i64
    %down = arith.extui %closes : i1 to i64
    %increased = arith.addi %depth, %up : i64
    %next_depth = arith.subi %increased, %down : i64
    %at_root = arith.cmpi eq, %depth, %one : i64
    %is_colon = arith.cmpi eq, %ch, %colon : i64
    %member = arith.andi %at_root, %is_colon : i1
    %increment = arith.extui %member : i1 to i32
    %total = arith.addi %members, %increment : i32
    cf.br ^byte(%next, %next_depth, %total, %is_quote : i64, i64, i32, i1)
  ^invalid:
    %bad = arith.constant -1 : i32
    llvm.return %bad : i32
  ^done:
    llvm.return %members : i32
  }

  llvm.func internal @rpc_string(%obj: !llvm.ptr) -> !llvm.ptr {
    %string = arith.constant 6 : i32
    %type = llvm.call @json_object_get_type(%obj) : (!llvm.ptr) -> i32
    %ok = arith.cmpi eq, %type, %string : i32
    cf.cond_br %ok, ^valid, ^invalid
  ^valid:
    %str = llvm.call @json_object_get_string(%obj) : (!llvm.ptr) -> !llvm.ptr
    llvm.return %str : !llvm.ptr
  ^invalid:
    %null = llvm.mlir.zero : !llvm.ptr
    llvm.return %null : !llvm.ptr
  }

  llvm.func internal @rpc_int(%obj: !llvm.ptr) -> i64 {
    %integer = arith.constant 3 : i32
    %type = llvm.call @json_object_get_type(%obj) : (!llvm.ptr) -> i32
    %ok = arith.cmpi eq, %type, %integer : i32
    cf.cond_br %ok, ^valid, ^invalid
  ^valid:
    %num = llvm.call @json_object_get_int64(%obj) : (!llvm.ptr) -> i64
    llvm.return %num : i64
  ^invalid:
    %missing = arith.constant -1 : i64
    llvm.return %missing : i64
  }

  // Builders transfer ownership to their parent. If any allocation or
  // insertion fails, free the orphan and surface ENOMEM when staging.
  llvm.mlir.global internal @g_rpc_build_failed(false) : i1

  llvm.func internal @rpc_add_member(%obj: !llvm.ptr, %key: !llvm.ptr, %value: !llvm.ptr) -> i32 {
    %null = llvm.mlir.zero : !llvm.ptr
    %valid_obj = llvm.icmp "ne" %obj, %null : !llvm.ptr
    %valid_value = llvm.icmp "ne" %value, %null : !llvm.ptr
    %valid = arith.andi %valid_obj, %valid_value : i1
    %zero = arith.constant 0 : i32
    cf.cond_br %valid, ^insert, ^failed
  ^insert:
    %rc = llvm.call @json_object_object_add(%obj, %key, %value) : (!llvm.ptr, !llvm.ptr, !llvm.ptr) -> i32
    %success = arith.cmpi sge, %rc, %zero : i32
    cf.cond_br %success, ^done(%rc : i32), ^failed
  ^failed:
    %drop = llvm.call @json_object_put(%value) : (!llvm.ptr) -> i32
    %failure = llvm.mlir.addressof @g_rpc_build_failed : !llvm.ptr
    %yes = arith.constant true
    llvm.store %yes, %failure : i1, !llvm.ptr
    %nomem = arith.constant -12 : i32
    cf.br ^done(%nomem : i32)
  ^done(%result: i32):
    llvm.return %result : i32
  }

  llvm.func internal @rpc_add_item(%array: !llvm.ptr, %value: !llvm.ptr) -> i32 {
    %null = llvm.mlir.zero : !llvm.ptr
    %valid_array = llvm.icmp "ne" %array, %null : !llvm.ptr
    %valid_value = llvm.icmp "ne" %value, %null : !llvm.ptr
    %valid = arith.andi %valid_array, %valid_value : i1
    %zero = arith.constant 0 : i32
    cf.cond_br %valid, ^insert, ^failed
  ^insert:
    %rc = llvm.call @json_object_array_add(%array, %value) : (!llvm.ptr, !llvm.ptr) -> i32
    %success = arith.cmpi sge, %rc, %zero : i32
    cf.cond_br %success, ^done(%rc : i32), ^failed
  ^failed:
    // The caller is still building the item. It will free it after the
    // remaining fields have been attached; staging cannot send this tree.
    %failure = llvm.mlir.addressof @g_rpc_build_failed : !llvm.ptr
    %yes = arith.constant true
    llvm.store %yes, %failure : i1, !llvm.ptr
    %nomem = arith.constant -12 : i32
    cf.br ^done(%nomem : i32)
  ^done(%result: i32):
    llvm.return %result : i32
  }

  llvm.func internal @rpc_number_field(%obj: !llvm.ptr, %key: !llvm.ptr, %value: i64) {
    %num = llvm.call @json_object_new_int64(%value) : (i64) -> !llvm.ptr
    %ret = llvm.call @rpc_add_member(%obj, %key, %num) : (!llvm.ptr, !llvm.ptr, !llvm.ptr) -> i32
    llvm.return
  }

  llvm.func internal @rpc_string_field(%obj: !llvm.ptr, %key: !llvm.ptr, %value: !llvm.ptr) {
    %str = llvm.call @json_object_new_string(%value) : (!llvm.ptr) -> !llvm.ptr
    %ret = llvm.call @rpc_add_member(%obj, %key, %str) : (!llvm.ptr, !llvm.ptr, !llvm.ptr) -> i32
    llvm.return
  }

  llvm.func internal @rpc_position(%line: i64, %column: i64) -> !llvm.ptr {
    %pos = llvm.call @json_object_new_object() : () -> !llvm.ptr
    %linekey = llvm.mlir.addressof @s_rpc_line : !llvm.ptr
    %colkey = llvm.mlir.addressof @s_rpc_character : !llvm.ptr
    llvm.call @rpc_number_field(%pos, %linekey, %line) : (!llvm.ptr, !llvm.ptr, i64) -> ()
    llvm.call @rpc_number_field(%pos, %colkey, %column) : (!llvm.ptr, !llvm.ptr, i64) -> ()
    llvm.return %pos : !llvm.ptr
  }

  // Serialize into the reusable outbound mapping. Consumes the JSON tree.
  llvm.func internal @rpc_stage(%obj: !llvm.ptr) -> i64 {
    %z = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %headroom = arith.constant 40 : i64
    %plain = arith.constant 16 : i32 // JSON_C_TO_STRING_NOSLASHESCAPE
    %failure = llvm.mlir.addressof @g_rpc_build_failed : !llvm.ptr
    %failed = llvm.load %failure : !llvm.ptr -> i1
    %no = arith.constant false
    llvm.store %no, %failure : i1, !llvm.ptr
    %null = llvm.mlir.zero : !llvm.ptr
    %missing = llvm.icmp "eq" %obj, %null : !llvm.ptr
    %invalid = arith.ori %failed, %missing : i1
    %nomem = arith.constant -12 : i64
    cf.cond_br %invalid, ^done(%nomem : i64), ^serialize
  ^serialize:
    %size = llvm.alloca %one x i64 : (i64) -> !llvm.ptr
    %data = llvm.call @json_object_to_json_string_length(%obj, %plain, %size) : (!llvm.ptr, i32, !llvm.ptr) -> !llvm.ptr
    %serialized = llvm.icmp "ne" %data, %null : !llvm.ptr
    cf.cond_br %serialized, ^capacity, ^done(%nomem : i64)
  ^capacity:
    %len = llvm.load %size : !llvm.ptr -> i64
    %lenp = llvm.mlir.addressof @g_lsp_pending_len : !llvm.ptr
    %pending = llvm.load %lenp : !llvm.ptr -> i64
    %tail = arith.addi %len, %headroom : i64
    %need = arith.addi %pending, %tail : i64
    %bufp = llvm.mlir.addressof @g_lsp_pending_buf : !llvm.ptr
    %capp = llvm.mlir.addressof @g_lsp_pending_cap : !llvm.ptr
    %rc = llvm.call @ensure_mapping(%bufp, %capp, %need) : (!llvm.ptr, !llvm.ptr, i64) -> i64
    %ok = arith.cmpi sge, %rc, %z : i64
    cf.cond_br %ok, ^write, ^done(%rc : i64)
  ^write:
    %base = llvm.load %bufp : !llvm.ptr -> i64
    %buf = arith.addi %base, %pending : i64
    %head = llvm.mlir.addressof @s_rpc_length_prefix : !llvm.ptr
    %hp = llvm.ptrtoint %head : !llvm.ptr to i64
    %digits = llvm.call @copy_cstr_end(%hp, %buf) : (i64, i64) -> i64
    %digits_len = llvm.call @u64str(%len, %digits) : (i64, i64) -> i64
    %eol = arith.addi %digits, %digits_len : i64
    %crlf = llvm.mlir.addressof @lsp_header_end : !llvm.ptr
    %crlf_addr = llvm.ptrtoint %crlf : !llvm.ptr to i64
    %payload = llvm.call @copy_cstr_end(%crlf_addr, %eol) : (i64, i64) -> i64
    %src = llvm.ptrtoint %data : !llvm.ptr to i64
    %copy = llvm.call @memcpy(%payload, %src, %len) : (i64, i64, i64) -> i64
    %header_len = arith.subi %payload, %buf : i64
    %frame_len = arith.addi %header_len, %len : i64
    %total = arith.addi %pending, %frame_len : i64
    llvm.store %total, %lenp : i64, !llvm.ptr
    cf.br ^done(%one : i64)
  ^done(%result: i64):
    %drop = llvm.call @json_object_put(%obj) : (!llvm.ptr) -> i32
    llvm.return %result : i64
  }

  llvm.mlir.global internal constant @lsp_header_end("\0D\0A\0D\0A\00") : !llvm.array<5 x i8>

  llvm.func internal @rpc_message(%method: !llvm.ptr, %params: !llvm.ptr, %id: i64) -> !llvm.ptr {
    %msg = llvm.call @json_object_new_object() : () -> !llvm.ptr
    %rpc = llvm.mlir.addressof @s_rpc_jsonrpc : !llvm.ptr
    %version = llvm.mlir.addressof @s_rpc_version_2 : !llvm.ptr
    llvm.call @rpc_string_field(%msg, %rpc, %version) : (!llvm.ptr, !llvm.ptr, !llvm.ptr) -> ()
    %null = llvm.mlir.zero : !llvm.ptr
    %has_method = llvm.icmp "ne" %method, %null : !llvm.ptr
    cf.cond_br %has_method, ^method, ^params
  ^method:
    %method_key = llvm.mlir.addressof @s_rpc_method : !llvm.ptr
    llvm.call @rpc_string_field(%msg, %method_key, %method) : (!llvm.ptr, !llvm.ptr, !llvm.ptr) -> ()
    cf.br ^params
  ^params:
    %has_params = llvm.icmp "ne" %params, %null : !llvm.ptr
    cf.cond_br %has_params, ^add_params, ^id
  ^add_params:
    %params_key = llvm.mlir.addressof @s_rpc_params : !llvm.ptr
    %rc = llvm.call @rpc_add_member(%msg, %params_key, %params) : (!llvm.ptr, !llvm.ptr, !llvm.ptr) -> i32
    cf.br ^id
  ^id:
    %zero = arith.constant 0 : i64
    %has_id = arith.cmpi sge, %id, %zero : i64
    cf.cond_br %has_id, ^add_id, ^done
  ^add_id:
    %id_key = llvm.mlir.addressof @s_rpc_id : !llvm.ptr
    llvm.call @rpc_number_field(%msg, %id_key, %id) : (!llvm.ptr, !llvm.ptr, i64) -> ()
    cf.br ^done
  ^done:
    llvm.return %msg : !llvm.ptr
  }

  llvm.mlir.global internal @g_rpc_docs() : !llvm.ptr {
    %null = llvm.mlir.zero : !llvm.ptr
    llvm.return %null : !llvm.ptr
  }
  llvm.mlir.global internal @g_rpc_uri() : !llvm.ptr {
    %null = llvm.mlir.zero : !llvm.ptr
    llvm.return %null : !llvm.ptr
  }
  // Each occupied entry owns the URI sent with this buffer slot's didOpen.
  llvm.mlir.global internal @g_rpc_open_uris() : !llvm.array<64 x !llvm.ptr> {
    %none = llvm.mlir.zero : !llvm.array<64 x !llvm.ptr>
    llvm.return %none : !llvm.array<64 x !llvm.ptr>
  }
  llvm.mlir.global internal @g_rpc_out(-1 : i64) : i64
  llvm.mlir.global internal @g_rpc_position_width(16 : i8) : i8
  llvm.mlir.global internal @g_rpc_open(false) : i1
  llvm.mlir.global internal @g_rpc_sync(0 : i64) : i64
  // 0: no save notifications; 1: identifier only; 2: include document text.
  llvm.mlir.global internal @g_rpc_save(0 : i8) : i8
  llvm.mlir.global internal @g_rpc_init_deadline(0 : i64) : i64
  llvm.mlir.global internal @g_rpc_request_kind(0 : i64) : i64
  llvm.mlir.global internal @g_rpc_providers(0 : i64) : i64
  llvm.mlir.global internal @g_rpc_shutdown_id(-1 : i64) : i64

  llvm.func internal @rpc_open_uri_slot(%slot: i64) -> !llvm.ptr {
    %base = llvm.mlir.addressof @g_rpc_open_uris : !llvm.ptr
    %entry = llvm.getelementptr %base[0, %slot] : (!llvm.ptr, i64) -> !llvm.ptr, !llvm.array<64 x !llvm.ptr>
    llvm.return %entry : !llvm.ptr
  }

  // The active buffer has a live marker as well as its saved slot state.
  llvm.func internal @rpc_clear_diagnostic(%slot: i64) -> i64 {
    %zero = arith.constant 0 : i64
    %c328 = arith.constant 328 : i64
    %cbp = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %current = llvm.load %cbp : !llvm.ptr -> i64
    %active = arith.cmpi eq, %slot, %current : i64
    %markp = llvm.mlir.addressof @g_diag_active : !llvm.ptr
    cf.cond_br %active, ^live, ^stored
  ^live:
    %live_mark = llvm.load %markp : !llvm.ptr -> i64
    cf.br ^check(%live_mark : i64)
  ^stored:
    %stored_mark = llvm.call @buf_get(%slot, %c328) : (i64, i64) -> i64
    cf.br ^check(%stored_mark : i64)
  ^check(%mark: i64):
    %marked = arith.cmpi ne, %mark, %zero : i64
    cf.cond_br %marked, ^clear, ^done(%zero : i64)
  ^clear:
    %cleared = llvm.call @buf_set(%slot, %c328, %zero) : (i64, i64, i64) -> i64
    cf.cond_br %active, ^clear_live, ^status
  ^clear_live:
    llvm.store %zero, %markp : i64, !llvm.ptr
    cf.br ^status
  ^status:
    %c16 = arith.constant 16 : i64
    %number = llvm.call @buf_get(%slot, %c16) : (i64, i64) -> i64
    %ownerp = llvm.mlir.addressof @g_lsp_status_bufnr : !llvm.ptr
    %owner = llvm.load %ownerp : !llvm.ptr -> i64
    %owns_status = arith.cmpi eq, %number, %owner : i64
    %redraw = arith.constant 2 : i64
    cf.cond_br %owns_status, ^clear_status, ^done(%redraw : i64)
  ^clear_status:
    %clear_text = llvm.call @set_status_len(%zero) : (i64) -> i64
    cf.br ^done(%redraw : i64)
  ^done(%activity: i64):
    llvm.return %activity : i64
  }

  // Clear diagnostics also for servers that never negotiated open/close.
  // They can still publish unversioned diagnostics for loaded documents.
  llvm.func internal @rpc_reset() {
    %build = llvm.mlir.addressof @g_rpc_build_failed : !llvm.ptr
    %no = arith.constant false
    llvm.store %no, %build : i1, !llvm.ptr
    %docs = llvm.mlir.addressof @g_rpc_docs : !llvm.ptr
    %active_uri = llvm.mlir.addressof @g_rpc_uri : !llvm.ptr
    %old = llvm.load %docs : !llvm.ptr -> !llvm.ptr
    %uri = llvm.load %active_uri : !llvm.ptr -> !llvm.ptr
    %null = llvm.mlir.zero : !llvm.ptr
    %had_session = llvm.icmp "ne" %old, %null : !llvm.ptr
    %drop = llvm.call @json_object_put(%old) : (!llvm.ptr) -> i32
    %drop_uri = llvm.call @json_object_put(%uri) : (!llvm.ptr) -> i32
    llvm.store %null, %docs : !llvm.ptr, !llvm.ptr
    llvm.store %null, %active_uri : !llvm.ptr, !llvm.ptr
    %zero = arith.constant 0 : i64
    %none = arith.constant -1 : i64
    %deadline = llvm.mlir.addressof @g_rpc_init_deadline : !llvm.ptr
    %shutdown = llvm.mlir.addressof @g_rpc_shutdown_id : !llvm.ptr
    llvm.store %zero, %deadline : i64, !llvm.ptr
    llvm.store %none, %shutdown : i64, !llvm.ptr
    %openp = llvm.mlir.addressof @g_rpc_open : !llvm.ptr
    %had_open_close = llvm.load %openp : !llvm.ptr -> i1
    llvm.store %no, %openp : i1, !llvm.ptr
    %max_slots = arith.constant 64 : i64
    %one = arith.constant 1 : i64
    cf.cond_br %had_session, ^clear(%zero : i64), ^done
  ^clear(%slot: i64):
    %cleared = llvm.call @rpc_clear_diagnostic(%slot) : (i64) -> i64
    cf.cond_br %had_open_close, ^release_uri, ^next_slot
  ^release_uri:
    %entry = llvm.call @rpc_open_uri_slot(%slot) : (i64) -> !llvm.ptr
    %opened = llvm.load %entry : !llvm.ptr -> !llvm.ptr
    %release = llvm.call @json_object_put(%opened) : (!llvm.ptr) -> i32
    llvm.store %null, %entry : !llvm.ptr, !llvm.ptr
    cf.br ^next_slot
  ^next_slot:
    %next = arith.addi %slot, %one : i64
    %finished = arith.cmpi eq, %next, %max_slots : i64
    cf.cond_br %finished, ^done, ^clear(%next : i64)
  ^done:
    llvm.return
  }

  // A committed rename or disposal ends ownership of the old document URI.
  // Stage the close behind any pending changes, without waiting for the server.
  llvm.func internal @lsp_document_closed(%slot: i64) {
    %cleared = llvm.call @rpc_clear_diagnostic(%slot) : (i64) -> i64
    %entry = llvm.call @rpc_open_uri_slot(%slot) : (i64) -> !llvm.ptr
    %uri = llvm.load %entry : !llvm.ptr -> !llvm.ptr
    %null = llvm.mlir.zero : !llvm.ptr
    %opened = llvm.icmp "ne" %uri, %null : !llvm.ptr
    cf.cond_br %opened, ^close, ^done
  ^close:
    llvm.store %null, %entry : !llvm.ptr, !llvm.ptr
    %docs_addr = llvm.mlir.addressof @g_rpc_docs : !llvm.ptr
    %docs = llvm.load %docs_addr : !llvm.ptr -> !llvm.ptr
    %uri_key = llvm.call @json_object_get_string(%uri) : (!llvm.ptr) -> !llvm.ptr
    llvm.call @json_object_object_del(%docs, %uri_key) : (!llvm.ptr, !llvm.ptr) -> ()
    %params = llvm.call @json_object_new_object() : () -> !llvm.ptr
    %document = llvm.call @json_object_new_object() : () -> !llvm.ptr
    %uri_field = llvm.mlir.addressof @s_rpc_uri : !llvm.ptr
    %add_uri = llvm.call @rpc_add_member(%document, %uri_field, %uri) : (!llvm.ptr, !llvm.ptr, !llvm.ptr) -> i32
    %document_field = llvm.mlir.addressof @s_rpc_text_document : !llvm.ptr
    %add_document = llvm.call @rpc_add_member(%params, %document_field, %document) : (!llvm.ptr, !llvm.ptr, !llvm.ptr) -> i32
    %method = llvm.mlir.addressof @s_rpc_text_document_did_close : !llvm.ptr
    %none = arith.constant -1 : i64
    %message = llvm.call @rpc_message(%method, %params, %none) : (!llvm.ptr, !llvm.ptr, i64) -> !llvm.ptr
    %staged = llvm.call @rpc_stage(%message) : (!llvm.ptr) -> i64
    %zero = arith.constant 0 : i64
    %failed = arith.cmpi slt, %staged, %zero : i64
    cf.cond_br %failed, ^abort, ^done
  ^abort:
    %no = arith.constant false
    %reaped = llvm.call @rpc_reap(%no) : (i1) -> i64
    cf.br ^done
  ^done:
    llvm.return
  }

  llvm.func internal @rpc_default_server(%lang: i64) -> i64 {
    %zero = arith.constant 0 : i64
    cf.br ^check0
  ^check0:
    %lang0 = llvm.mlir.addressof @s_rpc_c : !llvm.ptr
    %addr0 = llvm.ptrtoint %lang0 : !llvm.ptr to i64
    %match0 = llvm.call @cstr_eq(%lang, %addr0) : (i64, i64) -> i64
    %same0 = arith.cmpi ne, %match0, %zero : i64
    cf.cond_br %same0, ^server0, ^check1
  ^server0:
    %server0 = llvm.mlir.addressof @s_rpc_server_clangd : !llvm.ptr
    %command0 = llvm.ptrtoint %server0 : !llvm.ptr to i64
    llvm.return %command0 : i64
  ^check1:
    %lang1 = llvm.mlir.addressof @s_rpc_cpp : !llvm.ptr
    %addr1 = llvm.ptrtoint %lang1 : !llvm.ptr to i64
    %match1 = llvm.call @cstr_eq(%lang, %addr1) : (i64, i64) -> i64
    %same1 = arith.cmpi ne, %match1, %zero : i64
    cf.cond_br %same1, ^server1, ^check2
  ^server1:
    %server1 = llvm.mlir.addressof @s_rpc_server_clangd : !llvm.ptr
    %command1 = llvm.ptrtoint %server1 : !llvm.ptr to i64
    llvm.return %command1 : i64
  ^check2:
    %lang2 = llvm.mlir.addressof @s_rpc_python : !llvm.ptr
    %addr2 = llvm.ptrtoint %lang2 : !llvm.ptr to i64
    %match2 = llvm.call @cstr_eq(%lang, %addr2) : (i64, i64) -> i64
    %same2 = arith.cmpi ne, %match2, %zero : i64
    cf.cond_br %same2, ^server2, ^check3
  ^server2:
    %server2 = llvm.mlir.addressof @s_rpc_server_pyright : !llvm.ptr
    %command2 = llvm.ptrtoint %server2 : !llvm.ptr to i64
    llvm.return %command2 : i64
  ^check3:
    %lang3 = llvm.mlir.addressof @s_rpc_rust : !llvm.ptr
    %addr3 = llvm.ptrtoint %lang3 : !llvm.ptr to i64
    %match3 = llvm.call @cstr_eq(%lang, %addr3) : (i64, i64) -> i64
    %same3 = arith.cmpi ne, %match3, %zero : i64
    cf.cond_br %same3, ^server3, ^check4
  ^server3:
    %server3 = llvm.mlir.addressof @s_rpc_server_rust_analyzer : !llvm.ptr
    %command3 = llvm.ptrtoint %server3 : !llvm.ptr to i64
    llvm.return %command3 : i64
  ^check4:
    %lang4 = llvm.mlir.addressof @s_rpc_go : !llvm.ptr
    %addr4 = llvm.ptrtoint %lang4 : !llvm.ptr to i64
    %match4 = llvm.call @cstr_eq(%lang, %addr4) : (i64, i64) -> i64
    %same4 = arith.cmpi ne, %match4, %zero : i64
    cf.cond_br %same4, ^server4, ^check5
  ^server4:
    %server4 = llvm.mlir.addressof @s_rpc_server_gopls : !llvm.ptr
    %command4 = llvm.ptrtoint %server4 : !llvm.ptr to i64
    llvm.return %command4 : i64
  ^check5:
    %lang5 = llvm.mlir.addressof @s_rpc_typescript : !llvm.ptr
    %addr5 = llvm.ptrtoint %lang5 : !llvm.ptr to i64
    %match5 = llvm.call @cstr_eq(%lang, %addr5) : (i64, i64) -> i64
    %same5 = arith.cmpi ne, %match5, %zero : i64
    cf.cond_br %same5, ^server5, ^check6
  ^server5:
    %server5 = llvm.mlir.addressof @s_rpc_server_typescript : !llvm.ptr
    %command5 = llvm.ptrtoint %server5 : !llvm.ptr to i64
    llvm.return %command5 : i64
  ^check6:
    %lang6 = llvm.mlir.addressof @s_rpc_javascript : !llvm.ptr
    %addr6 = llvm.ptrtoint %lang6 : !llvm.ptr to i64
    %match6 = llvm.call @cstr_eq(%lang, %addr6) : (i64, i64) -> i64
    %same6 = arith.cmpi ne, %match6, %zero : i64
    cf.cond_br %same6, ^server6, ^check7
  ^server6:
    %server6 = llvm.mlir.addressof @s_rpc_server_typescript : !llvm.ptr
    %command6 = llvm.ptrtoint %server6 : !llvm.ptr to i64
    llvm.return %command6 : i64
  ^check7:
    %lang7 = llvm.mlir.addressof @s_rpc_typescriptreact : !llvm.ptr
    %addr7 = llvm.ptrtoint %lang7 : !llvm.ptr to i64
    %match7 = llvm.call @cstr_eq(%lang, %addr7) : (i64, i64) -> i64
    %same7 = arith.cmpi ne, %match7, %zero : i64
    cf.cond_br %same7, ^server7, ^check8
  ^server7:
    %server7 = llvm.mlir.addressof @s_rpc_server_typescript : !llvm.ptr
    %command7 = llvm.ptrtoint %server7 : !llvm.ptr to i64
    llvm.return %command7 : i64
  ^check8:
    %lang8 = llvm.mlir.addressof @s_rpc_javascriptreact : !llvm.ptr
    %addr8 = llvm.ptrtoint %lang8 : !llvm.ptr to i64
    %match8 = llvm.call @cstr_eq(%lang, %addr8) : (i64, i64) -> i64
    %same8 = arith.cmpi ne, %match8, %zero : i64
    cf.cond_br %same8, ^server8, ^unknown
  ^server8:
    %server8 = llvm.mlir.addressof @s_rpc_server_typescript : !llvm.ptr
    %command8 = llvm.ptrtoint %server8 : !llvm.ptr to i64
    llvm.return %command8 : i64
  ^unknown:
    llvm.return %zero : i64
  }

  // Split the configured argv exactly like the previous public setting:
  // spaces and tabs separate arguments; no shell interpretation.
  llvm.func internal @rpc_exec(%command: i64) {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %two = arith.constant 2 : i64
    %size = llvm.call @strlen(%command) : (i64) -> i64
    %capacity = arith.addi %size, %one : i64
    %area = llvm.alloca %capacity x i8 : (i64) -> !llvm.ptr
    %max_args = arith.divui %size, %two : i64
    %count = arith.addi %max_args, %two : i64
    %args = llvm.alloca %count x !llvm.ptr : (i64) -> !llvm.ptr
    %state = llvm.alloca %one x !llvm.ptr : (i64) -> !llvm.ptr
    %dst = llvm.ptrtoint %area : !llvm.ptr to i64
    %copied = llvm.call @copy_cstr(%command, %dst) : (i64, i64) -> i64
    %sep = llvm.mlir.addressof @lsp_command_separator : !llvm.ptr
    %null = llvm.mlir.zero : !llvm.ptr
    %first = llvm.call @strtok_r(%area, %sep, %state) : (!llvm.ptr, !llvm.ptr, !llvm.ptr) -> !llvm.ptr
    cf.br ^token(%zero, %first : i64, !llvm.ptr)
  ^token(%i: i64, %word: !llvm.ptr):
    %slot = llvm.getelementptr %args[%i] : (!llvm.ptr, i64) -> !llvm.ptr, !llvm.ptr
    llvm.store %word, %slot : !llvm.ptr, !llvm.ptr
    %done = llvm.icmp "eq" %word, %null : !llvm.ptr
    cf.cond_br %done, ^call, ^next
  ^next:
    %after = arith.addi %i, %one : i64
    %token = llvm.call @strtok_r(%null, %sep, %state) : (!llvm.ptr, !llvm.ptr, !llvm.ptr) -> !llvm.ptr
    cf.br ^token(%after, %token : i64, !llvm.ptr)
  ^call:
    %empty = arith.cmpi eq, %i, %zero : i64
    cf.cond_br %empty, ^done, ^exec
  ^exec:
    %rc = llvm.call @execvp(%first, %args) : (!llvm.ptr, !llvm.ptr) -> i32
    cf.br ^done
  ^done:
    llvm.return
  }

  llvm.mlir.global internal constant @lsp_command_separator(" \09\00") : !llvm.array<3 x i8>

  llvm.func internal @rpc_child(%fd: i64, %output: i64, %parent: i64, %reader: i64, %parent_pid: i64, %command: i64) {
    %z = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %two = arith.constant 2 : i64
    %setpgid = arith.constant 109 : i64
    %group = vl.syscall %setpgid(%z, %z) : i64
    %prctl = arith.constant 157 : i64
    %kill = arith.constant 9 : i64
    %pdeath = vl.syscall %prctl(%one, %kill, %z, %z, %z) : i64
    %getppid = arith.constant 110 : i64
    %ppid = vl.syscall %getppid() : i64
    %parent_alive = arith.cmpi eq, %ppid, %parent_pid : i64
    cf.cond_br %parent_alive, ^redirect_streams, ^failed
  ^redirect_streams:
    %drop = llvm.call @sys_close(%parent) : (i64) -> i64
    %drop_read = llvm.call @sys_close(%reader) : (i64) -> i64
    %stdin = llvm.call @sys_dup2(%fd, %z) : (i64, i64) -> i64
    %stdout = llvm.call @sys_dup2(%output, %one) : (i64, i64) -> i64
    %errors = arith.ori %stdin, %stdout : i64
    %bad = arith.cmpi slt, %errors, %z : i64
    cf.cond_br %bad, ^failed, ^stderr
  ^stderr:
    %drop_fd = llvm.call @sys_close(%fd) : (i64) -> i64
    %drop_output = llvm.call @sys_close(%output) : (i64) -> i64
    %device = llvm.mlir.addressof @s_rpc_dev_null : !llvm.ptr
    %path = llvm.ptrtoint %device : !llvm.ptr to i64
    %errfd = llvm.call @sys_open(%path, %one, %z) : (i64, i64, i64) -> i64
    %opened = arith.cmpi sge, %errfd, %z : i64
    cf.cond_br %opened, ^redirect, ^failed
  ^redirect:
    %err = llvm.call @sys_dup2(%errfd, %two) : (i64, i64) -> i64
    %above = arith.cmpi sgt, %errfd, %two : i64
    cf.cond_br %above, ^close_err, ^exec
  ^close_err:
    %closed = llvm.call @sys_close(%errfd) : (i64) -> i64
    cf.br ^exec
  ^exec:
    llvm.call @rpc_exec(%command) : (i64) -> ()
    cf.br ^failed
  ^failed:
    %code = arith.constant 127 : i64
    %exit = llvm.call @sys_exit(%code) : (i64) -> i64
    llvm.unreachable
  }

  llvm.func @lsp_launch() -> i64 {
    %z = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %no = arith.constant false
    %fdp = llvm.mlir.addressof @g_lsp_in : !llvm.ptr
    %fd = llvm.load %fdp : !llvm.ptr -> i64
    %local = llvm.call @lsp_is_local_document() : () -> i1
    cf.cond_br %local, ^connected, ^unsupported
  ^unsupported:
    %unsupported = arith.constant -95 : i64
    llvm.return %unsupported : i64
  ^connected:
    %open = arith.cmpi sge, %fd, %z : i64
    cf.cond_br %open, ^done(%z : i64), ^choose
  ^choose:
    %reap = llvm.call @rpc_reap(%no) : (i1) -> i64
    %env = llvm.mlir.addressof @s_env_lsp : !llvm.ptr
    %env_name = llvm.ptrtoint %env : !llvm.ptr to i64
    %env_len = arith.constant 18 : i64
    %configured = llvm.call @env_find(%env_name, %env_len) : (i64, i64) -> i64
    %has_command = arith.cmpi ne, %configured, %z : i64
    cf.cond_br %has_command, ^check_empty, ^default_command
  ^check_empty:
    %first = llvm.call @load_byte(%configured, %z) : (i64, i64) -> i64
    %empty = arith.cmpi eq, %first, %z : i64
    cf.cond_br %empty, ^default_command, ^socket(%configured : i64)
  ^default_command:
    %pathp = llvm.mlir.addressof @g_path : !llvm.ptr
    %path = llvm.load %pathp : !llvm.ptr -> i64
    %yes = arith.constant true
    %language = llvm.call @file_language(%path, %yes) : (i64, i1) -> i64
    %default = llvm.call @rpc_default_server(%language) : (i64) -> i64
    %known = arith.cmpi ne, %default, %z : i64
    cf.cond_br %known, ^socket(%default : i64), ^no_server
  ^no_server:
    %missing = arith.constant -93 : i64
    llvm.return %missing : i64
  ^socket(%command: i64):
    %socketpair = arith.constant 53 : i64
    %flags = arith.constant 524289 : i64 // SOCK_CLOEXEC | SOCK_STREAM
    %ends = llvm.alloca %one x i64 : (i64) -> !llvm.ptr
    %address = llvm.ptrtoint %ends : !llvm.ptr to i64
    %rc = vl.syscall %socketpair(%one, %flags, %z, %address) : i64
    %ok = arith.cmpi sge, %rc, %z : i64
    cf.cond_br %ok, ^pipe, ^done(%rc : i64)
  ^pipe:
    %four = arith.constant 4 : i64
    %second = arith.addi %address, %four : i64
    %child_fd = llvm.call @ld32(%address) : (i64) -> i64
    %parent_fd = llvm.call @ld32(%second) : (i64) -> i64
    %pipe2 = arith.constant 293 : i64
    %cloexec = arith.constant 524288 : i64
    %pipes = llvm.alloca %one x i64 : (i64) -> !llvm.ptr
    %pipe_addr = llvm.ptrtoint %pipes : !llvm.ptr to i64
    %pipe_rc = vl.syscall %pipe2(%pipe_addr, %cloexec) : i64
    %pipe_ok = arith.cmpi sge, %pipe_rc, %z : i64
    cf.cond_br %pipe_ok, ^setup, ^close_pair(%pipe_rc : i64)
  ^setup:
    %pipe_second = arith.addi %pipe_addr, %four : i64
    %reader = llvm.call @ld32(%pipe_addr) : (i64) -> i64
    %writer = llvm.call @ld32(%pipe_second) : (i64) -> i64
    %setfl = arith.constant 4 : i64
    %nonblock = arith.constant 2048 : i64
    %read_flags = llvm.call @sys_fcntl(%reader, %setfl, %nonblock) : (i64, i64, i64) -> i64
    %read_ok = arith.cmpi sge, %read_flags, %z : i64
    cf.cond_br %read_ok, ^write_flags, ^close_all(%read_flags : i64)
  ^write_flags:
    %changed = llvm.call @sys_fcntl(%parent_fd, %setfl, %nonblock) : (i64, i64, i64) -> i64
    %blocking_error = arith.cmpi slt, %changed, %z : i64
    cf.cond_br %blocking_error, ^close_all(%changed : i64), ^fork
  ^fork:
    %getpid = arith.constant 39 : i64
    %parent_pid = vl.syscall %getpid() : i64
    %pid = llvm.call @sys_fork() : () -> i64
    %child = arith.cmpi eq, %pid, %z : i64
    cf.cond_br %child, ^child, ^parent
  ^child:
    llvm.call @rpc_child(%child_fd, %writer, %parent_fd, %reader, %parent_pid, %command) : (i64, i64, i64, i64, i64, i64) -> ()
    llvm.unreachable
  ^parent:
    %success = arith.cmpi sgt, %pid, %z : i64
    cf.cond_br %success, ^launched, ^close_all(%pid : i64)
  ^close_all(%error: i64):
    %close_read = llvm.call @sys_close(%reader) : (i64) -> i64
    %close_write = llvm.call @sys_close(%writer) : (i64) -> i64
    cf.br ^close_pair(%error : i64)
  ^close_pair(%err: i64):
    %closed_child = llvm.call @sys_close(%child_fd) : (i64) -> i64
    %closed_parent = llvm.call @sys_close(%parent_fd) : (i64) -> i64
    cf.br ^done(%err : i64)
  ^launched:
    %setpgid = arith.constant 109 : i64
    %group = vl.syscall %setpgid(%pid, %pid) : i64
    %closed = llvm.call @sys_close(%child_fd) : (i64) -> i64
    %close_writer = llvm.call @sys_close(%writer) : (i64) -> i64
    %outp = llvm.mlir.addressof @g_rpc_out : !llvm.ptr
    llvm.store %reader, %outp : i64, !llvm.ptr
    %pidp = llvm.mlir.addressof @g_lsp_pid : !llvm.ptr
    llvm.store %pid, %pidp : i64, !llvm.ptr
    llvm.store %parent_fd, %fdp : i64, !llvm.ptr
    %init = llvm.call @rpc_initialize() : () -> i64
    %init_failed = arith.cmpi slt, %init, %z : i64
    cf.cond_br %init_failed, ^abort, ^done(%z : i64)
  ^abort:
    %clean = llvm.call @rpc_reap(%no) : (i1) -> i64
    cf.br ^done(%init : i64)
  ^done(%result: i64):
    llvm.return %result : i64
  }

  llvm.func internal @rpc_initialize() -> i64 {
    %zero = arith.constant 0 : i64
    %minus = arith.constant -1 : i64
    %cap = arith.constant 32768 : i64
    %area = llvm.alloca %cap x i8 : (i64) -> !llvm.ptr
    %addr = llvm.ptrtoint %area : !llvm.ptr to i64
    %pathp = llvm.mlir.addressof @g_path : !llvm.ptr
    %path = llvm.load %pathp : !llvm.ptr -> i64
    %n = llvm.call @lsp_write_file_uri(%addr, %path) : (i64, i64) -> i64
    %bad = arith.cmpi slt, %n, %zero : i64
    cf.cond_br %bad, ^done(%n : i64), ^root
  ^root:
    %slash = arith.constant 47 : i32
    %last = llvm.call @strrchr(%area, %slash) : (!llvm.ptr, i32) -> !llvm.ptr
    %last_addr = llvm.ptrtoint %last : !llvm.ptr to i64
    %root_start = llvm.getelementptr %area[7] : (!llvm.ptr) -> !llvm.ptr, i8
    %at_root = llvm.icmp "eq" %last, %root_start : !llvm.ptr
    %one = arith.constant 1 : i64
    %after = arith.addi %last_addr, %one : i64
    %end = arith.select %at_root, %after, %last_addr : i64
    %first = llvm.call @load_byte(%path, %zero) : (i64, i64) -> i64
    %unnamed = arith.cmpi eq, %first, %zero : i64
    %full_end = arith.addi %addr, %n : i64
    %term_pos = arith.select %unnamed, %full_end, %end : i64
    %term = llvm.call @store_byte(%term_pos, %zero, %zero) : (i64, i64, i64) -> i64
    %params = llvm.call @json_object_new_object() : () -> !llvm.ptr
    %getpid = arith.constant 39 : i64
    %pid = vl.syscall %getpid() : i64
    %params_area_key = llvm.mlir.addressof @s_rpc_root_uri : !llvm.ptr
    llvm.call @rpc_string_field(%params, %params_area_key, %area) : (!llvm.ptr, !llvm.ptr, !llvm.ptr) -> ()
    %params_pid_key = llvm.mlir.addressof @s_rpc_process_id : !llvm.ptr
    llvm.call @rpc_number_field(%params, %params_pid_key, %pid) : (!llvm.ptr, !llvm.ptr, i64) -> ()
    %caps_text = llvm.mlir.addressof @s_rpc_client_capabilities : !llvm.ptr
    %caps_addr = llvm.ptrtoint %caps_text : !llvm.ptr to i64
    %caps_size = llvm.call @strlen(%caps_addr) : (i64) -> i64
    %caps_len = arith.trunci %caps_size : i64 to i32
    %caps = llvm.call @rpc_parse(%caps_text, %caps_len) : (!llvm.ptr, i32) -> !llvm.ptr
    %params_caps_key = llvm.mlir.addressof @s_rpc_capabilities : !llvm.ptr
    %params_caps_result = llvm.call @rpc_add_member(%params, %params_caps_key, %caps) : (!llvm.ptr, !llvm.ptr, !llvm.ptr) -> i32
    %method = llvm.mlir.addressof @s_rpc_initialize : !llvm.ptr
    %msg = llvm.call @rpc_message(%method, %params, %zero) : (!llvm.ptr, !llvm.ptr, i64) -> !llvm.ptr
    %stage = llvm.call @rpc_stage(%msg) : (!llvm.ptr) -> i64
    %now = llvm.call @monotonic_millis() : () -> i64
    %budget = arith.constant 4000 : i64
    %deadline = arith.addi %now, %budget : i64
    %deadlinep = llvm.mlir.addressof @g_rpc_init_deadline : !llvm.ptr
    llvm.store %deadline, %deadlinep : i64, !llvm.ptr
    %docs = llvm.call @json_object_new_object() : () -> !llvm.ptr
    %docsp = llvm.mlir.addressof @g_rpc_docs : !llvm.ptr
    llvm.store %docs, %docsp : !llvm.ptr, !llvm.ptr
    %null = llvm.mlir.zero : !llvm.ptr
    %storage = llvm.icmp "ne" %docs, %null : !llvm.ptr
    %nomem = arith.constant -12 : i64
    %rc = arith.select %storage, %stage, %nomem : i64
    cf.br ^done(%rc : i64)
  ^done(%result: i64):
    llvm.return %result : i64
  }

  llvm.func internal @rpc_document_uri(%dst: i64, %number: i64) -> i64 {
    %zero = arith.constant 0 : i64
    %pathp = llvm.mlir.addressof @g_path : !llvm.ptr
    %path = llvm.load %pathp : !llvm.ptr -> i64
    %len = llvm.call @lsp_write_file_uri(%dst, %path) : (i64, i64) -> i64
    %valid = arith.cmpi sge, %len, %zero : i64
    cf.cond_br %valid, ^path, ^out(%len : i64)
  ^path:
    %first = llvm.call @load_byte(%path, %zero) : (i64, i64) -> i64
    %unnamed = arith.cmpi eq, %first, %zero : i64
    cf.cond_br %unnamed, ^synthetic, ^out(%len : i64)
  ^synthetic:
    %end = arith.addi %dst, %len : i64
    %n = llvm.call @lsp_write_unnamed(%end, %number) : (i64, i64) -> i64
    %total = arith.addi %len, %n : i64
    cf.br ^out(%total : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  llvm.mlir.global internal @g_rpc_normalized(0 : i64) : i64
  llvm.mlir.global internal @g_rpc_normalized_cap(0 : i64) : i64

  llvm.func internal @lsp_sync_active_doc() -> i64 {
    %z = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %none = arith.constant -1 : i64
    %null = llvm.mlir.zero : !llvm.ptr
    %ready_p = llvm.mlir.addressof @g_lsp_ready : !llvm.ptr
    %ready = llvm.load %ready_p : !llvm.ptr -> i1
    cf.cond_br %ready, ^document, ^done(%z : i64)
  ^document:
    %cbp = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %cb = llvm.load %cbp : !llvm.ptr -> i64
    %c16 = arith.constant 16 : i64
    %number = llvm.call @buf_get(%cb, %c16) : (i64, i64) -> i64
    %lvp = llvm.mlir.addressof @g_lsp_version : !llvm.ptr
    %lv = llvm.load %lvp : !llvm.ptr -> i64
    %sbp = llvm.mlir.addressof @g_lsp_synced_buf : !llvm.ptr
    %svp = llvm.mlir.addressof @g_lsp_synced_ver : !llvm.ptr
    %sb = llvm.load %sbp : !llvm.ptr -> i64
    %sv = llvm.load %svp : !llvm.ptr -> i64
    %sameb = arith.cmpi eq, %number, %sb : i64
    %samev = arith.cmpi eq, %lv, %sv : i64
    %fresh = arith.andi %sameb, %samev : i1
    cf.cond_br %fresh, ^done(%z : i64), ^uri
  ^uri:
    %open_uri_slot = llvm.call @rpc_open_uri_slot(%cb) : (i64) -> !llvm.ptr
    %opened_uri = llvm.load %open_uri_slot : !llvm.ptr -> !llvm.ptr
    %has_open_uri = llvm.icmp "ne" %opened_uri, %null : !llvm.ptr
    cf.cond_br %has_open_uri, ^reuse_open_uri, ^encode_uri
  ^reuse_open_uri:
    %cached = llvm.call @json_object_get(%opened_uri) : (!llvm.ptr) -> !llvm.ptr
    cf.br ^track(%cached : !llvm.ptr)
  ^encode_uri:
    %uri_cap = arith.constant 32768 : i64
    %uri_bytes = llvm.alloca %uri_cap x i8 : (i64) -> !llvm.ptr
    %dst = llvm.ptrtoint %uri_bytes : !llvm.ptr to i64
    %uri_len = llvm.call @rpc_document_uri(%dst, %number) : (i64, i64) -> i64
    %bad = arith.cmpi slt, %uri_len, %z : i64
    cf.cond_br %bad, ^done(%uri_len : i64), ^new_uri
  ^new_uri:
    %encoded = llvm.call @json_object_new_string(%uri_bytes) : (!llvm.ptr) -> !llvm.ptr
    %stored_uri = llvm.icmp "ne" %encoded, %null : !llvm.ptr
    %nomem = arith.constant -12 : i64
    cf.cond_br %stored_uri, ^track(%encoded : !llvm.ptr), ^done(%nomem : i64)
  ^track(%new_uri: !llvm.ptr):
    %uri = llvm.call @json_object_get_string(%new_uri) : (!llvm.ptr) -> !llvm.ptr
    %docsp = llvm.mlir.addressof @g_rpc_docs : !llvm.ptr
    %docs = llvm.load %docsp : !llvm.ptr -> !llvm.ptr
    %prior = llvm.call @json_object_object_get(%docs, %uri) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    %seen = llvm.icmp "ne" %prior, %null : !llvm.ptr
    %uri_slot = llvm.mlir.addressof @g_rpc_uri : !llvm.ptr
    %old_uri = llvm.load %uri_slot : !llvm.ptr -> !llvm.ptr
    llvm.store %new_uri, %uri_slot : !llvm.ptr, !llvm.ptr
    %release = llvm.call @json_object_put(%old_uri) : (!llvm.ptr) -> i32
    %openp = llvm.mlir.addressof @g_rpc_open : !llvm.ptr
    %open_close = llvm.load %openp : !llvm.ptr -> i1
    %syncp = llvm.mlir.addressof @g_rpc_sync : !llvm.ptr
    %sync = llvm.load %syncp : !llvm.ptr -> i64
    %true = arith.constant true
    %unseen = arith.xori %seen, %true : i1
    %opening = arith.andi %unseen, %open_close : i1
    %changes = arith.cmpi ne, %sync, %z : i64
    %epoch_key = llvm.mlir.addressof @s_rpc_epoch : !llvm.ptr
    %old_epoch_obj = llvm.call @json_object_object_get(%prior, %epoch_key) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    %old_epoch = llvm.call @rpc_int(%old_epoch_obj) : (!llvm.ptr) -> i64
    %same_epoch = arith.cmpi eq, %old_epoch, %lv : i64
    %number_key = llvm.mlir.addressof @s_rpc_buffer_number : !llvm.ptr
    %old_number_obj = llvm.call @json_object_object_get(%prior, %number_key) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    %old_number = llvm.call @rpc_int(%old_number_obj) : (!llvm.ptr) -> i64
    %same_number = arith.cmpi eq, %old_number, %number : i64
    %already_synced = arith.andi %same_number, %same_epoch : i1
    %needs_update = arith.xori %already_synced, %true : i1
    %changed = arith.andi %changes, %needs_update : i1
    %send = arith.ori %opening, %changed : i1
    llvm.store %number, %sbp : i64, !llvm.ptr
    llvm.store %lv, %svp : i64, !llvm.ptr
    cf.cond_br %send, ^version, ^done(%z : i64)
  ^version:
    %old_version_key = llvm.mlir.addressof @s_rpc_version : !llvm.ptr
    %old_version = llvm.call @json_object_object_get(%prior, %old_version_key) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    %old = llvm.call @json_object_get_int64(%old_version) : (!llvm.ptr) -> i64
    %next_version = arith.addi %old, %one : i64
    %incremental_mode = arith.constant 2 : i64
    %need_end = arith.cmpi eq, %sync, %incremental_mode : i64
    %lenp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %len = llvm.load %lenp : !llvm.ptr -> i64
    cf.cond_br %need_end, ^index_end, ^document_text(%z, %z : i64, i64)
  ^index_end:
    %widthp = llvm.mlir.addressof @g_rpc_position_width : !llvm.ptr
    %width = llvm.load %widthp : !llvm.ptr -> i8
    %position = llvm.call @pt_lsp_position(%len, %width) : (i64,i8) -> !llvm.struct<(i64,i64)>
    %row = llvm.extractvalue %position[0] : !llvm.struct<(i64, i64)>
    %col = llvm.extractvalue %position[1] : !llvm.struct<(i64, i64)>
    %position_failed = arith.cmpi slt, %row, %z : i64
    cf.cond_br %position_failed, ^done(%row : i64), ^document_text(%row, %col : i64, i64)
  ^document_text(%end_row: i64, %end_col: i64):
    %bytes = llvm.call @pt_borrow_text() : () -> i64
    %text = llvm.call @rpc_document_text(%bytes, %len) : (i64, i64) -> !llvm.ptr
    %available = llvm.icmp "ne" %text, %null : !llvm.ptr
    cf.cond_br %available, ^build, ^done(%none : i64)
  ^build:
    %params = llvm.call @json_object_new_object() : () -> !llvm.ptr
    %document = llvm.call @json_object_new_object() : () -> !llvm.ptr
    %document_uri_key = llvm.mlir.addressof @s_rpc_uri : !llvm.ptr
    %uri_ref = llvm.call @json_object_get(%new_uri) : (!llvm.ptr) -> !llvm.ptr
    %document_uri_result = llvm.call @rpc_add_member(%document, %document_uri_key, %uri_ref) : (!llvm.ptr, !llvm.ptr, !llvm.ptr) -> i32
    %document_next_version_key = llvm.mlir.addressof @s_rpc_version : !llvm.ptr
    llvm.call @rpc_number_field(%document, %document_next_version_key, %next_version) : (!llvm.ptr, !llvm.ptr, i64) -> ()
    cf.cond_br %opening, ^open, ^change
  ^open:
    %pathp = llvm.mlir.addressof @g_path : !llvm.ptr
    %path = llvm.load %pathp : !llvm.ptr -> i64
    %language = llvm.call @file_language(%path, %true) : (i64, i1) -> i64
    %lang = llvm.inttoptr %language : i64 to !llvm.ptr
    %document_lang_key = llvm.mlir.addressof @s_rpc_language_id : !llvm.ptr
    llvm.call @rpc_string_field(%document, %document_lang_key, %lang) : (!llvm.ptr, !llvm.ptr, !llvm.ptr) -> ()
    %document_text_key = llvm.mlir.addressof @s_rpc_text : !llvm.ptr
    %document_text_result = llvm.call @rpc_add_member(%document, %document_text_key, %text) : (!llvm.ptr, !llvm.ptr, !llvm.ptr) -> i32
    %open_method = llvm.mlir.addressof @s_rpc_text_document_did_open : !llvm.ptr
    cf.br ^track_end(%open_method : !llvm.ptr)
  ^change:
    %change_list = llvm.call @json_object_new_array() : () -> !llvm.ptr
    %change_obj = llvm.call @json_object_new_object() : () -> !llvm.ptr
    %change_obj_text_key = llvm.mlir.addressof @s_rpc_text : !llvm.ptr
    %change_obj_text_result = llvm.call @rpc_add_member(%change_obj, %change_obj_text_key, %text) : (!llvm.ptr, !llvm.ptr, !llvm.ptr) -> i32
    %change_method = llvm.mlir.addressof @s_rpc_text_document_did_change : !llvm.ptr
    %two = arith.constant 2 : i64
    %incremental = arith.cmpi eq, %sync, %two : i64
    %range_needed = arith.andi %incremental, %seen : i1
    cf.cond_br %range_needed, ^range, ^attach_change
  ^range:
    %range = llvm.call @json_object_new_object() : () -> !llvm.ptr
    %start = llvm.call @rpc_position(%z, %z) : (i64, i64) -> !llvm.ptr
    %old_end_key = llvm.mlir.addressof @s_rpc_end : !llvm.ptr
    %old_end = llvm.call @json_object_object_get(%prior, %old_end_key) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    %end = llvm.call @json_object_get(%old_end) : (!llvm.ptr) -> !llvm.ptr
    %range_start_key = llvm.mlir.addressof @s_rpc_start : !llvm.ptr
    %range_start_result = llvm.call @rpc_add_member(%range, %range_start_key, %start) : (!llvm.ptr, !llvm.ptr, !llvm.ptr) -> i32
    %range_end_key = llvm.mlir.addressof @s_rpc_end : !llvm.ptr
    %range_end_result = llvm.call @rpc_add_member(%range, %range_end_key, %end) : (!llvm.ptr, !llvm.ptr, !llvm.ptr) -> i32
    %change_obj_range_key = llvm.mlir.addressof @s_rpc_range : !llvm.ptr
    %change_obj_range_result = llvm.call @rpc_add_member(%change_obj, %change_obj_range_key, %range) : (!llvm.ptr, !llvm.ptr, !llvm.ptr) -> i32
    cf.br ^attach_change
  ^attach_change:
    %array_add = llvm.call @rpc_add_item(%change_list, %change_obj) : (!llvm.ptr, !llvm.ptr) -> i32
    %z32 = arith.constant 0 : i32
    %item_failed = arith.cmpi slt, %array_add, %z32 : i32
    cf.cond_br %item_failed, ^drop_item, ^attach_list
  ^drop_item:
    %release_item = llvm.call @json_object_put(%change_obj) : (!llvm.ptr) -> i32
    cf.br ^attach_list
  ^attach_list:
    %params_change_list_key = llvm.mlir.addressof @s_rpc_content_changes : !llvm.ptr
    %params_change_list_result = llvm.call @rpc_add_member(%params, %params_change_list_key, %change_list) : (!llvm.ptr, !llvm.ptr, !llvm.ptr) -> i32
    cf.br ^track_end(%change_method : !llvm.ptr)
  ^track_end(%method: !llvm.ptr):
    %params_document_key = llvm.mlir.addressof @s_rpc_text_document : !llvm.ptr
    %params_document_result = llvm.call @rpc_add_member(%params, %params_document_key, %document) : (!llvm.ptr, !llvm.ptr, !llvm.ptr) -> i32
    %state = llvm.call @json_object_new_object() : () -> !llvm.ptr
    cf.cond_br %need_end, ^remember_end, ^save_state
  ^remember_end:
    %end_position = llvm.call @rpc_position(%end_row, %end_col) : (i64, i64) -> !llvm.ptr
    %state_end_position_key = llvm.mlir.addressof @s_rpc_end : !llvm.ptr
    %state_end_position_result = llvm.call @rpc_add_member(%state, %state_end_position_key, %end_position) : (!llvm.ptr, !llvm.ptr, !llvm.ptr) -> i32
    cf.br ^save_state
  ^save_state:
    %state_next_version_key = llvm.mlir.addressof @s_rpc_version : !llvm.ptr
    llvm.call @rpc_number_field(%state, %state_next_version_key, %next_version) : (!llvm.ptr, !llvm.ptr, i64) -> ()
    llvm.call @rpc_number_field(%state, %epoch_key, %lv) : (!llvm.ptr, !llvm.ptr, i64) -> ()
    llvm.call @rpc_number_field(%state, %number_key, %number) : (!llvm.ptr, !llvm.ptr, i64) -> ()
    %save = llvm.call @rpc_add_member(%docs, %uri, %state) : (!llvm.ptr, !llvm.ptr, !llvm.ptr) -> i32
    %msg = llvm.call @rpc_message(%method, %params, %none) : (!llvm.ptr, !llvm.ptr, i64) -> !llvm.ptr
    %staged = llvm.call @rpc_stage(%msg) : (!llvm.ptr) -> i64
    %stage_ok = arith.cmpi sgt, %staged, %z : i64
    %remember = arith.andi %opening, %stage_ok : i1
    cf.cond_br %remember, ^remember_open, ^done(%staged : i64)
  ^remember_open:
    %open_ref = llvm.call @json_object_get(%new_uri) : (!llvm.ptr) -> !llvm.ptr
    llvm.store %open_ref, %open_uri_slot : !llvm.ptr, !llvm.ptr
    cf.br ^done(%staged : i64)
  ^done(%result: i64):
    llvm.return %result : i64
  }
  llvm.func internal @rpc_document_text(%bytes: i64, %len: i64) -> !llvm.ptr {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %two = arith.constant 2 : i64
    %three = arith.constant 3 : i64
    %null = llvm.mlir.zero : !llvm.ptr
    %max = arith.constant 2147483647 : i64
    %ok = arith.cmpi ule, %len, %max : i64
    cf.cond_br %ok, ^inspect(%zero : i64), ^failed
  ^inspect(%i: i64):
    %end = arith.cmpi eq, %i, %len : i64
    cf.cond_br %end, ^encode(%bytes, %len : i64, i64), ^decode
  ^decode:
    %offset = arith.addi %bytes, %i : i64
    %remaining = arith.subi %len, %i : i64
    %scalar = llvm.call @utf8_decode(%offset, %remaining) : (i64, i64) -> !llvm.struct<(i64, i64)>
    %cp = llvm.extractvalue %scalar[0] : !llvm.struct<(i64, i64)>
    %width = llvm.extractvalue %scalar[1] : !llvm.struct<(i64, i64)>
    %valid = arith.cmpi sge, %cp, %zero : i64
    %next = arith.addi %i, %width : i64
    cf.cond_br %valid, ^inspect(%next : i64), ^allocate
  ^allocate:
    %bufp = llvm.mlir.addressof @g_rpc_normalized : !llvm.ptr
    %capp = llvm.mlir.addressof @g_rpc_normalized_cap : !llvm.ptr
    %upper = arith.muli %remaining, %three : i64
    %max_expansion = arith.addi %i, %upper : i64
    %capacity = arith.minui %max_expansion, %max : i64
    %rc = llvm.call @ensure_mapping(%bufp, %capp, %capacity) : (!llvm.ptr, !llvm.ptr, i64) -> i64
    %allocated = arith.cmpi sge, %rc, %zero : i64
    cf.cond_br %allocated, ^copy_prefix, ^failed
  ^copy_prefix:
    %dst = llvm.load %bufp : !llvm.ptr -> i64
    %copy = llvm.call @memcpy(%dst, %bytes, %i) : (i64, i64, i64) -> i64
    cf.br ^normalize(%i, %i : i64, i64)
  ^normalize(%src_i: i64, %dst_i: i64):
    %all = arith.cmpi eq, %src_i, %len : i64
    cf.cond_br %all, ^encode(%dst, %dst_i : i64, i64), ^scalar
  ^scalar:
    %addr = arith.addi %bytes, %src_i : i64
    %available_bytes = arith.subi %len, %src_i : i64
    %rune = llvm.call @utf8_decode(%addr, %available_bytes) : (i64, i64) -> !llvm.struct<(i64, i64)>
    %codepoint = llvm.extractvalue %rune[0] : !llvm.struct<(i64, i64)>
    %source_width = llvm.extractvalue %rune[1] : !llvm.struct<(i64, i64)>
    %is_scalar = arith.cmpi sge, %codepoint, %zero : i64
    %doc_width = arith.select %is_scalar, %source_width, %three : i64
    %src_after = arith.addi %src_i, %source_width : i64
    %dst_after = arith.addi %dst_i, %doc_width : i64
    %fits = arith.cmpi ule, %dst_after, %capacity : i64
    cf.cond_br %fits, ^write, ^failed
  ^write:
    %ptr = arith.addi %dst, %dst_i : i64
    cf.cond_br %is_scalar, ^copy_scalar, ^replacement
  ^copy_scalar:
    %cp_bytes = llvm.call @memcpy(%ptr, %addr, %source_width) : (i64, i64, i64) -> i64
    cf.br ^normalize(%src_after, %dst_after : i64, i64)
  ^replacement:
    %first = arith.constant 239 : i64
    %second = arith.constant 191 : i64
    %last = arith.constant 189 : i64
    %a = llvm.call @store_byte(%ptr, %zero, %first) : (i64, i64, i64) -> i64
    %b = llvm.call @store_byte(%ptr, %one, %second) : (i64, i64, i64) -> i64
    %c = llvm.call @store_byte(%ptr, %two, %last) : (i64, i64, i64) -> i64
    cf.br ^normalize(%src_after, %dst_after : i64, i64)
  ^encode(%address: i64, %size: i64):
    %text = llvm.inttoptr %address : i64 to !llvm.ptr
    %n = arith.trunci %size : i64 to i32
    %value = llvm.call @json_object_new_string_len(%text, %n) : (!llvm.ptr, i32) -> !llvm.ptr
    llvm.return %value : !llvm.ptr
  ^failed:
    llvm.return %null : !llvm.ptr
  }

  // Write notifications follow the open/change frames for the saved contents.
  llvm.func internal @lsp_document_saved() {
    %readyp = llvm.mlir.addressof @g_lsp_ready : !llvm.ptr
    %ready = llvm.load %readyp : !llvm.ptr -> i1
    %savep = llvm.mlir.addressof @g_rpc_save : !llvm.ptr
    %mode = llvm.load %savep : !llvm.ptr -> i8
    %disabled = arith.constant 0 : i8
    %enabled = arith.cmpi ne, %mode, %disabled : i8
    %negotiated = arith.andi %ready, %enabled : i1
    cf.cond_br %negotiated, ^local, ^done
  ^local:
    %local_document = llvm.call @lsp_is_local_document() : () -> i1
    cf.cond_br %local_document, ^sync, ^done
  ^sync:
    %z = arith.constant 0 : i64
    %synced = llvm.call @lsp_sync_active_doc() : () -> i64
    %failed = arith.cmpi slt, %synced, %z : i64
    cf.cond_br %failed, ^abort, ^build
  ^build:
    %params = llvm.call @json_object_new_object() : () -> !llvm.ptr
    %document = llvm.call @json_object_new_object() : () -> !llvm.ptr
    %uri_slot = llvm.mlir.addressof @g_rpc_uri : !llvm.ptr
    %uri = llvm.load %uri_slot : !llvm.ptr -> !llvm.ptr
    %uri_ref = llvm.call @json_object_get(%uri) : (!llvm.ptr) -> !llvm.ptr
    %uri_key = llvm.mlir.addressof @s_rpc_uri : !llvm.ptr
    %add_uri = llvm.call @rpc_add_member(%document, %uri_key, %uri_ref) : (!llvm.ptr, !llvm.ptr, !llvm.ptr) -> i32
    %document_key = llvm.mlir.addressof @s_rpc_text_document : !llvm.ptr
    %add_document = llvm.call @rpc_add_member(%params, %document_key, %document) : (!llvm.ptr, !llvm.ptr, !llvm.ptr) -> i32
    %with_text = arith.constant 2 : i8
    %include_text = arith.cmpi eq, %mode, %with_text : i8
    cf.cond_br %include_text, ^text, ^stage
  ^text:
    %lenp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %len = llvm.load %lenp : !llvm.ptr -> i64
    %bytes = llvm.call @pt_borrow_text() : () -> i64
    %text = llvm.call @rpc_document_text(%bytes, %len) : (i64, i64) -> !llvm.ptr
    %text_key = llvm.mlir.addressof @s_rpc_text : !llvm.ptr
    %add_text = llvm.call @rpc_add_member(%params, %text_key, %text) : (!llvm.ptr, !llvm.ptr, !llvm.ptr) -> i32
    cf.br ^stage
  ^stage:
    %method = llvm.mlir.addressof @s_rpc_text_document_did_save : !llvm.ptr
    %none = arith.constant -1 : i64
    %message = llvm.call @rpc_message(%method, %params, %none) : (!llvm.ptr, !llvm.ptr, i64) -> !llvm.ptr
    %staged = llvm.call @rpc_stage(%message) : (!llvm.ptr) -> i64
    %stage_failed = arith.cmpi slt, %staged, %z : i64
    cf.cond_br %stage_failed, ^abort, ^done
  ^abort:
    %no = arith.constant false
    %reaped = llvm.call @rpc_reap(%no) : (i1) -> i64
    cf.br ^done
  ^done:
    llvm.return
  }

  // Advance through a batch in place. Move the residual bytes only when the
  // next read needs space or an awaited reply leaves more frames buffered.
  llvm.func internal @rpc_compact_input(%buf: i64, %len: i64) {
    %zero = arith.constant 0 : i64
    %bufp = llvm.mlir.addressof @g_lsp_buf : !llvm.ptr
    %base = llvm.load %bufp : !llvm.ptr -> i64
    %advanced = arith.cmpi ne, %buf, %base : i64
    %nonempty = arith.cmpi ne, %len, %zero : i64
    %copy = arith.andi %advanced, %nonempty : i1
    cf.cond_br %copy, ^compact, ^done
  ^compact:
    %move = llvm.call @memmove(%base, %buf, %len) : (i64, i64, i64) -> i64
    cf.br ^done
  ^done:
    %lenp = llvm.mlir.addressof @g_lsp_buf_len : !llvm.ptr
    llvm.store %len, %lenp : i64, !llvm.ptr
    llvm.return
  }

  // Incomplete frames stay in the input mapping across idle polls.
  llvm.func internal @lsp_poll(%expected: i64) -> i64 {
    %z = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %four = arith.constant 4 : i64
    %none = arith.constant -1 : i64
    %fatal = arith.constant 8 : i64
    %limit = arith.constant 16777216 : i64
    %chunk = arith.constant 16384 : i64
    %fdp = llvm.mlir.addressof @g_rpc_out : !llvm.ptr
    %fd = llvm.load %fdp : !llvm.ptr -> i64
    %open = arith.cmpi sge, %fd, %z : i64
    cf.cond_br %open, ^start, ^done(%z : i64)
  ^start:
    %bufp = llvm.mlir.addressof @g_lsp_buf : !llvm.ptr
    %capp = llvm.mlir.addressof @g_lsp_buf_cap : !llvm.ptr
    %lenp = llvm.mlir.addressof @g_lsp_buf_len : !llvm.ptr
    %data = llvm.load %bufp : !llvm.ptr -> i64
    %size = llvm.load %lenp : !llvm.ptr -> i64
    %reads = llvm.alloca %one x i64 : (i64) -> !llvm.ptr
    %budget = arith.constant 32 : i64
    llvm.store %budget, %reads : i64, !llvm.ptr
    cf.br ^scan(%data, %size, %z : i64, i64, i64)
  ^scan(%buf: i64, %len: i64, %activity: i64):
    %end = llvm.mlir.addressof @lsp_header_end : !llvm.ptr
    %end_addr = llvm.ptrtoint %end : !llvm.ptr to i64
    %header_limit = arith.constant 8192 : i64
    %scan_len = arith.minui %header_limit, %len : i64
    %mark = llvm.call @lsp_find(%buf, %scan_len, %end_addr, %four) : (i64, i64, i64, i64) -> i64
    %found = arith.cmpi sge, %mark, %z : i64
    cf.cond_br %found, ^header, ^incomplete
  ^incomplete:
    %overlong = arith.cmpi uge, %len, %header_limit : i64
    cf.cond_br %overlong, ^broken, ^grow
  ^header:
    %length = llvm.call @rpc_content_length(%buf, %mark) : (i64, i64) -> i64
    %positive = arith.cmpi sgt, %length, %z : i64
    %head_size = arith.addi %mark, %four : i64
    %total = arith.addi %head_size, %length : i64
    %bounded = arith.cmpi ule, %total, %limit : i64
    %valid = arith.andi %positive, %bounded : i1
    cf.cond_br %valid, ^complete, ^broken
  ^complete:
    %have = arith.cmpi uge, %len, %total : i64
    cf.cond_br %have, ^consume, ^grow
  ^consume:
    %body_addr = arith.addi %buf, %head_size : i64
    %body = llvm.inttoptr %body_addr : i64 to !llvm.ptr
    %count = arith.trunci %length : i64 to i32
    %obj = llvm.call @rpc_parse(%body, %count) : (!llvm.ptr, i32) -> !llvm.ptr
    %result = llvm.call @rpc_dispatch(%obj, %expected) : (!llvm.ptr, i64) -> i64
    %drop = llvm.call @json_object_put(%obj) : (!llvm.ptr) -> i32
    %remaining = arith.subi %len, %total : i64
    %remaining_addr = arith.addi %buf, %total : i64
    %activity_next = arith.ori %result, %activity : i64
    %terminal = arith.constant 9 : i64
    %finished = arith.andi %result, %terminal : i64
    %stop = arith.cmpi ne, %finished, %z : i64
    %failure = arith.andi %result, %fatal : i64
    %failed = arith.cmpi ne, %failure, %z : i64
    cf.cond_br %failed, ^abort_read, ^continue_scan
  ^abort_read:
    %no_grace = arith.constant false
    %close_failed = llvm.call @rpc_reap(%no_grace) : (i1) -> i64
    cf.br ^done(%activity_next : i64)
  ^continue_scan:
    cf.cond_br %stop, ^pause(%remaining_addr, %remaining, %activity_next : i64, i64, i64), ^scan(%remaining_addr, %remaining, %activity_next : i64, i64, i64)
  ^grow:
    %remaining_reads = llvm.load %reads : !llvm.ptr -> i64
    %exhausted = arith.cmpi eq, %remaining_reads, %z : i64
    cf.cond_br %exhausted, ^pause(%buf, %len, %activity : i64, i64, i64), ^read_again
  ^read_again:
    %next_budget = arith.subi %remaining_reads, %one : i64
    llvm.store %next_budget, %reads : i64, !llvm.ptr
    llvm.call @rpc_compact_input(%buf, %len) : (i64, i64) -> ()
    %want = arith.addi %len, %chunk : i64
    %needed = arith.minui %want, %limit : i64
    %rc = llvm.call @ensure_mapping(%bufp, %capp, %needed) : (!llvm.ptr, !llvm.ptr, i64) -> i64
    %alloc_failed = arith.cmpi slt, %rc, %z : i64
    cf.cond_br %alloc_failed, ^broken, ^read
  ^read:
    %base = llvm.load %bufp : !llvm.ptr -> i64
    %cap = llvm.load %capp : !llvm.ptr -> i64
    %max = arith.minui %cap, %limit : i64
    %room = arith.subi %max, %len : i64
    %dst = arith.addi %base, %len : i64
    %read = llvm.call @sys_read(%fd, %dst, %room) : (i64, i64, i64) -> i64
    %got = arith.cmpi sgt, %read, %z : i64
    cf.cond_br %got, ^received, ^read_status
  ^received:
    %updated = arith.addi %len, %read : i64
    cf.br ^scan(%base, %updated, %activity : i64, i64, i64)
  ^read_status:
    %interrupted = arith.constant -4 : i64
    %retry = arith.cmpi eq, %read, %interrupted : i64
    cf.cond_br %retry, ^read, ^would_block
  ^would_block:
    %again = arith.constant -11 : i64
    %blocked = arith.cmpi eq, %read, %again : i64
    cf.cond_br %blocked, ^done(%activity : i64), ^broken
  ^pause(%tail: i64, %tail_len: i64, %flags: i64):
    llvm.call @rpc_compact_input(%tail, %tail_len) : (i64, i64) -> ()
    cf.br ^done(%flags : i64)
  ^broken:
    %rp = llvm.mlir.addressof @g_lsp_ready : !llvm.ptr
    %ready = llvm.load %rp : !llvm.ptr -> i1
    %no_reap = arith.constant false
    %closed = llvm.call @rpc_reap(%no_reap) : (i1) -> i64
    cf.cond_br %ready, ^after_ready, ^startup_error
  ^after_ready:
    %background = arith.cmpi eq, %expected, %none : i64
    cf.cond_br %background, ^report_disconnect, ^done(%none : i64)
  ^report_disconnect:
    %unavailable = llvm.mlir.addressof @s_lsp_unavailable : !llvm.ptr
    %unavailable_len = arith.constant 26 : i64
    %shown = llvm.call @set_status_global(%unavailable, %unavailable_len) : (!llvm.ptr, i64) -> i64
    %changed_and_failed = arith.constant 10 : i64
    cf.br ^done(%changed_and_failed : i64)
  ^startup_error:
    %msg = llvm.mlir.addressof @s_rpc_start_disconnected : !llvm.ptr
    %addr = llvm.ptrtoint %msg : !llvm.ptr to i64
    %mlen = llvm.call @strlen(%addr) : (i64) -> i64
    %status = llvm.call @set_status(%addr, %mlen) : (i64, i64) -> i64
    %redraw = arith.constant 10 : i64
    cf.br ^done(%redraw : i64)
  ^done(%poll_result: i64):
    llvm.return %poll_result : i64
  }

  llvm.func internal @rpc_content_length(%buf: i64, %end: i64) -> i64 {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %lf = arith.constant 10 : i64
    %cr = arith.constant 13 : i64
    %count = arith.constant 15 : i64
    %key = llvm.mlir.addressof @s_rpc_length_key : !llvm.ptr
    %minus = arith.constant -1 : i64
    cf.br ^header(%zero, %minus : i64, i64)
  ^header(%index: i64, %previous: i64):
    %break = llvm.call @scan_byte_to(%buf, %index, %end, %lf) : (i64, i64, i64, i64) -> i64
    %last_line = arith.cmpi eq, %break, %end : i64
    %before_lf = arith.subi %break, %one : i64
    %line_end = arith.select %last_line, %end, %before_lf : i64
    %nonempty = arith.cmpi ugt, %line_end, %index : i64
    %not_at_start = arith.cmpi ugt, %break, %index : i64
    %valid_line = arith.andi %nonempty, %not_at_start : i1
    cf.cond_br %valid_line, ^check_cr, ^bad
  ^check_cr:
    %last_byte = llvm.call @load_byte(%buf, %line_end) : (i64, i64) -> i64
    %has_cr = arith.cmpi eq, %last_byte, %cr : i64
    cf.cond_br %has_cr, ^length, ^bad
  ^length:
    %line_len = arith.subi %line_end, %index : i64
    %long = arith.cmpi uge, %line_len, %count : i64
    cf.cond_br %long, ^match, ^next(%previous : i64)
  ^match:
    %line = arith.addi %buf, %index : i64
    %ptr = llvm.inttoptr %line : i64 to !llvm.ptr
    %cmp = llvm.call @strncasecmp(%ptr, %key, %count) : (!llvm.ptr, !llvm.ptr, i64) -> i32
    %z32 = arith.constant 0 : i32
    %same = arith.cmpi eq, %cmp, %z32 : i32
    cf.cond_br %same, ^unique, ^next(%previous : i64)
  ^unique:
    %first = arith.cmpi eq, %previous, %minus : i64
    cf.cond_br %first, ^value, ^bad
  ^value:
    %start = arith.addi %line, %count : i64
    %bottom = arith.addi %buf, %line_end : i64
    %digits = llvm.call @lsp_skip_sp(%start, %bottom) : (i64, i64) -> i64
    %last = llvm.call @hl_num_end(%digits, %bottom) : (i64, i64) -> i64
    %n = arith.subi %last, %digits : i64
    %max_digits = arith.constant 8 : i64
    %bounded = arith.cmpi ule, %n, %max_digits : i64
    %has_digits = arith.cmpi ne, %n, %zero : i64
    %valid = arith.andi %bounded, %has_digits : i1
    cf.cond_br %valid, ^suffix, ^bad
  ^suffix:
    %trailing = llvm.call @lsp_skip_sp(%last, %bottom) : (i64, i64) -> i64
    %finished = arith.cmpi eq, %trailing, %bottom : i64
    cf.cond_br %finished, ^parsed, ^bad
  ^parsed:
    %len = llvm.call @lsp_num(%digits) : (i64) -> i64
    cf.br ^next(%len : i64)
  ^next(%current: i64):
    %after = arith.addi %break, %one : i64
    cf.cond_br %last_line, ^done(%current : i64), ^header(%after, %current : i64, i64)
  ^bad:
    cf.br ^done(%minus : i64)
  ^done(%result: i64):
    llvm.return %result : i64
  }

  llvm.func internal @rpc_equal(%str: !llvm.ptr, %literal: !llvm.ptr) -> i1 {
    %null = llvm.mlir.zero : !llvm.ptr
    %valid = llvm.icmp "ne" %str, %null : !llvm.ptr
    cf.cond_br %valid, ^compare, ^missing
  ^compare:
    %a = llvm.ptrtoint %str : !llvm.ptr to i64
    %b = llvm.ptrtoint %literal : !llvm.ptr to i64
    %rc = llvm.call @cstr_eq(%a, %b) : (i64, i64) -> i64
    %z = arith.constant 0 : i64
    %same = arith.cmpi ne, %rc, %z : i64
    llvm.return %same : i1
  ^missing:
    %false = arith.constant false
    llvm.return %false : i1
  }

  llvm.func internal @rpc_string_matches(%obj: !llvm.ptr, %literal: !llvm.ptr) -> i1 {
    %addr = llvm.ptrtoint %literal : !llvm.ptr to i64
    %literal_len = llvm.call @strlen(%addr) : (i64) -> i64
    %n = llvm.call @json_object_get_string_len(%obj) : (!llvm.ptr) -> i32
    %len = arith.extui %n : i32 to i64
    %same_len = arith.cmpi eq, %len, %literal_len : i64
    cf.cond_br %same_len, ^compare, ^different
  ^compare:
    %str = llvm.call @rpc_string(%obj) : (!llvm.ptr) -> !llvm.ptr
    %same = llvm.call @rpc_equal(%str, %literal) : (!llvm.ptr, !llvm.ptr) -> i1
    llvm.return %same : i1
  ^different:
    %no = arith.constant false
    llvm.return %no : i1
  }

  llvm.func @json_object_get_boolean(!llvm.ptr) -> i32

  llvm.func internal @rpc_provider(%obj: !llvm.ptr, %bool_allowed: i1) -> i1 {
    %bool = arith.constant 1 : i32
    %object = arith.constant 4 : i32
    %type = llvm.call @json_object_get_type(%obj) : (!llvm.ptr) -> i32
    %is_object = arith.cmpi eq, %type, %object : i32
    %is_bool = arith.cmpi eq, %type, %bool : i32
    %test = arith.andi %bool_allowed, %is_bool : i1
    cf.cond_br %test, ^bool, ^out(%is_object : i1)
  ^bool:
    %z = arith.constant 0 : i32
    %val = llvm.call @json_object_get_boolean(%obj) : (!llvm.ptr) -> i32
    %yes = arith.cmpi ne, %val, %z : i32
    cf.br ^out(%yes : i1)
  ^out(%result: i1):
    llvm.return %result : i1
  }

  llvm.func internal @rpc_capabilities(%result: !llvm.ptr) -> i1 {
    %z = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %two = arith.constant 2 : i64
    %yes = arith.constant true
    %no = arith.constant false
    %zero32 = arith.constant 0 : i32
    %caps_key = llvm.mlir.addressof @s_rpc_capabilities : !llvm.ptr
    %caps = llvm.call @json_object_object_get(%result, %caps_key) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    %object = arith.constant 4 : i32
    %type = llvm.call @json_object_get_type(%caps) : (!llvm.ptr) -> i32
    %valid = arith.cmpi eq, %type, %object : i32
    cf.cond_br %valid, ^encoding, ^bad
  ^encoding:
    %enc_key = llvm.mlir.addressof @s_rpc_position_encoding : !llvm.ptr
    %enc_slot = llvm.alloca %one x !llvm.ptr : (i64) -> !llvm.ptr
    %found = llvm.call @json_object_object_get_ex(%caps, %enc_key, %enc_slot) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i32
    %omitted = arith.cmpi eq, %found, %zero32 : i32
    %width8 = arith.constant 8 : i8
    %width16 = arith.constant 16 : i8
    %width32 = arith.constant 32 : i8
    cf.cond_br %omitted, ^providers(%width16 : i8), ^check_utf8
  ^check_utf8:
    %enc = llvm.load %enc_slot : !llvm.ptr -> !llvm.ptr
    %utf8_name = llvm.mlir.addressof @s_rpc_utf_8 : !llvm.ptr
    %utf8 = llvm.call @rpc_string_matches(%enc, %utf8_name) : (!llvm.ptr,!llvm.ptr) -> i1
    cf.cond_br %utf8, ^providers(%width8 : i8), ^check_utf16
  ^check_utf16:
    %utf16_name = llvm.mlir.addressof @s_rpc_utf_16 : !llvm.ptr
    %utf16 = llvm.call @rpc_string_matches(%enc, %utf16_name) : (!llvm.ptr,!llvm.ptr) -> i1
    cf.cond_br %utf16, ^providers(%width16 : i8), ^check_utf32
  ^check_utf32:
    %utf32_name = llvm.mlir.addressof @s_rpc_utf_32 : !llvm.ptr
    %utf32 = llvm.call @rpc_string_matches(%enc, %utf32_name) : (!llvm.ptr,!llvm.ptr) -> i1
    cf.cond_br %utf32, ^providers(%width32 : i8), ^bad
  ^providers(%position_width: i8):
    %encoding = llvm.mlir.addressof @g_rpc_position_width : !llvm.ptr
    llvm.store %position_width, %encoding : i8, !llvm.ptr
    %def_key = llvm.mlir.addressof @s_rpc_definition_provider : !llvm.ptr
    %def = llvm.call @json_object_object_get(%caps, %def_key) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    %hover_key = llvm.mlir.addressof @s_rpc_hover_provider : !llvm.ptr
    %hover = llvm.call @json_object_object_get(%caps, %hover_key) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    %comp_key = llvm.mlir.addressof @s_rpc_completion_provider : !llvm.ptr
    %comp = llvm.call @json_object_object_get(%caps, %comp_key) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    %sync_key = llvm.mlir.addressof @s_rpc_text_document_sync : !llvm.ptr
    %sync = llvm.call @json_object_object_get(%caps, %sync_key) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    %supports_def = llvm.call @rpc_provider(%def, %yes) : (!llvm.ptr, i1) -> i1
    %supports_hover = llvm.call @rpc_provider(%hover, %yes) : (!llvm.ptr, i1) -> i1
    %supports_comp = llvm.call @rpc_provider(%comp, %no) : (!llvm.ptr, i1) -> i1
    %bit_def = arith.extui %supports_def : i1 to i64
    %hover_bit = arith.extui %supports_hover : i1 to i64
    %comp_bit = arith.extui %supports_comp : i1 to i64
    %bit_hover = arith.shli %hover_bit, %one : i64
    %bit_comp = arith.shli %comp_bit, %two : i64
    %first = arith.ori %bit_def, %bit_hover : i64
    %bits = arith.ori %first, %bit_comp : i64
    %providers = llvm.mlir.addressof @g_rpc_providers : !llvm.ptr
    llvm.store %bits, %providers : i64, !llvm.ptr
    %sync_type = llvm.call @json_object_get_type(%sync) : (!llvm.ptr) -> i32
    %structured = arith.cmpi eq, %sync_type, %object : i32
    cf.cond_br %structured, ^options, ^simple
  ^options:
    %open_key = llvm.mlir.addressof @s_rpc_open_close : !llvm.ptr
    %open = llvm.call @json_object_object_get(%sync, %open_key) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    %change_key = llvm.mlir.addressof @s_rpc_change : !llvm.ptr
    %change = llvm.call @json_object_object_get(%sync, %change_key) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    %bool32 = llvm.call @json_object_get_boolean(%open) : (!llvm.ptr) -> i32
    %enabled = arith.cmpi ne, %bool32, %zero32 : i32
    %kind = llvm.call @rpc_int(%change) : (!llvm.ptr) -> i64
    %save_key = llvm.mlir.addressof @s_rpc_save : !llvm.ptr
    %save = llvm.call @json_object_object_get(%sync, %save_key) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    %save_enabled = llvm.call @rpc_provider(%save, %yes) : (!llvm.ptr, i1) -> i1
    %include_key = llvm.mlir.addressof @s_rpc_include_text : !llvm.ptr
    %include = llvm.call @json_object_object_get(%save, %include_key) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    %include_type = llvm.call @json_object_get_type(%include) : (!llvm.ptr) -> i32
    %boolean = arith.constant 1 : i32
    %is_boolean = arith.cmpi eq, %include_type, %boolean : i32
    %include_value = llvm.call @json_object_get_boolean(%include) : (!llvm.ptr) -> i32
    %include_true = arith.cmpi ne, %include_value, %zero32 : i32
    %include_text = arith.andi %is_boolean, %include_true : i1
    %save_text = arith.andi %save_enabled, %include_text : i1
    %save8 = arith.extui %save_enabled : i1 to i8
    %text8 = arith.extui %save_text : i1 to i8
    %options_save_mode = arith.addi %save8, %text8 : i8
    cf.br ^store(%enabled, %kind, %options_save_mode : i1, i64, i8)
  ^simple:
    %simple_kind = llvm.call @rpc_int(%sync) : (!llvm.ptr) -> i64
    %full = arith.cmpi eq, %simple_kind, %one : i64
    %incremental = arith.cmpi eq, %simple_kind, %two : i64
    %open_simple = arith.ori %full, %incremental : i1
    %no_save = arith.constant 0 : i8
    cf.br ^store(%open_simple, %simple_kind, %no_save : i1, i64, i8)
  ^store(%open_close: i1, %mode: i64, %save_mode: i8):
    %full_mode = arith.cmpi eq, %mode, %one : i64
    %inc_mode = arith.cmpi eq, %mode, %two : i64
    %sync_valid = arith.ori %full_mode, %inc_mode : i1
    %sync_mode = arith.select %sync_valid, %mode, %z : i64
    %syncp = llvm.mlir.addressof @g_rpc_sync : !llvm.ptr
    %openp = llvm.mlir.addressof @g_rpc_open : !llvm.ptr
    llvm.store %sync_mode, %syncp : i64, !llvm.ptr
    llvm.store %open_close, %openp : i1, !llvm.ptr
    %savep = llvm.mlir.addressof @g_rpc_save : !llvm.ptr
    llvm.store %save_mode, %savep : i8, !llvm.ptr
    llvm.return %yes : i1
  ^bad:
    llvm.return %no : i1
  }

  llvm.func internal @rpc_dispatch(%obj: !llvm.ptr, %expected: i64) -> i64 {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %none = arith.constant -1 : i64
    %null = llvm.mlir.zero : !llvm.ptr
    %rpc_key = llvm.mlir.addressof @s_rpc_jsonrpc : !llvm.ptr
    %rpc = llvm.call @json_object_object_get(%obj, %rpc_key) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    %method_obj_key = llvm.mlir.addressof @s_rpc_method : !llvm.ptr
    %method_obj = llvm.call @json_object_object_get(%obj, %method_obj_key) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    %method_present = llvm.call @json_object_object_get_ex(%obj, %method_obj_key, %null) : (!llvm.ptr, !llvm.ptr, !llvm.ptr) -> i32
    %id_obj_key = llvm.mlir.addressof @s_rpc_id : !llvm.ptr
    %id_obj = llvm.call @json_object_object_get(%obj, %id_obj_key) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    %id_present = llvm.call @json_object_object_get_ex(%obj, %id_obj_key, %null) : (!llvm.ptr, !llvm.ptr, !llvm.ptr) -> i32
    %result_key = llvm.mlir.addressof @s_rpc_result : !llvm.ptr
    %result_slot = llvm.alloca %one x !llvm.ptr : (i64) -> !llvm.ptr
    llvm.store %null, %result_slot : !llvm.ptr, !llvm.ptr
    %result_found = llvm.call @json_object_object_get_ex(%obj, %result_key, %result_slot) : (!llvm.ptr, !llvm.ptr, !llvm.ptr) -> i32
    %result = llvm.load %result_slot : !llvm.ptr -> !llvm.ptr
    %error_key = llvm.mlir.addressof @s_rpc_error : !llvm.ptr
    %error_slot = llvm.alloca %one x !llvm.ptr : (i64) -> !llvm.ptr
    llvm.store %null, %error_slot : !llvm.ptr, !llvm.ptr
    %error_found = llvm.call @json_object_object_get_ex(%obj, %error_key, %error_slot) : (!llvm.ptr, !llvm.ptr, !llvm.ptr) -> i32
    %error = llvm.load %error_slot : !llvm.ptr -> !llvm.ptr
    %params_key = llvm.mlir.addressof @s_rpc_params : !llvm.ptr
    %params = llvm.call @json_object_object_get(%obj, %params_key) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    %version = llvm.mlir.addressof @s_rpc_version_2 : !llvm.ptr
    %valid = llvm.call @rpc_string_matches(%rpc, %version) : (!llvm.ptr, !llvm.ptr) -> i1
    cf.cond_br %valid, ^method, ^done(%zero : i64)
  ^method:
    %z32 = arith.constant 0 : i32
    %has_method = arith.cmpi ne, %method_present, %z32 : i32
    cf.cond_br %has_method, ^valid_method, ^response
  ^valid_method:
    %method_str = llvm.call @rpc_string(%method_obj) : (!llvm.ptr) -> !llvm.ptr
    %is_string = llvm.icmp "ne" %method_str, %null : !llvm.ptr
    %with_result = arith.ori %result_found, %error_found : i32
    %request_shape = arith.cmpi eq, %with_result, %z32 : i32
    %is_request = arith.andi %is_string, %request_shape : i1
    cf.cond_br %is_request, ^notification, ^done(%zero : i64)
  ^notification:
    %has_id = arith.cmpi ne, %id_present, %z32 : i32
    cf.cond_br %has_id, ^reject, ^diagnostic
  ^reject:
    %type = llvm.call @json_object_get_type(%id_obj) : (!llvm.ptr) -> i32
    %integer = arith.constant 3 : i32
    %string = arith.constant 6 : i32
    %numeric = arith.cmpi eq, %type, %integer : i32
    %text_id = arith.cmpi eq, %type, %string : i32
    %valid_id = arith.ori %numeric, %text_id : i1
    cf.cond_br %valid_id, ^reject_valid, ^done(%zero : i64)
  ^reject_valid:
    %answer = llvm.call @rpc_message(%null, %null, %none) : (!llvm.ptr, !llvm.ptr, i64) -> !llvm.ptr
    %answer_id = llvm.call @json_object_get(%id_obj) : (!llvm.ptr) -> !llvm.ptr
    %fault = llvm.call @json_object_new_object() : () -> !llvm.ptr
    %code = arith.constant -32601 : i64
    %missing_method = llvm.mlir.addressof @s_rpc_method_not_found : !llvm.ptr
    %answer_answer_id_key = llvm.mlir.addressof @s_rpc_id : !llvm.ptr
    %answer_answer_id_result = llvm.call @rpc_add_member(%answer, %answer_answer_id_key, %answer_id) : (!llvm.ptr, !llvm.ptr, !llvm.ptr) -> i32
    %fault_code_key = llvm.mlir.addressof @s_rpc_code : !llvm.ptr
    llvm.call @rpc_number_field(%fault, %fault_code_key, %code) : (!llvm.ptr, !llvm.ptr, i64) -> ()
    %fault_missing_method_key = llvm.mlir.addressof @s_rpc_message : !llvm.ptr
    llvm.call @rpc_string_field(%fault, %fault_missing_method_key, %missing_method) : (!llvm.ptr, !llvm.ptr, !llvm.ptr) -> ()
    %answer_fault_key = llvm.mlir.addressof @s_rpc_error : !llvm.ptr
    %answer_fault_result = llvm.call @rpc_add_member(%answer, %answer_fault_key, %fault) : (!llvm.ptr, !llvm.ptr, !llvm.ptr) -> i32
    %queued = llvm.call @rpc_stage(%answer) : (!llvm.ptr) -> i64
    %queue_error = arith.cmpi slt, %queued, %zero : i64
    cf.cond_br %queue_error, ^fatal, ^done(%zero : i64)
  ^diagnostic:
    %diag_method = llvm.mlir.addressof @s_rpc_text_document_publish_diagnostics : !llvm.ptr
    %diag = llvm.call @rpc_string_matches(%method_obj, %diag_method) : (!llvm.ptr, !llvm.ptr) -> i1
    %diag_readyp = llvm.mlir.addressof @g_lsp_ready : !llvm.ptr
    %diag_ready = llvm.load %diag_readyp : !llvm.ptr -> i1
    %can_publish = arith.andi %diag, %diag_ready : i1
    cf.cond_br %can_publish, ^show_diag, ^done(%zero : i64)
  ^show_diag:
    %activity = llvm.call @rpc_diagnostics(%params) : (!llvm.ptr) -> i64
    cf.br ^done(%activity : i64)
  ^response:
    %has_result = arith.cmpi ne, %result_found, %z32 : i32
    %has_error_member = arith.cmpi ne, %error_found, %z32 : i32
    %exclusive = arith.xori %has_result, %has_error_member : i1
    cf.cond_br %exclusive, ^check_error_member, ^done(%zero : i64)
  ^check_error_member:
    cf.cond_br %has_error_member, ^error_shape, ^valid_response(%zero : i64)
  ^error_shape:
    %code_key = llvm.mlir.addressof @s_rpc_code : !llvm.ptr
    %message_key = llvm.mlir.addressof @s_rpc_message : !llvm.ptr
    %err_code = llvm.call @json_object_object_get(%error, %code_key) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    %err_message = llvm.call @json_object_object_get(%error, %message_key) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    %err_code_type = llvm.call @json_object_get_type(%err_code) : (!llvm.ptr) -> i32
    %numeric_type = arith.constant 3 : i32
    %valid_code = arith.cmpi eq, %err_code_type, %numeric_type : i32
    %err_str = llvm.call @rpc_string(%err_message) : (!llvm.ptr) -> !llvm.ptr
    %valid_message = llvm.icmp "ne" %err_str, %null : !llvm.ptr
    %valid_error = arith.andi %valid_code, %valid_message : i1
    %error_code = llvm.call @json_object_get_int64(%err_code) : (!llvm.ptr) -> i64
    cf.cond_br %valid_error, ^valid_response(%error_code : i64), ^done(%zero : i64)
  ^valid_response(%code_value: i64):
    %id = llvm.call @rpc_int(%id_obj) : (!llvm.ptr) -> i64
    %readyp = llvm.mlir.addressof @g_lsp_ready : !llvm.ptr
    %ready = llvm.load %readyp : !llvm.ptr -> i1
    %initialize = arith.cmpi eq, %id, %zero : i64
    cf.cond_br %ready, ^match, ^check_initialize
  ^check_initialize:
    cf.cond_br %initialize, ^initialize, ^done(%zero : i64)
  ^initialize:
    %capable = llvm.call @rpc_capabilities(%result) : (!llvm.ptr) -> i1
    cf.cond_br %capable, ^initialized, ^init_error
  ^initialized:
    %initialized_method = llvm.mlir.addressof @s_rpc_initialized : !llvm.ptr
    %empty = llvm.call @json_object_new_object() : () -> !llvm.ptr
    %msg = llvm.call @rpc_message(%initialized_method, %empty, %none) : (!llvm.ptr, !llvm.ptr, i64) -> !llvm.ptr
    %staged = llvm.call @rpc_stage(%msg) : (!llvm.ptr) -> i64
    %staged_ok = arith.cmpi sge, %staged, %zero : i64
    cf.cond_br %staged_ok, ^ready, ^fatal
  ^ready:
    %yes = arith.constant true
    llvm.store %yes, %readyp : i1, !llvm.ptr
    cf.br ^done(%zero : i64)
  ^init_error:
    %init_fallback = llvm.mlir.addressof @s_rpc_initialize_failed : !llvm.ptr
    llvm.call @rpc_error(%error, %init_fallback) : (!llvm.ptr, !llvm.ptr) -> ()
    cf.br ^fatal_close
  ^match:
    %valid_id_number = arith.cmpi sgt, %id, %zero : i64
    %same_id = arith.cmpi eq, %id, %expected : i64
    %matched = arith.andi %valid_id_number, %same_id : i1
    cf.cond_br %matched, ^check_reply, ^done(%zero : i64)
  ^check_reply:
    %shutdownp = llvm.mlir.addressof @g_rpc_shutdown_id : !llvm.ptr
    %shutdown = llvm.load %shutdownp : !llvm.ptr -> i64
    %shutting_down = arith.cmpi eq, %id, %shutdown : i64
    cf.cond_br %shutting_down, ^shutdown_reply, ^reply
  ^shutdown_reply:
    // A successful shutdown response carries a JSON null, not any result.
    // A valid JSON-RPC error also completes the request.
    %shutdown_answer = llvm.icmp "eq" %result, %null : !llvm.ptr
    %completed = arith.select %shutdown_answer, %one, %zero : i64
    cf.br ^done(%completed : i64)
  ^reply:
    %has_error = llvm.icmp "ne" %error, %null : !llvm.ptr
    cf.cond_br %has_error, ^check_error_code, ^show_reply
  ^check_error_code:
    // A project-state change can invalidate an in-flight result without a user-facing error.
    %content_modified = arith.constant -32801 : i64
    %obsolete = arith.cmpi eq, %code_value, %content_modified : i64
    cf.cond_br %obsolete, ^done(%one : i64), ^show_error
  ^show_error:
    %fallback = llvm.mlir.addressof @s_rpc_request_failed : !llvm.ptr
    llvm.call @rpc_error(%error, %fallback) : (!llvm.ptr, !llvm.ptr) -> ()
    cf.br ^done(%one : i64)
  ^show_reply:
    %kindp = llvm.mlir.addressof @g_rpc_request_kind : !llvm.ptr
    %kind = llvm.load %kindp : !llvm.ptr -> i64
    llvm.call @rpc_result(%kind, %result) : (i64, !llvm.ptr) -> ()
    cf.br ^done(%one : i64)
  ^fatal:
    %unavailable = llvm.mlir.addressof @s_lsp_unavailable : !llvm.ptr
    %size = arith.constant 26 : i64
    %set = llvm.call @set_status_global(%unavailable, %size) : (!llvm.ptr, i64) -> i64
    cf.br ^fatal_close
  ^fatal_close:
    %flags = arith.constant 10 : i64
    cf.br ^done(%flags : i64)
  ^done(%value: i64):
    llvm.return %value : i64
  }

  // Translate a local file URI into a buffer path. Keep authorities other
  // than localhost and raw controls out of filesystem operations.
  llvm.func internal @rpc_decode_uri(%obj: !llvm.ptr, %dst: i64) -> i64 {
    %null = llvm.mlir.zero : !llvm.ptr
    %zero = arith.constant 0 : i64
    %z32 = arith.constant 0 : i32
    %bad = arith.constant -1 : i64
    %str = llvm.call @rpc_string(%obj) : (!llvm.ptr) -> !llvm.ptr
    %valid = llvm.icmp "ne" %str, %null : !llvm.ptr
    cf.cond_br %valid, ^scheme, ^invalid
  ^scheme:
    %file = llvm.mlir.addressof @s_rpc_file_scheme : !llvm.ptr
    %five = arith.constant 5 : i64
    %cmp = llvm.call @strncasecmp(%str, %file, %five) : (!llvm.ptr, !llvm.ptr, i64) -> i32
    %is_file = arith.cmpi eq, %cmp, %z32 : i32
    cf.cond_br %is_file, ^authority, ^invalid
  ^authority:
    %raw = llvm.getelementptr %str[5] : (!llvm.ptr) -> !llvm.ptr, i8
    %double_slash = llvm.mlir.addressof @s_rpc_authority_prefix : !llvm.ptr
    %two = arith.constant 2 : i64
    %auth = llvm.call @strncasecmp(%raw, %double_slash, %two) : (!llvm.ptr, !llvm.ptr, i64) -> i32
    %has_auth = arith.cmpi eq, %auth, %z32 : i32
    cf.cond_br %has_auth, ^authority_value, ^check_path(%raw : !llvm.ptr)
  ^authority_value:
    %value = llvm.getelementptr %raw[2] : (!llvm.ptr) -> !llvm.ptr, i8
    %localhost = llvm.mlir.addressof @s_rpc_localhost : !llvm.ptr
    %ten = arith.constant 10 : i64
    %local = llvm.call @strncasecmp(%value, %localhost, %ten) : (!llvm.ptr, !llvm.ptr, i64) -> i32
    %is_local = arith.cmpi eq, %local, %z32 : i32
    %skip = llvm.getelementptr %value[9] : (!llvm.ptr) -> !llvm.ptr, i8
    %p = arith.select %is_local, %skip, %value : !llvm.ptr
    cf.br ^check_path(%p : !llvm.ptr)
  ^check_path(%path: !llvm.ptr):
    %addr = llvm.ptrtoint %path : !llvm.ptr to i64
    %len = llvm.call @strlen(%addr) : (i64) -> i64
    %uri_addr = llvm.ptrtoint %str : !llvm.ptr to i64
    %prefix_len = arith.subi %addr, %uri_addr : i64
    %full_len = arith.addi %prefix_len, %len : i64
    %len32 = llvm.call @json_object_get_string_len(%obj) : (!llvm.ptr) -> i32
    %json_len = arith.extui %len32 : i32 to i64
    %untruncated = arith.cmpi eq, %full_len, %json_len : i64
    %first = llvm.call @load_byte(%addr, %zero) : (i64, i64) -> i64
    %slash = arith.constant 47 : i64
    %absolute = arith.cmpi eq, %first, %slash : i64
    %max_encoded = arith.constant 12286 : i64
    %fits = arith.cmpi ult, %len, %max_encoded : i64
    %local_path = arith.andi %absolute, %fits : i1
    %valid_path = arith.andi %local_path, %untruncated : i1
    cf.cond_br %valid_path, ^validate(%zero : i64), ^invalid
  ^validate(%i: i64):
    %done = arith.cmpi eq, %i, %len : i64
    cf.cond_br %done, ^decode, ^byte
  ^byte:
    %ch = llvm.call @load_byte(%addr, %i) : (i64, i64) -> i64
    %space = arith.constant 32 : i64
    %del = arith.constant 127 : i64
    %hash = arith.constant 35 : i64
    %question = arith.constant 63 : i64
    %backslash = arith.constant 92 : i64
    %control = arith.cmpi ule, %ch, %space : i64
    %high = arith.cmpi uge, %ch, %del : i64
    %fragment = arith.cmpi eq, %ch, %hash : i64
    %query = arith.cmpi eq, %ch, %question : i64
    %back = arith.cmpi eq, %ch, %backslash : i64
    %a = arith.ori %control, %high : i1
    %b = arith.ori %fragment, %query : i1
    %c = arith.ori %a, %b : i1
    %invalid = arith.ori %c, %back : i1
    %one = arith.constant 1 : i64
    %next = arith.addi %i, %one : i64
    cf.cond_br %invalid, ^invalid, ^validate(%next : i64)
  ^decode:
    %size = llvm.call @uri_decode(%addr, %len, %dst) : (i64, i64, i64) -> i64
    %max_path = arith.constant 4096 : i64
    %ok = arith.cmpi ult, %size, %max_path : i64
    %result = arith.select %ok, %size, %bad : i64
    llvm.return %result : i64
  ^invalid:
    llvm.return %bad : i64
  }

  // Copy one decoded JSON string to status text without passing through
  // terminal controls (including NULs embedded in JSON strings).
  llvm.func internal @rpc_append_status(%dst: i64, %pos: i64, %src: i64, %len: i64) -> i64 {
    %z = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %cap = arith.constant 511 : i64
    %space = arith.constant 32 : i64
    %del = arith.constant 127 : i64
    %slash = arith.constant 92 : i64
    %lf = arith.constant 10 : i64
    %tab = arith.constant 9 : i64
    %n = arith.constant 110 : i64
    %t = arith.constant 116 : i64
    cf.br ^loop(%pos, %z : i64, i64)
  ^loop(%at: i64, %i: i64):
    %finished = arith.cmpi uge, %i, %len : i64
    %limit = arith.cmpi uge, %at, %cap : i64
    %done = arith.ori %finished, %limit : i1
    cf.cond_br %done, ^out, ^byte
  ^byte:
    %ch = llvm.call @load_byte(%src, %i) : (i64, i64) -> i64
    %is_nl = arith.cmpi eq, %ch, %lf : i64
    %is_tab = arith.cmpi eq, %ch, %tab : i64
    %is_slash = arith.cmpi eq, %ch, %slash : i64
    %escaped_space = arith.ori %is_nl, %is_tab : i1
    %escaped = arith.ori %escaped_space, %is_slash : i1
    %next_i = arith.addi %i, %one : i64
    %next_at = arith.addi %at, %one : i64
    cf.cond_br %escaped, ^escape, ^regular
  ^escape:
    %fits = arith.cmpi ult, %next_at, %cap : i64
    cf.cond_br %fits, ^write_escape, ^out
  ^write_escape:
    %letter = arith.select %is_tab, %t, %n : i64
    %escaped_ch = arith.select %is_slash, %slash, %letter : i64
    %prefix = llvm.call @store_byte(%dst, %at, %slash) : (i64, i64, i64) -> i64
    %put_letter = llvm.call @store_byte(%dst, %next_at, %escaped_ch) : (i64, i64, i64) -> i64
    %after = arith.addi %next_at, %one : i64
    cf.br ^loop(%after, %next_i : i64, i64)
  ^regular:
    %low = arith.cmpi ult, %ch, %space : i64
    %is_del = arith.cmpi eq, %ch, %del : i64
    %control = arith.ori %low, %is_del : i1
    %safe = arith.select %control, %space, %ch : i64
    %put = llvm.call @store_byte(%dst, %at, %safe) : (i64, i64, i64) -> i64
    cf.br ^loop(%next_at, %next_i : i64, i64)
  ^out:
    llvm.return %at : i64
  }

  llvm.func internal @rpc_error(%error: !llvm.ptr, %fallback: !llvm.ptr) {
    %message_key = llvm.mlir.addressof @s_rpc_message : !llvm.ptr
    %message = llvm.call @json_object_object_get(%error, %message_key) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    %str = llvm.call @rpc_string(%message) : (!llvm.ptr) -> !llvm.ptr
    %null = llvm.mlir.zero : !llvm.ptr
    %present = llvm.icmp "ne" %str, %null : !llvm.ptr
    %len32 = llvm.call @json_object_get_string_len(%message) : (!llvm.ptr) -> i32
    %len = arith.extui %len32 : i32 to i64
    %zero = arith.constant 0 : i64
    %nonempty = arith.cmpi ne, %len, %zero : i64
    %valid = arith.andi %present, %nonempty : i1
    %size = arith.constant 511 : i64
    %buf = llvm.alloca %size x i8 : (i64) -> !llvm.ptr
    %dst = llvm.ptrtoint %buf : !llvm.ptr to i64
    %pre = llvm.mlir.addressof @s_rpc_status_prefix : !llvm.ptr
    %pre_addr = llvm.ptrtoint %pre : !llvm.ptr to i64
    %copy = llvm.call @copy_cstr(%pre_addr, %dst) : (i64, i64) -> i64
    cf.cond_br %valid, ^show(%str, %len : !llvm.ptr, i64), ^fallback
  ^fallback:
    %fallback_addr = llvm.ptrtoint %fallback : !llvm.ptr to i64
    %fallback_len = llvm.call @strlen(%fallback_addr) : (i64) -> i64
    cf.br ^show(%fallback, %fallback_len : !llvm.ptr, i64)
  ^show(%text: !llvm.ptr, %length: i64):
    %src = llvm.ptrtoint %text : !llvm.ptr to i64
    %prefix_len = arith.constant 5 : i64
    %end = llvm.call @rpc_append_status(%dst, %prefix_len, %src, %length) : (i64, i64, i64, i64) -> i64
    %set = llvm.call @set_status(%dst, %end) : (i64, i64) -> i64
    llvm.return
  }

  llvm.func internal @rpc_definition_location(%obj: !llvm.ptr) -> i1 {
    %z = arith.constant 0 : i64
    %false = arith.constant false
    %true = arith.constant true
    %null = llvm.mlir.zero : !llvm.ptr
    %uri_key = llvm.mlir.addressof @s_rpc_uri : !llvm.ptr
    %uri = llvm.call @json_object_object_get(%obj, %uri_key) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    %range_key = llvm.mlir.addressof @s_rpc_range : !llvm.ptr
    %range = llvm.call @json_object_object_get(%obj, %range_key) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    %location = llvm.icmp "ne" %uri, %null : !llvm.ptr
    cf.cond_br %location, ^start(%uri, %range : !llvm.ptr, !llvm.ptr), ^link
  ^link:
    %link_uri_key = llvm.mlir.addressof @s_rpc_target_uri : !llvm.ptr
    %link_uri = llvm.call @json_object_object_get(%obj, %link_uri_key) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    %selection_key = llvm.mlir.addressof @s_rpc_target_selection_range : !llvm.ptr
    %selection = llvm.call @json_object_object_get(%obj, %selection_key) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    cf.br ^start(%link_uri, %selection : !llvm.ptr, !llvm.ptr)
  ^start(%uri_obj: !llvm.ptr, %range_obj: !llvm.ptr):
    %start_key = llvm.mlir.addressof @s_rpc_start : !llvm.ptr
    %start = llvm.call @json_object_object_get(%range_obj, %start_key) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    %line_key = llvm.mlir.addressof @s_rpc_line : !llvm.ptr
    %line = llvm.call @json_object_object_get(%start, %line_key) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    %col_key = llvm.mlir.addressof @s_rpc_character : !llvm.ptr
    %col = llvm.call @json_object_object_get(%start, %col_key) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    %ln = llvm.call @rpc_int(%line) : (!llvm.ptr) -> i64
    %ch = llvm.call @rpc_int(%col) : (!llvm.ptr) -> i64
    %max_position = arith.constant 2147483647 : i64
    %bad_line = arith.cmpi ugt, %ln, %max_position : i64
    %bad_col = arith.cmpi ugt, %ch, %max_position : i64
    %bad_pos = arith.ori %bad_line, %bad_col : i1
    cf.cond_br %bad_pos, ^invalid, ^decode
  ^decode:
    %cap = arith.constant 12286 : i64
    %area = llvm.alloca %cap x i8 : (i64) -> !llvm.ptr
    %path = llvm.ptrtoint %area : !llvm.ptr to i64
    %decoded = llvm.call @rpc_decode_uri(%uri_obj, %path) : (!llvm.ptr, i64) -> i64
    %valid = arith.cmpi sge, %decoded, %z : i64
    cf.cond_br %valid, ^target, ^invalid
  ^target:
    %curp0 = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur0 = llvm.load %curp0 : !llvm.ptr -> i64
    %origin_nr = llvm.call @jump_buffer_number() : () -> i64
    %widthp = llvm.mlir.addressof @g_rpc_position_width : !llvm.ptr
    %width = llvm.load %widthp : !llvm.ptr -> i8
    %active_uri_p = llvm.mlir.addressof @g_rpc_uri : !llvm.ptr
    %active_uri_o = llvm.load %active_uri_p : !llvm.ptr -> !llvm.ptr
    %area2 = llvm.alloca %cap x i8 : (i64) -> !llvm.ptr
    %active_path = llvm.ptrtoint %area2 : !llvm.ptr to i64
    %active_len = llvm.call @rpc_decode_uri(%active_uri_o, %active_path) : (!llvm.ptr, i64) -> i64
    %same_size = arith.cmpi eq, %decoded, %active_len : i64
    cf.cond_br %same_size, ^compare, ^open
  ^compare:
    %same = llvm.call @str_eq_n(%path, %active_path, %decoded) : (i64, i64, i64) -> i64
    %self = arith.cmpi ne, %same, %z : i64
    cf.cond_br %self, ^seek_def(%ln, %ch : i64, i64), ^open
  ^open:
    %op = llvm.call @buf_open_path(%path, %true, %true) : (i64, i1, i1) -> i64
    %opened = arith.cmpi sge, %op, %z : i64
    cf.cond_br %opened, ^seek_def(%ln, %ch : i64, i64), ^unnamed
  ^unnamed:
    %slot = llvm.call @lsp_find_unnamed(%path, %decoded) : (i64, i64) -> i64
    %found = arith.cmpi sge, %slot, %z : i64
    cf.cond_br %found, ^switch, ^invalid
  ^switch:
    %sw = llvm.call @buf_switch_in_win(%slot) : (i64) -> i64
    cf.br ^seek_def(%ln, %ch : i64, i64)
  ^seek_def(%ln2: i64, %ch2: i64):
    %toff = llvm.call @pt_lsp_offset(%ln2, %ch2, %width) : (i64,i64,i8) -> i64
    %invalid_position = arith.cmpi slt, %toff, %z : i64
    cf.cond_br %invalid_position, ^invalid, ^land_definition
  ^land_definition:
    llvm.call @jump_place(%toff, %z) : (i64,i64) -> ()
    %colp2 = llvm.mlir.addressof @g_coloff : !llvm.ptr
    %rowp2 = llvm.mlir.addressof @g_rowoff : !llvm.ptr
    llvm.store %z, %rowp2 : i64, !llvm.ptr
    llvm.store %z, %colp2 : i64, !llvm.ptr
    %av = llvm.call @adjust_view() : () -> i64
    llvm.call @jump_record_transition(%cur0, %origin_nr) : (i64,i64) -> ()
    %msg = llvm.mlir.addressof @s_def_status : !llvm.ptr
    %msg_len = llvm.mlir.constant(15 : i64) : i64
    %status = llvm.call @set_status_global(%msg, %msg_len) : (!llvm.ptr, i64) -> i64
    llvm.return %true : i1
  ^invalid:
    llvm.return %false : i1
  }

  llvm.func internal @rpc_result(%kind: i64, %result: !llvm.ptr) {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %two = arith.constant 2 : i64
    %null = llvm.mlir.zero : !llvm.ptr
    %array = arith.constant 5 : i32
    %def = arith.cmpi eq, %kind, %zero : i64
    cf.cond_br %def, ^definition, ^text
  ^definition:
    %type = llvm.call @json_object_get_type(%result) : (!llvm.ptr) -> i32
    %many = arith.cmpi eq, %type, %array : i32
    cf.cond_br %many, ^definitions, ^single_def
  ^single_def:
    %ok = llvm.call @rpc_definition_location(%result) : (!llvm.ptr) -> i1
    cf.cond_br %ok, ^done, ^missing_def
  ^definitions:
    %count = llvm.call @json_object_array_length(%result) : (!llvm.ptr) -> i64
    cf.br ^candidate(%zero : i64)
  ^candidate(%i: i64):
    %end = arith.cmpi eq, %i, %count : i64
    cf.cond_br %end, ^missing_def, ^test
  ^test:
    %location = llvm.call @json_object_array_get_idx(%result, %i) : (!llvm.ptr, i64) -> !llvm.ptr
    %found = llvm.call @rpc_definition_location(%location) : (!llvm.ptr) -> i1
    %next = arith.addi %i, %one : i64
    cf.cond_br %found, ^done, ^candidate(%next : i64)
  ^missing_def:
    %negative = llvm.mlir.addressof @s_lsp_no_definition : !llvm.ptr
    %n = arith.constant 24 : i64
    %set = llvm.call @set_status_global(%negative, %n) : (!llvm.ptr, i64) -> i64
    cf.br ^done
  ^text:
    %hover = arith.cmpi eq, %kind, %one : i64
    cf.cond_br %hover, ^hover, ^completion
  ^hover:
    %contents_key = llvm.mlir.addressof @s_rpc_contents : !llvm.ptr
    %contents = llvm.call @json_object_object_get(%result, %contents_key) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    %sep_hover = llvm.mlir.addressof @lsp_hover_separator : !llvm.ptr
    %missing_hover = llvm.mlir.addressof @s_rpc_no_hover : !llvm.ptr
    cf.br ^format(%contents, %sep_hover, %missing_hover : !llvm.ptr, !llvm.ptr, !llvm.ptr)
  ^completion:
    %items_key = llvm.mlir.addressof @s_rpc_items : !llvm.ptr
    %items = llvm.call @json_object_object_get(%result, %items_key) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    %result_type = llvm.call @json_object_get_type(%result) : (!llvm.ptr) -> i32
    %plain = arith.cmpi eq, %result_type, %array : i32
    %completions = arith.select %plain, %result, %items : !llvm.ptr
    %sep_comp = llvm.mlir.addressof @s_rpc_completion_separator : !llvm.ptr
    %missing_comp = llvm.mlir.addressof @s_rpc_no_completions : !llvm.ptr
    cf.br ^format(%completions, %sep_comp, %missing_comp : !llvm.ptr, !llvm.ptr, !llvm.ptr)
  ^format(%value: !llvm.ptr, %sep: !llvm.ptr, %fallback: !llvm.ptr):
    %max = arith.constant 511 : i64
    %storage = llvm.alloca %max x i8 : (i64) -> !llvm.ptr
    %dst = llvm.ptrtoint %storage : !llvm.ptr to i64
    %sep_addr = llvm.ptrtoint %sep : !llvm.ptr to i64
    %value_type = llvm.call @json_object_get_type(%value) : (!llvm.ptr) -> i32
    %list = arith.cmpi eq, %value_type, %array : i32
    cf.cond_br %list, ^list, ^not_list
  ^list:
    %size = llvm.call @json_object_array_length(%value) : (!llvm.ptr) -> i64
    cf.br ^loop(%zero, %zero, %zero, %size : i64, i64, i64, i64)
  ^not_list:
    %size_single = arith.select %hover, %one, %zero : i64
    cf.br ^loop(%zero, %zero, %zero, %size_single : i64, i64, i64, i64)
  ^loop(%idx: i64, %pos: i64, %labels: i64, %size_limit: i64):
    %max_labels = arith.constant 32 : i64
    %all = arith.cmpi uge, %idx, %size_limit : i64
    %label_limit = arith.cmpi uge, %labels, %max_labels : i64
    %no_room = arith.cmpi uge, %pos, %max : i64
    %end_loop = arith.ori %all, %label_limit : i1
    %finish = arith.ori %end_loop, %no_room : i1
    cf.cond_br %finish, ^show, ^element
  ^element:
    %next_idx = arith.addi %idx, %one : i64
    cf.cond_br %list, ^index, ^entry(%value : !llvm.ptr)
  ^index:
    %item = llvm.call @json_object_array_get_idx(%value, %idx) : (!llvm.ptr, i64) -> !llvm.ptr
    cf.br ^entry(%item : !llvm.ptr)
  ^entry(%obj: !llvm.ptr):
    %value_key = llvm.mlir.addressof @s_rpc_value : !llvm.ptr
    %label_key = llvm.mlir.addressof @s_rpc_label : !llvm.ptr
    %key = arith.select %hover, %value_key, %label_key : !llvm.ptr
    %field = llvm.call @json_object_object_get(%obj, %key) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    %direct = llvm.call @rpc_string(%obj) : (!llvm.ptr) -> !llvm.ptr
    %has_direct = llvm.icmp "ne" %direct, %null : !llvm.ptr
    %use_direct = arith.andi %has_direct, %hover : i1
    %content = arith.select %use_direct, %obj, %field : !llvm.ptr
    %text = llvm.call @rpc_string(%content) : (!llvm.ptr) -> !llvm.ptr
    %valid = llvm.icmp "ne" %text, %null : !llvm.ptr
    %len32 = llvm.call @json_object_get_string_len(%content) : (!llvm.ptr) -> i32
    %len = arith.extui %len32 : i32 to i64
    %nonempty = arith.cmpi ne, %len, %zero : i64
    %show_item = arith.andi %valid, %nonempty : i1
    cf.cond_br %show_item, ^separator, ^loop(%next_idx, %pos, %labels, %size_limit : i64, i64, i64, i64)
  ^separator:
    %first = arith.cmpi eq, %pos, %zero : i64
    cf.cond_br %first, ^append(%pos : i64), ^copy_separator
  ^copy_separator:
    %after_sep = arith.addi %pos, %two : i64
    %room = arith.cmpi ult, %after_sep, %max : i64
    cf.cond_br %room, ^write_sep, ^show
  ^write_sep:
    %sep_dst = arith.addi %dst, %pos : i64
    %sep_copy = llvm.call @memcpy(%sep_dst, %sep_addr, %two) : (i64, i64, i64) -> i64
    cf.br ^append(%after_sep : i64)
  ^append(%offset: i64):
    %src = llvm.ptrtoint %text : !llvm.ptr to i64
    %new_pos = llvm.call @rpc_append_status(%dst, %offset, %src, %len) : (i64, i64, i64, i64) -> i64
    %total = arith.addi %labels, %one : i64
    cf.br ^loop(%next_idx, %new_pos, %total, %size_limit : i64, i64, i64, i64)
  ^show:
    %empty = arith.cmpi eq, %pos, %zero : i64
    cf.cond_br %empty, ^empty, ^show_status(%dst, %pos : i64, i64)
  ^empty:
    %fallback_addr = llvm.ptrtoint %fallback : !llvm.ptr to i64
    %fallback_len = llvm.call @strlen(%fallback_addr) : (i64) -> i64
    cf.br ^show_status(%fallback_addr, %fallback_len : i64, i64)
  ^show_status(%status: i64, %status_len: i64):
    %shown = llvm.call @set_status(%status, %status_len) : (i64, i64) -> i64
    cf.br ^done
  ^done:
    llvm.return
  }

  llvm.mlir.global internal constant @lsp_hover_separator("\5Cn\00") : !llvm.array<3 x i8>

  llvm.func internal @rpc_diagnostics(%params: !llvm.ptr) -> i64 {
    %z = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %two = arith.constant 2 : i64
    %null = llvm.mlir.zero : !llvm.ptr
    %arr_type = arith.constant 5 : i32
    %diags_key = llvm.mlir.addressof @s_rpc_diagnostics : !llvm.ptr
    %diags = llvm.call @json_object_object_get(%params, %diags_key) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    %uri_obj_key = llvm.mlir.addressof @s_rpc_uri : !llvm.ptr
    %uri_obj = llvm.call @json_object_object_get(%params, %uri_obj_key) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    %version_key = llvm.mlir.addressof @s_rpc_version : !llvm.ptr
    %version_slot = llvm.alloca %one x !llvm.ptr : (i64) -> !llvm.ptr
    llvm.store %null, %version_slot : !llvm.ptr, !llvm.ptr
    %version_found = llvm.call @json_object_object_get_ex(%params, %version_key, %version_slot) : (!llvm.ptr, !llvm.ptr, !llvm.ptr) -> i32
    %version = llvm.load %version_slot : !llvm.ptr -> !llvm.ptr
    %zero32 = arith.constant 0 : i32
    %has_ver = arith.cmpi ne, %version_found, %zero32 : i32
    %type = llvm.call @json_object_get_type(%diags) : (!llvm.ptr) -> i32
    %valid = arith.cmpi eq, %type, %arr_type : i32
    cf.cond_br %valid, ^decode, ^out(%z : i64)
  ^decode:
    %cap = arith.constant 12286 : i64
    %area = llvm.alloca %cap x i8 : (i64) -> !llvm.ptr
    %path = llvm.ptrtoint %area : !llvm.ptr to i64
    %decoded = llvm.call @rpc_decode_uri(%uri_obj, %path) : (!llvm.ptr, i64) -> i64
    %decoded_ok = arith.cmpi sge, %decoded, %z : i64
    cf.cond_br %decoded_ok, ^lookup, ^out(%z : i64)
  ^lookup:
    %named_slot = llvm.call @buf_find_by_path(%path) : (i64) -> i64
    %known = arith.cmpi sge, %named_slot, %z : i64
    cf.cond_br %known, ^version(%named_slot : i64), ^lookup_unnamed
  ^lookup_unnamed:
    %unnamed_slot = llvm.call @lsp_find_unnamed(%path, %decoded) : (i64, i64) -> i64
    %known_unnamed = arith.cmpi sge, %unnamed_slot, %z : i64
    cf.cond_br %known_unnamed, ^version(%unnamed_slot : i64), ^out(%z : i64)
  ^version(%slot: i64):
    cf.cond_br %has_ver, ^verify_version, ^route
  ^verify_version:
    %requested_ver = llvm.call @rpc_int(%version) : (!llvm.ptr) -> i64
    %docsp = llvm.mlir.addressof @g_rpc_docs : !llvm.ptr
    %docs = llvm.load %docsp : !llvm.ptr -> !llvm.ptr
    %canonical_cap = arith.constant 32768 : i64
    %canonical = llvm.alloca %canonical_cap x i8 : (i64) -> !llvm.ptr
    %canonical_addr = llvm.ptrtoint %canonical : !llvm.ptr to i64
    %n = llvm.call @lsp_write_file_uri(%canonical_addr, %path) : (i64, i64) -> i64
    %state = llvm.call @json_object_object_get(%docs, %canonical) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    %state_version_key = llvm.mlir.addressof @s_rpc_version : !llvm.ptr
    %state_version = llvm.call @json_object_object_get(%state, %state_version_key) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    %state_epoch_key = llvm.mlir.addressof @s_rpc_epoch : !llvm.ptr
    %state_epoch = llvm.call @json_object_object_get(%state, %state_epoch_key) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    %expected_ver = llvm.call @rpc_int(%state_version) : (!llvm.ptr) -> i64
    %version_eq = arith.cmpi eq, %requested_ver, %expected_ver : i64
    %positive_ver = arith.cmpi sgt, %requested_ver, %z : i64
    %version_matches = arith.andi %version_eq, %positive_ver : i1
    %sent_epoch = llvm.call @rpc_int(%state_epoch) : (!llvm.ptr) -> i64
    %epoch_offset = arith.constant 440 : i64
    %actual_epoch = llvm.call @buf_get(%slot, %epoch_offset) : (i64, i64) -> i64
    %epoch_eq = arith.cmpi eq, %sent_epoch, %actual_epoch : i64
    %state_number_key = llvm.mlir.addressof @s_rpc_buffer_number : !llvm.ptr
    %state_number_obj = llvm.call @json_object_object_get(%state, %state_number_key) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    %state_number = llvm.call @rpc_int(%state_number_obj) : (!llvm.ptr) -> i64
    %number_offset = arith.constant 16 : i64
    %actual_number = llvm.call @buf_get(%slot, %number_offset) : (i64, i64) -> i64
    %number_eq = arith.cmpi eq, %state_number, %actual_number : i64
    %same_buffer_epoch = arith.andi %number_eq, %epoch_eq : i1
    %up_to_date = arith.andi %same_buffer_epoch, %version_matches : i1
    cf.cond_br %up_to_date, ^route, ^out(%z : i64)
  ^route:
    %cbp = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %current = llvm.load %cbp : !llvm.ptr -> i64
    %is_current = arith.cmpi eq, %slot, %current : i64
    %c328 = llvm.mlir.constant(328 : i64) : i64
    %c336 = llvm.mlir.constant(336 : i64) : i64
    %activep = llvm.mlir.addressof @g_diag_active : !llvm.ptr
    %count = llvm.call @json_object_array_length(%diags) : (!llvm.ptr) -> i64
    cf.br ^candidate(%z : i64)
  ^clear:
    %activity = llvm.call @rpc_clear_diagnostic(%slot) : (i64) -> i64
    cf.br ^out(%activity : i64)
  ^candidate(%idx: i64):
    %end = arith.cmpi uge, %idx, %count : i64
    cf.cond_br %end, ^clear, ^entry
  ^entry:
    %diag = llvm.call @json_object_array_get_idx(%diags, %idx) : (!llvm.ptr, i64) -> !llvm.ptr
    %range_key = llvm.mlir.addressof @s_rpc_range : !llvm.ptr
    %range = llvm.call @json_object_object_get(%diag, %range_key) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    %start_key = llvm.mlir.addressof @s_rpc_start : !llvm.ptr
    %start = llvm.call @json_object_object_get(%range, %start_key) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    %line_obj_key = llvm.mlir.addressof @s_rpc_line : !llvm.ptr
    %line_obj = llvm.call @json_object_object_get(%start, %line_obj_key) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    %message_key = llvm.mlir.addressof @s_rpc_message : !llvm.ptr
    %message = llvm.call @json_object_object_get(%diag, %message_key) : (!llvm.ptr, !llvm.ptr) -> !llvm.ptr
    %logical_line = llvm.call @rpc_int(%line_obj) : (!llvm.ptr) -> i64
    %msg = llvm.call @rpc_string(%message) : (!llvm.ptr) -> !llvm.ptr
    %valid_line = arith.cmpi sge, %logical_line, %z : i64
    %valid_msg = llvm.icmp "ne" %msg, %null : !llvm.ptr
    %usable = arith.andi %valid_line, %valid_msg : i1
    %next = arith.addi %idx, %one : i64
    cf.cond_br %usable, ^locate, ^candidate(%next : i64)
  ^locate:
    %line = llvm.call @pt_lsp_display_row(%slot, %logical_line) : (i64,i64) -> i64
    %invalid_line = arith.cmpi slt, %line, %z : i64
    cf.cond_br %invalid_line, ^candidate(%next : i64), ^mark
  ^mark:
    %marked = llvm.call @buf_set(%slot, %c328, %one) : (i64, i64, i64) -> i64
    %saved_line = llvm.call @buf_set(%slot, %c336, %line) : (i64, i64, i64) -> i64
    cf.cond_br %is_current, ^update_active, ^out(%two : i64)
  ^update_active:
    %dlp = llvm.mlir.addressof @g_diag_line : !llvm.ptr
    llvm.store %line, %dlp : i64, !llvm.ptr
    llvm.store %one, %activep : i64, !llvm.ptr
    %len32 = llvm.call @json_object_get_string_len(%message) : (!llvm.ptr) -> i32
    %len = arith.extui %len32 : i32 to i64
    %size = arith.constant 511 : i64
    %buf = llvm.alloca %size x i8 : (i64) -> !llvm.ptr
    %dst = llvm.ptrtoint %buf : !llvm.ptr to i64
    %src = llvm.ptrtoint %msg : !llvm.ptr to i64
    %status_len = llvm.call @rpc_append_status(%dst, %z, %src, %len) : (i64, i64, i64, i64) -> i64
    %set = llvm.call @set_status(%dst, %status_len) : (i64, i64) -> i64
    %c16 = llvm.mlir.constant(16 : i64) : i64
    %nr = llvm.call @buf_get(%slot, %c16) : (i64, i64) -> i64
    %ownerp = llvm.mlir.addressof @g_lsp_status_bufnr : !llvm.ptr
    llvm.store %nr, %ownerp : i64, !llvm.ptr
    %redraw_and_notify = llvm.mlir.constant(6 : i64) : i64
    cf.br ^out(%redraw_and_notify : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  // On failure, terminate the whole server process group even if one child
  // is holding the transport open. Never wait for an uncooperative peer.
  llvm.func internal @rpc_reap(%graceful: i1) -> i64 {
    %z = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %none = arith.constant -1 : i64
    %pidp = llvm.mlir.addressof @g_lsp_pid : !llvm.ptr
    %pid = llvm.load %pidp : !llvm.ptr -> i64
    %closed = llvm.call @lsp_close_input() : () -> i64
    %running = arith.cmpi sgt, %pid, %z : i64
    cf.cond_br %running, ^server, ^done(%z : i64)
  ^server:
    %group = arith.subi %z, %pid : i64
    cf.cond_br %graceful, ^grace, ^kill
  ^grace:
    %sleep = arith.constant 35 : i64
    %two = arith.constant 2 : i64
    %delay = llvm.alloca %two x i64 : (i64) -> !llvm.ptr
    %d = llvm.ptrtoint %delay : !llvm.ptr to i64
    %ns = arith.constant 10000000 : i64
    %ns_slot = llvm.getelementptr %delay[1] : (!llvm.ptr) -> !llvm.ptr, i64
    llvm.store %z, %delay : i64, !llvm.ptr
    llvm.store %ns, %ns_slot : i64, !llvm.ptr
    %attempts = arith.constant 20 : i64
    cf.br ^try_wait(%attempts : i64)
  ^try_wait(%remaining: i64):
    %waited = llvm.call @sys_wait4(%pid, %z, %one, %z) : (i64, i64, i64, i64) -> i64
    %exited = arith.cmpi eq, %waited, %pid : i64
    cf.cond_br %exited, ^clean_group, ^check
  ^check:
    %time_left = arith.cmpi sgt, %remaining, %z : i64
    cf.cond_br %time_left, ^sleep, ^kill
  ^sleep:
    %slept = vl.syscall %sleep(%d, %z) : i64
    %next = arith.subi %remaining, %one : i64
    cf.br ^try_wait(%next : i64)
  ^clean_group:
    %kill_signal = arith.constant 9 : i64
    %cleanup = llvm.call @sys_kill(%group, %kill_signal) : (i64, i64) -> i64
    cf.br ^done(%z : i64)
  ^kill:
    %sigkill = arith.constant 9 : i64
    %killed = llvm.call @sys_kill(%group, %sigkill) : (i64, i64) -> i64
    %fallback = llvm.call @sys_kill(%pid, %sigkill) : (i64, i64) -> i64
    cf.br ^wait
  ^wait:
    %rc = llvm.call @sys_wait4(%pid, %z, %z, %z) : (i64, i64, i64, i64) -> i64
    %eintr = arith.constant -4 : i64
    %interrupted = arith.cmpi eq, %rc, %eintr : i64
    cf.cond_br %interrupted, ^wait, ^done(%rc : i64)
  ^done(%result: i64):
    llvm.store %none, %pidp : i64, !llvm.ptr
    llvm.return %result : i64
  }

  llvm.func @lsp_stop() -> i64 {
    %z = arith.constant 0 : i64
    %none = arith.constant -1 : i64
    %no = arith.constant false
    %yes = arith.constant true
    %null = llvm.mlir.zero : !llvm.ptr
    %readyp = llvm.mlir.addressof @g_lsp_ready : !llvm.ptr
    %ready = llvm.load %readyp : !llvm.ptr -> i1
    cf.cond_br %ready, ^shutdown, ^failed
  ^shutdown:
    %idp = llvm.mlir.addressof @g_lsp_req_id : !llvm.ptr
    %id = llvm.load %idp : !llvm.ptr -> i64
    %shutdownp = llvm.mlir.addressof @g_rpc_shutdown_id : !llvm.ptr
    llvm.store %id, %shutdownp : i64, !llvm.ptr
    %method = llvm.mlir.addressof @s_rpc_shutdown : !llvm.ptr
    %req = llvm.call @rpc_message(%method, %null, %id) : (!llvm.ptr, !llvm.ptr, i64) -> !llvm.ptr
    %stage = llvm.call @rpc_stage(%req) : (!llvm.ptr) -> i64
    %ok = arith.cmpi sge, %stage, %z : i64
    %now = llvm.call @monotonic_millis() : () -> i64
    %budget = arith.constant 500 : i64
    %deadline = arith.addi %now, %budget : i64
    cf.cond_br %ok, ^progress, ^failed
  ^progress:
    %sent = llvm.call @lsp_flush_pending() : () -> i64
    %send_failed = arith.cmpi slt, %sent, %z : i64
    cf.cond_br %send_failed, ^failed, ^read
  ^read:
    %activity = llvm.call @lsp_poll(%id) : (i64) -> i64
    %one = arith.constant 1 : i64
    %answer = arith.andi %activity, %one : i64
    %nonnegative = arith.cmpi sge, %activity, %z : i64
    %matched = arith.cmpi ne, %answer, %z : i64
    %received = arith.andi %matched, %nonnegative : i1
    cf.cond_br %received, ^exit, ^wait
  ^wait:
    %event = llvm.call @rpc_wait(%deadline) : (i64) -> i64
    %more = arith.cmpi sgt, %event, %z : i64
    cf.cond_br %more, ^progress, ^failed
  ^exit:
    %exit_method = llvm.mlir.addressof @s_rpc_exit : !llvm.ptr
    %notice = llvm.call @rpc_message(%exit_method, %null, %none) : (!llvm.ptr, !llvm.ptr, i64) -> !llvm.ptr
    %queued = llvm.call @rpc_stage(%notice) : (!llvm.ptr) -> i64
    %staged = arith.cmpi sge, %queued, %z : i64
    cf.cond_br %staged, ^flush, ^failed
  ^flush:
    %flush_rc = llvm.call @lsp_flush_pending() : () -> i64
    %drained = arith.cmpi eq, %flush_rc, %z : i64
    cf.cond_br %drained, ^reap(%yes : i1), ^wait_flush
  ^wait_flush:
    %writable = llvm.call @rpc_wait(%deadline) : (i64) -> i64
    %write_progress = arith.cmpi sgt, %writable, %z : i64
    cf.cond_br %write_progress, ^flush, ^failed
  ^failed:
    cf.br ^reap(%no : i1)
  ^reap(%graceful: i1):
    %result = llvm.call @rpc_reap(%graceful) : (i1) -> i64
    llvm.return %result : i64
  }

  llvm.func internal @rpc_wait(%deadline: i64) -> i64 {
    %zero = arith.constant 0 : i64
    %two = arith.constant 2 : i64
    %poll = arith.constant 7 : i64
    %read = arith.constant 4294967296 : i64 // POLLIN << 32
    %write = arith.constant 17179869184 : i64 // POLLOUT << 32
    %inactive = arith.constant 4294967295 : i64 // fd -1; events 0
    %outp = llvm.mlir.addressof @g_rpc_out : !llvm.ptr
    %reader = llvm.load %outp : !llvm.ptr -> i64
    %fdp = llvm.mlir.addressof @g_lsp_in : !llvm.ptr
    %writer = llvm.load %fdp : !llvm.ptr -> i64
    %open = arith.cmpi sge, %reader, %zero : i64
    cf.cond_br %open, ^setup, ^done(%reader : i64)
  ^setup:
    %lenp = llvm.mlir.addressof @g_lsp_pending_len : !llvm.ptr
    %queued = llvm.load %lenp : !llvm.ptr -> i64
    %pending = arith.cmpi ne, %queued, %zero : i64
    %read_spec = arith.ori %reader, %read : i64
    %write_spec = arith.ori %writer, %write : i64
    %want_write = arith.select %pending, %write_spec, %inactive : i64
    %fds = llvm.alloca %two x i64 : (i64) -> !llvm.ptr
    %second = llvm.getelementptr %fds[1] : (!llvm.ptr) -> !llvm.ptr, i64
    llvm.store %read_spec, %fds : i64, !llvm.ptr
    llvm.store %want_write, %second : i64, !llvm.ptr
    %addr = llvm.ptrtoint %fds : !llvm.ptr to i64
    cf.br ^clock
  ^clock:
    %signal = llvm.call @term_signal_pending() : () -> i64
    %interrupted = arith.cmpi sgt, %signal, %zero : i64
    %interruption = arith.constant -4 : i64
    cf.cond_br %interrupted, ^done(%interruption : i64), ^read_clock
  ^read_clock:
    %now = llvm.call @monotonic_millis() : () -> i64
    %clock_failed = arith.cmpi slt, %now, %zero : i64
    cf.cond_br %clock_failed, ^done(%now : i64), ^time
  ^time:
    %left = arith.subi %deadline, %now : i64
    %expired = arith.cmpi sle, %left, %zero : i64
    cf.cond_br %expired, ^done(%zero : i64), ^poll
  ^poll:
    %rc = vl.syscall %poll(%addr, %two, %left) : i64
    %eintr = arith.constant -4 : i64
    %retry = arith.cmpi eq, %rc, %eintr : i64
    cf.cond_br %retry, ^clock, ^done(%rc : i64)
  ^done(%value: i64):
    llvm.return %value : i64
  }
