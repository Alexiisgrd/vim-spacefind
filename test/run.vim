" Run the tests from the root of the repository:
"
"   test/run.sh [path/to/vim]
"
" The exit code is 0 when every test passes.

set nocompatible
let s:root = expand('<sfile>:p:h:h')
execute 'set runtimepath^=' . fnameescape(s:root)
runtime plugin/spacefind.vim

let s:results = []

" Build a small project in a temporary directory.
function! s:make_fixture() abort
  let dir = tempname()
  call mkdir(dir . '/src/util', 'p')
  call mkdir(dir . '/docs', 'p')
  call mkdir(dir . '/node_modules/pkg', 'p')
  call writefile(['int main(void)', '{', '  return parse_config();', '}'], dir . '/src/main.c')
  call writefile(['/* Config parser */', 'int parse_config(void) { return 0; }'], dir . '/src/config.c')
  call writefile(['helpers'], dir . '/src/util/strings.c')
  call writefile(['# Config', 'How to write the CONFIG file.'], dir . '/docs/config.md')
  call writefile(['should be ignored: config'], dir . '/node_modules/pkg/config.js')
  call writefile(['swap file'], dir . '/src/.config.c.swp')
  return dir
endfunction

function! Test_filter_files() abort
  let files = ['src/main.c', 'src/config.c', 'docs/config.md', 'config/a.txt', 'README']
  call assert_equal(files, spacefind#filter_files(files, ''))
  " File name matches first, shorter paths first.
  call assert_equal(['src/config.c', 'docs/config.md', 'config/a.txt'],
        \ spacefind#filter_files(files, 'config'))
  " Smart case.
  call assert_equal(['README'], spacefind#filter_files(files, 'readme'))
  call assert_equal([], spacefind#filter_files(files, 'Readme'))
  " Every word must match.
  call assert_equal(['docs/config.md'], spacefind#filter_files(files, 'doc conf'))
endfunction

function! Test_parse_grep() abort
  let items = spacefind#parse_grep(['./src/a.c:12:  foo(bar);', 'b.txt:3:x:y', 'garbage'])
  call assert_equal(2, len(items))
  call assert_equal({'path': 'src/a.c', 'lnum': 12, 'text': '  foo(bar);'}, items[0])
  call assert_equal({'path': 'b.txt', 'lnum': 3, 'text': 'x:y'}, items[1])
endfunction

function! s:check_project(label) abort
  let files = sort(spacefind#list_files())
  call assert_equal(['docs/config.md', 'src/config.c', 'src/main.c', 'src/util/strings.c'],
        \ files, a:label . ': list_files')
  let paths = sort(map(spacefind#grep('config', files), 'v:val.path . ":" . v:val.lnum'))
  call assert_equal(['docs/config.md:1', 'docs/config.md:2', 'src/config.c:1',
        \ 'src/config.c:2', 'src/main.c:3'], paths, a:label . ': grep ignorecase')
  let paths = sort(map(spacefind#grep('CONFIG', files), 'v:val.path . ":" . v:val.lnum'))
  call assert_equal(['docs/config.md:2'], paths, a:label . ': grep smartcase')
  call assert_equal([], spacefind#grep('no-such-text', files), a:label . ': no match')
endfunction

function! Test_backends() abort
  let dir = s:make_fixture()
  let cwd = getcwd()
  execute 'cd ' . fnameescape(dir)
  try
    " Default backend (find + grep on Unix).
    call s:check_project('default')
    " Pure Vim script fallback.
    let g:spacefind_file_command = 'internal'
    let g:spacefind_grep_command = 'internal'
    call s:check_project('internal')
    unlet g:spacefind_file_command g:spacefind_grep_command
    " Git backend.
    if executable('git')
      call system('git init -q . && git add -A')
      call writefile(['node_modules/'], '.gitignore')
      call system('git rm -rq --cached node_modules')
      let files = sort(spacefind#list_files())
      call assert_equal(['.gitignore', 'docs/config.md', 'src/config.c',
            \ 'src/main.c', 'src/util/strings.c'], files, 'git: list_files')
      call assert_equal(5, len(spacefind#grep('config', files)), 'git: grep')
    endif
  finally
    execute 'cd ' . fnameescape(cwd)
  endtry
endfunction

" The French texts: README.fr.md, the help (same tags as in English), and the
" descriptions of the options shown by vim-tuner.
function! Test_french() abort
  let tags = {}
  for ext in ['txt', 'frx']
    let tags[ext] = []
    let file = glob(s:root . '/doc/*.' . ext)
    for line in readfile(file)
      call assert_true(strdisplaywidth(line) <= 80, file . ': ' . line)
      call assert_notmatch('[^\x01-\x7e]', line, file)
      call substitute(line, '\%(^\|\s\)\*\zs[^* \t|]\+\ze\*\%(\s\|$\)', '\=add(tags[ext], submatch(0))', 'g')
    endfor
  endfor
  call assert_equal(uniq(sort(tags.txt)), uniq(sort(tags.frx)))
  call assert_true(filereadable(s:root . '/README.fr.md'))
  for spec in values(get(g:, 'tuner_registry', {}))
    for item in [spec] + get(spec, 'options', [])
      call assert_true(get(item, 'description_fr', '') !=# '', string(item))
      call assert_notmatch('[^\x01-\x7e]', get(item, 'description_fr', ''))
    endfor
  endfor
endfunction

function! Test_commands_and_mappings() abort
  call assert_equal(2, exists(':SpaceFind'))
  call assert_equal(2, exists(':SpaceGrep'))
  call assert_equal('<Plug>(spacefind)', maparg('<Space><Space>', 'n'))
  call assert_equal('<Plug>(spacefind)', maparg('<Space><Space>', 'x'))
endfunction

" Drive the real user interface with typed keys.
function! Test_interactive() abort
  let dir = s:make_fixture()
  let cwd = getcwd()
  execute 'cd ' . fnameescape(dir)
  try
    " Find by name, then open the selected file.
    call feedkeys("strings\<CR>", 't')
    SpaceFind
    call assert_equal('strings.c', expand('%:t'))
    " Switch to grep mode with <C-g>, then jump to the matching line.
    enew
    call feedkeys("return parse\<C-g>\<CR>", 't')
    SpaceFind
    call assert_equal('main.c', expand('%:t'))
    call assert_equal(3, line('.'))
    call assert_equal(3, col('.'))
    " <Esc> cancels and closes the window.
    enew
    set laststatus=2 showtabline=1 ruler
    let wins = winnr('$')
    call feedkeys("main\<Esc>", 't')
    SpaceFind
    call assert_equal('', expand('%'))
    call assert_equal(wins, winnr('$'))
    call assert_equal(1, tabpagenr('$'))
    call assert_equal(0, bufexists('[SpaceFind]'))
    call assert_equal([2, 1, 1], [&laststatus, &showtabline, &ruler])
    " Scrolling past the visible rows, then <C-t> opens a tab page.
    call feedkeys("src" . repeat("\<C-n>", 2) . "\<C-t>", 't')
    let g:spacefind_height = 2
    SpaceFind
    unlet g:spacefind_height
    call assert_equal(2, tabpagenr('$'))
    call assert_equal('src/util/strings.c', expand('%'))
    tabonly
  finally
    execute 'cd ' . fnameescape(cwd)
  endtry
endfunction

let s:failed = 0
let s:tests = ['Test_filter_files', 'Test_parse_grep', 'Test_backends',
      \ 'Test_commands_and_mappings', 'Test_french', 'Test_interactive']
if $SPACEFIND_TESTS !=# ''
  let s:tests = split($SPACEFIND_TESTS)
endif
for s:name in s:tests
  let v:errors = []
  try
    call call(s:name, [])
  catch
    call add(v:errors, v:exception . ' @ ' . v:throwpoint)
  endtry
  if empty(v:errors)
    call add(s:results, 'ok   ' . s:name)
  else
    let s:failed += 1
    call add(s:results, 'FAIL ' . s:name)
    call extend(s:results, map(copy(v:errors), '"     " . v:val'))
  endif
endfor

function! s:patch_level() abort
  let n = 0
  while has('patch' . (n + 1))
    let n += 1
  endwhile
  return n
endfunction

call add(s:results, printf('%s -- Vim %d.%d.%d', s:failed ? 'FAILED' : 'PASSED',
      \ v:version / 100, v:version % 100, s:patch_level()))

if $SPACEFIND_TEST_OUT !=# ''
  call writefile(s:results, $SPACEFIND_TEST_OUT)
else
  for s:line in s:results
    verbose echo s:line . "\n"
  endfor
endif
if s:failed
  cquit!
endif
qall!
