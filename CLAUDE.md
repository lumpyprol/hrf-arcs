# HRF Arcs

## Architecture

- `good-game/GoodGame.scala` — the Akka HTTP/Slick/HSQLDB server. This is the actively-developed Scala source; safe to edit.
- `good-game/watcher/watch.js` — Playwright headless-browser watcher. Polls live games, reads the client's own rendered "whose turn" banner and log text (there's no server-side hook into game state for this — see comments at the top of the file), and calls the server's internal `/internal/notify-wait` route to trigger turn-notification emails.
- `haunt-roll-fail/` — the Scala.js game client source tree. See below — **do not treat this as buildable or editable in a way that affects production.**
- `scala-js-dom-reduced/` — a vendored dependency, published locally via `sbt publishLocal` per the README before the client can build at all.

## The client bundle is vendored — do not try to recompile it

**This is permanent, not a temporary gap.** The 0.8.160 source is confirmed unrecoverable — there is no path to ever getting it, so nothing here is a "for now." Any request to change the actual game (logic, layout, interaction, in-game copy, accessibility inside the component tree, anything beyond page-level CSS) needs to be declined or redirected, not investigated fresh each time.

This split is specific to Arcs. The other nine games under `haunt-roll-fail/` (`root/`, `vast/`, `coup/`, `doms/`, `dwam/`, `sehi/`, `suok/`, `yarg/`, `cthw/`, `inis/` — none of them currently wired up server-side) have no equivalent `vendor/` directory and would build from real, current source if any were ever brought online. Don't generalize this constraint to them.

Production serves `haunt-roll-fail/vendor/hrf-fastopt-0.8.160.js`, copied in verbatim. It is **not** built from `haunt-roll-fail/*.scala` — that local source tree only goes up to version 0.8.140 and does not match what's live. The Dockerfile spells this out and enforces it:

```dockerfile
# The haunt-roll-fail Scala source we have only goes up to 0.8.140; the
# client bundle actually served is vendored from hrf.im's 0.8.160 build
# (see haunt-roll-fail/vendor/) since we don't have source for it.
RUN mkdir -p /app/haunt-roll-fail/target/scala-2.13 \
    && cp /app/haunt-roll-fail/vendor/hrf-fastopt-0.8.160.js /app/haunt-roll-fail/target/scala-2.13/hrf-fastopt.js \
    && cp /app/haunt-roll-fail/vendor/hrf-fastopt-0.8.160.js /app/haunt-roll-fail/target/scala-2.13/hrf-fastopt-0.8.160.js \
    && cp /app/haunt-roll-fail/vendor/hrf-fastopt-0.8.157.js /app/haunt-roll-fail/target/scala-2.13/hrf-fastopt-0.8.157.js
```

This runs unconditionally, after `sbt compile`, and clobbers whatever `sbt fastOptJS` would have produced.

**Games are pinned to the client version they were created with.** A game's journal (`/read/...`) starts with `version X`; the client reloads itself with `?version=X`, and `index.html` then loads `hrf-fastopt-X.js`, falling back to the unversioned `hrf-fastopt.js`. A newer client won't play an older game, so the fallback just gives an empty board. **When upgrading the bundle, add the new file and keep every older one that still has live games, each copied to its versioned name.** Don't replace the old one. Unversioned `hrf-fastopt.js` is the default for new games. (The 0.8.160 upgrade deleted 0.8.157 and broke every in-progress game until it was restored.)

**Consequences — please follow these:**

- **Never run `sbt fastOptJS`** (or any other attempt to recompile the client) expecting it to change what's served. Even a successful compile is discarded by the Docker build in favor of the vendored 0.8.160 bundle.
- **Editing `.scala` files under `haunt-roll-fail/`** (styles, layout, CSS-in-Scala, components, etc.) **has zero effect on production.** If you find yourself about to change something in there to fix a visual/CSS issue, stop — that's not the right file.
- For CSS/visual/UI changes to the client: look at `haunt-roll-fail/index.html` first — it's real and unvendored, served as-is (inline `<style>`/`<script>` blocks live there), or at HTML templates in `good-game/GoodGame.scala`. If the requested change genuinely requires touching the client's own rendering logic (not just page-level HTML/CSS), say so explicitly and check with the user — the source needed to do that doesn't exist and never will.
- Every override lives in `index.html`'s global `<style>` block, matched by a substring selector (`[class*="arcs-blue"]`, not `.arcs-blue`) because the compiled bundle emits compound class names in some contexts (`arcs-blue---arcs-title`, joined with `---`) as well as bare ones. There is zero compile-time signal if hrf.im ever ships a different build and these class names shift — if colors/styling suddenly look wrong in production with no corresponding commit, suspect that first and go re-inspect the live DOM rather than assuming a regression in our own code.

**Known class-name vocabulary** (reverse-engineered by inspecting a live game's DOM in browser — there's no source to grep, so this list only grows by doing that again for anything not covered here):
- Faction colors: `arcs-blue`, `arcs-red`, `arcs-yellow`, `arcs-white` — brightened via `!important` overrides in `index.html` (see below).
- Other tag/keyword colors seen in the log: `arcs-empire` (magenta), `arcs-psionic` (pink), `arcs-weapon` (orange/rust), `arcs-blights` (green).
- Structural: `arcs-title` / `arcs-condensed` (wrapper spans, not colors themselves — a colored span is usually nested inside one of these), `arcs-title-w` (player name headers in the player-box UI, plain grey, not faction-colored despite the name).
- Log entries render real `<img>` icons (resource/dice icons) at `blob:` URLs — meaningless outside the page, not a class-name concern, but relevant if extending `watch.js`'s log scraping again (see `nodeToEmailHtml` in `good-game/watcher/watch.js` for the existing canvas-to-data-URI approach).

## Deploying

- `docker compose build && docker compose up -d` rebuilds and restarts the `hrf-arcs` container — this targets the real production server (`arcs.lumpy-arcs.com`), not a sandbox. Treat it accordingly for anything beyond a trivial/low-risk change.
- Verify a deploy with `docker logs hrf-arcs` (watch for `sbt` loading cleanly and `Started server.`).

## Git workflow

- Prefer a feature branch + merge over committing straight to `main`. Direct-to-`main` commits are acceptable for live-incident fixes, but call out that deviation rather than treating it as the norm.

## Local clutter

- `good-game-database-test.*` files at the repo root (from local test runs) aren't gitignored — don't stage them by accident (`git add -A`/`git add .` will pick them up).
