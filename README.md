# Sunam Fatak Live 1.0

A mobile-first installable web app and shared Node.js backend for reported road-level crossing positions. **No official live gate data source is connected.** All actual crossings default to unknown. The demo is separate and uses fictional labels. This is not a railway safety or signalling system; always obey physical barriers and signs.

## Run locally

Node.js 20+ required. `npm install` is required for web push, but the core server can run without packages if VAPID is not configured.

```sh
export OPERATOR_TOKEN="$(node -e 'console.log(require("crypto").randomBytes(32).toString("hex"))')"
echo "$OPERATOR_TOKEN" # save privately for authorized operator use
npm install
npm start
```

Open http://localhost:3000. The public status view is read-only; use Operator / setup with the token to verify/add crossings and publish recent physical observations. The two candidate names are based on public road references, not a verified active crossing inventory. To verify one, enter its exact name in Add crossing and check the local verification box. Do not add an underpass as a level crossing. The public app shows a fresh report for at most 90 seconds. If the network fails, it shows unknown immediately. For consistent continuous service an authorized observer/device must send a fresh observation at least every 30 seconds. No train timetable can confirm an open gate.

## Deploy and enable notifications

Deploy this Node service behind HTTPS with persistent storage mounted at `DATA_DIR` (for instance `/var/data/fatak`). Set a strong unique `OPERATOR_TOKEN` as a secret. For push, run `npm run push:keys` once and set the returned values as `VAPID_PUBLIC_KEY` and `VAPID_PRIVATE_KEY` plus a real contact URI in `VAPID_SUBJECT` (e.g. mailto:your-address). Never expose private keys or token. Run `npm start` and retain keys between deployments. On iPhone open in Safari, Share > Add to Home Screen, then launch the installed app, star verified crossings and enable alerts. On Android use a supported browser. No Apple developer membership is needed for web push. The app is not a native IPA. Test delivery on real devices and confirm the authorized source before public launch. Push is best effort and may be delayed; stale push messages display an expiry warning instead of the old signal. Public deployment should add reverse-proxy rate limiting, monitoring, operator/device-specific credentials, backups, privacy notice and source validation. The current backend is a single-process starter with JSON persistence; do not scale replicas against the same file.

## Authorized camera/IoT connector

The backend accepts observations from a future permitted camera/device integration. No camera classifier, railway API or automated prediction engine is included. Do not attach anything to railway infrastructure without written authorization. Keep camera processing limited to gate position, not people or vehicles. Use unknown when occluded, moving, or confidence is inadequate. Integrate only after testing and validating correct gate identification. Send UTC ISO timestamps; out-of-order and stale inputs are rejected. Example (replace ID with one returned by GET /api/status after local verification):

```sh
curl -X POST https://YOUR-HOST/api/report \
  -H "Authorization: Bearer $OPERATOR_TOKEN" \
  -H 'Content-Type: application/json' \
  -d "{\"id\":\"scooter-market\",\"status\":\"unknown\",\"observedAt\":\"$(date -u +%Y-%m-%dT%H:%M:%SZ)\"}"
```

## References
- Scooter Market crossing mentioned in 2021 tender: https://www.tenderdetail.com/Indian-Tenders/TenderNotice/29945467/2dc477bc17a932c9c2f78c918782d25b
- College Road crossing road reference: https://indiapropertyregister.com/city/punjab/sunam-udham-singh-wala
- Bus stand underbridge was reported inaugurated in March 2026 amid railway safety objections; no present status assumed: https://www.hindustantimes.com/cities/chandigarh-news/aman-arora-opens-sunam-rub-before-clearance-railways-objects-101773943106422.html
- Official train information: https://enquiry.indianrail.gov.in/ntes/
