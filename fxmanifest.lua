-- WaterAC by AmirALiZzZ (github.com/AmirALiZzZ) | based on FIREAC (c) Amirreza Jaberi | AGPL-3.0
fx_version 'cerulean'
game 'gta5'

author 'Amirreza Jaberi'
description 'WATERAC hardened anti-cheat and admin UI'
version '8.0.0'

ui_page 'ui/index.html'

files {
    'ui/*.html',
    'ui/css/*.css',
    'ui/js/*.js',
    'ui/assists/**/*.*'
}

shared_scripts {
    'tables/*.lua',
    'configs/water-config.lua',
    'configs/water-shield-config.lua'
}

client_scripts {
    'src/water-client.lua',
    'src/water-menu.lua',
    'src/water-shield-client.lua'
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'configs/water-webhook.lua',
    'src/water-server.lua',
    'src/water-shield-server.lua'
}

exports {
    'WATERAC_CHANGE_TEMP_WHITELIST',
    'WATERAC_CHANGE_TEMP_WHHITELIST',
    'WATERAC_CHECK_TEMP_WHITELIST',
    'WATERAC_ACTION'
}

server_exports {
    'WATERAC_CHANGE_TEMP_WHITELIST',
    'WATERAC_CHANGE_TEMP_WHHITELIST',
    'WATERAC_CHECK_TEMP_WHITELIST',
    'WATERAC_ACTION',
    'WATERAC_BAN_PLAYER',
    'BanPlayer',
    'WATERAC_UNBAN_PLAYER',
    'UnbanPlayer'
}

dependencies {
    'oxmysql'
}
