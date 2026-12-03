# UI icons

SVG chrome icons are vendored from [Tabler Icons](https://tabler.io/icons) through Iconify. Tabler is MIT licensed.

Each icon is pre-tinted into `textPrimary`, `textSecondary`, `textMuted`, `accentText`, `accent` and `hot` directories so the QML side does not need a colorization effect.

Run `python3 ../scripts/fetch_icons.py` after editing `manifest.json`.
The shell does not call Iconify at runtime.
