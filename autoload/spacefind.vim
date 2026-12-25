" autoload/spacefind.vim - find a file by its name or by its content
" License: MIT (see LICENSE)
"
" Only features available in Vim 8.0.0000 are used here: no popup windows,
" no prompt buffers, no lambdas, no trim(), no deletebufline().

let s:save_cpo = &cpo
set cpo&vim

let s:bufname = '[SpaceFind]'
let s:st = {}

" ------------------------------------------------------------------ options

function! s:opt(name, default) abort
  return get(g:, 'spacefind_' . a:name, a:default)
endfunction

function! s:ignored() abort
  return s:opt('ignore', ['.git', '.hg', '.svn', 'node_modules'])
endfunction

" Smart case: ignore case unless the query contains an upper case letter.
function! s:ignorecase(query) abort
  if !s:opt('smartcase', 1)
    return 1
  endif
  return a:query !~# '\u'
endfunction

function! s:words(query) abort
  return split(a:query, '\s\+')
endfunction

" ------------------------------------------------------------- file listing

function! s:in_git_repo() abort
  if !executable('git')
    return 0
  endif
  call system('git rev-parse --is-inside-work-tree')
  return v:shell_error == 0
endfunction

function! s:file_command() abort
  let cmd = s:opt('file_command', '')
  if cmd ==# 'internal'
    return ''
  elseif !empty(cmd)
    return cmd
  endif
  if s:in_git_repo()
    return 'git -c core.quotepath=off ls-files --cached --others --exclude-standard'
  endif
  if executable('rg')
    let globs = map(copy(s:ignored()), '"-g " . shellescape("!" . v:val)')
    return 'rg --files --hidden ' . join(globs) . ' .'
  endif
  if !has('win32') && executable('find')
    let names = map(copy(s:ignored()), '"-name " . shellescape(v:val)')
    if empty(names)
      return 'find . -type f -print'
    endif
    return 'find . \( ' . join(names, ' -o ') . ' \) -prune -o -type f -print'
  endif
  return ''
endfunction

" Pattern matching a path that goes through one of the ignored directories.
function! s:ignore_pattern() abort
  let names = map(copy(s:ignored()), 'escape(v:val, ''\.*$^~[]'')')
  if empty(names)
    return ''
  endif
  return '\%(^\|[/\\]\)\%(' . join(names, '\|') . '\)\%([/\\]\|$\)'
endfunction

" Pure Vim script fallback, used when no external tool is available.
function! s:glob_files() abort
  let files = glob('**/*', 1, 1)
  call filter(files, '!isdirectory(v:val)')
  let pat = s:ignore_pattern()
  if !empty(pat)
    call filter(files, 'v:val !~# pat')
  endif
  return files
endfunction

" Remove the leading './', empty lines and Vim swap files (.foo.swp).
function! s:clean_paths(lines) abort
  call map(a:lines, 'substitute(v:val, ''^\.[/\\]'', "", "")')
  return filter(a:lines, 'v:val !=# "" && v:val !~# s:swap_pattern')
endfunction
let s:swap_pattern = '\%(^\|[/\\]\)\.[^/\\]*\.s[a-w][a-z]$'

" Return the list of files under the current directory.
function! spacefind#list_files() abort
  let cmd = s:file_command()
  let files = []
  if !empty(cmd)
    let files = systemlist(cmd)
    if v:shell_error
      let files = []
      let cmd = ''
    endif
  endif
  if empty(cmd)
    let files = s:glob_files()
  endif
  call s:clean_paths(files)
  let max = s:opt('max_files', 100000)
  if len(files) > max
    call remove(files, max, -1)
  endif
  return files
endfunction

" ---------------------------------------------------------- name matching

" Keep the files whose path contains every word of the query, best first:
" a match in the file name beats a match in a directory name, and shorter
" paths come before longer ones.
function! spacefind#filter_files(files, query) abort
  let words = s:words(a:query)
  if empty(words)
    return copy(a:files)
  endif
  let ic = s:ignorecase(a:query)
  if ic
    call map(words, 'tolower(v:val)')
  endif
  let res = copy(a:files)
  for w in words
    if ic
      call filter(res, 'stridx(tolower(v:val), w) >= 0')
    else
      call filter(res, 'stridx(v:val, w) >= 0')
    endif
  endfor
  let last = words[-1]
  let keyed = []
  for path in res
    let base = matchstr(path, '[^/\\]*$')
    let in_base = stridx(ic ? tolower(base) : base, last) >= 0
    call add(keyed, printf('%d%06d', in_base ? 0 : 1, len(path)) . path)
  endfor
  call sort(keyed)
  return map(keyed, 'strpart(v:val, 7)')
