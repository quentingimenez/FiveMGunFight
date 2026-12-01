# =============================================================================
#  Bot Discord du serveur Gunfight (bienvenue, tickets, giveaways).
#  Construit par docker-compose.yml (service discord-bot, profil « discord »).
#  Image de base épinglée par digest ; dépendances figées par package-lock.json.
# =============================================================================
FROM node:22.21.1-alpine3.22@sha256:b2358485e3e33bc3a33114d2b1bdb18cdbe4df01bd2b257198eb51beb1f026c5

ENV NODE_ENV=production \
    DATA_DIR=/app/data

WORKDIR /app

COPY package.json package-lock.json ./
RUN npm ci --omit=dev --no-audit --no-fund \
 && npm cache clean --force

COPY src ./src

# Dossier de l'état (volume discordbot) : appartient à l'utilisateur node.
RUN mkdir -p /app/data && chown node:node /app/data
USER node

CMD ["node", "src/index.js"]
