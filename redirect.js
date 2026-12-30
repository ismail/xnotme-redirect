// Safety net for rules.json when a browser skips declarativeNetRequest rules
// (for example, when a site's service worker answers the page load). X's worker
// did not do that as of December 2026, but this script catches those loads if it
// starts to. Keep the paths in step with the allow rules in rules.json.
const KEEP_ON_X = /^\/(login|logout|account|settings|oauth|i\/oauth2|i\/flow|i\/jf\/onboarding)(\/|$)/i;

if (!KEEP_ON_X.test(location.pathname)) {
  location.replace(
    "https://xnotme.com" + location.pathname + location.search + location.hash,
  );
}
