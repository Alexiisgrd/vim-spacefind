# vim-spacefind

English | [French](README.fr.md)

Find a file by its **name** or by its **content**, without leaving Vim.

Press `<Space><Space>`: a box opens in the middle of the screen. Type a word:
the files whose name contains that word show up. Press `<C-g>`: the list now shows the lines of the files that contain
the word. Press `<Enter>` to open the file.

![demo](assets/demo.gif)

- Works with **every Vim from 8.0.0000 on**: no Vim 8.1+ function. Vim 8.0
  has no popup window, so the centered box is drawn in a temporary tab page
  and everything is restored when it closes. It is tested on Vim 8.0.0000
  and on the latest Vim.
- **Plain ASCII** interface: no icons or special symbols, so it looks right
  on any terminal, even an old one.
- **No dependency.** It uses `git`, `rg`, `find` or `grep` when they exist,
  and falls back to pure Vim script otherwise (Windows included).
- Small: a single autoload file, loaded only when you use it.

## Screenshots

| Files mode | Grep mode |
| --- | --- |
| ![files mode](assets/files.png) | ![grep mode](assets/grep.png) |

Running in Vim 8.0.0000, with the default color scheme:

![vim 8.0](assets/vim80.png)

## Installation

The repository follows the standard plugin layout, so any method works.

### [Pathogen](https://github.com/tpope/vim-pathogen)

```sh
cd ~/.vim/bundle
git clone https://github.com/Alexiisgrd/vim-spacefind.git
```

Then run `:Helptags` once to build the help tags.

### Vim 8 native packages

No plugin manager needed (see `:help packages`):

```sh
mkdir -p ~/.vim/pack/plugins/start
cd ~/.vim/pack/plugins/start
git clone https://github.com/Alexiisgrd/vim-spacefind.git
vim -u NONE -c 'helptags vim-spacefind/doc' -c q
```

### [vim-plug](https://github.com/junegunn/vim-plug)

```vim
Plug 'Alexiisgrd/vim-spacefind'
```

Then `:PlugInstall`.

### [Vundle](https://github.com/VundleVim/Vundle.vim)

```vim
Plugin 'Alexiisgrd/vim-spacefind'
```

Then `:PluginInstall`.

### [minpac](https://github.com/k-takata/minpac)

```vim
call minpac#add('Alexiisgrd/vim-spacefind')
```

Then `:call minpac#update()`.

### [dein.vim](https://github.com/Shougo/dein.vim)

```vim
call dein#add('Alexiisgrd/vim-spacefind')
```

Then `:call dein#install()`.

### Manually

Copy `plugin/`, `autoload/` and `doc/` into `~/.vim/` (or `vimfiles\` on
Windows), then run `:helptags ~/.vim/doc`.

## Usage

| Key or command          | Action                                        |
| ----------------------- | --------------------------------------------- |
| `<Space><Space>`        | open the finder (normal mode)                 |
| `<Space><Space>`        | open it with the selected text (visual mode)  |
| `:SpaceFind [query]`    | open it in files mode                         |
| `:SpaceGrep [query]`    | open it in grep mode                          |

Inside the finder:

| Key                        | Action                                  |
| -------------------------- | --------------------------------------- |
| `<C-g>` or `<Tab>`         | switch between files mode and grep mode |
| `<C-j>` `<C-n>` `<Down>`   | next result                             |
| `<C-k>` `<C-p>` `<Up>`     | previous result                         |
| `<CR>`                     | open the file                           |
| `<C-x>` or `<C-s>`         | open in a horizontal split              |
| `<C-v>`                    | open in a vertical split                |
| `<C-t>`                    | open in a new tab                       |
| `<BS>` / `<C-w>` / `<C-u>` | delete a character / a word / all       |
| `<Esc>` or `<C-c>`         | close                                   |

How results are found:

- **Files mode** matches the path of every file below the current directory.
  Several words separated by spaces must all match. Files whose *name*
  contains the word come first.
- **Grep mode** searches the word as plain text inside the files and shows
  `path:line: text`. Opening a result puts the cursor on the match.
- The search ignores case unless the query contains an upper case letter.
- In a Git repository, files ignored by `.gitignore` are skipped.

## Configuration

```vim
" Use your own keys instead of <Space><Space>.
let g:spacefind_no_mappings = 1
nmap <Leader>f <Plug>(spacefind)
nmap <Leader>g <Plug>(spacefind-grep)

let g:spacefind_height = 15                  " number of result lines
let g:spacefind_background = 0               " no dimmed text behind the box
let g:spacefind_smartcase = 0                " always ignore case
let g:spacefind_ignore = ['.git', 'build']   " directories to skip
let g:spacefind_grep_min_chars = 3           " grep from 3 characters on

" Use other tools. 'internal' means pure Vim script.
let g:spacefind_file_command = 'fd --type f'
let g:spacefind_grep_command = 'ag --nocolor --vimgrep -Q %s'
```

All options and highlight groups are described in `:help spacefind`.

## Running the tests

```sh
test/run.sh                 # with the vim in your PATH
test/run.sh /path/to/vim    # with another Vim, e.g. a Vim 8.0.0000 build
```

## License

MIT, see [LICENSE](LICENSE).
