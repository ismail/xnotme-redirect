// Safety net for rules.json, which Chrome skips when a site's service worker
// answers the page load. X's worker did not do that as of December 2026, but
// this script catches those loads if it starts to. Keep the paths in step with
// rule 2 in rules.json.
const KEEP_ON_X = /^\/(login|logout|account|settings|oauth|i\/oauth2|i\/flow|i\/jf\/onboarding)(\/|$)/;

if (!KEEP_ON_X.test(location.pathname)) {
  location.replace(
    "https://xnotme.com" + location.pathname + location.search + location.hash,
  );
}
