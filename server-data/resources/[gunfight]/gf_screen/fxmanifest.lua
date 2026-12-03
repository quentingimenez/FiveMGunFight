fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'gf_screen'
description "Gunfight : visionnage discret de l'écran d'un joueur par un administrateur"
version '1.0.0'

ui_page 'html/index.html'

shared_script 'config.lua'
client_script 'client.lua'
server_script 'server.lua'

dependencies { 'gf_core', 'gf_admin' }

files {
    'html/index.html',
    'html/style.css',
    'html/app.js',
    'html/vendor/three.min.js',
    'html/fonts/saira-condensed-400.woff2',
    'html/fonts/saira-condensed-500.woff2',
    'html/fonts/saira-condensed-800.woff2',
    'html/fonts/gunfight-display-800-italic.woff2',
    'html/fonts/jetbrains-mono-500.woff2',
    'html/fonts/jetbrains-mono-700.woff2',
    'html/fonts/OFL-saira-condensed.txt',
    'html/fonts/OFL-jetbrains-mono.txt',
}
