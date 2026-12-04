# YTNext 2.0 source validation

| Revision | Automated evidence |
| --- | --- |
| [78327a0](https://github.com/Alzm10/YTNext/commit/78327a044ba4d1e9ab23a54c2baa3642c101c7bf) | [Run 47439513426](https://github.com/Alzm10/YTNext/actions/runs/47439513426) passed portable and supply-chain checks, candidate and baseline Apple SDK compilation and linking, pinned Theos, owned packaging, native fixtures and Apple Clang static analysis. This revision includes caption evidence, the shared local timer, chapter boundaries, the compatible profile rule editor and Subtitle Studio. |
| [d359219](https://github.com/Alzm10/YTNext/commit/d3592195c43f758313b3d56a0204f989db07186e) | [Run 47440127055](https://github.com/Alzm10/YTNext/actions/runs/47440127055) passed the same source checks, adding the Local Gesture Studio Foundation fixture. |
| [3a5a0db](https://github.com/Alzm10/YTNext/commit/3a5a0dbc55bc83f39f34ea6bc8130414b6c60bc4) | [Run 47440785472](https://github.com/Alzm10/YTNext/actions/runs/47440785472) passed the source workflow, including the profile and Home filter fixtures for favorites and temporary topic muting. |
| [975c3c3](https://github.com/Alzm10/YTNext/commit/975c3c3110cf0be0da144bab8ff31ae6e7c9966b) | [Run 47441345396](https://github.com/Alzm10/YTNext/actions/runs/47441345396) passed source validation for the local remote-command change. Lock-screen scrub and queue sequencing still need real MediaPlayer callbacks. |
| [6b15036](https://github.com/Alzm10/YTNext/commit/6b15036821930266f8be5c447e87bd6e9e871f41) | [Run 47441448537](https://github.com/Alzm10/YTNext/actions/runs/47441448537) passed the source workflow and analyzed 15 translation units. A nullability warning on unsuccessful profile file reads prompted an explicit parser guard. |

Linux source verification ran 22 Python cases with 20 passes and two Apple-only packaging skips. The startup state, A–B range and local content C/C++ fixtures passed both ordinary and AddressSanitizer/UndefinedBehaviorSanitizer runs. Leak detection was disabled in the sanitizer run. Documentation checks included English fallback strings, dependency locks, tracked-artifact policy and provenance.

The Apple checks compile and link and use owned fixtures. Gesture arbitration, playback, SideStore continuity, recovery and comparative performance require on-device acceptance. FFmpeg rebuilding is opt-in and has a separate qualification record in the earlier validation history.

On hardware, command the local player from Control Center, lock screen and an audio accessory. Queue two rapid track advances, then scrub and switch items before a pending command runs. Confirm stale scrub commands leave the replacement item alone. Stop and restart local playback while a sleep timer is active, and verify the host's own controls resume after local playback stops.
