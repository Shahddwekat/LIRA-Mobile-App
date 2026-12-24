# LIRA brand — "Balance" logo

Chosen direction: **Balance** — two legs, left and right, bent at the knee.
"Two sides. One stable foundation."

Files in `balance/` (from the designer, SVG = editable source, PNG = ready to use):

| File | Use |
| --- | --- |
| `symbol_*` | The two-leg symbol alone |
| `wordmark_EN_*`, `wordmark_AR_*` | "LIRA" / "ليرا" text only |
| `horizontal_*` | Symbol + name side by side (headers, slides) |
| `stacked_*` | Symbol above the name (posters, title slides) |
| `app-icon_1024.*` | App icon source |

Colour variants: `color` (on light backgrounds), `dark-background` / `white` (on dark green),
`green`, `black` (print).

Colours: #415B57 green · #2F4441 deep green · #A2C1BB sage · #FFC3A1 peach ·
#EBF9F7 mint · #4E8A80 left leg · #F0956A right leg.
Fonts: Manrope Bold (English), Noto Sans Arabic Bold (Arabic).

In the app the symbol is drawn in code: `lib/features/common/lira_logo.dart`.
App icons for Android / iOS / web were generated from `app-icon_1024.svg`.

Still to do with the designer: small refinement (optional ground line under the legs so it
doesn't read as brackets at small sizes) and a trademark check before final use.
