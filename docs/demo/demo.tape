# The README's GIF: a backup on the old Mac, then a restore on a new one.
# Run from the repository's root: vhs docs/demo/demo.tape   (see docs/demo/README.md)

Output docs/img/demo.gif

Require bash
Set Shell bash
Set FontSize 15
Set Width 1000
Set Height 720
Set Padding 24
Set Framerate 20
Set TypingSpeed 55ms
Set Theme "Catppuccin Mocha"
Set WindowBar Colorful
Set CursorBlink false

# The two made-up Macs, out of sight.
Hide
Type 'D="${TMPDIR:-/tmp}/dudu-demo"; docs/demo/setup.sh "$D" >/dev/null && "$D/old"'
Enter
Sleep 1s
Show

Sleep 600ms
Type "dudu backup"
Sleep 400ms
Enter
Sleep 4500ms
# "Show in Finder?": Enter is no.
Enter
Sleep 1500ms

# To the new Mac.
Hide
Type "exit"
Enter
Type '"$D/new"'
Enter
Sleep 1s
Show

Sleep 600ms
Type "dudu restore"
Sleep 400ms
Enter
Sleep 4500ms
Enter
Sleep 13s