endfunction

" ------------------------------------------------------------------- grep

function! s:grep_command(query, ic) abort
  let q = shellescape(a:query)
  let user = s:opt('grep_command', '')
  if user ==# 'internal'
    return ''
  elseif !empty(user)
    return substitute(user, '%s', escape(q, '\&'), 'g')
  endif
  if s:in_git_repo()
    return 'git --no-pager -c core.quotepath=off grep -n -I --untracked'
          \ . ' --fixed-strings' . (a:ic ? ' -i' : '') . ' -e ' . q
  endif
  if executable('rg')
    let globs = map(copy(s:ignored()), '"-g " . shellescape("!" . v:val)')
    return 'rg -n --no-heading --color never --hidden --fixed-strings '
          \ . (a:ic ? '-i ' : '-s ') . join(globs) . ' -e ' . q . ' .'
  endif
  if executable('grep') && !has('win32')
    let dirs = map(copy(s:ignored()), '"--exclude-dir=" . shellescape(v:val)')
    return 'grep -rnIF' . (a:ic ? 'i' : '') . ' ' . join(dirs) . ' -e ' . q . ' .'
  endif
  return ''
endfunction

" Turn 'path:lnum:text' lines into result items.
function! spacefind#parse_grep(lines) abort
  let items = []
  for line in a:lines
    let m = matchlist(line, '^\(.\{-1,}\):\(\d\+\):\(.*\)$')
    if empty(m)
      continue
    endif
    let path = substitute(m[1], '^\.[/\\]', '', '')
    call add(items, {'path': path, 'lnum': str2nr(m[2]), 'text': m[3]})
  endfor
  return items
endfunction

" Pure Vim script grep over a list of files (fallback).
function! s:grep_files(files, query, ic, max) abort
  let items = []
  let q = a:ic ? tolower(a:query) : a:query
  for path in a:files
    let size = getfsize(path)
    if size <= 0 || size > 1024 * 1024
      continue
    endif
    let lnum = 0
    for line in readfile(path)
      let lnum += 1
      if stridx(a:ic ? tolower(line) : line, q) >= 0
        call add(items, {'path': path, 'lnum': lnum, 'text': line})
        if len(items) >= a:max
          return items
        endif
      endif
    endfor
  endfor
  return items
endfunction

" Return the lines that contain the query, as a list of items.
function! spacefind#grep(query, files) abort
  if a:query ==# ''
    return []
  endif
  let ic = s:ignorecase(a:query)
  let max = s:opt('grep_max', 2000)
  let cmd = s:grep_command(a:query, ic)
  if empty(cmd)
    return s:grep_files(a:files, a:query, ic, max)
  endif
  if !has('win32')
    let cmd .= ' 2>/dev/null | head -n ' . max
  endif
  let items = spacefind#parse_grep(systemlist(cmd))
  if len(items) > max
    call remove(items, max, -1)
  endif
  return items
endfunction

" ------------------------------------------------------------------ window
"
" Vim 8.0 has no floating window. The finder opens a temporary tab page
" (without tab line nor status line) and draws an ASCII box in the middle
" of it, over a dimmed copy of the current window. Closing the finder
" wipes that tab page and restores everything.

function! s:highlights() abort
  highlight default link SpaceFindBackground Comment
  highlight default link SpaceFindBox        Normal
  highlight default link SpaceFindBorder     Normal
  highlight default link SpaceFindTitle      Title
  highlight default link SpaceFindModeFile   Search
  highlight default link SpaceFindModeGrep   IncSearch
  highlight default link SpaceFindPrompt     Question
  highlight default SpaceFindCursor term=reverse cterm=reverse gui=reverse
  highlight default link SpaceFindSelected   Visual
  highlight default link SpaceFindMatch      Search
  highlight default link SpaceFindDir        Comment
  highlight default link SpaceFindPath       Directory
  highlight default link SpaceFindLnum       LineNr
  highlight default link SpaceFindInfo       Comment
