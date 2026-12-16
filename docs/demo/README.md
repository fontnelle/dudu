# The README's GIF

`docs/img/demo.gif` is recorded with [VHS](https://github.com/charmbracelet/vhs) from `demo.tape`: a backup on an old Mac, then a restore on a new one.

Both Macs are made up by `setup.sh`: a HOME of their own, and stand-ins for `brew`, `node`, `npm`, `pipx` and `code`. The recording shows no real machine, user or package list, and installs nothing.

To record it again, after a change to what `dudu backup` or `dudu restore` shows:

```bash
brew install vhs gifsicle
vhs docs/demo/demo.tape                                  # from the repository's root
gifsicle -O3 --lossy=30 -b docs/img/demo.gif             # about 25% smaller
```
