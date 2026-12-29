# Why I built Workspace Desktop

**Creator and project lead — [@bekirand](https://github.com/bekirand)**

I wanted a cleaner desktop without losing the folder paths already saved in my tools. Moving a project into a tidy workspace fixed the visual clutter, but any program that expected its former desktop path could still break.

The project grew through everyday use:

1. I grouped projects under English directory names and chose Russian labels for the desktop. Ordinary shortcuts sorted alongside applications, so I switched category icons to numbered junctions. That was my personal layout. The installer now leaves the folder structure up to you.
2. I wanted a single relevant command on right-click. The menu now offers Show or Hide based on the visible junctions. A folder can have a different name on the desktop.
3. I needed old paths to survive F2 and moves. A local watcher remembers previously used names and tracks managed folders by NTFS identity. The history dialog lets me reclaim an old name.
4. Testing surfaced two practical problems. Hidden aliases can get in the way inside Git repositories, and a damaged state file can stop synchronization. Workspace Desktop skips new historical junctions in Git working trees and can recover history from a valid local mirror.

I defined the workflow, selected the features and directed their testing. I used OpenAI Codex to help implement, review, test and document the software. I developed and tested four local preview builds before preparing 1.0.0 for the first public release.

## Related work

[NTFS junctions](https://learn.microsoft.com/en-us/windows/win32/fileio/hard-links-and-junctions) are a Windows feature. [JunctionMaster](https://bitsum.com/portfolio/junctionmaster/) and [FreeMove](https://github.com/imDema/FreeMove) address folder relocation. [Link Shell Extension](https://schinagl.priv.at/nt/hardlinkshellext/linkshellextension.html) provides a broader set of Explorer link operations, including Smart Move.

The design here focuses on choosing which projects appear on the desktop, keeping a history of paths and making previous names reversible from Explorer. I make no claim to having invented junctions or to being the first person to combine these ideas.

## How to verify a release

Check the owner, signed commit and annotated tag on GitHub. Download the matching release and compare the installer SHA-256 with the checksum in that tagged source tree. The signed snapshot binds the checksum to that version. A signature identifies the signing key. It cannot establish who first conceived a feature or prove independent creation.
