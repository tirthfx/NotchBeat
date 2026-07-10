# Spotify setup (one-time)

NotchBeat talks to the Spotify Web API using an authorization-code + PKCE
flow — no client secret is embedded, so the only thing you need is a client ID
from your own (free) Spotify developer app.

1. Go to <https://developer.spotify.com/dashboard>, log in with your Spotify
   account, and click **Create app**.
2. Fill in:
   - **App name / description** — anything, e.g. "NotchBeat"
   - **Redirect URI** — exactly `notchbeat://auth-callback`
   - **API** — Web API
3. Copy the app's **Client ID** from its settings page.
4. In `project.yml`, replace `YOUR_SPOTIFY_CLIENT_ID` with your client ID,
   then run `xcodegen generate` and rebuild.
   (Editing `SpotifyClientID` in `NotchBeat/Info.plist` also works, but note
   that `xcodegen generate` regenerates that file from `project.yml`.)
5. Run NotchBeat, click the menu-bar note icon → **Connect Spotify…**, and
   approve access in the sign-in sheet.

Notes:

- The client ID is not a secret in a PKCE flow — committing it is fine.
- Spotify apps start in "Development mode", which only allows allow-listed
  accounts; the account that created the app works out of the box.
- Now-playing metadata requires an active Spotify session (desktop app,
  phone, or web player) on the same account.
