# Dingbat

*Formerly Ding Detective.*

A floating desktop widget + menu bar item that tells you which app (or website) just made that sound, keeps a catalogue of every ding, and links you straight back to the source.

## How it knows

| Source | What it catches | Permission |
| --- | --- | --- |
| CoreAudio process list | Apps playing their own sounds (Slack, Chrome tabs, Messages…) | none |
| Per-app audio taps | Real sound onsets, ignoring silent streams; filters out music/video/calls (>5 s) | System Audio Recording |
| Non-app audio tap | Sounds macOS plays for notification banners and alerts | System Audio Recording |
| Notification database | Which app/site sent it and what it said; matched to the sound by time | Full Disk Access |

Clicking a ding opens the exact Slack message or Messages conversation, or searches Superhuman or Gmail (in a browser) for the email's subject. With several Gmail accounts, the search runs in the first one. Anything else opens the app, or the sending site in the browser that showed it. Hover a row to open notification settings for that app or stop tracking it.

## Needs you

Notifications from the last 24 hours are sorted into Now, Later, or not needed. Longer messages get a one-line version of what they ask of you; if that line contains a date, number or name that isn't in the message, it's dropped and you see the original. Simple rules catch the obvious ones and Apple's on-device model handles the rest, so nothing leaves the Mac. The model needs macOS 26 with Apple Intelligence on; without it only the rules run and everything else lands under Later.

It leans toward flagging too much. Use the arrow and x buttons on a row (or the flag in the Feed) to correct it; recent corrections are used as examples for similar notifications. Sounds with no text, like most Chrome tab sounds, can't be sorted.

## Build

```bash
./build.sh
open "build/Dingbat.app"
```

Needs only the Xcode Command Line Tools. Grant **System Audio Recording** (prompted on launch) and **Full Disk Access** (add the app manually) in System Settings → Privacy & Security.

The app is ad-hoc signed. If a rebuild ever causes the permissions to stop working, reset them and grant again:

```bash
tccutil reset AudioCapture com.cheapassjimmy.dingdetective
tccutil reset SystemPolicyAllFiles com.cheapassjimmy.dingdetective
```

### Updating from Ding Detective

Quit Ding Detective first, then build and open Dingbat. Your history, settings and permissions carry over (the app keeps its old bundle ID for that reason). If you had Launch at Login on, check it's still ticked.

## Files

- Data: `~/Library/Application Support/Dingbat/dings.json`
- Debug log: `~/Library/Logs/Dingbat.log`
- Right-click the menu bar bat for: float vs. sit-on-desktop, ignored apps, launch at login, clear history.
