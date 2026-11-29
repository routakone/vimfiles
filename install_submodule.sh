#!/bin/sh
set -eu

url=$1
name=${1%.git}
name=${name%.vim}
name=${name%.nvim}
name=${name##*/}
# no --name: remove_submodule.sh finds a submodule by its path, which is what git
# names it by default
git submodule add "$url" vim/pack/light/opt/"$name"

#vim "+helptags ALL" +q
#nvim "+helptags ALL" "+UpdateRemotePlugins" +q
nvim -u NONE -N "+packadd $name | helptags ALL | quit"
echo "Run UpdateRemotePlugins if necessary"
