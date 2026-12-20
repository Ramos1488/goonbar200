GoonBar200

<p align="center">
  <img src="assets/logo.png" alt="GoonBar200 Logo" width="140">
</p><h1 align="center">GoonBar200</h1><p align="center">
  <strong>Your music. Your chaos. Your vibe.</strong>
</p><p align="center">
  A modern music player for Android and Windows.
</p><p align="center">
  ![Platform](https://img.shields.io/badge/Platform-Android%20%7C%20Windows-8B5CF6)
  ![Flutter](https://img.shields.io/badge/Flutter-Framework-02569B?logo=flutter)
  ![Status](https://img.shields.io/badge/Status-Development-orange)
  ![License](https://img.shields.io/badge/License-Apache--2.0-blue)
</p>---

About

GoonBar200 is a modern, minimalist music player with a dark aesthetic, local music library, playlists and Discord Rich Presence integration.

Designed for people who want a simple music experience without unnecessary distractions.

Features

- Import local audio files.
- Manage your personal music library.
- Play, pause and skip tracks.
- Shuffle playback.
- Repeat playback.
- Search your music.
- Edit track metadata.
- Create and manage playlists.
- Random messages and memes.
- Dark interface with purple accents.
- Responsive interface.
- Planned Discord Rich Presence integration.

Supported Platforms

Platform| Support
Android| In development
Windows| In development

Supported Audio Formats

- MP3
- WAV
- FLAC
- OGG
- M4A
- AAC

Tech Stack

- Flutter — UI framework
- Dart — Programming language
- just_audio — Audio playback
- file_picker — Local file importing
- shared_preferences — Local data storage
- GitHub Actions — Automated builds

Getting Started

Requirements

- Flutter SDK
- Dart SDK
- Android Studio or VS Code
- Git

Installation

Clone the repository:

git clone https://github.com/Ramos1488/goonbar200.git
cd goonbar200

Install dependencies:

flutter pub get

Run on Android:

flutter run

Run on Windows:

flutter run -d windows

Building

Android APK

flutter build apk --release

Windows

flutter build windows --release

Discord Rich Presence

The planned Discord integration will display:

- Listening to GoonBar200
- Current track title
- Artist name
- Playback progress
- Album artwork

Windows Rich Presence requires a Discord Application ID and native RPC integration.

Project Structure

GoonBar200/
├── .github/
│   └── workflows/
│       ├── android.yml
│       └── windows.yml
├── lib/
│   └── main.dart
├── analysis_options.yaml
├── pubspec.yaml
├── LICENSE
└── README.md

Roadmap

- [x] Initial Flutter project
- [x] Basic music player interface
- [x] Local audio importing
- [x] Playback controls
- [x] Music search
- [x] Playlist basics
- [x] Metadata editing
- [x] GitHub Actions workflow files
- [ ] Complete Discord Rich Presence
- [ ] Improved playlist management
- [ ] Equalizer
- [ ] Lyrics support
- [ ] More customization options
- [ ] Stable Android and Windows releases

Contributing

Contributions, ideas and bug reports are welcome.

Feel free to open an issue or submit a pull request.

License

GoonBar200 is licensed under the Apache License 2.0.

See the "LICENSE" (LICENSE) file for details.

---

<p align="center">
  Made with chaos and music.
</p><p align="center">
  <strong>GoonBar200 © 2026</strong>
</p>
