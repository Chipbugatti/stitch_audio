#!/bin/bash

# Simple OGG Audio Stitching with Opus Compression
# SoX for mixing + Opus for compression = small files

echo "Termux setup: pkg install sox unzip opus-tools"
echo "Simple: Mix with SoX → Compress to Opus → One small file!"
echo ""

set -e  # Exit on any error

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Function to print colored output
print_status() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Check if SoX is installed
check_sox() {
    if ! command -v sox &> /dev/null; then
        print_error "SoX is not installed. Install with: pkg install sox"
        exit 1
    fi
}

# Check if unzip is available
check_unzip() {
    if ! command -v unzip &> /dev/null; then
        print_error "unzip is not installed. Install with: pkg install unzip"
        exit 1
    fi
}

# Check if opus-tools is installed
check_opus() {
    if ! command -v opusenc &> /dev/null; then
        print_error "opus-tools is not installed. Install with: pkg install opus-tools"
        exit 1
    fi
}

# Function to extract zip file
extract_zip() {
    local zip_file="$1"
    local extract_dir="$2"
    
    if [[ ! -f "$zip_file" ]]; then
        print_error "Zip file not found: $zip_file"
        exit 1
    fi
    
    local zip_size=$(du -h "$zip_file" | cut -f1)
    print_status "Extracting: $zip_file ($zip_size)"
    mkdir -p "$extract_dir"
    
    if unzip -q "$zip_file" -d "$extract_dir"; then
        print_success "Zip file extracted"
    else
        print_error "Failed to extract zip file"
        exit 1
    fi
}

# Function to create mixed output using SoX with proper ETA
create_mixed_output() {
    local output_file="$1"
    shift
    local input_files=("$@")
    
    print_status "Mixing ${#input_files[@]} tracks → $output_file"
    
    # Calculate total input size
    local total_size=0
    for file in "${input_files[@]}"; do
        local file_size=$(du -k "$file" | cut -f1)
        total_size=$((total_size + file_size))
    done
    
    print_status "Processing ${total_size}KB of audio data..."
    
    # Start SoX mixing in background
    sox -m "${input_files[@]}" "$output_file" &
    local sox_pid=$!
    
    # Track start time
    local start_time=$(date +%s)
    
    # Monitor progress
    while kill -0 $sox_pid 2>/dev/null; do
        if [[ -f "$output_file" ]]; then
            local current_size=$(du -k "$output_file" 2>/dev/null | cut -f1 || echo 0)
            local current_time=$(date +%s)
            local elapsed=$((current_time - start_time))
            
            if [[ $current_size -gt 0 && $total_size -gt 0 ]]; then
                local progress=$((current_size * 100 / total_size))
                local current_mb=$((current_size / 1024))
                local total_mb=$((total_size / 1024))
                
                # ETA calculation
                if [[ $elapsed -gt 2 && $progress -gt 0 ]]; then
                    local rate=$((current_size / elapsed))
                    if [[ $rate -gt 0 ]]; then
                        local remaining_kb=$((total_size - current_size))
                        local remaining_sec=$((remaining_kb / rate))
                        local eta_min=$((remaining_sec / 60))
                        local eta_sec=$((remaining_sec % 60))
                        printf "\r[INFO] Progress: %d%% (%dMB/%dMB) ETA: %dm%02ds" "$progress" "$current_mb" "$total_mb" "$eta_min" "$eta_sec"
                    else
                        printf "\r[INFO] Progress: %d%% (%dMB/%dMB) ETA: calculating..." "$progress" "$current_mb" "$total_mb"
                    fi
                else
                    printf "\r[INFO] Progress: %d%% (%dMB/%dMB) ETA: calculating..." "$progress" "$current_mb" "$total_mb"
                fi
            fi
        fi
        sleep 1
    done
    
    wait $sox_pid
    local sox_result=$?
    echo ""  # New line after progress
    
    if [[ $sox_result -eq 0 ]]; then
        local size=$(du -h "$output_file" | cut -f1)
        local total_time=$(($(date +%s) - start_time))
        print_success "Mixed audio created: $size (took ${total_time}s)"
    else
        print_error "Failed to create mixed audio"
        exit 1
    fi
}

# Function to create Opus output
create_opus_output() {
    local input_file="$1"
    local output_file="${input_file%.ogg}.opus"
    
    print_status "Compressing to Opus (64kbps for speech)..."
    
    # Convert directly to Opus-friendly format to minimize temp file size
    # Downsample to 22kHz mono (perfect for speech, tiny temp file)
    local temp_wav="temp_opus_$$.wav"
    
    print_status "Creating optimized temp file (22kHz mono for small size)..."
    sox "$input_file" -r 22050 -c 1 "$temp_wav"  # 22kHz mono instead of 48kHz stereo
    
    # Encode with Opus (opusenc shows built-in progress)
    opusenc --bitrate 64 --music "$temp_wav" "$output_file"
    rm -f "$temp_wav"
    
    if [[ $? -eq 0 ]]; then
        local original_size=$(du -h "$input_file" | cut -f1)
        local opus_size=$(du -h "$output_file" | cut -f1)
        print_success "Opus created: $original_size → $opus_size"
        
        # Remove the original OGG file to save space
        rm -f "$input_file"
    else
        print_error "Failed to create Opus file"
        exit 1
    fi
}

