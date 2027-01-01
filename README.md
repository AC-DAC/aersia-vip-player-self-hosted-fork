# Aersia VIPVGM Player — Self-Hosted Fork

A self-hosted fork of [fpgaminer/vip-html5-player](https://github.com/fpgaminer/vip-html5-player), an HTML5 player for the [Vidya Intarweb Playlist](https://www.vipvgm.net) curated by Cats777 at [Aersia.net](https://aersia.net).

Live instance: privately hosted.

![Aersia VIP Player](assets/screenshots/aersia-player.png)

---

## What's Different From Upstream

| Feature | Upstream | This Fork |
|---------|----------|-----------|
| Playback mode | Shuffle only | Shuffle + Sequential toggle |
| Previous button | Goes to previous track | Shuffle: restarts current track. Sequential: goes to previous track |
| Session persistence | Volume + playlist | + Shuffle mode, per-playlist last track |
| Hosting | GitHub Pages | Self-hosted on Raspberry Pi 4B via Nginx |
| Playlist format | XML (aersia.net CDN) | JSON (vipvgm.net) + local proxy on Pi |
| Playlists | VIP, Mellow, Source, Exiled, WAP | VIP, Source, Mellow, Exiled, Omni, WAP |

---

## Infrastructure

```
Browser → Cloudflare (TLS proxy) → Cloudflare Tunnel → Nginx on Pi → index.html
```

| Component | Detail |
|-----------|--------|
| Server | Raspberry Pi 4 Model B 4GB, Debian Trixie ARM64 |
| Web server | Nginx 1.26 |
| TLS | Let's Encrypt via Certbot (DNS-01 challenge, Cloudflare plugin) |
| DNS | Cloudflare — CNAME to Cloudflare Tunnel, home IP not exposed |
| External access | Cloudflare Tunnel — outbound only, no open inbound ports, ISP-agnostic |
| Domain | Subdomain isolates from future portfolio at root domain |

---

## Features

- **Sequential mode** — play tracks in playlist order rather than random. Toggle via the shuffle button in the control bar (`fa-random` = shuffle, `fa-list-ol` = sequential). Pressing Next always advances from the currently playing track, regardless of whether it was reached via the next button or by clicking directly.
- **Previous button behaviour** — in shuffle mode, Previous restarts the current track from the beginning. In sequential mode, Previous plays the track before it in the playlist (from the first, the last).
- **Persistent state** — the shuffle setting and each playlist's last played track are stored. Switching playlists goes back to the last track in each, from its start.
- **Touch screens** — phones, held either way, and tablets get large buttons, and a seek bar a finger can drag.
- **Keyboard and screen readers** — Tab reaches every control. The track list is one stop: arrows, Page Up/Down, Home and End move through it, Enter or Space plays. On the seek bar, arrows move 5 seconds and Page Up/Down 30. Space plays and pauses everywhere else.
- **Media keys** — headphones, a keyboard's media keys and the lock screen play, pause and change track, and show what's playing, where the browser supports it.
- **Source fallback** — Source playlist tracks attempt to stream from `mu/source/` first. On failure, the player automatically retries from `mu/` before skipping to the next track.
- **Dropped connection** — a single broken track is skipped, but after 3 failures in a row (or at once when the device is offline) the player stops, goes back to the track that failed first and says so. Play, or the connection coming back, carries on from the same place.
- **Playlist that won't load** — a message says so, instead of an empty page. A slow playlist can't land on top of one chosen after it.
- **Omni playlist** — merges VIP, Mellow, Exiled and WAP into a single A-Z sorted playlist. Fetches all four rosters in parallel; one that fails to load is left out instead of breaking the rest.
- **Privacy** — `robots.txt` + `noindex` meta tag, so search engines don't list it. The page loads its libraries (jQuery, jQuery UI, Font Awesome) from its own `vendor/` folder; only the music and the WAP list come from outside.
- **Live playlist** — roster JSON files served from a local Pi proxy (`/roster/`), refreshed weekly via cron from `vipvgm.net`. WAP still uses XML from the original Aersia CDN. No local music storage required.

---

## Persistence Logic

State is stored in `localStorage` with the following keys:

| Key | Type | Purpose |
|-----|------|---------|
| `playlist` | string | Active playlist name (VIP, Mellow, etc.) |
| `shuffle` | boolean string | Playback mode |
| `volume` | number | Volume level |
| `last_track_<playlist>` | string | Track ID string per playlist — restores UI highlight and scroll position |

**Priority chain on load:** default → localStorage → URL hash (each overrides the previous). In shuffle mode the stored track is not used: without a hash, a visit starts on a random one.

**Per-playlist position:** each playlist stores its last position independently. Switching playlists restores where you left off in the target playlist rather than starting from the top.

**Sequential position:** `playTrack()` only pushes to `g_previous` when the incoming `trackid` differs from `g_previous[g_previous_idx]`. This prevents double-push when called from `playNextTrack()`, which already pushes before calling `playTrack()`. Direct clicks from the track list still record correctly.

---

## External Access

External access is handled via Cloudflare Tunnel (`cloudflared`), running as a systemd service on the Pi. The tunnel establishes an outbound-only connection to Cloudflare's edge — no port forwarding required, no dynamic DNS maintenance, and the home IP is never exposed.

The previous dynamic DNS approach (`update-cloudflare-dns.sh` + cron) was retired after an ISP change to a residential plan that blocks inbound ports 80/443.

---

## Access & Privacy

The live instance is privately hosted and its address isn't published here, but it has no login: anyone who has the address can open it. It is kept out of search engines and the origin is hidden by:
- `robots.txt` disallowing all crawlers
- `noindex, nofollow` meta tag
- Cloudflare proxy hiding the origin IP

**Note on Cloudflare Access:** Zero Trust access control (email PIN gate) was evaluated but not implemented. Cloudflare Access would block requests before the browser can authenticate, incompatible with how the player fetches roster files. The player holds no personal data, so it stays without a login.

**Note on PWA:** A PWA manifest and service worker were implemented and tested. Background audio playback on locked screens proved unreliable across Android (including GrapheneOS) and iOS due to OS-level power management killing the browser process. Since a broken PWA is worse than no PWA, it was removed. A native companion app, [Aersia VIPVGM Player — Android](https://github.com/AC-DAC/aersia-vip-player-android), covers background playback and lock screen controls instead.

---

## Deployment

Copy updated files to the Pi:

```bash
scp -r ./vendor pi:/var/www/aersia/      # first: index.html needs it
scp ./index.html ./robots.txt ./apple-touch-icon.png ./favicon/*.png ./favicon/favicon.ico pi:/var/www/aersia/
scp ./deploy/update-aersia-roster.sh pi:  # runs weekly: 0 3 * * 1 ~/update-aersia-roster.sh
ssh pi 'sudo chown -R alex:www-data /var/www/aersia/index.html /var/www/aersia/robots.txt /var/www/aersia/vendor'
```

Nginx config at `/etc/nginx/sites-available/aersia` — HTTP redirects to HTTPS, SSL served from Let's Encrypt certificates.

---

## Playlists

| Playlist | Format | Status |
|----------|--------|--------|
| VIP | JSON | ✅ Active — `vipvgm.net/roster.min.json` (local proxy) |
| Source | JSON | ✅ Active — `vipvgm.net/roster.min.json`, filtered to `s_file` tracks with `mu/source/` → `mu/` fallback |
| Mellow | JSON | ✅ Active — `vipvgm.net/roster-mellow.min.json` (local proxy) |
| Exiled | JSON | ✅ Active — `vipvgm.net/roster-exiled.min.json` (local proxy) |
| Omni | JSON + XML | ✅ Active — VIP + Mellow + Exiled + WAP merged and sorted A-Z |
| WAP | XML | ✅ Active — `wap.aersia.net/roster.xml` |

**Why a local proxy?** `vipvgm.net` does not include `Access-Control-Allow-Origin` headers on its JSON roster files, blocking cross-origin requests from the browser. Audio files are served with permissive CORS headers and stream directly from `vipvgm.net/mu/`. The local proxy only applies to the small roster metadata files, not the audio itself.

**Roster refresh:** `deploy/update-aersia-roster.sh` runs weekly via cron and re-fetches the three JSON files to `/var/www/aersia/roster/`. Each download is checked first (no HTTP error, valid JSON, has tracks) and only then swapped in, so any failure keeps the last known good copy. Results go to the systemd journal.

**Source playlist:** VIP contains arranged/remixed versions of tracks. Source contains the original unremixed versions of the same tracks. It lists only the VIP tracks that have one (683 of 2,721 in December 2026). Source tracks attempt `mu/source/` first and fall back to `mu/` automatically — no tracks are skipped due to CDN path inconsistency.

**Omni playlist:** Client-side merge of VIP, Mellow, Exiled and WAP. Four roster files are fetched in parallel via `$.when.apply`, each parsed with its own config, concatenated, then sorted A-Z by game + title before the track list is rendered.

---

## Credits

- Playlist curated by [Cats777](https://aersia.net) — all music © respective owners
- Original HTML5 player by [fpgaminer](https://github.com/fpgaminer/vip-html5-player)
- Fork by Alex Chuc

## License

MIT, as upstream (`LICENSE`).
