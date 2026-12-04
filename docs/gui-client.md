# Settings GUI client

Settings depends on the sibling `../remya-core` checkout through path dependencies
`remya_client` and `remya_ui`. Core owns the daemon, CLI, D-Bus contract, system
configuration and shared theme; see Core's [public API](../../remya-core/docs/public-api.md),
[XDG layout](../../remya-core/docs/xdg-layout.md) and
[preferences](../../remya-core/docs/app-preferences.md).

There is no local catalog snapshot or configuration writer. Navigation loads
`Get("catalog")`; page payloads load lazily through `Get("page:<id>")` and are
cached for the session. Changed signals invalidate opened pages. `reload()` calls
Core Reload before refreshing them. Opening a system preference page calls its
supported Manage feature(s) once per page per session; a failed attempt remains
retryable. Search keeps Core's result order and shows the category and matched setting.
Ctrl+K, Ctrl+F or Ctrl+E focuses search and selects its text. Use Up and Down
to choose a result and Enter to open its system or application page. For
catalog-rendered settings, opening a matched control reveals its section,
scrolls the row into view and focuses its first available control. Escape
dismisses search. Alt+Left returns to the preceding location.
Failed reads retain the previous valid page or preference values.

Camera frames alone stay in process. `camera_preview` depends on Core's camera
crate through a normal Cargo path dependency with its opt-in, plain Rust
`preview` feature. Core owns capture and validation; Settings owns `api.rs`,
the frame transfer type and generated FRB 2.13.0 bindings. No Core source files
are included directly and Core exports no FRB symbols.
Regenerate from the repository root with `flutter_rust_bridge_codegen` 2.13.0
and `cargo-expand` on PATH.

```sh
PATH="$PWD/.fvm/flutter_sdk/bin:$PATH" flutter_rust_bridge_codegen generate --config-file flutter_rust_bridge.camera.yaml
fvm dart format lib/src/rust/camera_bridge
cargo fmt --all
git diff --exit-code -- lib/src/rust/camera_bridge lib/src/rust/camera_preview/src/frb_generated.rs
```

Rust notices cover the wrapper's complete linked dependency graph, including
Core dependencies.

The runner opens the GUI with no arguments, a page argument, or `--gui <page>` /
`--settings <page>`. Core Open uses `--gui <page>`. The desktop settings action
uses `--settings`; there is no service or CLI dispatch in this executable.
The installer requires Core's activation file in an absolute XDG data root and
writes only the GUI bundle, command, desktop entries and icon. It refuses to
replace a running bundle and does not stop or install services.

Validation: `fvm flutter analyze`, `fvm flutter test`, `cargo fmt --all --check`,
`cargo build`, `cargo clippy --all-targets -- -D warnings`, `cargo test`,
`python -m unittest discover -s test -p '*_test.py'`, and
`fvm flutter build linux --release`. Component tests consume Core's authoritative
catalog as input rather than maintaining a duplicate snapshot. Catalog loader
regressions use minimal in-memory responses and never contact the live daemon.

## Appearance

Colors and themes uses the same Material controls as other Remy'a apps. Remy'a
Core applies the selected theme and contrast across the apps. Use **Apply to
system** to send the current light or dark mode to supported GNOME, GTK and
Qt Quick settings. If the saved system mode and desktop differ afterward,
Settings offers explicit choices to adopt the desktop mode or restore the
saved system mode.

## Avatar editor

The avatar editor shared with Remy'a Bar uses MIT-licensed Croppy with its public pure-Dart Cassowary solver.
Drag, pinch, vertical wheel and slider changes use the same controller and square
crop rectangle, with 1–8× zoom; scrolling up zooms in. The package's native asset
is still bundled and its Kiwi/Loki notices are retained, but crop geometry does
not depend on loading that library. Core owns image decoding, validation and
saved output; see the [avatar API](../../remya-core/docs/public-api.md#account-information-and-remya-avatar).

## Category navigation

At narrow content widths, categories with four or more pages use a single
keyboard-accessible page selector. Smaller groups keep their page buttons.
Ctrl+Page Down and Ctrl+Page Up cycle through the current category. The Back
button and Alt+Left return to the previous location.

| Category | Main interaction |
| --- | --- |
| Network & internet | Start with live connectivity, then select an adapter, saved connection or VPN. |
| Bluetooth & devices | Select the device or input surface before editing its controls. |
| Sound | Set everyday volume and defaults on Output & input, route applications in Volume mixer, and change profiles or ports on Devices. |
| Appearance | Preview a visual change on its page. Theme backup exports and restores shared Remya theme choices. |
| System | Work with display arrangements and storage visually. Workspace and environment editors expose exact values. |
| Power & battery | Change sleep or saver thresholds, then consult measured battery and screen history. |
| Apps and Remya apps | Search installed packages for details. Open each Remya application's own registered preferences. |
| AI | Choose a provider or endpoint before editing its settings. |
| System updates | Inspect packages and progress in place. Scheduling has its own active-hours controls. |
| Accounts | Change the local profile picture or configure the single-application kiosk session. |
| Privacy & security | Select a security key for passkeys or review which folders LocalSearch indexes. |
| Time & language | Search time zones and layouts by name. Input method tools open the installed configurator. |
| Accessibility | Preview text scaling, set magnification or open Orca preferences in Vision. Keyboard behavior accepts exact repeat values. |
