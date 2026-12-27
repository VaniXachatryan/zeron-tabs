# Zeron Tabs

A small template for [Zeron](https://github.com/zeronsh/zeron) that brings browser-like tabs to chats.

It is not a patch or a fork: Zeron's own app runs underneath and this template lays 5 files over it. Everything else is inherited, so the rest of the interface stays Zeron's own. Tested with Zeron 0.3.39 on macOS.

## What it does, from the user's side

- **Every chat gets its own tab.** Opening a chat - from the sidebar, the search palette, the archive, a link, a plugin - puts it in a new tab at the end of the top strip. If that chat already has a tab, that tab is focused instead of a second copy opening.
- **Tabs stay put.** The next chat you open no longer takes over the lone single-chat tab, and lone tabs are no longer collapsed into one. The strip simply accumulates tabs, like a browser. No cap and no setting: it always opens a new tab.
- **Splits work as before.** Dragging a chat onto a pane or onto a tab still forms a split. `Cmd+W` on a pane of a split pulls that chat out into its own tab at the end of the strip and leaves focus on its neighbour; `Cmd+W` on a one-chat tab still closes it.
- **Small extra.** A `/compact` reply (the agent's raw JSON with the summary and the context window) is shown in the chat as a collapsed card - the gist and the context window (before -> after) - with a "Show the full summary" button.

## Files

| file | what it changes |
| --- | --- |
| `screens/shell/split.luau` | new `open_tab(id)`: focus the chat's tab or append a new one; the focus effect appends a tab for a chat that has none; the effects that replaced a lone tab and collapsed lone tabs are removed; `unsplit(id)` for `Cmd+W` on a split pane |
| `screens/shell/sidebar.luau` | a click on a chat row goes through `open_tab(id)` instead of replacing the current single-chat tab |
| `screens/shell/init.luau` | `Cmd+W` on a split pane calls `splits.unsplit(focused)` instead of `splits.close(focused)` |
| `ds/transcript.luau` | renders a `/compact` reply through `ds/compact_result.luau` |
| `ds/compact_result.luau` | the collapsed card for a `/compact` result |

## Install

### From the release (signed package)

The [latest release](../../releases/latest) has `zeron-tabs-1.5.0.zeron-template`, a package signed with the author's device key. Ask Zeron to install it:

```
import_template { url: "https://github.com/VaniXachatryan/zeron-tabs/releases/latest/download/zeron-tabs-1.5.0.zeron-template" }
```

A package signed on someone else's device waits for you in Zeron's consent window (Templates page): a template runs as Zeron's own code with all its powers, so Zeron lets you allow it yourself. It runs as a preview until you keep it in Zeron's window.

### By hand

Copy `zeron-template.json`, `screens/` and `ds/` into a folder of their own inside Zeron's templates folder:

```
<zeron data>/templates/zeron-tabs/
  zeron-template.json
  screens/shell/{init,sidebar,split}.luau
  ds/{transcript,compact_result}.luau
```

(on this device `<zeron data>` is `~/.zeron`), then pick "Zeron Tabs" on the Templates page.

## Back to Zeron's own interface

View -> Use Zeron v3 in the menu bar (holding `Option` as Zeron opens, or launching with `--zeron-template`, does the same), or pick another template on the Templates page.

## Notes

- The template's manifest declares `zeron_version` 0.3.39. Zeron marks a template as out of date when one of Zeron's originals it overrides changes; the files here are small and the diff against Zeron's own is easy to re-check (`template_status` lists them).
- No settings and no shortcuts beyond the ones above: the behaviour is fixed, which is the point of this template.
