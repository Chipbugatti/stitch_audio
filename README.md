# Stitch Audio

A simple bash script for stitching OGG audio files together with Opus compression. Perfect for combining multiple audio recordings into a single, compressed file.

## Features

- Extract and process audio files from zip archives
- Mix multiple OGG files using SoX
- Compress output to Opus format for smaller file sizes (90MB → ~15MB)
- Real-time progress tracking with ETA
- Automatic cleanup of temporary files
- Optimized for speech content with 64kbps encoding

## Requirements

- `sox` - Audio processing
- `unzip` - Archive extraction
- `opus-tools` - Opus encoding

### Installation on Termux
```bash
pkg install sox unzip opus-tools
```

## Usage

### Process a zip file
```bash
./stitch_audio.sh meeting.zip
```

### Process local OGG files
```bash
./stitch_audio.sh
```

### Custom output directory
```bash
./stitch_audio.sh meeting.zip --output /storage/audio
./stitch_audio.sh --output ~/audio
```

### Help
```bash
./stitch_audio.sh --help
```

## How it works

1. **Extract**: Unzips archive if provided
2. **Mix**: Combines all OGG tracks using SoX with progress tracking
3. **Compress**: Converts to Opus format (22kHz mono, 64kbps for speech)
4. **Cleanup**: Removes intermediate files
5. **Output**: Single compressed .opus file

## Output

The script creates a timestamped directory containing the final compressed audio file:
- Format: `meeting_YYYYMMDD_HHMMSS/`
- Contains: `meeting_mixed_YYYYMMDD_HHMMSS.opus`

## License

MIT License