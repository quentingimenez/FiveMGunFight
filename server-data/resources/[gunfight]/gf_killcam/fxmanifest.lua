fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'gf_killcam'
description "Gunfight : killcam, la victime revoit la vraie vidéo de l'écran de son tueur"
version '1.0.0'

shared_scripts {
    'config.lua',
    'parts.lua',
}

client_scripts {
    'capture.lua',
}

server_scripts {
    'store.lua',
    'server.lua',
}

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/ring.js',
    'html/webm.js',
    'html/support.js',
    'html/cadence.js',
    'html/nettoyage.js',
    'html/hud_etat.js',
    'html/hud_dessin.js',
    'html/timecode.js',
    'html/incrustation.js',
    'html/demux.js',
    'html/lecteur.js',
    'html/capture.js',
    'html/liste_admin.js',
    'html/app.js',
    'html/vendor/three.min.js',
    'html/vendor/LICENSE-three.txt',
}

dependencies {
    'gf_core',
    'gf_ui',
}
