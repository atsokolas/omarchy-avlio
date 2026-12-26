# Avlio for Omarchy

The native [Avlio Quattro app](quattro/README.md) is developed here alongside
the Omarchy bar plugin and CLI. Use `./quattro/install` to install the native
app.

Avlio runs in its own browser app window and uses the normal browser profile for sign-in. Each window opens wearing the current Omarchy theme: a theme Avlio already has (Tokyo Night, Everforest, Gruvbox, Kanagawa, Nord, Matte Black, Catppuccin) is worn as Avlio keeps it, and any other becomes an Omarchy theme made from its colours, kept in that browser only. The Quickshell plugin runs on Omarchy 4.

## Install

```bash
omarchy plugin add https://github.com/atsokolas/omarchy-avlio --enable
```

That is the whole plugin: the Avlio label on the bar and its menu.

The launcher entry, the Aura shortcut, `avlio` and `avlioctl` on your PATH,
the `avlio` skill for your agents and the two timers are a separate, optional
step, since they change your own configuration:

```bash
~/.config/omarchy/plugins/avlio.launcher/bin/avlio-setup
```

It checks before each change, so running it again changes nothing, and it
reports only what it changed. `avlio-setup --dry-run` lists what it would
change without changing anything, and `avlio-setup --remove` undoes every one:

- **`~/.local/bin/avlio` and `~/.local/bin/avlioctl`:** links to this plugin's
  `bin`, which the launcher entry, the shortcut and the timers call.
