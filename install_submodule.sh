#!/bin/sh
set -eu

url=$1
name=${1%.git}
name=${name%.vim}
name=${name%.nvim}
name=${name##*/}
git submodule add "$url" vim/pack/light/opt/"$name"

# Separate commands: chained with "|" a failing one would skip the quit and leave
# nvim open.
nvim --headless -u NONE "+packadd $name" "+helptags ALL" +qall
# a headless nvim does not end its messages with a newline
echo
echo "Run UpdateRemotePlugins if necessary"
