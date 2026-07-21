# Original sound provenance

All 21 WAV files in Scrollable/Resources/Sounds are original, deterministic
assets generated for Scrollable by Tools/GenerateSounds.swift on July 21, 2026.
They do not sample, transform, or depend on the archived WAV, Snick, macOS
system sounds, or third-party recordings.

The generator combines elementary oscillators, seeded pseudo-random noise,
short envelopes, and per-preset filtering choices. Each of the seven presets
has three controlled pitch/noise variations. Output is mono, 48 kHz, 16-bit
PCM, 36–58 ms long, peak-limited to 0.75, and RMS-matched to a conservative
target. The generator source is the canonical editable form and may be rerun:

    DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
      xcrun swift Tools/GenerateSounds.swift Scrollable/Resources/Sounds

The generated assets are distributed under the same terms as Scrollable.
