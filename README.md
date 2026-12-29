# Spotonify

A minimal iPhone app that lists your 50 most recently liked songs and plays them on your iPhone or on another of your Spotify devices.

The source of truth is the ***plain spec in [memento/spotonify.plain](memento/spotonify.plain). What it could share with other Spotify apps is in [memento/template/spotify_ios_app.plain](memento/template/spotify_ios_app.plain). The Swift code is generated from it and is not committed.

## Requirements

- Xcode with an iOS 17 or newer simulator, and `python3`
- An iPhone with the Spotify app and a Spotify Premium account
- An app in the [Spotify developer dashboard](https://developer.spotify.com/dashboard) with the redirect URI `spotonify://callback` and the bundle ID `com.dusano.spotonify`

## Set your IDs

Create `Local.xcconfig` in the project root. Git ignores it.

```
SPOTIFY_CLIENT_ID = <your Spotify client ID>
DEVELOPMENT_TEAM = <your Apple team ID>
```

## Generate the code

In Claude Code with [rs-toolkit](https://www.npmjs.com/package/@plainlang/rs-toolkit) installed:

```
/regenerate memento/spotonify.plain
```

The Xcode project is written to `dist/`. Do not edit it by hand: the next regeneration overwrites it.

## Run

```
open dist/Spotonify.xcodeproj
```

Select your iPhone and press Run.

## Test

```
test_scripts/run_unittests_swift.sh dist
test_scripts/run_conformance_tests_swift.sh dist plain_module/tests
```

The conformance tests use the app in a simulator, with a fake server in place of Spotify. They are generated from the scenarios in [memento/tests](memento/tests).
