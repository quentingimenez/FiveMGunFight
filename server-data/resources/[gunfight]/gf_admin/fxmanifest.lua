fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'gf_admin'
description "Gunfight : panneau d'administration"
version '1.0.0'

ui_page 'html/index.html'

shared_script 'commands.lua'
server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'audit.lua',
    'server.lua',
}
client_script 'client.lua'

dependencies { 'oxmysql', 'gf_core', 'gf_db', 'gf_ui' }

files {
    'html/index.html',
    'html/style.css',
    'html/app.js',
    'html/don.js',
    'html/trefles.js',
    'html/vehicules.js',
    'html/fonts/saira-condensed-400.woff2',
    'html/fonts/saira-condensed-500.woff2',
    'html/fonts/saira-condensed-800.woff2',
    'html/fonts/jetbrains-mono-500.woff2',
    'html/fonts/jetbrains-mono-700.woff2',
    'html/fonts/OFL-saira-condensed.txt',
    'html/fonts/OFL-jetbrains-mono.txt',
}
