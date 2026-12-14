let s:sect = get(b:, 'man_sect', '')
if s:sect =~# '^7'
  unlet! b:current_syntax
  syntax clear
  let b:man_sect = '2'
  execute 'source' fnameescape($VIMRUNTIME . '/syntax/man.vim')
  let b:man_sect = s:sect
endif

if s:sect =~# '^[0237]'
  syntax region manCStruct start='^\s\+struct \h\w* {$' end='^\s\+};\=$' keepend contains=@c,manCFuncDefinition
endif
