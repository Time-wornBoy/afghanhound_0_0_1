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
Refreshing
or navigating from history to monthly details does not show another interstitial.
Only Android requests ads; iOS needs its own AdMob IDs.

Consent is refreshed on entry. Required consent forms are shown before ad
requests, with a privacy-options entry point when required by UMP. Configure
applicable messages in the AdMob Privacy & messaging console before release.
An ad is requested only when UMP permits it. Network preparation times out after
15 seconds (time spent answering a consent form is excluded). A loaded
interstitial has a notice with a single watch-ad action. Ad failures proceed
to PIN verification; late callbacks cannot show an ad after the entry gate closes or its
route is left. Production delivery still depends on AdMob account/app readiness.

Device verification: open history and monthly history, close the test ad, then
verify camera recognition resumes only after leaving history. Also check offline
entry, back navigation during loading, and background/foreground transitions.
Never use live ads for interactive development testing.

References:
- https://developers.google.com/admob/flutter/interstitial
- https://developers.google.com/admob/flutter/privacy
- https://developers.google.com/admob/flutter/banner
