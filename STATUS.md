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
- Suite green: 329 + 17 + 27 tests, 0 failures, 5 skipped.
- `/Applications/omux.app` built and installed, version 0.12.7.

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

## This session: the panel gutter, and the crash reports

Four macOS crash reports from 2026-11-29 and 2026-11-30, all version 0.12.6/0.12.7:

- Three are one trap, inside the SwiftTerm dependency:
  `Swift runtime failure: Double value cannot be converted to Int because it is either
  infinite or NaN` in `TerminalView.calculateMouseHitLocked(at:)`
  (`MacTerminalView.swift:3759`), reached from `mouseUp`. The line is
  `Int(point.x / cellDimension.width)`, with no guard; `MacTerminalView.swift:4456`
  already guards the same cell height for the wheel, so upstream knows the case exists.
  **The exact source of the non-finite value is not established.** Ruled out by
  measurement: an `NSView` cannot hold a NaN frame (AppKit traps first in
  `_NSViewValidateGeometry`), and `window?.backingScaleFactor` returned 2.0 even for a
  window placed off every screen, so neither path produces it. Fixing the trap site means
  forking `migueldeicaza/SwiftTerm`; nothing in omux can reach `cellDimension`.
- The fourth is an `NSException` out of `-[NSWindow _postWindowNeedsUpdateConstraints]`,
  under about twenty nested `_informContainerThatSubviewsNeedUpdateConstraints` frames
  below `NSHostingView.updateConstraints()`. Layout thrash, not a value.

Fixed in omux meanwhile:

- The right panel's gutter wrote `@AppStorage("panelWidth")` on every step of the drag,
  putting a synchronous `UserDefaults` write and a defaults-changed notification between
  each frame. The drag now moves view state (`dragPanelWidth`) and the default is written
  once, on release.
- The gutter set the cursor with `NSCursor.resizeLeftRight.push()` / `.pop()` from
  `onHover`. A hover that begins or ends without its pair leaves that stack unbalanced and
  the cursor stuck. It is a cursor rect now, which AppKit owns and cannot unbalance.
- The gutter's `DragGesture` measured itself in its own (local) coordinate space, which
  moves as the panel resizes: widening the panel slid the gutter left, the next
  `translation` was read from the new place, and the width went back. That feedback is why
  the resize stuttered and ran behind the mouse. It measures in `.global` now, as the pane
  splitter already did with its `pane-split` space. No test covers this — a gesture's
  coordinate space is not reachable from one; it needs a check by hand.
- `TerminalHost.Container.place()` clamps the pane's bounds and the scrollbar's strip, so
  the session is never handed a negative or non-finite width. Worth keeping whatever the
  trap turns out to be: a test that gave the pane an infinite width made SwiftTerm allocate
  until the machine ran out of application memory.

## Next step

Decide whether to fork `migueldeicaza/SwiftTerm` and guard `calculateMouseHitLocked`.
Until then the click crash can still happen. The stuck cursor and the gutter's jank need a
check by hand: drag the gutter between the session and the files panel. The branch has no pull request; `/ship` would open one.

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

- 2026-11-30: read the four crash reports, found three of them to be one unguarded `Int()`
  conversion in SwiftTerm's mouse handling, and fixed the right panel's gutter: the
  per-frame defaults write, the unbalanced cursor stack, and the pane's unclamped geometry.
- 2026-11-29: merged upstream 0.12.7, fixed the cache note's per-redraw process walk, then
  measured and removed the microphone's screen scan after it turned out to search for words
  Claude Code never writes.
- 2026-11-28: merged 41 upstream commits (0.12.4 → 0.12.6 and after), resolving the
  `Store.swift` live-session conflict by combining both sides.
