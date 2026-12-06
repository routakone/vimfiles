" Vim Keymap file that swaps the number keys of a US keyboard with their shifted
" characters.
scriptencoding utf-8

" Use this short name in the status line.
let b:keymap_name = "fast_us"

loadkeymap
" map each number to its shift-key character
 1 !
 2 @
 3 #
 4 $
 5 %
 6 ^
 7 &
 8 *
 9 (
 0 )
 - _
" and then the opposite
 ! 1
 @ 2
 # 3
 $ 4
 % 5
 ^ 6
 & 7
 * 8
 ( 9
 ) 0
 _ -