endfunction

" Copy of the visible part of the current window, used as background.
function! s:background() abort
  if !s:opt('background', 1)
    return []
  endif
  let first = line('w0')
  let lines = getline(first, first + &lines)
  let ts = repeat(' ', &tabstop)
  return map(lines, 'substitute(v:val, "\t", ts, "g")')
endfunction

let s:saved_options = ['showtabline', 'laststatus', 'ruler', 'showcmd']

function! s:open_window() abort
  let s:st.options = {}
  for name in s:saved_options
    let s:st.options[name] = eval('&' . name)
  endfor
  noautocmd keepalt tabnew
  set showtabline=0 laststatus=0 noruler noshowcmd
  " ':redraw' leaves the terminal cursor on the command line: hide it and
  " draw a fake one after the query.
  if !has('gui_running')
    let s:st.options['t_ve'] = &t_ve
    let &t_ve = ''
  endif
  setlocal buftype=nofile bufhidden=wipe noswapfile nobuflisted
  setlocal nowrap nonumber nolist nospell nofoldenable
  setlocal nocursorline nocursorcolumn foldcolumn=0 nomodifiable
  if exists('+relativenumber')
    setlocal norelativenumber
  endif
  if exists('+colorcolumn')
    setlocal colorcolumn=
  endif
  if exists('+signcolumn')
    setlocal signcolumn=no
  endif
  if exists('+conceallevel')
    setlocal conceallevel=0
  endif
  silent! execute 'file ' . fnameescape(s:bufname)
  setlocal filetype=spacefind
  syntax clear
  let s:st.bufnr = bufnr('%')
endfunction

function! s:close_window() abort
  if has_key(s:st, 'bufnr') && bufexists(s:st.bufnr)
    execute 'noautocmd silent! bwipeout! ' . s:st.bufnr
  endif
  call win_gotoid(s:st.orig_win)
  for [name, value] in items(get(s:st, 'options', {}))
    execute 'let &' . name . ' = value'
  endfor
  silent! execute s:st.winrest
  redraw
  echo ''
endfunction

" Size and position of the box, computed again on each redraw.
function! s:geometry() abort
  let sl = &lines - &cmdheight
  let cols = &columns
  let w = cols < 40 ? cols : min([cols - 4, max([60, cols * 3 / 4])])
  let rows = max([1, min([s:opt('height', 12), sl - 6])])
  return {'sl': sl, 'w': w, 'rows': rows,
        \ 'top': max([0, (sl - rows - 4) / 2]), 'left': max([0, (cols - w) / 2])}
endfunction

" ------------------------------------------------------------ text helpers

" Split {str} after {n} screen cells: [head, tail]. A wide character that
" does not fit is replaced by spaces so that columns stay aligned.
function! s:split_at(str, n) abort
  if a:str !~# '[^\x20-\x7e]'
    return [strpart(a:str, 0, a:n), strpart(a:str, a:n)]
  endif
  let head = ''
  let width = 0
  let chars = split(a:str, '\zs')
  let i = 0
  while i < len(chars)
    let cw = strdisplaywidth(chars[i], width)
    if width + cw > a:n
      break
    endif
    let head .= chars[i]
    let width += cw
    let i += 1
  endwhile
  let tail = join(chars[i :], '')
  if width < a:n && i < len(chars)
    let cw = strdisplaywidth(chars[i], width)
    let tail = repeat(' ', width + cw - a:n) . join(chars[i + 1 :], '')
  endif
  return [head, tail]
endfunction

" {str} cut or padded with spaces to exactly {n} screen cells.
function! s:fit(str, n) abort
  let head = s:split_at(a:str, a:n)[0]
  return head . repeat(' ', a:n - strdisplaywidth(head))
endfunction

" The end of {str}, at most {n} screen cells, with '..' when cut.
function! s:tail(str, n) abort
  let width = strdisplaywidth(a:str)
  if width <= a:n
    return a:str
  endif
  return '..' . s:split_at(a:str, width - a:n + 2)[1]
endfunction

" A border line: +- left ------ right -+
function! s:border(left, right, w) abort
  let left = a:left
  let right = a:right
  if strlen(left) + strlen(right) > a:w - 4
    let right = ''
  endif
  if strlen(left) > a:w - 4
    let left = ''
  endif
  return '+-' . left . repeat('-', a:w - 4 - strlen(left) - strlen(right))
        \ . right . '-+'
