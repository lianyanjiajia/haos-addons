# Home Assistant OS Add-ons

Personal Home Assistant OS add-on repository maintained by [lianyanjiajia](https://github.com/lianyanjiajia).

## Add Repository to Home Assistant

[![Open your Home Assistant instance and show the add add-on repository dialog with a specific repository URL pre-filled.](https://my.home-assistant.io/badges/supervisor_add_addon_repository.svg)](https://my.home-assistant.io/redirect/supervisor_add_addon_repository/?repository_url=https%3A%2F%2Fgithub.com%2Flianyanjiajia%2Fhaos-addons)

Or add manually in Home Assistant:
**Settings → Apps (Add-ons) → Add-on Store → `⋮` (top right) → Repositories** and paste:

```text
https://github.com/lianyanjiajia/haos-addons
```

## Included Add-ons

| Add-on | Slug | Version | Architectures | Ports | Notes |
| --- | --- | --- | --- | --- | --- |
| **GPT-Load** | `gpt_load` | `2.0.0-rc.71.1` | `aarch64`, `amd64` | `20012` (Web UI & API), `1455`, `54545`, `51121` | Multi-channel AI API gateway (`tbphp/gpt-load` v2). Leave `auth_key` / `encryption_key` empty on first start to auto-generate in `/data/gpt-load/`. |
| **Open-XiaoAI Bridge** | `open_xiaoai_bridge` | `1.1.0` | `aarch64`, `amd64`, `armv7` | Host network (`4399`) | Bridges open-xiaoai speakers to Home Assistant Assist Pipeline with local SenseVoice ASR & Silero VAD. **Set `ha_token` (Long-Lived Access Token) in configuration after install**; leave `ha_public_url` empty to auto-detect LAN IP. |
| **Provider Watcher** | `ma_provider_watcher` | `2.0.0.20261128102027` | `aarch64`, `amd64`, `armhf`, `armv7`, `i386` | — | Re-installs the bundled `ytmusic_free` provider (`1.2.4`) into Music Assistant after container restarts. **Requires Protection Mode disabled** for Docker API access. |
