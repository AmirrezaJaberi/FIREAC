<!-- WaterAC by AmirALiZzZ (github.com/AmirALiZzZ) | based on FIREAC (c) Amirreza Jaberi | AGPL-3.0 -->
<h1 align="center"><img src="ui/assists/logo.png" alt="" height="30"> <b>WaterAC</b></h1>

<p align="center"><b><a href="https://discord.gg/qjXy8Sdh3A">Discord</a></b></p>

WaterAC is a free FiveM anti-cheat for ESX, QBCore and standalone servers.

### 🛡️ Features

<details>
  <summary><b>Client Side Protection</b></summary>

- Anti-Health Hack
- Anti-Armor Hack
- Anti-Infinite Ammo
- Anti-Spectate
- Anti-Infinite Stamina
- Anti-Blacklist Weapon
- Anti-God Mode
- Anti-Noclip
- Anti-Rainbow Vehicle
- Anti-Teleport Vehicle / Ped
- Anti-Invisible
- Anti-Change Speed
- Anti-Free Camera
- Anti-Plate Changer
- Anti-Blacklist Plate
- Anti-Night Vision / Thermal Vision
- Anti-Super Jump
- Anti-Tiny Ped
- Anti-Ped Changer
- Anti-Blacklist Tasks / Animations
- Anti-Pickup Collect
- Anti-Suicide
</details>

<details>
  <summary><b>Server Side Protection</b></summary>

- Anti-Spam Chat
- Anti-Blacklist Commands
- Anti-Weapon Damage Changer
- Anti-Blacklist Word
- Anti-Bring All
- Anti-Blacklist Trigger
- Anti-Spam Trigger
- Anti-Clear Ped Tasks
- Anti-Taze Players
- Anti-Inject
- Anti-Blacklist Explosion
- Anti-Explosion Spam
- Anti-Blacklist Object / Ped / Vehicle
- Anti-Spam Object / Ped / Vehicle
- Anti-Change Permission
- Anti-Play Sound
- Server-Side Admin Menu Authorization
- Server-Validated Ban and Unban Actions
</details>

---

- Shield: entity, particle, projectile, fire and trigger flood limits
- Shield: honeypot events, heartbeat, resource stop, modified explosions
- Shield: chat links, long messages, super run, vehicle speed, menu textures

### 📦 Installation

Import `database.sql`, then add to `server.cfg`:

```cfg
ensure oxmysql
ensure WaterAC
```

Settings are in `configs/`. Build the panel with `cd web && npm install && npx vite build`.

### 📝 Commands

| Command | Description |
| ------- | ----------- |
| `funban [Ban ID]` | Unban a user from the database |
| `unban [Ban ID]` | Unban a user from the database |
| `addadmin [ID]` | Add an administrator with admin-menu access |
| `addwhitelist [ID]` | Add a player to the whitelist |
| `addunban [ID]` | Grant unban access |
| `wateracban [ID] [Reason]` | Ban a player |
| `wateracunban [Ban ID]` | Remove a ban |


### 💬 Support

[Join the Discord](https://discord.gg/qjXy8Sdh3A)

### 📜 License

AGPL-3.0. Based on [FIREAC](https://github.com/AmirrezaJaberi/FIREAC) by Amirreza Jaberi.
