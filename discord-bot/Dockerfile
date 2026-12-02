# =============================================================================
#  Bot Discord du serveur Gunfight (bienvenue, tickets, giveaways).
#  Publié par la CI (docker.yml, job bot) et construit en local par
#  docker-compose.yml (service discord-bot, profil « discord »).
#  Image de base épinglée par digest ; dépendances figées par package-lock.json.
# =============================================================================
FROM node:22.21.1-alpine3.22@sha256:b2358485e3e33bc3a33114d2b1bdb18cdbe4df01bd2b257198eb51beb1f026c5

ENV NODE_ENV=production \
    DATA_DIR=/app/data

WORKDIR /app

# Correctifs de sécurité d'Alpine (openssl, musl, zlib) publiés après le digest.
RUN apk upgrade --no-cache

COPY package.json package-lock.json ./
# npm, npx et corepack ne servent qu'à l'installation : retirés de l'image
# finale, ils y apportaient leurs propres failles (tar, glob…) signalées par
# Trivy, sans jamais être exécutés par le bot.
RUN npm ci --omit=dev --no-audit --no-fund \
 && npm cache clean --force \
 && rm -rf /usr/local/lib/node_modules/npm /usr/local/lib/node_modules/corepack \
           /usr/local/bin/npm /usr/local/bin/npx /usr/local/bin/corepack /root/.npm

COPY src ./src

# Dossier de l'état (volume discordbot) : appartient à l'utilisateur node.
RUN mkdir -p /app/data && chown 1000:1000 /app/data
# Utilisateur « node » de l'image officielle (uid 1000), en numérique.
USER 1000:1000

CMD ["node", "src/index.js"]
