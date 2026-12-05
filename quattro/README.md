# Avlio Quattro

A native Qt Quick palette for the local PersonalOS instance. It uses the same
authenticated Avlio CLI as the terminal and shows reports for that connection.
Open the full Agents desk from the palette to see the rest of the board.

| Key | Action |
| --- | --- |
| Ctrl+K | Search Worlds and commands |
| Ctrl+L | Open activity |
| Ctrl+N | Compose a handoff |
| Ctrl+R | Refresh reports and Worlds |
| Ctrl+Enter | Save the handoff and open Codex |
| Up / Down / Enter | Select and open a command |

To launch with the current terminal directory suggested as context, run
`avlio-quattro --context "$PWD"`. You can edit or clear the path before
submitting. Quattro shares the brief and path with an interactive Codex session.
Codex starts read-only unless you explicitly allow writes and select a directory. The path is an instruction about scope; it does
not restrict which files Codex can read.

A handoff starts queued. The Codex session receives the PersonalOS work ID
and instructions to report when it starts, needs input, completes, or fails.
Activity refreshes while its tab is open. Quattro does not run a background
agent or change permissions on an existing Codex session.

Run `./install` from this directory to build and install Quattro and the local CLI.
With PersonalOS running on port 3002, run
`AVLIO_ORIGIN=http://127.0.0.1:3002 avlioctl login` to authorize the CLI for it. Set `AVLIO_QUATTRO_CLI` to use a different CLI executable.

## Wall

**Ctrl+1** returns to the Wall from inside Quattro. The desktop launch actions
reuse the open Quattro window. To add the Wall and Palette to unused global
shortcuts, bind these commands in your Omarchy bindings:

```lua
o.bind("SUPER + ALT + W", "Avlio Quattro Wall", "avlio-quattro --view wall")
o.bind("SUPER + ALT + P", "Avlio Quattro Palette", "avlio-quattro --view palette")
```

The Wall uses the local PersonalOS layout and World sandbox inside a persistent
Qt WebEngine profile. Sign in to the same local PersonalOS account once in this
window. Use **Rearrange** to move or resize a tile, then **Keep arrangement** to
save it. A World can change what it shows as its dimensions change, and the
saved layout is also available in the browser dashboard.

Select a World while composing a handoff to attach its activity. Its current
report is shown when that World is open. The embedded wall retains PersonalOS
approval controls and its existing live data watch.
