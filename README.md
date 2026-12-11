
# La Pasion

A lightweight, multithreaded Windows file organizer with automatic 
categorization, exact duplicate detection, and customizable file renaming.

## Features

- Automatic extension-based file categorization
- Multithreaded duplicate detection
- Automatic CPU thread detection
- Custom filename patterns with arithmetic offsets
- Arabic and Roman numeral numbering
- Interactive configuration menu
- Automatic PowerShell 7 installation
- Execution statistics and overwrite protection

## Technology Stack

| Technology | Purpose |
|---|---|
| Windows Batch (CMD) | Bootstrap and dependency management |
| PowerShell 7 | Core processing engine |
| .NET | File system operations and CPU detection |
| SHA-256 | Content hashing |
| Binary comparison | Exact duplicate verification |
| WinGet | Automatic dependency installation |

## Architecture

La Pasion uses a hybrid CMD/PowerShell architecture:

- **Bootstrap layer:** Dependency detection and automatic setup.
- **Presentation layer:** Interactive CLI menu and configuration.
- **Processing layer:** File indexing, size filtering, and parallel hashing.
- **Verification layer:** Byte-for-byte duplicate comparison.
- **Storage layer:** Sequential file movement and renaming.

## Optimization

- Adaptive worker allocation
- File-size prefiltering
- Cached hash lookups
- Parallel hash computation
- Sequential I/O to prevent naming conflicts

## Requirements

- Windows 10 or 11
- PowerShell 7 (automatic installation supported)
- Internet connection for initial dependency installation

## Usage

1. Place `LaPasion.bat` inside the target directory.
2. Run the script.
3. Configure the desired settings.
4. Press `S` to start processing.

Duplicates are moved into `_duplicates` rather than permanently deleted.

## Status

Experimental. Feel free to test 
