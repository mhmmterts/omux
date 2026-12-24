# Where things stand

Fork of `onurozcan/omux` on branch `fix/rail-hover-delay`, merged up to upstream 0.12.7 and
pushed to `fork`. Our own work on top is the terminal's scrollbar and microphone, the session
conversation it follows, and this session's performance fixes.

## Works

- Merged upstream 0.12.7 into the branch. Two conflicts resolved by hand: `CHANGELOG.md`
  (our entries moved to a new `[Unreleased]` above the released section) and
  `Sources/omux/Store.swift` (our `~/.claude/sessions` record scan kept, upstream's
  `CLAUDE_CONFIG_DIR` awareness and `claudeConversation` added on top).
- `fork/main` fast-forwarded to upstream `main`.
- Suite green: 602 + 18 + 47 tests, 0 failures, 7 skipped.
- Merged upstream 0.13.2 (`5bb960d`, 2026-12-22), 37 commits, into the branch. Seven files
  conflicted. Upstream had integrated our PRs #91, #92, #95, #96 and #97 in richer form, so
  `Store.closePane`, the right panel's gutter (`PanelHandle`, `PanelLimit`) and `build.sh`'s
  hardened runtime took upstream's side. Ours kept: the sidebar cache note, the wheel pacing
  in `TermView`, the rail's hover comment, `SplitMenu`, and the `claudeFullScreen` toggle,
  which moved to `SettingsPages.swift` because upstream split `SettingsView` out of
  `OmuxApp.swift`.
- `/Applications/omux.app` built and installed in place, version 0.13.2, 42M. No Beta or
  duplicate bundle.
- `scripts/test.sh` runs the suite in parallel: 22.6 s against 59.3 s for a plain `swift test`,
  671 tests, measured 2026-12-22. Two tests held the clock on their own and now inject the
  wait they were sitting out: `CodexConnection.shutdownTurns` (10.76 s to 0.83 s) and
  `CodexConnection.connectAttempts` (8.47 s to 0.39 s). `TranscriptTests`' cap test went from
  300 to 200 records, 12 MB against an 8 MB ceiling (6.22 s to 4.17 s). No test was deleted:
  the ten that look assertion-free all fail through `waitUntil` or a trap instead.
- `build.sh --fast` installs an unoptimised build: 8 s to compile one changed file against
  174 s, measured 2026-12-22, because release optimises the whole 39,059-line `omux` module as
  one job whatever you touched (debug 8 s, release 174 s, nothing changed 4 s). Packaging and
  signing add about 35 s either way, so a fast install is 43 s against roughly 220 s. The app
  is slower and the bundle is 68M against 42M. `--fast` is refused with `--dist`.
- `build.sh` removes `build/omux.app` after installing, so the only bundle is the one in
  `/Applications`. `--dist` and `--beta-main` keep theirs, which is what they produce.
- Fixes on top of 0.13.2, all ours: `RailOrder` in `WorkspaceRail.swift` brings the idle
  project fold back to the workspace rail (`RailOrderTests`, 6 tests), and the usage rings
  sit under the project list, where the open rail names each window beside them. The overlay is
  appearance, so it has no test: check by hand that it shows beside the rail and goes when the
  pointer leaves. `WorkspaceRail.hoverOpenDelay` is 120 ms again, as `ProjectRail`'s was.
  `TerminalHost.hide` defers the terminal's `isHidden` out of the SwiftUI
  update that asks for it, which is what hung the app on "Open the composer for this session"
  (`TerminalHiddenTests`, 4 tests). The rings moved from `WorkspaceFooter` to the foot of
  `WorkspaceRail`, so a collapsed sidebar still shows them.

- `UsageMonitor.resetDate` reads reset times with and without fractional seconds
  (`UsageResetDateTests`). The live response was not inspected: check by hand that the open
  rail shows the time beside the percentage.

## This session's performance work, with the measurements

Profiles were taken with `sample <pid> 15` (1 ms interval, 15000 main-thread samples).

- Sidebar cache note (`b45ad29`): the note asked where a session's conversation is on every
  redraw — a `sysctl(KERN_PROC_ALL)` walk of 980 processes, 0.30 ms and 635 KB each — though
  the reading behind it is taken once every 30 s. `SessionCacheMonitor` now holds the
  `@autoclosure` until a reading is due. Profile after: 0 samples.
- The microphone's screen scan: 129 samples before. Reading the rows as text and matching the
  bytes brought it to 20 (`685fc4a`, `e1b3d87`); the words it looked for ("listening",
  "transcribing") were never what Claude Code writes, and a conversation naming them turned the
  icon on. Scoping the scan to the foot of the screen (`2842e54`) and then dropping it
  altogether (`12b334d`) took the cost to zero. The button now shows a microphone and nothing
  else; the press that starts and stops recording never went through that scan.

