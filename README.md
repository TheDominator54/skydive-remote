# Skydive Remote

Talk to ChatGPT Skydive on your Mac from an iPhone and watch the Mac’s screen live. The iPhone app is called **Call Mac**. **Skydive Remote** runs in the Mac menu bar.

**Early access · Build from source** · [Installation](#install) · [Test status](#status) · [Security](SECURITY.md)

This is an independent community fork of [Skydive Remote](https://github.com/honzasanford-vangst/skydive-remote). It has no affiliation with OpenAI or Apple.

<p align="center">
  <img src="docs/images/iphone-pairing.png" height="360" alt="Call Mac on iPhone showing the Add Mac button">
  &nbsp;&nbsp;
  <img src="docs/images/mac-setup.png" height="360" alt="Skydive Remote on macOS showing permission checks and Phone Mic diagnostics">
</p>

At home, calls go directly over your local network. For access away from home, you can [host your own relay](docs/AWAY-FROM-HOME.md). The apps encrypt audio and video end to end.

> **Before pairing**
>
> A paired phone can see your screen, hear system audio and direct Skydive using your Mac’s permissions. Keep the QR code and manual code private. By default, a call closes any existing Skydive session and starts a fresh one. Change this in **Settings → General**.

## How it works

```
 iPhone app (PhoneCall)                         Mac
 ──────────────────────                         ───────────────────────────────────────────────
 microphone ──── encrypted audio ───────────▶  Skydive Remote ──▶ "Phone Mic" ──▶ Skydive
 screen view ◀── encrypted H.264 video ─────── Skydive Remote ◀── screen capture
 speaker ◀────── encrypted audio ───────────── Skydive Remote ◀── all of the Mac's sound
```

The Mac app routes your voice through a virtual microphone called Phone Mic. It can open Skydive and select **Session → Start Voice** using Accessibility.

## Requirements

- A Mac with **macOS 15 or later** and **Xcode** installed, with ChatGPT (Skydive) on it.
- An **iPhone with iOS 18 or later**, with
  [Developer Mode](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device)
  on.
- An **Apple Account signed in to Xcode** (Xcode > Settings > Accounts). The iPhone app is
  installed from source, so it must be signed with your own team. A paid Apple Developer
  membership keeps the app installed for a year; a free account works for 7 days at a time.
- Both devices on the **same network**, or [your own relay](docs/AWAY-FROM-HOME.md) for calls from
  elsewhere.

## Install

```bash
git clone https://github.com/TheDominator54/skydive-remote.git
cd skydive-remote
make install-mac      # Phone Mic audio device + the Mac helper (asks for your admin password)
make install-iphone   # builds and installs the iPhone app on your connected iPhone
```

The Mac installer adds a system-wide audio driver and restarts Core Audio when the driver changes. This briefly interrupts sound. The iPhone installer uses your own Apple development team. See the [installation guide](docs/INSTALL.md) for signing and manual setup.

Look for the waveform in the Mac menu bar. To launch automatically, choose **Settings → General → Start at Login**.

## First call

1. Choose **Skydive Remote > Settings > Mac Setup** on the Mac. **Test Phone Mic** sends a short tone into Phone Mic.
   Check screen recording, Accessibility and Skydive here. Relay status is in General.
2. Choose **Show Pairing QR Code…**. On the iPhone, open **Call Mac > Add Mac > Scan pairing QR code**,
   scan the Mac's code and tap **Save**. Keep this code private. Closing the window hides the code,
   and **Revoke Pairing** invalidates it.
   - Without a camera, choose a nearby Mac and paste its code from **Settings > General > Copy Pairing Code**.
     You can also enter a local address and port (default 47900). Prefer the Mac's `.local` name so
     address changes don't interrupt pairing. Bonjour availability only indicates local discovery.
   - Tap the computer name to switch Macs or add another. The gear opens settings for the selected
     Mac, including relay setup and **Forget this Mac**.
3. Tap **Call Mac**. Allow microphone and local network access on iPhone. On first use, allow
   **Screen & System Audio Recording** on the Mac, choose **Quit & Reopen**, then call again.
   - The helper switches the Mac's input to **Phone Mic** for the call and restores it afterwards.
   - Skydive opens fresh with voice on. **If it’s already open, it’s quit first**, which can end the
     current conversation. Turn off **Settings > General > Open and Close Skydive with Calls** to use the existing session.
4. Tap the video for controls. Pinch to zoom, drag to pan and double-tap to fit. The microphone
   button stops sending your voice and the meter shows input level. Controls hide after five seconds
   unless VoiceOver is on. Use **Picture in Picture** on supported devices to watch from another app.
   A Live Activity shows duration and status when enabled. The **Call my Mac** shortcut calls the
   selected Mac. Try “Siri, start Call Mac”.
5. Hang up to close a managed Skydive session. Drops end calls by default. **Reconnect dropped calls**
   in iPhone settings applies to all Macs. With it enabled, Skydive can keep working for up to 15 seconds
   after the helper detects a drop. Media stops during the wait. **End Session** stops retries immediately.
   An unreachable Mac cleans up when its own timer expires. Locking the Mac ends an active session.

Choose **Skydive Remote > Share on Next Call** to select a display or limit capture to Skydive on that display.
Skydive-only mode shows no desktop if Skydive is unavailable. Changes take effect on the next new call.
Video quality adapts to expensive network paths and congestion. A weak connection indicator appears when
backlogged video forces a bitrate reduction.

To choose the input yourself, turn off **Settings > General > Switch Input During Calls** and select Phone Mic in
System Settings > Sound > Input before a call. If the Mac's input changes during a call, for example
because you connect AirPods, the helper leaves it alone: Skydive stops hearing the phone until you
select Phone Mic again.

## Calling a locked Mac

With both apps updated, a paired call waits up to two minutes
for your desktop to unlock. The Mac holds off on screen capture, Phone Mic, and
Skydive. If the Mac locks during an active call, the helper ends the call.

If you use Sill, pair it with your Mac before you leave. Tap **Open Sill**, select your Mac,
unlock it in Sill, then switch back to Call Mac. If Sill shows a pairing-link
warning, dismiss it and select the saved Mac. You can also open Sill manually.
Call Mac never sends your address, pairing key, or password to Sill.

The phone reconnects automatically on return within the original time limit.
If you unlock locally while Call Mac is in front, the same connection resumes.
A sleeping or offline Mac must first be made reachable. A switched-out user
session or a Mac waiting for its first login may require local access.

## Permissions

| Permission | Why | When |
|---|---|---|
| Admin password | Installs the Phone Mic audio device | `make install-mac` |
| Keychain | Stores the pairing key; signing uses your certificate | First launch and install |
| Screen & System Audio Recording | Shows the Mac's screen on the phone | First call |
| Accessibility *(optional)* | Opens Skydive with voice on when you call | Only if you want that |
| Camera (iPhone, optional) | Scan a pairing code | QR setup |
| Microphone (iPhone) | Sends your voice to the Mac | First call |
| Local Network (iPhone) | Connects to your Mac | First call |

The helper opens `~/.codex/skydive/Skydive.app` directly and checks **Session → Start Voice**. The
phone can't press anything on the Mac. The helper never records the Mac's microphone.

## Status

This preview is for people comfortable building from source. The table records earlier testing on one Mac and one iPhone. The latest build still needs [physical-device verification](docs/RELEASE.md), including pairing revocation, reconnect and login startup.

| Check | Result |
|---|---|
| Your voice reaches Skydive through Phone Mic, and Skydive acts on a request | Passed |
| Live video of the Mac on the iPhone | Passed |
| Calling into a Skydive session that's already running | Passed |
| Phone Mic keeps working when you change the Mac's input mid-call | Passed |
| The Mac's input switches for a call and back afterwards | Passed |
| Skydive opens with voice on when a call starts, and quits when it ends | Passed |
| Revoke pairing and dropped network | Not yet tested |
| Calls through your own relay | Passed |
| Calls over cellular | Not yet tested |

## Uninstall

```bash
make uninstall-mac                 # removes the Mac helper and Phone Mic; keeps your pairing
scripts/uninstall-mac.sh --all     # also deletes the pairing key, relay token and settings, and resets permissions
```

On the iPhone, delete the **Call Mac** app.

## Documentation

- [docs/INSTALL.md](docs/INSTALL.md): installation options, manual steps, updating, uninstalling.
- [docs/AWAY-FROM-HOME.md](docs/AWAY-FROM-HOME.md): hosting a relay and calling from anywhere.
- [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md): no video, no voice, repeated prompts.
- [SECURITY.md](SECURITY.md): how pairing and encryption work, and what the helper can and can't do.
- [docs/DESIGN.md](docs/DESIGN.md): how the parts fit together, and known limits.

## Development

```bash
make test        # Swift unit tests (CallCore, HostPolicy) and the Phone Mic driver tests
make test-relay  # install relay dependencies and run Node tests (Node.js 22.18+)
node Relay/test/with-local-relay.mjs  # run make test with a temporary loopback relay
make helper      # build the Mac helper into .build/Skydive Remote.app without installing
make driver      # build the Phone Mic driver into .build/driver without installing
```

| Path | What |
|---|---|
| `Sources/CallCore` | Shared protocol: framing, pairing, encryption, audio packets, jitter buffer |
| `Sources/HostPolicy` | Testable Mac-side rules: address checks, key routing, audio recovery, input switching, starting Skydive |
| `Sources/MacHost` | The Mac helper: screen capture, video, calls, Phone Mic output, Skydive's keys |
| `iOS/PhoneCall` | The iPhone app (SwiftUI) |
| `Driver/PhoneMic` | The Phone Mic loopback audio device (Core Audio plug-in) |
| `Relay` | The optional relay for calls from away (Node.js) |
| `scripts/` | Build, sign and install scripts |
| `Tests/` | Unit tests |

## FAQ

**Can I use ChatGPT Skydive from my iPhone?**
Skydive runs on the Mac and has no official iPhone remote or API. Skydive Remote gives you one: your
voice goes to Skydive through a virtual microphone, and you watch the Mac's screen on the phone.

**Does it need a server, an account or a subscription?**
Not at home: the iPhone connects directly to your Mac. Calling from elsewhere needs a small relay that
you host yourself. Either way you need your own ChatGPT plan with Skydive, and an Apple Account to install the iPhone app from source.

**Does it work away from home?**
Yes, through a relay you host. See [docs/AWAY-FROM-HOME.md](docs/AWAY-FROM-HOME.md).

**Does Skydive reply out loud on the phone?**
Skydive's replies appear on screen, which you see in the live video.

## Reporting problems

Use [private vulnerability reporting](https://github.com/TheDominator54/skydive-remote/security/advisories/new) for security concerns. Leave pairing codes, relay tokens and private screen content out of bug reports.

## License

[MIT](LICENSE). Free to use, change and share, with no warranty.
