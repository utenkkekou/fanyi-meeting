# FanyiMeeting | macOS Translation Assistant

A Swift menu-bar and floating-window prototype for streaming transcription and translation during meetings. The architecture separates system-audio capture, streaming ASR, translation, optional language-model refinement, and outgoing text-to-speech. Real provider credentials are user-configured.

## Build

Requires macOS 14.2 or later and Xcode / Swift 6.

```bash
swift build
```

This is a source prototype, not a validated conferencing product. Provider and virtual-audio integration may require configuration and has not been end-to-end verified on this release. Use audio capture and translated voice only with participants' informed permission and in accordance with meeting rules. No recordings, credentials or private data are included.

Local build verification (2026-12-29): `swift build` completed successfully, with concurrency warnings. No microphone, conference, or provider integration test was run.
