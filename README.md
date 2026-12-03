# Vimlite

Vimlite is a **Vim-style terminal editor for Linux x86-64, written in MLIR**. It combines modal editing, an editable directory browser, and built-in code assistance in one native executable. It is not a Vim or Neovim fork and does not run Vimscript or Neovim plugins.

## Build and run

You need GNU Make, CMake 3.20+, Ninja, Clang/Clang++, LLD, and matching LLVM and MLIR development installations with TableGen and the X86 backend. The editor links to json-c, Tree-sitter 0.25 or newer, and the Tree-sitter **C, Lua, and Markdown grammar libraries**. Install the libraries, not just the Tree-sitter CLI. [Linux CI](.github/workflows/linux.yml) lists the Arch packages and builds upstream LLVM/MLIR 23.1.4. Use Linux 6.5 or newer for full Oil filesystem support.

```sh
# If CMake can already find LLVM and MLIR:
make -j4 vimlite

# Otherwise, pass the installation prefix:
make -j4 vimlite MLIR_PREFIX=/path/to/llvm-install

./vimlite README.md
./vimlite .
```

Set `LLVM_PREFIX` separately if LLVM and MLIR are installed in different locations. The default build uses LLVM IR optimization level 2 and detects the build machine's CPU features. To target generic x86-64, build with `VLC_FLAGS='-O 2 -native=false -cpu=generic'`.

## Editing and navigation

| Feature | Try it |
| --- | --- |
| Modal editing | `i`, `R`, `v`, `V`, `Ctrl-V`; counts, operators, text objects, registers, macros, dot-repeat, undo, and redo. |
| Search and Ex | `/` and `?` for incremental search, `:%s/old/new/g` to replace, `:s#/old/path#/new/path#` for paths, `:g/pattern/d` or `:v/pattern/d` to delete matching or non-matching lines, `:sort n` or `:sort x` for numeric sorting, and `:read path` to insert a file. |
| Buffers, splits, and tabs | `:ls`, `:b`, `:b #`, `:split`, `:vsplit`, and `:tabnew`. Split views can share live edits while keeping separate cursors and jump lists. `zf` creates a fold; `za` toggles it. |
| Quickfix | `:grep` and `:make` collect results. Open the clickable list with `:copen` or jump with `:cc`, `:cnext`, and `:cprev`. |
| Code assistance | Incremental Tree-sitter highlighting for C, Lua, and Markdown. For local files, the built-in LSP client supports definition (`gd`), hover (`K`), completion (`F9`), and diagnostics, with UTF-8, UTF-16, and UTF-32 position encodings. Install a language server separately; Vimlite can discover it or use `VIMLITE_LSP_SERVER`. |
| Terminal integration | Unicode display and editing, bracketed paste, Kitty keyboard events, mouse and focus reporting, OSC 7 working-directory reporting, OSC 8 hyperlinks, OSC 52 clipboard, and Kitty or iTerm2 graphics where supported. |

Use `:w` to save, `:q` to quit, and `:q!` to discard changes when closing their last view. Normal writes protect externally changed local files from being overwritten. For a named buffer, `:w path` exports a copy; `:saveas path` writes and adopts the new name. Use `Tab` for command and path completion, or `PageUp` and `PageDown` for prompt history. Set `VIMLITE_ALTSCREEN=1` to opt into the alternate screen; `VIMLITE_TERM_DISABLE=mouse,osc52` disables those capabilities.

### Oil: edit directories as text

Open a directory with `./vimlite .` or `:Oil [directory]`. Press `Enter` to open the selected entry, `-` to go to its parent, `Ctrl-P` to preview, and `g?` for Oil shortcuts. Edit the listing to stage filesystem changes; `:w` shows the plan before you confirm it. In a local listing, `gY` copies a file URI to the system clipboard and `gP` stages files from it. File buffers and directory listings retain separate identities when you move between them, so returning to a listing does not discard unsaved file edits.

Oil supports FreeDesktop Trash and remote locations. Use `oil-ssh://user@host/path/` with configured `ssh` and `sftp`, or `oil-s3://bucket/prefix/` with the AWS CLI. Configure access and credentials separately.

## Screenshots

Captured in fullscreen Kitty sessions with a sample C project.

