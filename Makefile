# vimlite_mlir build
#
# Set MLIR_PREFIX (and optionally LLVM_PREFIX) for non-system installations.

BUILD_DIR ?= build
MLIR_PREFIX ?=
LLVM_PREFIX ?= $(MLIR_PREFIX)
LINKER ?= ld.lld
VLC ?= $(BUILD_DIR)/tools/vlc
EDITOR_OBJ ?= $(BUILD_DIR)/editor.o
TARGET ?= vimlite

EDITOR_SOURCES := $(addprefix src/,$(shell awk '!/^#/ {print $$1}' src/modules.txt))
.DELETE_ON_ERROR:
.PHONY: all configure editor test clean

all: $(TARGET)

configure:
	$(configure_build)

define configure_build
cmake -S . -B "$(BUILD_DIR)" -G Ninja \
  $(if $(MLIR_PREFIX),"-DMLIR_DIR=$(MLIR_PREFIX)/lib/cmake/mlir") \
  $(if $(LLVM_PREFIX),"-DLLVM_DIR=$(LLVM_PREFIX)/lib/cmake/llvm") \
  -DCMAKE_C_COMPILER=clang -DCMAKE_CXX_COMPILER=clang++ \
  -DCMAKE_BUILD_TYPE=Release
endef

$(BUILD_DIR)/CMakeCache.txt:
	$(configure_build)

$(VLC): $(shell find include lib tools -type f) CMakeLists.txt | $(BUILD_DIR)/CMakeCache.txt
	cmake --build $(BUILD_DIR) --target vlc

# Refresh the stamp only when the compiler flags change. A normal incremental
# build does not run a shell or rewrite the stamp just to compare flags.
.PHONY: editor-flags-changed
ifneq "$(file <$(EDITOR_OBJ).flags)" "$(VLC_FLAGS)"
$(EDITOR_OBJ).flags: editor-flags-changed
endif

$(EDITOR_OBJ).flags: | $(BUILD_DIR)/CMakeCache.txt
	@tmp=$$(mktemp "$@.XXXXXX") || exit; \
	  trap 'rm -f -- "$$tmp"' EXIT; \
	  printf '%s\n' '$(subst ','"'"',$(VLC_FLAGS))' > "$$tmp" && mv -f -- "$$tmp" "$@"

# Compile the editor IR through MLIR and LLVM.
$(EDITOR_OBJ): $(VLC) $(EDITOR_SOURCES) src/modules.txt $(EDITOR_OBJ).flags
	$(VLC) $(EDITOR_SOURCES) -o $@ $(VLC_FLAGS)

$(TARGET): $(EDITOR_OBJ) Makefile
	clang --ld-path="$(LINKER)" -pie -Wl,-z,noexecstack -o $@ $(EDITOR_OBJ) \
	  -ltree-sitter -ltree-sitter-c -ltree-sitter-lua -ltree-sitter-markdown -ljson-c -ldl

editor: $(EDITOR_OBJ)

.PHONY: verify time-editor
verify: $(VLC) $(EDITOR_SOURCES)
	$(VLC) $(EDITOR_SOURCES) -verify

# Time one compilation without building or replacing the normal editor object.
time-editor: $(VLC) $(EDITOR_SOURCES)
	@tmp=$$(mktemp -d) || exit; \
	  trap 'rm -f -- "$$tmp/editor.o"; rmdir -- "$$tmp"' EXIT; \
	  $(VLC) $(EDITOR_SOURCES) -o "$$tmp/editor.o" $(VLC_FLAGS) -time-passes

export VIMLITE_EDITOR
test: VIMLITE_EDITOR = $(abspath $(TARGET))
test: $(TARGET)
	python3 tests/run_tests.py "$(VIMLITE_EDITOR)"
	python3 tests/oil_tests.py "$(VIMLITE_EDITOR)"
	python3 tests/oil_buffer_tests.py
	VLC="$(abspath $(VLC))" LINKER="$(LINKER)" python3 tests/test_pipeline.py
	python3 tests/lsp_tests.py
	python3 tests/syntax_tests.py
	python3 tests/nvim_tests.py
	python3 tests/visual_tests.py
	python3 tests/marks_tests.py
	python3 tests/jumplist_tests.py
	python3 tests/completion_tests.py
	python3 tests/dot_tests.py
	python3 tests/macro_tests.py
	python3 tests/history_tests.py
	python3 tests/register_tests.py
	python3 tests/options_tests.py
	python3 tests/command_alias_tests.py
	python3 tests/nvim_editing_tests.py
	python3 tests/substitute_tests.py
	python3 tests/editor_feature_tests.py "$(VIMLITE_EDITOR)"
	python3 tests/terminal_integration_tests.py "$(VIMLITE_EDITOR)"
	python3 tests/buffers_splits_tabs_tests.py
	python3 tests/vim_keys_commands_tests.py

clean:
	rm -rf $(BUILD_DIR) $(TARGET) tests/__pycache__ "$(EDITOR_OBJ).flags"
