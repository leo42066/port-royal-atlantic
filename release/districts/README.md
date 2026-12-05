# Waterfront art for Port Royal Atlantic

These files supply the managed Godot resources for the twelve playable districts. ART-MANIFEST.json records each reconstructed path and SHA-256, the artist archive name and checksum, and the checksum for every input piece. The release was prepared by comparing the reconstructed resources and importer settings with the artist archive.

The numbered pieces hold one LZMA stream. After decompression it begins with a JSON index on a single line. An entry contains an original file from the previous waterfront kit if applicable, the byte offset used from it, the byte count supplied here and the expected SHA-256. The remaining bytes follow the index order. This preserves materials and geometry already in the previous release without duplicating those files. imports.zip contains Godot importer metadata. The pinned base kit retains its license notices, which are copied into the game.

Run tools/world_build.sh to assemble the playable game. tools/world_kit.py restores the named resources and imports them. The artist’s reference images and design review project are separate from these runtime files. The complete public Windows release installs from a single ZIP.
