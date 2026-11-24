# AdMob integration

- Android app ID: `ca-app-pub-2338508943945024~5855675830`.
- Release interstitial unit: `ca-app-pub-2338508943945024/2052162190`.
- Debug/profile builds use Google's Android test interstitial unit.
- Release banner unit: `ca-app-pub-2338508943945024/8262347325`.
- Debug/profile banners use Google's Android test banner unit.

Opening history or monthly history pauses the camera and enters
`AttendanceAdGate`: interstitial first, then administrator PIN, then history.
Cancelling PIN returns to the camera without mounting history.
The face-recognition attendance screen displays a bottom banner; history screens
do not contain banners. The banner refreshes consent before its first request.
Failed banner requests retry after 30, 60, then at most every 120 seconds while
the camera route is active. Backgrounding cancels the retry timer; returning to
the foreground retries an absent banner. Pending and successful requests are
not duplicated. Successful banners keep AdMob's configured refresh behavior.
Switching from settings to either report, switching between the two reports,
or revisiting a report starts a new interstitial gate in AdminWorkspace.
The camera route marks only its first ad attempt as already handled to avoid showing
the same entry's ad twice. Refreshing or filtering within a report is not a new entry.
Only Android requests ads; iOS needs its own AdMob IDs.

Consent is refreshed on entry. Required consent forms are shown before ad
requests, with a privacy-options entry point when required by UMP. Configure
applicable messages in the AdMob Privacy & messaging console before release.
An ad is requested only when UMP permits it. Each entry has at most two attempts:
the first failure automatically reloads, and the second failure continues to
administrator access. Consent unavailability, timeout, loading failure and display
failure count as failed attempts. Network preparation times out after 15 seconds
per attempt (up to 30 seconds for two timeouts, excluding time answering consent
forms and ad notices). A loaded interstitial has a notice with a single watch-ad action.
Ads that display normally must close before access begins;
the deadline does not interrupt a displayed ad. Late callbacks cannot show an ad
after the gate has completed. PIN verification is still required where applicable,
and background completion defers retry or PIN until the app resumes. Duplicate or
stale failure callbacks do not count as another attempt. Existing administrator session
protection continues to apply. Production delivery still depends on AdMob account/app readiness.

Device verification: open history and monthly history, close the test ad, then
verify camera recognition resumes only after leaving history. Also check offline
entry (must retry once, then continue to administrator access), settings-to-report navigation in both directions,
report-to-report navigation in both directions, back navigation during loading,
and background/foreground transitions.
Never use live ads for interactive development testing.

Tests simulate SDK callbacks; live Android ad delivery must be checked separately.
2026-11-24: 32 targeted retry/logging/navigation/PIN/localization tests passed;
Flutter analysis reported no issues. This change has not been installed on a device.

Ad diagnostics are emitted to logcat with `[AttendanceAds]` and saved locally under
the application support directory in `diagnostics/attendance_ads.jsonl`.
Rotation retains `attendance_ads.previous.jsonl`; each file is limited to 256 KiB.
Entries include UTC time, screen, entry ID, attempt (1 or 2), stage and retry/access
decision. SDK errors include domain, code, message and, when available, response ID
and mediation adapter. Employee data, face data, PIN values and response extras
are excluded. Logs are not uploaded or included in attendance exports. Log storage
failure does not block advertising or PIN verification.

When ads differ between devices, first compare installed build mode (test versus
release ads), network, ad-filtering apps and private DNS configuration. A load
failure alone does not establish ad blocking; inspect SDK error details and compare
the affected device with filtering temporarily disabled or an app exception enabled.

References:
- https://developers.google.com/admob/flutter/interstitial
- https://developers.google.com/admob/flutter/privacy
- https://developers.google.com/admob/flutter/banner