endfunction

" Byte positions of every {needle} in {text}: [[start, len], ...] (0-based).
function! s:find_all(text, needle, ic) abort
  let res = []
  if a:needle ==# ''
    return res
  endif
  let hay = a:ic ? tolower(a:text) : a:text
  let needle = a:ic ? tolower(a:needle) : a:needle
  let idx = stridx(hay, needle)
  while idx >= 0
    call add(res, [idx, strlen(needle)])
    let idx = stridx(hay, needle, idx + strlen(needle))
  endwhile
  return res
endfunction

" ----------------------------------------------------------------- render

" The text shown for an item, and the byte ranges to highlight in it.
function! s:item_line(item, width) abort
  if !has_key(a:item, 'lnum')
    let text = s:tail(a:item.path, a:width)
    let dir = matchend(text, '.*[/\\]')
    return [text, dir > 0 ? [['SpaceFindDir', 0, dir]] : []]
  endif
  let body = substitute(a:item.text, '^\s\+', '', '')
  let body = substitute(body, '\t', '    ', 'g')
  let lnum = ':' . a:item.lnum . ':'
  let text = s:fit(a:item.path . lnum . ' ' . body, a:width)
  let plen = min([strlen(a:item.path), strlen(text)])
  return [text, [['SpaceFindPath', 0, plen],
        \ ['SpaceFindLnum', plen, min([strlen(lnum), strlen(text) - plen])]]]
endfunction

function! s:update() abort
  let st = s:st
  let st.sel = 0
  let st.offset = 0
  let st.truncated = 0
  if st.mode ==# 'file'
    let st.items = map(spacefind#filter_files(st.files, st.query),
          \ '{"path": v:val}')
  elseif strchars(st.query) < s:opt('grep_min_chars', 2)
    let st.items = []
  else
    let st.items = spacefind#grep(st.query, st.files)
    let st.truncated = len(st.items) >= s:opt('grep_max', 2000)
  endif
  let st.total = len(st.items)
  let max = s:opt('max_results', 500)
  if len(st.items) > max
    call remove(st.items, max, -1)
  endif
endfunction

function! s:info_line() abort
  if s:st.mode ==# 'grep' && strchars(s:st.query) < s:opt('grep_min_chars', 2)
    return '-- type at least ' . s:opt('grep_min_chars', 2)
          \ . ' characters to search inside the files --'
  endif
  return '-- no match --'
endfunction

" Add highlight {group} at [[lnum, col, len], ...], 8 positions per call
" (the maximum of matchaddpos() in Vim 8.0).
function! s:hl(group, positions, priority) abort
  let pos = filter(copy(a:positions), 'len(v:val) == 1 || v:val[2] > 0')
  let i = 0
  while i < len(pos)
    call matchaddpos(a:group, pos[i : i + 7], a:priority)
    let i += 8
  endwhile
endfunction

