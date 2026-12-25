" spacefind.vim - find a file by its name or by its content
" Press <Space><Space> in normal mode, type a word, press <C-g> to grep.
" Requires: Vim 8.0 or later.
" License:  MIT (see LICENSE)

if exists('g:loaded_spacefind') || &compatible || v:version < 800
  finish
endif
let g:loaded_spacefind = 1

let s:save_cpo = &cpo
set cpo&vim

command! -nargs=? SpaceFind call spacefind#open('file', <q-args>)
command! -nargs=? SpaceGrep call spacefind#open('grep', <q-args>)

nnoremap <silent> <Plug>(spacefind)      :<C-u>call spacefind#open('file', '')<CR>
nnoremap <silent> <Plug>(spacefind-grep) :<C-u>call spacefind#open('grep', '')<CR>
xnoremap <silent> <Plug>(spacefind)      :<C-u>call spacefind#visual('file')<CR>
xnoremap <silent> <Plug>(spacefind-grep) :<C-u>call spacefind#visual('grep')<CR>

if !get(g:, 'spacefind_no_mappings', 0)
  if !hasmapto('<Plug>(spacefind)', 'n') && maparg('<Space><Space>', 'n') ==# ''
    nmap <Space><Space> <Plug>(spacefind)
  endif
  if !hasmapto('<Plug>(spacefind)', 'x') && maparg('<Space><Space>', 'x') ==# ''
    xmap <Space><Space> <Plug>(spacefind)
  endif
endif

let &cpo = s:save_cpo
unlet s:save_cpo
