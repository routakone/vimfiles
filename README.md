# To add a plugin
```
./install_submodule.sh <https url>
```

It becomes the submodule `vim/pack/light/opt/<name>`. Load it with `packadd!` in
`vim/vimrc`.

# To remove a plugin
```
./remove_submodule.sh vim/pack/light/opt/<name>
```

It asks first, and stages the removal. `--force` removes a plugin that has
changes or files of its own.

# After a pull
```
./install.sh
./init.sh
```

`install.sh` fetches the plugins that the pull added or updated. `init.sh` builds
what they need: the library of blink.cmp, the parsers of treesitter and the help
tags. `BATCH=1` makes it ask nothing. Until `install.sh` has run, nvim starts
without the setup of the plugins and says which ones are not fetched.

# After a pull that removed plugins
```
./cleanup.sh
```

git leaves the directory of a removed submodule, its section in `.git/config`
and its clone in `.git/modules`. This removes them, asking about each. What took
the place of a submodule at its path, like a repository of its own, stays.
