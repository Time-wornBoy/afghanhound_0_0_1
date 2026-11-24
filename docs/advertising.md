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
The camera route marks only its first entry as already gated to avoid showing
the same entry's ad twice. Refreshing or filtering within a report is not a new entry.
Only Android requests ads; iOS needs its own AdMob IDs.

Consent is refreshed on entry. Required consent forms are shown before ad
requests, with a privacy-options entry point when required by UMP. Configure
applicable messages in the AdMob Privacy & messaging console before release.
An ad is requested only when UMP permits it. Network preparation times out after
15 seconds (time spent answering a consent form is excluded). A loaded
interstitial has a notice with a single watch-ad action. Records remain locked
on consent unavailability, timeout, loading failure or display failure; the user
can retry or return using back navigation. Only an ad that emitted both displayed
and dismissed callbacks completes the gate. Retry attempts have separate IDs so
late callbacks cannot complete a later attempt. Existing administrator session
protection continues to apply. Production delivery still depends on AdMob account/app readiness.

Device verification: open history and monthly history, close the test ad, then
verify camera recognition resumes only after leaving history. Also check offline
entry (must stay locked), settings-to-report navigation in both directions,
report-to-report navigation in both directions, back navigation during loading,
and background/foreground transitions.
Never use live ads for interactive development testing.

2026-11-24: 27 targeted navigation/ad/PIN/localization tests passed. Tests simulate
SDK callbacks; live Android ad delivery has not been rechecked for this change.

References:
- https://developers.google.com/admob/flutter/interstitial
- https://developers.google.com/admob/flutter/privacy
- https://developers.google.com/admob/flutter/banner
