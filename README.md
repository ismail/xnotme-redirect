# XNotMe Redirect

<img src="icons/icon-128.png" width="128" height="128" alt="A blue letter X with its arms up, wearing fake-nose glasses and a moustache">

A Chrome and Safari extension that opens x.com and twitter.com links on
[xnotme.com](https://xnotme.com), so you can read public posts without logging
in.

For example, `https://x.com/jack/status/20` opens as
`https://xnotme.com/jack/status/20`.

## Install the extension

The extension isn't in the Chrome Web Store or the App Store, so you load it
from a local copy.

### Chrome

1. Clone the repository:

   ```bash
   git clone https://github.com/ismail/xnotme-redirect.git
   ```

2. In Chrome, open `chrome://extensions`.
3. Turn on **Developer mode**.
4. Click **Load unpacked**, and then select the `xnotme-redirect` folder.

Keep the folder where it is, because Chrome loads the extension from there.

To update, run `git pull` in the folder, and then click the reload icon on the
extension's card in `chrome://extensions`.

### Safari (macOS)

Requires macOS with Xcode installed (no Apple Developer account needed).

1. Clone the repository and build the unsigned Xcode app:

   ```bash
   git clone https://github.com/ismail/xnotme-redirect.git
   cd xnotme-redirect
   ./scripts/build-safari.sh
   ```

   This generates an unsigned Xcode project (ad-hoc / **Sign to Run Locally**,
   so Apple Silicon Macs allow it to run) and builds
   `build/safari/XNotMe Redirect.app`. Pass `--open` to open the generated
   project in Xcode, or `--project-only` to generate it without building.

2. Open `build/safari/XNotMe Redirect.app` once so macOS registers the
   extension with Safari. If you plan to keep it, move the app to
   `/Applications` before opening it.
3. In Safari, open **Safari > Settings > Advanced** and turn on **Show features
   for web developers**.
4. Open **Safari > Settings > Developer** and turn on **Allow unsigned
   extensions**. Safari turns this off whenever you quit Safari, so you need to
   re-enable it after quitting.
5. Open **Safari > Settings > Extensions**, enable **XNotMe Redirect**, and
   grant it access to the X and Twitter websites (via **Edit Websites…** or the
   permission prompt in that pane).

For quick one-session testing without building an app, you can also load the
`xnotme-redirect` folder directly via **Safari > Settings > Developer > Add
Temporary Extension…** (Safari removes temporary extensions after 24 hours or
when you quit Safari).

To update the built app, run `git pull`, re-run `./scripts/build-safari.sh`,
and open the newly built app once (or replace your copy in `/Applications`).

## What it redirects

The extension redirects pages on x.com and twitter.com, including their `www`
and `mobile` subdomains. It keeps the path and the query string.

These pages stay on X:

- **Sign-in and account pages**: `/login`, `/logout`, `/account`, `/settings`,
  `/oauth`, `/i/oauth2`, `/i/flow`, and `/i/jf/onboarding`. If these pages
  redirected, you couldn't sign in with X, and your sign-in tokens would go to
  xnotme.com.
- **Other subdomains**, such as help.x.com.

Posts embedded in other sites don't change.

## Permissions and privacy

The extension asks for access to the six hosts that it redirects, and nothing
else. It doesn't collect or store any data.

xnotme.com receives the address of every page that the extension redirects. It
then forwards you to a public instance of Nitter, an alternative front end for
X. Different people run those instances, so some might be slow or unavailable.

## How it works

| File | Purpose |
| --- | --- |
| `rules.json` | Redirects a page before the browser sends a request to X. Uses separate rules without regex alternation (`|`) so both Safari's WebKit engine and Chrome compile them. |
| `redirect.js` | Redirects a page that a service worker answers, when the browser skips `rules.json`. X doesn't answer pages this way as of December 2026, so this script is a safety net. |
| `scripts/build-safari.sh` | Generates an unsigned macOS Safari Web Extension Xcode project and builds `build/safari/XNotMe Redirect.app`. |
| `icons/icon.svg` | The source for the 32, 48, and 128 pixel icons. |
| `icons/icon-small.svg` | The source for the 16 pixel icon. |

Both `rules.json` and `redirect.js` list the pages that stay on X. If you change
one list, change the other.

## License

This project is available under the [MIT License](LICENSE).
