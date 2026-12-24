# Publishing Mac Knotch updates

The public [updates branch](https://github.com/fermiion/Mac-Knotch/tree/updates) contains the signed Sparkle feed, a [stable download](https://raw.githubusercontent.com/fermiion/Mac-Knotch/updates/Mac-Knotch.dmg) and a build-specific copy of each installer. Both names point to the same Git blob. Keep the build-specific paths immutable so cached feeds always fetch the right bytes. The branch has its own history. Do not merge it into main.

## Signing

Keep the signing key private and back it up securely. Only the public key belongs in Info.plist. The packaging script reads the private key from an owner-only file outside the repository. Set `KNOTCH_SIGNING_KEY` to its path if using another location. Never put the key itself in an environment variable or in Git. A replacement key will not be trusted automatically by installed copies.

## Publish a build

1. Increase `CFBundleVersion` in Info.plist. The display version can stay the same for small changes.
2. Run the test suite and build the app. Create a DMG with Mac Knotch.app and the Applications shortcut. Verify the DMG and use the app extracted from that exact image for signing checks.
3. Clone only the distribution branch into a separate directory. From the source checkout run the following, substituting the actual app and DMG paths.

    ```sh
    git clone --single-branch --branch updates https://github.com/fermiion/Mac-Knotch.git ../distribution
    ./Scripts/prepare-update.py "/Volumes/Mac Knotch/Mac Knotch.app" "path/to/Mac-Knotch.dmg" ../distribution
    ```

4. Review the signed XML, validate the download and verify that the new build number is higher. Stage only appcast.xml, Mac-Knotch.dmg and the new build directory. Commit and push to `updates` together. Never edit the XML after signing.
5. Verify the live files against the originals after GitHub caches refresh. Test the manual check on a previous updater-enabled build and on the current build. Complete a test install and relaunch on a Mac before announcing an update.

Sparkle validates the signed feed, the bundle identifier and the signed archive before extraction. Updates require user confirmation. Apple's Developer ID signing and notarization are separate from Sparkle signing.

## Windows updates

Build 21 is the first Windows client with in-app installation. The [windows-dist branch](https://github.com/fermiion/Mac-Knotch/tree/windows-dist) keeps the stable EXE download for first installs and older clients. Its signed `version.json` identifies a specific distribution commit so newer clients download the correct file even when the branch advances.

Use Python 3.9+, OpenSSL and the .NET 10 SDK. Keep the Windows P-256 signing key outside the repository in an owner-only file. Back it up securely. Set `KNOTCH_WINDOWS_SIGNING_KEY` to the file path if you use a different location from the publishing script. The Windows key is separate from Sparkle and from Windows Authenticode. Existing clients trust the public key in `Windows/UpdateFeed.cs`.

1. Increment the four-part Windows version in `Windows/MacKnotch.csproj`. Push the source and wait for the Windows workflow, including the packaged restart test, to pass.
2. In a separate checkout of `windows-dist`, copy the tested artifact to `Mac-Knotch.exe`. Compare its SHA-256 with the Windows job log. Commit the executable locally and leave that checkout clean.
3. From the source checkout, sign the feed with the full source commit ID and the SHA-256 from that job.

    ```sh
    python3 Scripts/prepare-windows-update.py ../windows-dist "$SOURCE_COMMIT" "$WINDOWS_SHA256"
    ```

4. Review `version.json` and `SHA256SUMS`. Update the distribution README with the build number, checksum, source and Windows checks. Commit these files and push both commits together to `windows-dist`. Keep the payload commit in the branch history.
5. Download the public feed and its commit-specific EXE. Check them with `dotnet run --project Tests/WindowsUpdates -- --verify version.json Mac-Knotch.exe`. Verify the stable download matches as well. Check for Updates in the previous updater-enabled client before announcing the build.
