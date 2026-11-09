# AdMob integration

- Android app ID: `ca-app-pub-2338508943945024~5855675830`.
- Release interstitial unit: `ca-app-pub-2338508943945024/2052162190`.
- Debug/profile builds use Google's Android test interstitial unit.
- The previously supplied banner unit is not used.

After administrator verification, opening history or monthly history from the
camera enters `AttendanceAdGate`. The camera is already paused. There are no
ads on recognition, check-in/check-out, refresh, or navigation from history to
monthly details. Only Android requests ads; iOS needs its own AdMob IDs.

Consent is refreshed on entry. Required consent forms are shown before ad
requests, with a privacy-options entry point when required by UMP. Configure
applicable messages in the AdMob Privacy & messaging console before release.
An ad is requested only when UMP permits it. Network preparation times out after
four seconds (time spent answering a consent form is excluded). Failures reveal
history; late callbacks cannot show an ad after the entry gate closes or its
route is left. Production delivery still depends on AdMob account/app readiness.

Device verification: open history and monthly history, close the test ad, then
verify camera recognition resumes only after leaving history. Also check offline
entry, back navigation during loading, and background/foreground transitions.
Never use live ads for interactive development testing.

References:
- https://developers.google.com/admob/flutter/interstitial
- https://developers.google.com/admob/flutter/privacy