# Main function to process zip file
process_zip() {
    local zip_file="$1"
    local custom_output="$2"
    
    # Create extraction directory
    local extract_dir="extracted_$(basename "$zip_file" .zip | sed 's/.vorbis$//')_$$"
    extract_zip "$zip_file" "$extract_dir"
    
    # Change to extraction directory
    cd "$extract_dir"
    
    # Find OGG files
    local ogg_files=(*.ogg)
    
    if [[ ${#ogg_files[@]} -eq 0 ]] || [[ ! -f "${ogg_files[0]}" ]]; then
        print_error "No OGG files found in zip"
        cd ..
        rm -rf "$extract_dir"
        exit 1
    fi
    
    # Sort files naturally
    IFS=$'\n' ogg_files=($(sort <<<"${ogg_files[*]}"))
    unset IFS
    
    print_status "Found ${#ogg_files[@]} OGG files:"
    for file in "${ogg_files[@]}"; do
        echo "  - $file"
    done
    
    # Generate timestamp and create output directory
    local timestamp=$(date +%Y%m%d_%H%M%S)
    local output_dir="stitched_audio"
    mkdir -p "$output_dir"
    
    # Mix audio files
    create_mixed_output "$output_dir/meeting_mixed_${timestamp}.ogg" "${ogg_files[@]}"
    
    # Convert to Opus and remove original
    create_opus_output "$output_dir/meeting_mixed_${timestamp}.ogg"
    
    # Move output to final location and cleanup
    cd ..
    
    if [[ -n "$custom_output" ]]; then
        mkdir -p "$custom_output"
        mv "$extract_dir/$output_dir"/* "$custom_output/"
        final_output="$custom_output"
    else
        mv "$extract_dir/$output_dir" "./meeting_${timestamp}"
        final_output="meeting_${timestamp}"
    fi
    
    rm -rf "$extract_dir"
    
    print_success "Complete! Output: $final_output/"
    ls -lh "$final_output/"* 2>/dev/null
}

# Main function to process current directory
process_local() {
    local custom_output="$1"
    
    # Find OGG files in current directory
    local ogg_files=(*.ogg)
    
    if [[ ${#ogg_files[@]} -eq 0 ]] || [[ ! -f "${ogg_files[0]}" ]]; then
        print_error "No OGG files found in current directory"
        exit 1
    fi
    
    # Sort files naturally
    IFS=$'\n' ogg_files=($(sort <<<"${ogg_files[*]}"))
    unset IFS
    
    print_status "Found ${#ogg_files[@]} OGG files:"
    for file in "${ogg_files[@]}"; do
        echo "  - $file"
    done
    
    # Generate timestamp
    local timestamp=$(date +%Y%m%d_%H%M%S)
    local output_dir="${custom_output:-meeting_${timestamp}}"
    mkdir -p "$output_dir"
    
    # Mix audio files
    create_mixed_output "$output_dir/meeting_mixed_${timestamp}.ogg" "${ogg_files[@]}"
    
    # Convert to Opus and remove original
    create_opus_output "$output_dir/meeting_mixed_${timestamp}.ogg"
    
    print_success "Complete! Output: $output_dir/"
    ls -lh "$output_dir/"* 2>/dev/null
}

# Parse arguments
CUSTOM_OUTPUT=""
ZIP_FILE=""

while [[ $# -gt 0 ]]; do
    case $1 in
        --help|-h)
            echo "Simple OGG Audio Stitching with Opus Compression"
            echo ""
            echo "Usage: $0 [zipfile.zip] [--output DIR]"
            echo ""
            echo "Examples:"
            echo "  $0 meeting.zip                    # Mix → Opus in meeting_TIMESTAMP/"
            echo "  $0 meeting.zip --output /storage  # Mix → Opus in /storage/"
            echo "  $0 --output ~/audio               # Mix local OGGs → ~/audio/"
            echo ""
            echo "What it does:"
            echo "  1. Extract zip (if provided)"
            echo "  2. Mix all OGG tracks with SoX (with progress)"
            echo "  3. Compress to Opus (90MB → ~15MB)"
            echo "  4. Delete intermediate files"
            echo "  5. Output: 1 small .opus file"
            echo ""
            echo "Requirements: sox unzip opus-tools"
            exit 0
            ;;
        --output)
            shift
            CUSTOM_OUTPUT="$1"
            ;;
        *.zip|*.vorbis.zip)
            ZIP_FILE="$1"
            ;;
        *)
            print_error "Unknown argument: $1"
            echo "Use --help for usage information"
            exit 1
            ;;
    esac
    shift
done

# Check dependencies
check_sox
check_opus

# Process files
if [[ -n "$ZIP_FILE" ]]; then
    check_unzip
    process_zip "$ZIP_FILE" "$CUSTOM_OUTPUT"
else
    process_local "$CUSTOM_OUTPUT"
fi
