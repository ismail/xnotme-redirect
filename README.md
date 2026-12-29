# XNotMe Redirect

<img src="icons/icon-128.png" width="128" height="128" alt="A blue letter X with its arms up, wearing fake-nose glasses and a moustache">

A Chrome extension that opens x.com and twitter.com links on
[xnotme.com](https://xnotme.com), so you can read public posts without logging
in.

For example, `https://x.com/jack/status/20` opens as
`https://xnotme.com/jack/status/20`.

## Install the extension

The extension isn't in the Chrome Web Store, so you load it from a local copy:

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
| `rules.json` | Redirects a page before Chrome sends a request to X. |
| `redirect.js` | Redirects a page that a service worker answers, because Chrome doesn't apply `rules.json` to it. X doesn't answer pages this way as of December 2026, so this script is a safety net. |
| `icons/icon.svg` | The source for the 32, 48, and 128 pixel icons. |
| `icons/icon-small.svg` | The source for the 16 pixel icon. |

Both `rules.json` and `redirect.js` list the pages that stay on X. If you change
one list, change the other.

## License

This project is available under the [MIT License](LICENSE).