function! s:render() abort
  let st = s:st
  let g = s:geometry()
  let inner = g.w - 4
  if st.sel < st.offset
    let st.offset = st.sel
  elseif st.sel >= st.offset + g.rows
    let st.offset = st.sel - g.rows + 1
  endif

  " Build the box, line by line. hls: [group, line index, byte col, len]
  let ic = s:ignorecase(st.query)
  let mode = st.mode ==# 'file' ? ' FILES ' : ' GREP '
  let box = [s:border(' SpaceFind ', mode, g.w)]
  let hls = [['SpaceFindTitle', 0, 2, 11],
        \ ['SpaceFindMode' . (st.mode ==# 'file' ? 'File' : 'Grep'), 0,
        \  g.w - 2 - strlen(mode), strlen(mode)]]
  let query = s:tail(st.query, inner - 3)
  call add(box, '| > ' . s:fit(query, inner - 2) . ' |')
  call add(hls, ['SpaceFindPrompt', 1, 2, 1])
  call add(box, '+' . repeat('-', g.w - 2) . '+')
  let needles = st.mode ==# 'file' ? s:words(st.query) : [st.query]
  for i in range(g.rows)
    let idx = st.offset + i
    let text = ''
    if idx < len(st.items)
      let [text, parts] = s:item_line(st.items[idx], inner)
      for [group, start, len] in parts
        call add(hls, [group, len(box), 2 + start, len])
      endfor
      for n in needles
        for [start, len] in s:find_all(text, n, ic)
          call add(hls, ['SpaceFindMatch', len(box), 2 + start, len])
        endfor
      endfor
      if idx == st.sel
        call add(hls, ['SpaceFindSelected', len(box), 1, strlen(s:fit(text, inner)) + 2])
      endif
    elseif i == 0 && empty(st.items)
      let text = s:info_line()
      call add(hls, ['SpaceFindInfo', len(box), 2, strlen(text)])
    endif
    call add(box, '| ' . s:fit(text, inner) . ' |')
  endfor
  let info = st.total . (st.truncated ? '+' : '') . ' '
        \ . (st.mode ==# 'file' ? 'files' : 'lines')
  if st.total > 0
    let info = (st.sel + 1) . '/' . info
  endif
  let other = st.mode ==# 'file' ? 'grep' : 'files'
  let hints = ' <C-g> ' . other . '  <CR> open  <Esc> quit '
  if strlen(hints) + strlen(info) + 6 > g.w
    let hints = ' <C-g> ' . other . ' '
  endif
  call add(box, s:border(' ' . info . ' ', hints, g.w))

  " Draw the box over the background.
  let lines = st.bg[0 : g.sl - 1]
  while len(lines) < g.sl
    call add(lines, '')
  endwhile
  let cols = []
  for i in range(len(box))
    let row = g.top + i
    if row >= g.sl
      break
    endif
    let [head, tail] = s:split_at(lines[row], g.left + g.w)
    let left = s:fit(head, g.left)
    let lines[row] = left . box[i] . s:split_at(tail, 0)[1]
    call add(cols, strlen(left) + 1)
  endfor
  setlocal modifiable
  call setline(1, lines)
  silent! execute (len(lines) + 1) . ',$delete _'
  setlocal nomodifiable

  " Highlights: the box first, then the details on top of it.
  call clearmatches()
  let border = []
  let inside = []
  for i in range(len(cols))
    let lnum = g.top + i + 1
    if i == 0 || i == 2 || i == len(box) - 1
      call add(border, [lnum, cols[i], strlen(box[i])])
    else
      call add(border, [lnum, cols[i], 1])
      call add(border, [lnum, cols[i] + strlen(box[i]) - 1, 1])
      call add(inside, [lnum, cols[i] + 1, strlen(box[i]) - 2])
    endif
  endfor
  let bg = []
  for lnum in range(1, len(lines))
    let i = lnum - 1 - g.top
    if i >= 0 && i < len(cols)
      call add(bg, [lnum, 1, cols[i] - 1])
      call add(bg, [lnum, cols[i] + strlen(box[i]), 9999])
    elseif lines[lnum - 1] !=# ''
      call add(bg, [lnum])
    endif
  endfor
  call s:hl('SpaceFindBackground', bg, 10)
  call s:hl('SpaceFindBorder', border, 10)
  call s:hl('SpaceFindBox', inside, 10)
  let prio = {'SpaceFindSelected': 11, 'SpaceFindMatch': 13}
  for [group, i, col, len] in hls
    if i < len(cols)
      call s:hl(group, [[g.top + i + 1, cols[i] + col, len]], get(prio, group, 12))
    endif
  endfor

  " The (fake) cursor sits at the end of the query.
  if len(cols) > 1
    let col = cols[1] + 4 + strlen(query)
    call cursor(g.top + 2, col)
    call s:hl('SpaceFindCursor', [[g.top + 2, col, 1]], 14)
  endif
  redraw
endfunction

" -------------------------------------------------------------- main loop

function! s:move(delta) abort
  let n = len(s:st.items)
  if n == 0
    return
  endif
  let s:st.sel = (s:st.sel + a:delta) % n
  if s:st.sel < 0
    let s:st.sel += n
  endif
endfunction

let s:actions = {
      \ "\<CR>": 'edit',
      \ "\<C-x>": 'split',
      \ "\<C-s>": 'split',
      \ "\<C-v>": 'vsplit',
      \ "\<C-t>": 'tab',
      \ }

let s:moves = {
      \ "\<C-j>": 1, "\<C-n>": 1, "\<Down>": 1,
      \ "\<C-k>": -1, "\<C-p>": -1, "\<Up>": -1,
      \ }

" Read keys until the user picks a result or quits.
" Return the chosen action, or '' when cancelled.
function! s:loop() abort
  let st = s:st
  let dirty = 1
  while 1
    " Only search again when no key is waiting: typing stays fast.
    if !getchar(1)
      if dirty
        call s:update()
        let dirty = 0
      endif
      call s:render()
    endif
    try
      let c = getchar()
    catch /^Vim:Interrupt$/
      return ''
    endtry
    let key = type(c) == type(0) ? nr2char(c) : c

    " Keys typed ahead may not have been searched for yet: do it before
    " moving the selection or opening a result.
    if dirty && (has_key(s:actions, key) || has_key(s:moves, key))
      call s:update()
      let dirty = 0
    endif

    if key ==# "\<Esc>" || key ==# "\<C-c>"
      return ''
    elseif has_key(s:actions, key)
      if !empty(st.items)
        return s:actions[key]
      endif
    elseif key ==# "\<C-g>" || key ==# "\<Tab>"
      let st.mode = st.mode ==# 'file' ? 'grep' : 'file'
      let dirty = 1
    elseif has_key(s:moves, key)
      call s:move(s:moves[key])
    elseif key ==# "\<BS>" || key ==# "\<C-h>" || key ==# "\<Del>"
      let st.query = substitute(st.query, '.$', '', '')
      let dirty = 1
    elseif key ==# "\<C-w>"
      let st.query = substitute(st.query, '\S*\s*$', '', '')
      let dirty = 1
    elseif key ==# "\<C-u>"
      let st.query = ''
      let dirty = 1
    elseif type(c) == type(0) && c >= 32 && c != 127
      let st.query .= key
      let dirty = 1
    endif
  endwhile
endfunction

function! s:accept(action, item) abort
  let cmd = {'edit': 'edit', 'split': 'split', 'vsplit': 'vsplit',
        \ 'tab': 'tabedit'}[a:action]
  let path = a:item.path
  try
    if !(cmd ==# 'edit' && fnamemodify(path, ':p') ==# expand('%:p'))
      execute cmd . ' ' . fnameescape(path)
    endif
  catch
    echohl ErrorMsg
    echomsg 'SpaceFind: ' . substitute(v:exception, '^Vim(\a\+):', '', '')
    echohl None
    return
  endtry
  if has_key(a:item, 'lnum')
    execute 'normal! ' . a:item.lnum . 'G'
    let flag = s:ignorecase(s:st.query) ? '\c' : '\C'
    let col = match(getline('.'), flag . '\V' . escape(s:st.query, '\'))
    call cursor(0, col < 0 ? 1 : col + 1)
    normal! zvzz
  endif
endfunction

" ------------------------------------------------------------------- API

" Open the finder. {mode} is 'file' or 'grep', {query} the initial text.
function! spacefind#open(mode, query) abort
  if getcmdwintype() !=# ''
    echohl ErrorMsg | echo 'SpaceFind: not available in the command-line window' | echohl None
    return
  endif
  call s:highlights()
  let s:st = {
        \ 'mode': a:mode ==# 'grep' ? 'grep' : 'file',
        \ 'query': a:query,
        \ 'items': [], 'total': 0, 'sel': 0, 'offset': 0, 'truncated': 0,
        \ 'orig_win': win_getid(),
        \ 'winrest': winrestcmd(),
        \ }
  redraw
  echo 'SpaceFind: listing files...'
  let s:st.files = spacefind#list_files()
  let s:st.bg = s:background()

  let action = ''
  let item = {}
  call s:open_window()
  try
    let action = s:loop()
    if action !=# ''
      let item = s:st.items[s:st.sel]
    endif
  finally
    call s:close_window()
  endtry
  if action !=# ''
    call s:accept(action, item)
  endif
endfunction

" Open the finder with the visually selected text as the query.
function! spacefind#visual(mode) abort
  let save = [getreg('"'), getregtype('"')]
  silent normal! gvy
  let text = matchstr(getreg('"'), '^[^\n]*')
  call setreg('"', save[0], save[1])
  call spacefind#open(a:mode, text)
endfunction

let &cpo = s:save_cpo
unlet s:save_cpo
