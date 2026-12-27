# Early access release checks

Build both apps from the same commit. Record the commit, OS versions and results before tagging a release. Keep device names, pairing codes, QR images and relay credentials out of test reports.

## Automated checks

[Build and test](../.github/workflows/ci.yml) runs on pushes to main and on pull requests. It runs the Node relay tests, Swift suites, an end-to-end test against a temporary loopback relay, and both Phone Mic driver tests. It packages the Mac app and builds the iPhone app and widget without signing. It does not install a driver or change login settings.

## Physical devices

These checks are pending for the current preview. Use a dedicated test pairing and a Mac with no sensitive windows or active Skydive work. Revoking a pairing disconnects all phones that used it.

- [ ] Install both apps. Verify that the Mac shows a waveform and only one copy of Skydive Remote is running. Check permissions under **Settings → Mac Setup**.
- [ ] Pair by scanning the QR code. Make a local call, verify audio and video, then hang up. Check that the previous audio input returns.
- [ ] During a test call, choose **Settings → General → Revoke Pairing**. Confirm that the call ends. Restart the Mac app, verify that the saved phone profile cannot call, then pair again with the new QR code.
- [ ] With **Reconnect dropped calls** off, briefly disconnect the phone from the network. Confirm that the session ends. With it on, reconnect within 15 seconds of drop detection and verify that the same session resumes. Repeat beyond the timeout and verify that the session ends.
- [ ] Call a locked Mac. Verify that audio and video stay off until unlock. Lock it during an active call and confirm that the call ends.
- [ ] Enable **Start at Login**, approve it if prompted, and sign out and back in. Verify a single menu item and no settings window. Disable it and repeat. Restore the original preference.
- [ ] Call through a private relay over cellular with Wi-Fi off. Check audio, screen sharing and hang-up from both ends.