- **The Avlio launcher entry** and its icon.
- **`avlio` in each agent harness's skills folder:** a link to `skill/avlio`
  (see [Local agents](#local-agents)).
- **`avlio-checkin.timer` and `avlio-wallpaper.timer`:** systemd user timers,
  each inert until you sign it in (see below).
- **`~/.config/hypr/bindings.lua`:** one line under a `-- Avlio` comment.

`omarchy-avlio` is this folder published on its own by
`.github/workflows/omarchy-plugin.yml` in PersonalOS, since that repository's
root is the web app and `omarchy plugin add` cannot read it. From a checkout,
`cp -r integrations/omarchy ~/.config/omarchy/plugins/avlio.launcher` does the
same.

- **Super+Alt+A** opens Aura.
- **Left-click the bar label** to open the Wall.
- **Middle-click** to open Aura.
- **Right-click** for the Wall, Aura, GTD Inbox, Agents Desk, Notifications, Avlio Quattro, and the optional pinned World.

The default server is `https://personalos-kappa.vercel.app`, the hosted instance documented in PersonalOS. To use a different instance, put its origin on one line in `${XDG_CONFIG_HOME:-$HOME/.config}/avlio/origin`. HTTPS and local HTTP (localhost or 127.0.0.1) are supported.

To pin a World, copy its app ID from `/apps/<id>` and run `omarchy bar set avlio.launcher pinnedWorld <id>`. The label lands on the left of the bar; `omarchy bar move avlio.launcher --section right` moves it. To hide it, run `omarchy plugin disable avlio.launcher`.


## Chromium integration

Run `./install-browser` to add the Avlio-only Chromium extension, the native
messaging host, and a backed-up update to Chromium’s extension flags. Quit
and reopen Chromium once to load it. Enable Morning Desk in the menu with
`omarchy bar set avlio.launcher morningDesk true --json`.

The extension uses Avlio’s existing Chromium session. It focuses Aura’s
composer when available and invokes Avlio’s existing Morning Desk shortcut.
It checks the hosted Avlio account for pending approvals and agent questions
whenever an Avlio page opens, and otherwise every fifteen minutes while
Chromium runs, since each check reads the account from storage. The bar
receives only a route and a timestamp, and hides the dot when the status is more than forty minutes old.
Clicking the dot opens the relevant run, Activity, or the question on the
Agents Desk. The Chromium integration applies only to the hosted origin.

## Local agents

Connect Codex or Claude Code to `https://personalos-kappa.vercel.app/mcp`.
An agent you start locally can use `asks_list` for work addressed to it and
`report_work` with the same ask ID to post `working`, then `needs_you`,
`done`, or `failed`. Include the result link on completion. Authorize
each client against your own Avlio account.


`avlio-setup` gives every agent harness Omarchy links skills into (Claude Code,
Codex, Pi, Gemini, Hermes, and `~/.agents/skills`) that is on this machine the
`avlio` skill. It
teaches the agent to check in for asks, report on the Agents desk, build or
revise Worlds, and tend the Worlds it made with fresh entries, all through
`avlioctl`. Ask any of them to "check in with Avlio".

Every evening at 21:00, Avlio's default check-in time, `avlio-checkin.timer`
opens Omarchy's default agent with that request (`avlio checkin`), in its
own window. Nobody watches it start, so it runs only Claude Code or Codex, with
approvals on, and refuses any other default agent rather than run one that
Omarchy launches with approvals skipped. A machine that slept through
it catches up at login. The timer stays inert until `avlioctl login`, and the
agent moves it when the person picks another check-in time in Avlio. The
maintenance runs on this machine, so it costs the hosted Avlio nothing but the
reads and writes the agent makes.

### Start them when you ask

`avlioctl listen` starts Codex, Hermes, OpenClaw or Claude Code on this
computer when you ask for work or answer a decision in Avlio. It opens your
browser for approval the first time, then checks Avlio every 15 seconds.
It needs no incoming connection. A fresh turn reads the reply on the same
Avlio job, so put the task in the work title and record progress in detail.
Codex runs in a read-only sandbox with Avlio as its only MCP server. OpenClaw runs as you set it up. `--agents codex
openclaw` limits it to those two. On a Mac, `avlioctl listen --install` keeps it
running across restarts and `--remove` takes it off again. Revoke it at any
time in Avlio, Settings, Agents.

For automatic replies with Hermes and Codex, connect both clients to the
same Avlio first. Check `hermes mcp list --json` and `codex mcp list --json`.
Hermes needs exactly one enabled HTTP server with the matching /mcp URL.
The helper starts a one-shot turn with that server's toolset. Codex uses its
existing OAuth sign-in. For a private test host you can instead supply
`--codex-token-file PATH` with the named Codex token for that origin in a
file only your account can read (mode 600). Keep the token out of the command
line. A decision turn in Codex receives the work and decision tools only.

For a new setup, run `avlioctl listen --agents hermes codex` in a terminal.
An existing approval covers only the agents you authorized. To update a
Mac installation, run `avlioctl listen --install --agents hermes codex`
and include any other agents you still want it to start. Approve the updated
list in the browser. The Mac must be awake.
If a turn fails to start or exits with an error, the helper checks that the
ask is still open before retrying after 30 seconds, 2 minutes and 5 minutes.
Each turn uses that agent's plan or its local model.

## The planet as your wallpaper

The desktop background can be your Avlio planet, turned to the place an agent
built last and tagged with who built it and when. Once every build is more
than three days old, it shows the planet as the Wall opens on it. Run `avlio-setup`, then sign
the wallpaper in once:

    avlio wallpaper sign-in

That opens Avlio in a Chrome or Chromium profile kept only for the wallpaper
(`~/.local/state/avlio/wallpaper/profile`). Sign in, close the window, and
`avlio-wallpaper.timer` takes it from there. The picture is a screenshot of
`/dashboard?desktop=wallpaper`, the planet with nothing else on it, drawn by
that profile in a headless browser on this machine at the focused monitor's
size, then set with `omarchy-theme-bg-set`. No key or token is stored: the
profile holds the same session cookie your browser does.

Avlio cannot reach your desktop, so the desktop asks. Every hour the timer
redraws it, so a build shows within the hour and the sky keeps up. Each
redraw first reads the few bytes the Agents desk watches
(`/api/bootstrap?entries=1`) to check the session still holds; if it ever runs
out, you get one notification asking you to run `avlio wallpaper sign-in` again.

Run `avlio wallpaper` to redraw now. A theme switch puts the theme's own
background back until the next redraw. To stop, run
`systemctl --user disable --now avlio-wallpaper.timer`.

## Avlio CLI

`avlio-setup` puts `avlioctl` on your PATH beside the launcher. Run `avlioctl login` and approve the named connection in your browser.
For an existing token from **Settings → Agents**, use `avlioctl login --token`
and enter it at the private prompt. The CLI validates the credential before
saving it in a user-only file. For a process with an injected credential, it also reads
`AVLIO_AGENT_TOKEN`. Use a separate Avlio connection for each agent identity.

Commands produce JSON. Use `avlioctl tools` to see the live input schemas.
Commands that take arguments accept `--input FILE` or `--input -` for stdin.

- **Handle an ask.** Run `avlioctl asks list`. Pass the ask ID, title, status,
  and optional detail or link in JSON to `avlioctl work report --input report.json`.
- **Build or revise a World.** Start with `avlioctl world guide`,
  `avlioctl world examples`, or `avlioctl world read --input world.json`.
  Run `avlioctl world check --source-file world.tsx --input contract.json`
  before `avlioctl world submit --source-file world.tsx --input build.json`.
  For a revision, include the existing World ID and keep its data streams.
  Supply an operation ID for submit. If the build is still running, pass
  its job ID to `avlioctl world status`.
- **Tweak the board.** Run `avlioctl board inspect`, then preview the change
  with `avlioctl board preview --input change.json`. For example, a change
  file can contain `{"kind":"move","tile":"GTD","toPosition":2}`. After
  reviewing the preview, add its `baseRevision` and a stable `operationId`
  to the same operation and run `avlioctl board apply --input change.json`.
  Use `avlioctl board undo --input receipt.json` with the returned
  `receiptId` to reverse that change. Avlio enforces layout revision,
  ownership, and pinned or user-sized tile protections.

A working agent can report the start of the ask, check or preview its changes,
apply them when requested, and report the finished World URL or layout receipt
on the original ask.