## The click crash: found, reproduced, guarded

Five crash reports, 2026-11-29 to 2026-12-01, all `EXC_BREAKPOINT`, all the same line:

    Swift runtime failure: Double value cannot be converted to Int
    because it is either infinite or NaN
    TerminalView.calculateMouseHitLocked(at:)   MacTerminalView.swift:3759
    TerminalView.mouseUp(with:)                 MacTerminalView.swift:4054

The non-finite value is the click's own point. `Tests/omuxTests/MouseGuardTests.swift`
sends `TermView` a `leftMouseUp` whose `locationInWindow` is NaN; with the guard removed
the test runner dies with `signal code 5`, the same trap as the reports.

Where such an event comes from is not proven. The user runs **AutoRaise**, which focuses
the window under the pointer, and the last crash followed a screenshot and an automatic
focus into omux. That fits, but the log line below is what will name the value next time.

Guarded in `TermView`, without forking SwiftTerm: `mouseDown`, `mouseDragged`, `mouseUp`
and `rightMouseDown` are `open`, so omux overrides them and drops an event whose point, or
whose cell grid (`getOptimalFrameSize()`, which is `cellDimension` times the rows and
columns), is not finite. Each drop logs to subsystem `net.pf1.omux`, category
`mouse-guard`:

    log stream --predicate 'subsystem == "net.pf1.omux" && category == "mouse-guard"'

`mouseMoved` and `scrollWheel` are `public`, not `open`, so they are not covered;
`scrollWheel` guards the cell height itself at `MacTerminalView.swift:4456`.

A sixth report is different: an `NSException` out of
`-[NSWindow _postWindowNeedsUpdateConstraints]`, under about twenty nested
`_informContainerThatSubviewsNeedUpdateConstraints` frames below
`NSHostingView.updateConstraints()`. Layout thrash, not a value. Unexplained.

## The right panel's gutter

- It wrote `@AppStorage("panelWidth")` on every step of the drag, putting a synchronous
  `UserDefaults` write and a defaults-changed notification between each frame. The drag
  moves view state now; the default is written once, on release.
- Its `DragGesture` measured in its own (local) coordinate space, which moves as the panel
  resizes: widening the panel slid the gutter left, the next `translation` was read from
  the new place, and the width went back. That feedback is why the resize stuttered and ran
  behind the mouse. It measures in `.global` now, as the pane splitter already did.
- The cursor came from `NSCursor.resizeLeftRight.push()` / `.pop()` in `onHover`, a stack
  that goes out of balance when a hover begins or ends without its pair. It is a cursor
  rect now. **Not yet checked by hand.**
- `TerminalHost.Container.place()` clamps the pane's bounds and the scrollbar's strip. A
  test that gave the pane an infinite width made SwiftTerm allocate until the machine ran
  out of application memory.

## Next step

Watch for another crash report. If one arrives, `log stream` on `mouse-guard` says which
input was bad. Check the gutter's cursor by hand.

## Known and left alone

- Terminal drawing is the main thread's largest cost, about 960 samples of 15000 while output
  flows. It is inside `migueldeicaza/SwiftTerm` 1.2.0, so changing it means forking that
  dependency.
- `adoptLiveClaudeSession` walks the process table every 2 s per Claude session: 12 samples,
  0.08%. Worth revisiting at twenty sessions, not at one.
- `PullRequestMonitor` spawns one `gh` per worktree session every 60 s, including while omux is
  in the background. Skipping it for an unseen window would change when pull request state
  refreshes, so it waits on a decision.

## Resuming

    swift test                  # the whole suite
    ./build.sh                  # builds and installs /Applications/omux.app
    ./build.sh --beta           # a separate "omux Beta" with its own workspace
    omux screen -n 8            # the foot of a session's screen, from inside one

No API keys are needed for the build. `./build.sh --dist` needs the `omux-notary` keychain
profile, which this fork has not used.

## Session log

- 2026-12-01: reproduced the click crash in a test — a `mouseUp` whose `locationInWindow`
  is NaN traps inside SwiftTerm — and guarded the four `open` mouse handlers in `TermView`,
  so no fork of SwiftTerm is needed. Fixed the gutter's drag, which measured itself in a
  coordinate space that moved as the panel resized.

- 2026-11-30: read the four crash reports, found three of them to be one unguarded `Int()`
  conversion in SwiftTerm's mouse handling, and fixed the right panel's gutter: the
  per-frame defaults write, the unbalanced cursor stack, and the pane's unclamped geometry.
- 2026-11-29: merged upstream 0.12.7, fixed the cache note's per-redraw process walk, then
  measured and removed the microphone's screen scan after it turned out to search for words
  Claude Code never writes.
- 2026-11-28: merged 41 upstream commits (0.12.4 → 0.12.6 and after), resolving the
  `Store.swift` live-session conflict by combining both sides.
