# Build Note Sorter on a Mac

The build targets macOS 14 or later and uses Apple's Command Line Tools for Xcode. Check that `xcrun swiftc --version` and `/usr/bin/python3 --version` work. The app also uses `/usr/bin/python3` when it runs. No pip or Swift package downloads are needed.

Start with the repository in a folder of its own. The build writes to **Note Sorter.app in the parent folder**. If an app with that name is already there, use another location to avoid overwriting it.

In Terminal, change to the repository folder and run these commands.

```sh
./test.sh
./build.sh
```

The tests use fictional notes and temporary files. The build creates an ad hoc signed app for your Mac’s processor. Open the app and try the practice cards. See [the README](README.md) to use your own export.

Keep personal exports, vaults, review history and built apps outside this repository.
