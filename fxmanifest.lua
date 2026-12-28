fx_version 'cerulean'
game 'rdr3'
rdr3_warning 'I acknowledge that this is a prerelease build of RedM, and I am aware my resources *will* become incompatible once RedM ships.'
lua54 'yes'

author 'DB-Mining'
description 'DB-Mining: mining job for VORP Core: pickaxe durability, skill checks, weighted rewards, job lock, Discord logging'
version '1.0.0'

dependencies {
    'vorp_core',
    'vorp_inventory'
}

shared_script 'config.lua'

client_scripts {
    'client/main.lua'
}

server_scripts {
    'server/main.lua'
}

ui_page 'html/index.html'

files {
    'html/index.html'
}