### LSP and syntax highlighting

`gd` jumps to a definition with clangd; Tree-sitter highlights the source.

![Vimlite on sensor.c, with the cursor at the signal_limit definition and an LSP confirmation in the status area](assets/screenshots/lsp.png)

### Oil file preview

`Ctrl-P` previews a file without leaving the directory listing.

![Oil listing on the left and the selected Markdown file preview on the right](assets/screenshots/oil.png)

### Quickfix and splits

`:grep TODO sensor.c station.c` collects matches from both files. `:copen` displays them over the split views.

![Quickfix panel with three matches across two syntax-highlighted C buffers](assets/screenshots/quickfix.png)

## Performance compared with Neovim

Measured on an Intel Core i7-1370P (one performance core, Linux 7.3.5), using the current Vimlite source built with upstream LLVM/MLIR 23.1.4 and native `-O2`, and Arch's Neovim 0.12.6. Both ran in a 24×80 PTY with `TERM=xterm-256color`, warm files, and terminal-probe replies. Neovim ran with `-u NONE -i NONE -n -c 'set nobackup nowritebackup nowrap ttimeoutlen=0'`. Each cell is the median of 11 interleaved runs per editor after one warm-up run. PSS is proportional set size sampled after the operation across the whole process tree, including Neovim's terminal UI process.

| Workload | Vimlite time | Neovim time | Vimlite PSS | Neovim PSS |
| --- | ---: | ---: | ---: | ---: |
| Open a 32-byte text file | 0.96 ms | 8.72 ms | 1.11 MiB | 9.04 MiB |
| Open a 4 MiB text file (65,536 lines) | 3.77 ms | 15.16 ms | 5.58 MiB | 13.78 MiB |
| Search from the first to the last line of that file | 1.89 ms | 9.25 ms | 5.69 MiB | 15.69 MiB |
| `:read` 8 KiB into the small file and `:w` | 1.99 ms | 3.36 ms | 1.19 MiB | 11.06 MiB |

Opening is timed from process launch to the first line reaching the PTY. Search is timed after startup until the target line is displayed. The read-and-save case ends at the write acknowledgment; the saved bytes were checked on every run. These are plain-text workloads, not measurements of LSP, syntax highlighting, plugins, or feature parity.

The measured executable sizes were **611 KiB** for Vimlite (625,400 bytes) and **5.32 MiB** for Neovim (5,583,120 bytes). These sizes exclude shared libraries and runtime files; Neovim's installed Arch package, including its runtime, was 30.51 MiB.

## LLVM, MLIR, and the native executable

**Vimlite does not patch or fork LLVM or MLIR.** The compiler extensions live in this repository:

- The [TableGen `vl` dialect](include/vimlite/VimliteOps.td) defines `vl.syscall`, which takes an `i64` syscall number and up to six `i64` arguments. The [`vl-lower-syscall` pass](lib/LowerVimlite.cpp) lowers it to side-effecting `llvm.inline_asm` using the Linux x86-64 syscall ABI. The kernel's raw result, including negative error numbers, reaches the editor unchanged.
- The C++ [`vlc` driver](tools/vlc.cpp) parses the [ordered MLIR fragments](src/modules.txt) as a single module. It verifies and lowers the module, translates it to LLVM IR, and uses LLVM's optimization and native object emission. Clang and LLD link the output as a dynamically linked PIE. LLVM and MLIR are build-time dependencies, not editor runtime libraries.
- The [editor](src/editor/) is handwritten MLIR. Oil, the LSP client, and syntax integration are part of that module, not C code translated to MLIR or separate bridge executables. The editor still calls Tree-sitter and json-c through their C APIs, and launches external language servers and remote tools when needed. The active document stores contiguous bytes and a separate index of line endings.

## Verify and test

```sh
make verify                    # Parse and verify the editor MLIR
make test                      # Compiler and editor tests (Python 3, Linux PTYs)
python3 tests/lsp_live_tests.py # Optional live check with clangd
```

The regular LSP tests use a fixture server. `make time-editor` reports compiler-pass timings for the selected build flags. [`tests/bench_insert.py`](tests/bench_insert.py) is a separate Vimlite typing-throughput benchmark.

[MIT license](LICENSE)
