### Fixed

- `close` now unmaps the file and frees decompressed bytes; reading a closed dataset throws `ArgumentError`.
